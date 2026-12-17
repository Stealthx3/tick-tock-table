// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The shield over the widget overlay's widgets while it closes: nothing
// reaches them, the keyboard focus comes back, and it is gone at rest.

#include "overlayshield.h"

#include <QAccessible>
#include <QDropEvent>
#include <QMimeData>
#include <QPointingDevice>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QQuickWindow>
#include <QSignalSpy>
#include <QTest>

using namespace Qt::StringLiterals;

namespace
{
// One of each kind of thing a widget may take input with, in columns of 50.
constexpr auto Scene = R"(
import QtQuick
import QtQuick.Controls.Basic
import Test
Window {
    id: w
    width: 500; height: 100; visible: true
    property var log: []
    property alias over: hover.hovered
    property alias overArea: area.containsMouse
    function add(what) { w.log = w.log.concat([what]); }
    Item {
        id: widgets
        objectName: "widgets"
        anchors.fill: parent
        enabled: !shield.disables
        MouseArea {
            id: area
            objectName: "area"
            width: 50; height: 100
            hoverEnabled: true
            onPressed: w.add("press")
            onClicked: w.add("click")
            onCanceled: w.add("cancel")
        }
        Item {
            x: 50; width: 50; height: 100
            TapHandler { onTapped: w.add("tap") }
            HoverHandler { id: hover }
            WheelHandler { acceptedDevices: PointerDevice.AllDevices; onWheel: w.add("wheel") }
        }
        Button {
            objectName: "button"
            x: 100; width: 50; height: 100
            text: "B"
            focusPolicy: Qt.StrongFocus
            action: Action { shortcut: "Ctrl+B" }
            onClicked: w.add("button")
        }
        Button {
            objectName: "plainButton"
            x: 150; width: 50; height: 100
            onClicked: w.add("plain")
        }
        // As KDE's tool buttons answer a screen reader.
        Button {
            objectName: "kdeButton"
            x: 350; width: 50; height: 100
            onClicked: w.add("kde")
            Accessible.onPressAction: clicked()
        }
        FocusScope {
            objectName: "scope"
            x: 200; width: 50; height: 100
            TextInput { objectName: "text"; anchors.fill: parent; focus: true }
        }
        DropArea {
            x: 250; width: 50; height: 100
            onEntered: w.add("drag")
            onDropped: w.add("drop")
        }
        MultiPointTouchArea {
            x: 300; width: 50; height: 100
            mouseEnabled: false
            onPressed: w.add("touch")
            onCanceled: w.add("touchcancel")
        }
    }
    OverlayShield { id: shield; objectName: "shield"; anchors.fill: parent; covered: widgets }
}
)";
}

class OverlayShieldTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void initTestCase()
    {
        qmlRegisterType<OverlayShield>("Test", 1, 0, "OverlayShield");
        m_touch.reset(QTest::createTouchDevice());
    }

    void init()
    {
        QQmlComponent component(&m_engine);
        component.setData(Scene, QUrl());
        m_window.reset(qobject_cast<QQuickWindow *>(component.create()));
        QVERIFY2(m_window, qPrintable(component.errorString()));
        m_window->requestActivate();
        QVERIFY(QTest::qWaitForWindowActive(m_window.get()));
        m_shield = m_window->findChild<OverlayShield *>();
        QVERIFY(m_shield);
    }

    void cleanup()
    {
        QAccessible::setActive(false);
        m_window.reset();
    }

    void everythingReachesTheWidgetsAtRest()
    {
        QVERIFY(!m_shield->isVisible());
        tryAll();
        for (const auto &what : {u"click"_s, u"tap"_s, u"wheel"_s, u"button"_s, u"drag"_s, u"drop"_s, u"touch"_s}) {
            QVERIFY2(log().contains(what), qPrintable(what));
        }
        QCOMPARE(item("text")->property("text").toString(), u"x"_s);
        QVERIFY(m_window->property("over").toBool());
    }

    void nothingReachesThemWhileItIsUp()
    {
        item("text")->forceActiveFocus();
        m_shield->raise();
        QVERIFY(m_shield->isVisible());
        QVERIFY(!m_shield->disables()); // no accessibility: no recoloring
        QVERIFY(item("widgets")->isEnabled());
        tryAll();
        QCOMPARE(log(), QStringList());
        QCOMPARE(item("text")->property("text").toString(), QString());
        QVERIFY(!m_window->property("over").toBool());
        hover(25);
        QVERIFY(!m_window->property("overArea").toBool());
        // Tab has not walked on from it.
        QCOMPARE(m_window->activeFocusItem(), m_shield);

        // And gone again, it takes nothing.
        QSignalSpy lowered(m_shield, &OverlayShield::lowered);
        m_shield->lower();
        QCOMPARE_GT(lowered.value(0).value(0).toInt(), 0);
        QVERIFY(!m_shield->isVisible());
        everythingReachesTheWidgetsAtRest();
    }

    void hoverIsTakenFromAWidgetUnderAPointerAtRest()
    {
        hover(75);
        QTRY_VERIFY(m_window->property("over").toBool());
        m_shield->raise();
        item("widgets")->setY(2); // they sink
        QTRY_VERIFY(!m_window->property("over").toBool());
    }

    void theFocusGoesBackToTheWidgets()
    {
        QQuickItem *text = item("text");
        text->forceActiveFocus();
        m_shield->raise();
        QVERIFY(!text->hasActiveFocus());
        m_shield->lower();
        QVERIFY(text->hasActiveFocus());
        QTest::keyClick(m_window.get(), Qt::Key_Y);
        QCOMPARE(text->property("text").toString(), u"y"_s);

        // Raised or lowered twice, nothing is lost.
        m_shield->raise();
        m_shield->raise();
        m_shield->lower();
        m_shield->lower();
        QVERIFY(text->hasActiveFocus());

        // A widget gone meanwhile: the focus goes to what holds the widgets.
        m_shield->raise();
        delete item("scope");
        m_shield->lower();
        QVERIFY(item("widgets")->hasActiveFocus());
    }

    void aPressFromBeforeIsLetGo()
    {
        QTest::mousePress(m_window.get(), Qt::LeftButton, {}, at(25));
        QTest::touchEvent(m_window.get(), m_touch.get()).press(1, at(325));
        m_shield->raise();
        QTest::touchEvent(m_window.get(), m_touch.get()).release(1, at(325));
        QTest::mouseRelease(m_window.get(), Qt::LeftButton, {}, at(25));
        QVERIFY(log().contains(u"cancel"_s));
        QVERIFY(log().contains(u"touchcancel"_s));
        QVERIFY(!log().contains(u"click"_s));
    }

    void aScreenReaderPressesNothingWhileItIsUp()
    {
        QAccessible::setActive(true);
        // Qt 6.8 turns accessibility on only through the platform's own, and
        // the offscreen platform has none: there it stays off (Debian 13 in
        // the shell's CI). A real session has the platform's.
        if (!QAccessible::isActive()) {
            QSKIP("accessibility can't be turned on on this platform");
        }
        press("plainButton");
        press("kdeButton");
        const QStringList atRest{u"plain"_s, u"kde"_s};
        QCOMPARE(log(), atRest);

        // Now: in Qt 6.11 such a press focuses the button.
        QQuickItem *text = item("text");
        text->forceActiveFocus();
        m_shield->raise();
        QVERIFY(m_shield->disables());
        press("plainButton");
        press("kdeButton");
        tryAll();
        QCOMPARE(log(), atRest);

        m_shield->lower();
        QVERIFY(!m_shield->disables());
        QVERIFY(text->hasActiveFocus());
        press("plainButton");
        press("kdeButton");
        QCOMPARE(log(), atRest + atRest);
    }

private:
    static QPoint at(int x)
    {
        return {x, 50};
    }
    QQuickItem *item(const char *name) const
    {
        return m_window->findChild<QQuickItem *>(QLatin1StringView(name));
    }
    QStringList log() const
    {
        return m_window->property("log").toStringList();
    }
    void hover(int x)
    {
        QTest::mouseMove(m_window.get(), at(x) + QPoint(1, 1));
        QTest::mouseMove(m_window.get(), at(x));
    }
    void press(const char *name)
    {
        QAccessibleInterface *button = QAccessible::queryAccessibleInterface(item(name));
        QVERIFY(button && button->actionInterface());
        button->actionInterface()->doAction(QAccessibleActionInterface::pressAction());
    }
    void drop(int x)
    {
        QMimeData data;
        data.setText(u"text"_s);
        QDragEnterEvent enter(at(x), Qt::CopyAction, &data, Qt::LeftButton, {});
        QCoreApplication::sendEvent(m_window.get(), &enter);
        QDropEvent drop(at(x), Qt::CopyAction, &data, Qt::LeftButton, {});
        QCoreApplication::sendEvent(m_window.get(), &drop);
        QDragLeaveEvent leave;
        QCoreApplication::sendEvent(m_window.get(), &leave);
    }
    // Every kind of input on every widget, the keyboard last.
    void tryAll()
    {
        QTest::mouseClick(m_window.get(), Qt::LeftButton, {}, at(25));
        QTest::mouseClick(m_window.get(), Qt::LeftButton, {}, at(75));
        QTest::mouseClick(m_window.get(), Qt::LeftButton, {}, at(125));
        QTest::touchEvent(m_window.get(), m_touch.get()).press(1, at(325));
        QTest::touchEvent(m_window.get(), m_touch.get()).release(1, at(325));
        QTest::touchEvent(m_window.get(), m_touch.get()).press(1, at(75));
        QTest::touchEvent(m_window.get(), m_touch.get()).release(1, at(75));
        QTest::wheelEvent(m_window.get(), at(75), QPoint(0, 120));
        drop(275);
        hover(75);
        QTest::keyClick(m_window.get(), Qt::Key_B, Qt::ControlModifier);
        if (!m_shield->isVisible()) {
            item("text")->forceActiveFocus();
        }
        QTest::keyClick(m_window.get(), Qt::Key_X);
        QTest::keyClick(m_window.get(), Qt::Key_Tab);
    }

    QQmlEngine m_engine;
    std::unique_ptr<QPointingDevice> m_touch;
    std::unique_ptr<QQuickWindow> m_window;
    OverlayShield *m_shield = nullptr;
};

QTEST_MAIN(OverlayShieldTest)

#include "overlay_shield_test.moc"

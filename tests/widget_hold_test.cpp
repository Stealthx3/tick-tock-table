// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// A finger held on a widget of the Table (rules 2.17 and 2.18): what opens,
// who gets the finger then, and what keeps its own hold. Mouse presses go on
// as before. The timings here are short ones; the Table's are the shared ones.

#include "widgetholddrag.h"

#include <QPointingDevice>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QQuickWindow>
#include <QTest>
#include <QTouchEvent>

using namespace Qt::StringLiterals;

// As Plasma's own, by name: what the Table moves.
class ItemContainer : public QQuickItem
{
    Q_OBJECT
};

namespace
{
constexpr int HoldMs = 300; // as the scene's

// One widget of each kind, in columns of 50.
constexpr auto Scene = R"(
import QtQuick
import QtQuick.Controls.Basic
import Test
Window {
    id: w
    width: 700; height: 200; visible: true
    flags: Qt.FramelessWindowHint // no frame between its place and its scene
    property var log: []
    /// What touchHeld answers; "" opens nothing.
    property string next: "stroke"
    property string owner: "-"
    property alias hold: hold
    property bool movable: true
    function add(what) { w.log = w.log.concat([what]); }
    Item {
        id: layout
        anchors.fill: parent
        ItemContainer { // an app icon: as Plasma's launcher widget
            objectName: "icon"
            width: 50; height: 100
            MouseArea { anchors.fill: parent; onClicked: w.add("click"); onCanceled: w.add("lost") }
        }
        ItemContainer {
            x: 50; width: 50; height: 100
            Button { anchors.fill: parent; onClicked: w.add("click"); onCanceled: w.add("lost") }
        }
        ItemContainer {
            x: 100; width: 50; height: 100
            ListView {
                objectName: "list"
                anchors.fill: parent
                model: 50
                delegate: ItemDelegate { width: 50; height: 20; onClicked: w.add("click") }
            }
        }
        ItemContainer {
            x: 150; width: 50; height: 100
            Slider { objectName: "slider"; orientation: Qt.Vertical; anchors.fill: parent }
        }
        ItemContainer {
            x: 200; width: 50; height: 100
            TextField { anchors.fill: parent }
        }
        ItemContainer {
            x: 250; width: 50; height: 100
            MouseArea { anchors.fill: parent; onPressAndHold: w.add("own hold") }
        }
        ItemContainer {
            x: 300; width: 50; height: 100
            Button { anchors.fill: parent; autoRepeat: true; onClicked: w.add("click") }
        }
        ItemContainer {
            x: 350; width: 50; height: 100
            MultiPointTouchArea { anchors.fill: parent; mouseEnabled: false; onReleased: w.add("own release") }
        }
        ItemContainer {
            x: 400; width: 50; height: 100
            TapHandler { longPressThreshold: 0.5; onLongPressed: w.add("own hold") }
        }
        ItemContainer {
            x: 450; width: 50; height: 100
            TapHandler { onTapped: w.add("click") }
        }
        ItemContainer { objectName: "plain"; x: 500; width: 50; height: 100 }
    }
    WidgetHoldDrag {
        id: hold
        objectName: "hold"
        layout: layout
        holdMs: 300
        movable: container => w.movable
        touchHeld: (container, x, y, owner) => {
            w.owner = owner;
            if (owner !== "" || w.next === "") {
                return "";
            }
            hold.takeTouch();
            w.add("open " + x + "," + y);
            return w.next;
        }
        onHeld: w.add("held")
        onStarted: w.add("drag")
        onDropped: w.add("drop")
        onStrokeMoved: (x, y) => w.add("move " + x + "," + y)
        onStrokeReleased: (x, y, moved) => w.add((moved ? "choose " : "rest ") + x + "," + y)
        onStrokeCancelled: undo => w.add(undo ? "undo" : "cancel")
    }
}
)";
}

struct TouchCount : QObject {
    int begins = 0;
    bool eventFilter(QObject *, QEvent *event) override
    {
        begins += event->type() == QEvent::TouchBegin ? 1 : 0;
        return false;
    }
};

class WidgetHoldTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void initTestCase()
    {
        qmlRegisterType<WidgetHoldDrag>("Test", 1, 0, "WidgetHoldDrag");
        qmlRegisterType<ItemContainer>("Test", 1, 0, "ItemContainer");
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
    }

    void cleanup()
    {
        m_window.reset();
    }

    void aTapIsTheWidgets()
    {
        aTap(25);
        QTest::qWait(HoldMs * 2);
        QCOMPARE(log(), QStringList{u"click"_s});
    }

    void heldAndLiftedLeavesThePieOpenAndClicksNothing()
    {
        down({25, 50});
        QTRY_COMPARE(log(), (QStringList{u"lost"_s, u"open 25,50"_s}));
        QVERIFY(hold()->property("touching").toBool());
        up({25, 50});
        QCOMPARE(log(), (QStringList{u"lost"_s, u"open 25,50"_s, u"rest 25,50"_s}));
        QVERIFY(!hold()->property("touching").toBool());
        // The next tap is the icon's again.
        aTap(25);
        QCOMPARE(log().last(), u"click"_s);
    }

    void heldSlidAndLiftedChooses()
    {
        down({25, 50});
        QTRY_VERIFY(log().contains(u"open 25,50"_s));
        move({30, 50}); // within the hold distance: it rests
        QCOMPARE(log().last(), u"open 25,50"_s);
        move({65, 50});
        QCOMPARE(log().last(), u"move 65,50"_s);
        move({27, 50}); // back: it has left, so it goes on counting
        QCOMPARE(log().last(), u"move 27,50"_s);
        move({80, 50});
        up({80, 50});
        QCOMPARE(log().last(), u"choose 80,50"_s);
        QVERIFY(!log().contains(u"click"_s));
        QVERIFY(!log().contains(u"drag"_s));
        QCOMPARE(item("icon")->x(), 0);
    }

    void movedBeforeTheHoldOpensNothing()
    {
        down({125, 90});
        for (int y = 80; y >= 10; y -= 10) {
            move({125, y});
            QTest::qWait(5);
        }
        QTest::qWait(HoldMs * 2);
        up({125, 10});
        QCOMPARE(log(), QStringList());
        QVERIFY(item("list")->property("contentY").toReal() > 20); // it scrolled
    }

    void aSecondFingerChoosesNothing()
    {
        down({25, 50});
        QTRY_VERIFY(log().contains(u"open 25,50"_s));
        move({80, 50});
        QTest::touchEvent(m_window.get(), m_touch.get()).stationary(0).press(1, QPoint(525, 50), m_window.get());
        QCOMPARE(log().last(), u"cancel"_s);
        const QStringList so = log();
        QTest::touchEvent(m_window.get(), m_touch.get()).move(0, QPoint(60, 50), m_window.get()).stationary(1);
        QTest::touchEvent(m_window.get(), m_touch.get()).release(0, QPoint(60, 50), m_window.get()).stationary(1);
        QTest::touchEvent(m_window.get(), m_touch.get()).release(1, QPoint(525, 50), m_window.get());
        QCOMPARE(log(), so); // both lifted: nothing more
        aTap(25);
        QCOMPARE(log().last(), u"click"_s);
    }

    // The pie's own surface covers the screen, so a second finger lands there.
    void aSecondFingerOnThePiesWindowChoosesNothing()
    {
        QQuickWindow pie;
        pie.setFlags(Qt::FramelessWindowHint);
        pie.resize(200, 200);
        pie.show();
        QVERIFY(QTest::qWaitForWindowExposed(&pie));
        TouchCount count;
        pie.installEventFilter(&count);

        down({25, 50});
        QTRY_VERIFY(log().contains(u"open 25,50"_s));
        move({80, 50});
        QTest::touchEvent(&pie, m_touch.get()).stationary(0).press(1, QPoint(100, 100), &pie);
        QCOMPARE(log().last(), u"cancel"_s);
        const QStringList so = log();
        QTest::touchEvent(&pie, m_touch.get()).release(1, QPoint(100, 100), &pie);
        up({80, 50});
        QCOMPARE(log(), so);
        QCOMPARE(count.begins, 0); // the second finger chooses nothing either

        // With no stroke going on, its touches are its own.
        QTest::touchEvent(&pie, m_touch.get()).press(0, QPoint(100, 100), &pie);
        QTest::touchEvent(&pie, m_touch.get()).release(0, QPoint(100, 100), &pie);
        QCOMPARE(count.begins, 1);
    }

    void aSecondFingerBeforeTheHoldOpensNothing()
    {
        down({25, 50});
        QTest::touchEvent(m_window.get(), m_touch.get()).stationary(0).press(1, QPoint(525, 50), m_window.get());
        QTest::qWait(HoldMs * 2);
        QVERIFY(!log().contains(u"open 25,50"_s));
        QTest::touchEvent(m_window.get(), m_touch.get()).release(0, QPoint(25, 50), m_window.get()).release(1, QPoint(525, 50), m_window.get());
    }

    void aLostTouchChoosesNothing()
    {
        down({25, 50});
        QTRY_VERIFY(log().contains(u"open 25,50"_s));
        move({80, 50});
        QTouchEvent cancel(QEvent::TouchCancel, m_touch.get());
        QCoreApplication::sendEvent(m_window.get(), &cancel);
        QCOMPARE(log().last(), u"cancel"_s);
        QVERIFY(!hold()->property("touching").toBool());
        QVERIFY(!log().contains(u"click"_s));
    }

    // The gesture vocabulary's rule 5: the events' own times say what was a
    // hold, not when a timer got to run.
    void aHoldIsJudgedByTheEventsTimes()
    {
        send(QEvent::TouchBegin, QEventPoint::Pressed, {25, 50}, 1000);
        send(QEvent::TouchEnd, QEventPoint::Released, {25, 50}, 1000 + HoldMs + 50); // at once
        QCOMPARE(log(), (QStringList{u"lost"_s, u"open 25,50"_s, u"rest 25,50"_s}));

        m_window->setProperty("log", QStringList());
        send(QEvent::TouchBegin, QEventPoint::Pressed, {25, 50}, 5000);
        QTRY_VERIFY(log().contains(u"open 25,50"_s));
        send(QEvent::TouchEnd, QEventPoint::Released, {25, 50}, 5000 + HoldMs / 2); // a tap, late
        QCOMPARE(log().last(), u"undo"_s);
    }

    void aBusyLoopMakesNoHoldOfATap()
    {
        down({25, 50});
        QTest::qSleep(HoldMs * 2); // the timer is overdue, and the lift waits behind it
        QMetaObject::invokeMethod(
            this,
            [this] {
                up({25, 50});
            },
            Qt::QueuedConnection);
        QTest::qWait(HoldMs);
        QVERIFY(log().contains(u"open 25,50"_s)); // by its time it was a hold
        QCOMPARE(log().last(), u"rest 25,50"_s);
    }

    void aWidgetsPieOpensAndADragStillMovesIt()
    {
        m_window->setProperty("next", u"move"_s);
        down({525, 50});
        QTRY_COMPARE(log(), (QStringList{u"open 525,50"_s, u"held"_s}));
        up({525, 50});
        QCOMPARE(log().last(), u"rest 525,50"_s);

        m_window->setProperty("log", QStringList());
        down({525, 50});
        QTRY_VERIFY(log().contains(u"held"_s));
        move({525, 80});
        up({525, 80});
        QCOMPARE(log(), (QStringList{u"open 525,50"_s, u"held"_s, u"drag"_s, u"drop"_s}));
        QCOMPARE(item("plain")->y(), 30);
    }

    void aWidgetThatMayNotMoveTakesTheStroke()
    {
        m_window->setProperty("next", u"move"_s);
        hold()->setProperty("enabled", false); // locked, or lifted
        down({525, 50});
        QTRY_COMPARE(log(), QStringList{u"open 525,50"_s});
        move({560, 50});
        up({560, 50});
        QCOMPARE(log().last(), u"choose 560,50"_s);
        QCOMPARE(item("plain")->x(), 500);
    }

    void contentThatNeedsTheHoldKeepsIt_data()
    {
        QTest::addColumn<int>("x");
        QTest::addColumn<QString>("owner");
        QTest::newRow("icon") << 25 << QString();
        QTest::newRow("button") << 75 << QString();
        QTest::newRow("list") << 125 << QString();
        QTest::newRow("slider") << 175 << u"slider"_s;
        QTest::newRow("text field") << 225 << u"text"_s;
        QTest::newRow("its own press and hold") << 275 << u"press-and-hold"_s;
        QTest::newRow("a repeating button") << 325 << u"repeat"_s;
        QTest::newRow("its own touch") << 375 << u"own touch"_s;
        QTest::newRow("a handler's long press") << 425 << u"press-and-hold"_s;
        QTest::newRow("a tap handler") << 475 << QString();
        QTest::newRow("nothing") << 525 << QString();
    }
    void contentThatNeedsTheHoldKeepsIt()
    {
        QFETCH(int, x);
        QFETCH(QString, owner);
        down({x, 50});
        QTRY_COMPARE(m_window->property("owner").toString(), owner);
        QCOMPARE(log().contains(u"open %1,50"_s.arg(x)), owner.isEmpty());
        QTest::qWait(900); // past Qt's own press and hold
        up({x, 50});
        QCOMPARE(log().contains(u"click"_s), owner == u"repeat"_s);
        if (owner == u"press-and-hold"_s) {
            QVERIFY(log().contains(u"own hold"_s));
        } else if (owner == u"own touch"_s) {
            QVERIFY(log().contains(u"own release"_s));
        }
    }

    void aSliderStillSlidesAfterTheHold()
    {
        hold()->setProperty("enabled", false); // else a held drag moves the widget, as before
        down({175, 90});
        QTRY_COMPARE(m_window->property("owner").toString(), u"slider"_s);
        for (int y = 80; y >= 20; y -= 10) {
            move({175, y});
        }
        up({175, 20});
        QVERIFY(item("slider")->property("value").toReal() > 0.5);
    }

    void aMouseHoldOpensNothingAndMoves()
    {
        const QPoint at(25, 50);
        QTest::mousePress(m_window.get(), Qt::LeftButton, {}, at);
        QTRY_COMPARE(log(), QStringList{u"held"_s});
        QVERIFY(!hold()->property("touching").toBool());
        QTest::mouseMove(m_window.get(), {25, 90});
        QTest::mouseRelease(m_window.get(), Qt::LeftButton, {}, {25, 90});
        QCOMPARE(log(), (QStringList{u"held"_s, u"lost"_s, u"drag"_s, u"drop"_s}));
        QCOMPARE(item("icon")->y(), 40);

        m_window->setProperty("log", QStringList());
        QTest::mousePress(m_window.get(), Qt::LeftButton, {}, {25, 90});
        QTRY_COMPARE(log(), QStringList{u"held"_s});
        QTest::mouseRelease(m_window.get(), Qt::LeftButton, {}, {25, 90});
        QCOMPARE(log(), (QStringList{u"held"_s, u"click"_s})); // let go in place: the widget's
    }

private:
    QStringList log() const
    {
        return m_window->property("log").toStringList();
    }
    QQuickItem *item(const char *name) const
    {
        return m_window->findChild<QQuickItem *>(QLatin1String(name));
    }
    QObject *hold() const
    {
        return m_window->property("hold").value<QObject *>();
    }
    void down(const QPoint &p)
    {
        QTest::touchEvent(m_window.get(), m_touch.get()).press(0, p, m_window.get());
    }
    void move(const QPoint &p)
    {
        QTest::touchEvent(m_window.get(), m_touch.get()).move(0, p, m_window.get());
    }
    void up(const QPoint &p)
    {
        QTest::touchEvent(m_window.get(), m_touch.get()).release(0, p, m_window.get());
    }
    void aTap(int x)
    {
        down({x, 50});
        up({x, 50});
    }
    /// A touch event with a time of its own (ms).
    void send(QEvent::Type type, QEventPoint::State state, const QPointF &p, quint64 time)
    {
        QTouchEvent event(type, m_touch.get(), Qt::NoModifier, {QEventPoint(0, state, p, p)});
        event.setTimestamp(time);
        QCoreApplication::sendEvent(m_window.get(), &event);
    }

    QQmlEngine m_engine;
    std::unique_ptr<QPointingDevice> m_touch;
    std::unique_ptr<QQuickWindow> m_window;
};

QTEST_MAIN(WidgetHoldTest)
#include "widget_hold_test.moc"

// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "tablesurfaces.h"

#include "tablelog.h"

#include <QEvent>
#include <QGuiApplication>
#include <QJSEngine>
#include <QScreen>
#include <QWindow>

#ifdef TICKTOCK_TABLE_LAYERSHELL_SCREEN
#include <LayerShellQt/Window>
#endif

using namespace Qt::StringLiterals;

TableSurfaces::TableSurfaces(QObject *parent)
    : QObject(parent)
{
}

TableSurfaces *TableSurfaces::create(QQmlEngine *, QJSEngine *)
{
    static TableSurfaces *surfaces = new TableSurfaces;
    QJSEngine::setObjectOwnership(surfaces, QJSEngine::CppOwnership); // shared by every screen's engine
    return surfaces;
}

void TableSurfaces::watch(QWindow *window, const QString &label)
{
    if (!window || m_watched.contains(window)) {
        return;
    }
    m_watched.insert(window, label);
    window->installEventFilter(this);
    connect(window, &QObject::destroyed, this, [this, window] {
        m_watched.remove(window);
        m_placed.remove(window);
    });
}

void TableSurfaces::place(QWindow *window, const QString &screenName)
{
    if (!window) {
        return;
    }
    QScreen *screen = nullptr;
    const auto screens = QGuiApplication::screens();
    for (QScreen *s : screens) {
        if (s->name() == screenName) {
            screen = s;
            break;
        }
    }
    if (!screen) {
        return;
    }
    if (!m_placed.contains(window) && !m_watched.contains(window)) {
        connect(window, &QObject::destroyed, this, [this, window] {
            m_placed.remove(window);
        });
    }
    Placed &placed = m_placed[window];
    const bool moved = placed.screen != screen->name() || placed.geometry != screen->geometry() || placed.scale != screen->devicePixelRatio();
    if (!moved && window->screen() == screen && window->geometry().topLeft() == screen->geometry().topLeft()) {
        return;
    }
    // A new surface, made where the window now is (Qt takes its output from
    // the geometry); only while hidden, so an open pie is never torn down.
    if (window->handle() && !window->isVisible()) {
        window->destroy();
    }
    window->setScreen(screen);
    window->setGeometry(screen->geometry());
#ifdef TICKTOCK_TABLE_LAYERSHELL_SCREEN
    if (auto *layer = LayerShellQt::Window::get(window)) {
        layer->setScreen(screen);
    }
#endif
    placed.screen = screen->name();
    placed.geometry = screen->geometry();
    placed.scale = screen->devicePixelRatio();
    qCInfo(lcTable).noquote() << "tick-tock-table:" << m_watched.value(window, u"a"_s) << "surface placed on" << screen->name() << screen->geometry();
}

QString TableSurfaces::surface(QWindow *window) const
{
    if (!window) {
        return QString();
    }
    return u"%1 %2"_s.arg(window->screen() ? window->screen()->name() : u"none"_s).arg(window->devicePixelRatio());
}

bool TableSurfaces::eventFilter(QObject *watched, QEvent *event)
{
    // Where the surface is and at what scale: the output's fractional scale
    // arrives a little after the surface is shown.
    if (event->type() == QEvent::DevicePixelRatioChange || event->type() == QEvent::Show) {
        auto *window = qobject_cast<QWindow *>(watched);
        if (window && m_watched.contains(window)) {
            qCInfo(lcTable).noquote() << "tick-tock-table:" << m_watched.value(window) << "surface on" << surface(window).replace(u' ', u", device pixel ratio "_s);
        }
    }
    return QObject::eventFilter(watched, event);
}

#include "moc_tablesurfaces.cpp"

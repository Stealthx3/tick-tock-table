// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "contextmenuguard.h"

#include <QContextMenuEvent>
#include <QQuickWindow>

QQuickWindow *ContextMenuGuard::window() const
{
    return m_window;
}

void ContextMenuGuard::setWindow(QQuickWindow *window)
{
    if (m_window == window) {
        return;
    }
    if (m_window) {
        m_window->removeEventFilter(this);
    }
    m_window = window;
    if (m_window) {
        m_window->installEventFilter(this);
    }
    Q_EMIT windowChanged();
}

bool ContextMenuGuard::eventFilter(QObject *watched, QEvent *event)
{
    if (event->type() == QEvent::ContextMenu && watched == m_window && !m_window->activeFocusItem()
        && static_cast<QContextMenuEvent *>(event)->pos().isNull()) {
        return true; // Qt would map a null active focus item.
    }
    return QObject::eventFilter(watched, event);
}

// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "overlayshield.h"

#include <QAccessible>
#include <QPointerEvent>
#include <QQuickWindow>

namespace
{
// As disabling an item does, for it and everything in it.
void letGo(QQuickItem *item)
{
    item->ungrabMouse();
    item->ungrabTouchPoints();
    const auto children = item->childItems();
    for (QQuickItem *child : children) {
        letGo(child);
    }
}

// A press from before the shield that a handler still holds: it gets its
// release, or it would stay pressed.
bool held(QPointerEvent *event)
{
    for (qsizetype i = 0; i < event->pointCount(); ++i) {
        const QEventPoint &point = event->point(i);
        if (event->exclusiveGrabber(point) || !event->passiveGrabbers(point).isEmpty()) {
            return true;
        }
    }
    return false;
}
}

OverlayShield::OverlayShield(QQuickItem *parent)
    : QQuickItem(parent)
{
    setVisible(false);
    // Over the widgets, it takes the hover from them, also when they move
    // under a pointer at rest.
    setAcceptHoverEvents(true);
}

bool OverlayShield::disables() const
{
    return m_disables;
}

void OverlayShield::setDisables(bool on)
{
    if (m_disables != on) {
        m_disables = on;
        Q_EMIT disablesChanged();
    }
}

void OverlayShield::silence(QQuickItem *item)
{
    const auto objects = item->children();
    for (QObject *object : objects) {
        // Qt's class behind Accessible is private: known by its name.
        if (object->inherits("QQuickAccessibleAttached") && !object->blockSignals(true)) {
            m_silenced.append(object);
        }
    }
    const auto items = item->childItems();
    for (QQuickItem *child : items) {
        silence(child);
    }
}

void OverlayShield::raise()
{
    if (m_window || !window()) {
        return;
    }
    m_window = window();
    m_focusBefore = m_window->activeFocusItem();
    if (m_covered) {
        letGo(m_covered);
    }
    setVisible(true);
    // Off the widgets, so an input method has nothing to write into.
    forceActiveFocus(Qt::OtherFocusReason);
    m_window->installEventFilter(this);
    m_kept = 0;
    setDisables(QAccessible::isActive());
    if (m_disables && m_covered) {
        silence(m_covered);
    }
}

void OverlayShield::lower()
{
    if (!m_window) {
        return;
    }
    m_window->removeEventFilter(this);
    for (const auto &object : std::as_const(m_silenced)) {
        if (object) {
            object->blockSignals(false);
        }
    }
    m_silenced.clear();
    setDisables(false);
    // Unless a widget has taken the focus by itself meanwhile.
    const bool mine = !m_window->activeFocusItem() || hasActiveFocus();
    QQuickItem *back = m_focusBefore ? m_focusBefore.data() : m_covered.data();
    if (mine && back && back->window() == m_window) {
        back->forceActiveFocus(Qt::OtherFocusReason);
    }
    setVisible(false);
    m_focusBefore.clear();
    m_window.clear();
    Q_EMIT lowered(m_kept);
}

bool OverlayShield::eventFilter(QObject *watched, QEvent *event)
{
    if (watched != m_window) {
        return QQuickItem::eventFilter(watched, event);
    }
    switch (event->type()) {
    case QEvent::MouseMove:
        // With no button down it only hovers, which this item takes.
        if (static_cast<QMouseEvent *>(event)->buttons() == Qt::NoButton) {
            return false;
        }
        [[fallthrough]];
    case QEvent::MouseButtonPress:
    case QEvent::MouseButtonRelease:
    case QEvent::MouseButtonDblClick:
    case QEvent::TouchBegin:
    case QEvent::TouchUpdate:
    case QEvent::TouchEnd:
    case QEvent::TabletPress:
    case QEvent::TabletMove:
    case QEvent::TabletRelease:
        if (held(static_cast<QPointerEvent *>(event))) {
            return false;
        }
        break;
    case QEvent::ShortcutOverride: // accepted: it is no shortcut, but a key
        event->accept();
        return true;
    case QEvent::Wheel:
    case QEvent::NativeGesture:
    case QEvent::KeyPress:
    case QEvent::KeyRelease:
        break;
    case QEvent::DragEnter:
    case QEvent::DragMove:
    case QEvent::Drop:
        event->ignore();
        return true;
    default:
        return false;
    }
    ++m_kept;
    event->accept();
    return true;
}

#include "moc_overlayshield.cpp"

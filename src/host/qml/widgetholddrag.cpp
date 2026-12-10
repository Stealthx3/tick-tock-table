// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "widgetholddrag.h"

#include "tablelog.h"

#include <QJSEngine>
#include <QMouseEvent>
#include <QQuickWindow>
#include <QTimerEvent>
#include <QTouchEvent>
#include <QtMath>

WidgetHoldDrag::WidgetHoldDrag(QObject *parent)
    : QObject(parent)
{
}

WidgetHoldDrag::~WidgetHoldDrag()
{
    if (m_window) {
        m_window->removeEventFilter(this);
    }
}

QQuickItem *WidgetHoldDrag::layout() const
{
    return m_layout;
}

void WidgetHoldDrag::setLayout(QQuickItem *layout)
{
    if (m_layout == layout) {
        return;
    }
    if (m_layout) {
        disconnect(m_layout, nullptr, this, nullptr);
    }
    reset();
    m_layout = layout;
    if (m_layout) {
        connect(m_layout, &QQuickItem::windowChanged, this, &WidgetHoldDrag::watchWindow);
    }
    watchWindow();
    Q_EMIT layoutChanged();
}

int WidgetHoldDrag::holdMs() const
{
    return m_holdMs;
}

void WidgetHoldDrag::setHoldMs(int ms)
{
    ms = qMax(1, ms);
    if (m_holdMs != ms) {
        m_holdMs = ms;
        Q_EMIT holdMsChanged();
    }
}

qreal WidgetHoldDrag::tolerance() const
{
    return m_tolerance;
}

void WidgetHoldDrag::setTolerance(qreal tolerance)
{
    tolerance = qMax<qreal>(0, tolerance);
    if (!qFuzzyCompare(m_tolerance + 1, tolerance + 1)) {
        m_tolerance = tolerance;
        Q_EMIT toleranceChanged();
    }
}

QJSValue WidgetHoldDrag::movable() const
{
    return m_movable;
}

void WidgetHoldDrag::setMovable(const QJSValue &movable)
{
    m_movable = movable;
    Q_EMIT movableChanged();
}

bool WidgetHoldDrag::isEnabled() const
{
    return m_enabled;
}

void WidgetHoldDrag::setEnabled(bool enabled)
{
    if (m_enabled == enabled) {
        return;
    }
    m_enabled = enabled;
    if (!enabled && m_state != State::Dragging) {
        reset();
    }
    Q_EMIT enabledChanged();
}

bool WidgetHoldDrag::isDragging() const
{
    return m_state == State::Dragging;
}

QQuickItem *WidgetHoldDrag::heldItem() const
{
    return m_heldItem;
}

void WidgetHoldDrag::setHeldItem(QQuickItem *item)
{
    if (m_heldItem == item) {
        return;
    }
    m_heldItem = item;
    Q_EMIT heldItemChanged();
}

void WidgetHoldDrag::watchWindow()
{
    QQuickWindow *window = m_layout ? m_layout->window() : nullptr;
    if (window == m_window) {
        return;
    }
    if (m_window) {
        m_window->removeEventFilter(this);
    }
    reset();
    m_window = window;
    if (m_window) {
        m_window->installEventFilter(this);
    }
}

QQuickItem *WidgetHoldDrag::containerAt(const QPointF &scenePos) const
{
    if (!m_layout || !m_layout->isVisible() || !m_layout->isEnabled()) {
        return nullptr;
    }
    const QPointF p = m_layout->mapFromScene(scenePos);
    QQuickItem *item = m_layout->childAt(p.x(), p.y());
    // Only the layout's item containers: not the input surface, the
    // placeholder or the overlay's closer, which are its children too.
    if (!item || !item->inherits("ItemContainer") || item->inherits("PlaceHolder") || !item->isEnabled()) {
        return nullptr;
    }
    if (m_movable.isCallable()) {
        QJSEngine *engine = qjsEngine(this);
        if (!engine) {
            return nullptr;
        }
        if (!m_movable.call({engine->toScriptValue(item)}).toBool()) {
            return nullptr;
        }
    }
    return item;
}

bool WidgetHoldDrag::press(const QPointF &scenePos, int pointId, bool touch)
{
    reset();
    if (!m_enabled) {
        return false;
    }
    QQuickItem *container = containerAt(scenePos);
    if (!container) {
        return false;
    }
    m_container = container;
    m_pressScene = scenePos;
    m_startPos = container->position();
    m_pointId = pointId;
    m_touch = touch;
    m_state = State::Pending;
    m_pressTime.start();
    m_timer.start(m_holdMs, Qt::PreciseTimer, this);
    return false; // the press goes on to the widget
}

bool WidgetHoldDrag::move(QPointerEvent *event, const QPointF &scenePos)
{
    if (m_state == State::Idle) {
        return false;
    }
    if (!m_container || !m_layout) {
        reset();
        return false;
    }
    const QPointF delta = scenePos - m_pressScene;
    const bool beyond = qSqrt(delta.x() * delta.x() + delta.y() * delta.y()) > m_tolerance;
    if (m_state == State::Pending) {
        // Moved before the hold: the widget's own drag, or a flick.
        if (beyond) {
            reset();
        }
        return false;
    }
    if (m_state == State::Held) {
        if (!beyond) {
            return false;
        }
        // A held press that moves: the move is this widget's. Whatever had
        // the press (the widget's own handler or mouse area) is cancelled.
        for (const QEventPoint &pt : event->points()) {
            event->setExclusiveGrabber(pt, nullptr);
            event->clearPassiveGrabbers(pt);
        }
        m_state = State::Dragging;
        m_container->setZ(1000);
        qCInfo(lcTable) << "tick-tock-table: moving widget" << m_container->property("widgetId").toString();
        Q_EMIT draggingChanged();
        Q_EMIT started(m_container);
    }
    // Dragging: the container follows, kept on the layout.
    const QPointF from = m_layout->mapFromScene(m_pressScene);
    const QPointF to = m_layout->mapFromScene(scenePos);
    QPointF pos = m_startPos + (to - from);
    pos.setX(qBound<qreal>(0, pos.x(), qMax<qreal>(0, m_layout->width() - m_container->width())));
    pos.setY(qBound<qreal>(0, pos.y(), qMax<qreal>(0, m_layout->height() - m_container->height())));
    m_container->setPosition(pos);
    Q_EMIT moved(m_container);
    return true;
}

bool WidgetHoldDrag::release(const QPointF &scenePos)
{
    Q_UNUSED(scenePos);
    if (m_state != State::Dragging) {
        // A tap, a click or a hold let go in place: the widget's.
        reset();
        return false;
    }
    QPointer<QQuickItem> container = m_container;
    m_timer.stop();
    m_state = State::Idle;
    m_container = nullptr;
    m_pointId = -1;
    if (container) {
        container->setZ(0);
        qCInfo(lcTable).nospace().noquote() << "tick-tock-table: widget " << container->property("widgetId").toString() << " dropped at "
                                  << qRound(container->x()) << "," << qRound(container->y());
        Q_EMIT dropped(container);
    }
    setHeldItem(nullptr);
    Q_EMIT draggingChanged();
    return true;
}

void WidgetHoldDrag::reset()
{
    m_timer.stop();
    const bool wasDragging = m_state == State::Dragging;
    if (wasDragging && m_container) {
        // Interrupted (the window went away): placed where it is.
        m_container->setZ(0);
        Q_EMIT dropped(m_container);
    }
    m_state = State::Idle;
    m_container = nullptr;
    m_pointId = -1;
    setHeldItem(nullptr);
    if (wasDragging) {
        Q_EMIT draggingChanged();
    }
}

void WidgetHoldDrag::timerEvent(QTimerEvent *event)
{
    if (event->timerId() != m_timer.timerId()) {
        QObject::timerEvent(event);
        return;
    }
    m_timer.stop();
    if (m_state == State::Pending && m_container) {
        m_state = State::Held;
        qCInfo(lcTable).nospace().noquote() << "tick-tock-table: widget " << m_container->property("widgetId").toString() << " held after "
                                  << m_pressTime.elapsed() << " ms";
        setHeldItem(m_container);
        Q_EMIT held(m_container);
    }
}

bool WidgetHoldDrag::eventFilter(QObject *watched, QEvent *event)
{
    if (watched != m_window) {
        return false;
    }
    switch (event->type()) {
    case QEvent::MouseButtonPress: {
        auto *me = static_cast<QMouseEvent *>(event);
        // Real mouse presses only: a touch reaches here as touch events.
        if (me->source() != Qt::MouseEventNotSynthesized || me->button() != Qt::LeftButton || me->buttons() != Qt::LeftButton) {
            if (m_state != State::Dragging) {
                reset();
            }
            return m_state == State::Dragging;
        }
        return press(me->scenePosition(), -1, false);
    }
    case QEvent::MouseMove: {
        auto *me = static_cast<QMouseEvent *>(event);
        if (m_touch || me->source() != Qt::MouseEventNotSynthesized) {
            return false;
        }
        return move(me, me->scenePosition());
    }
    case QEvent::MouseButtonRelease: {
        auto *me = static_cast<QMouseEvent *>(event);
        if (m_touch || me->source() != Qt::MouseEventNotSynthesized || me->button() != Qt::LeftButton) {
            return false;
        }
        return release(me->scenePosition());
    }
    case QEvent::TouchBegin: {
        auto *te = static_cast<QTouchEvent *>(event);
        if (te->pointCount() != 1) {
            reset();
            return false;
        }
        return press(te->point(0).scenePosition(), te->point(0).id(), true);
    }
    case QEvent::TouchUpdate:
    case QEvent::TouchEnd: {
        if (!m_touch || m_state == State::Idle) {
            return false;
        }
        auto *te = static_cast<QTouchEvent *>(event);
        if (te->pointCount() != 1) {
            // A second finger: a pinch or the like, not a move.
            if (m_state != State::Dragging) {
                reset();
                return false;
            }
        }
        const QEventPoint *pt = nullptr;
        for (const QEventPoint &p : te->points()) {
            if (p.id() == m_pointId) {
                pt = &p;
            }
        }
        if (!pt) {
            return m_state == State::Dragging;
        }
        if (event->type() == QEvent::TouchEnd || pt->state() == QEventPoint::Released) {
            return release(pt->scenePosition());
        }
        return move(te, pt->scenePosition());
    }
    case QEvent::TouchCancel:
        if (m_touch) {
            reset();
        }
        return false;
    default:
        return false;
    }
}

#include "moc_widgetholddrag.cpp"

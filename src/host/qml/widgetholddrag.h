// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Moving a widget on the Table (maintainer decision, 2026-12-10): press and
// hold on the widget, then drag it, and it moves; letting go drops it. Mouse
// (left button) and touch alike, with the shell's one press and hold (the
// input matrix's touch-screen timing: how long, and how far the press may
// move meanwhile). A press that moves sooner, or lets go sooner, is left to
// the widget: its own clicks, drags and taps reach it as before. Only once a
// held press then moves does this take it: the widget's grab is cancelled and
// the drag is the move.
//
// Watches the Table window's input before Qt Quick delivers it (an event
// filter on the window), so it sees presses a widget takes itself. The
// layout's own calls (free the item's space, show the placeholder, place the
// item and save) are made in QML from the signals, as Plasma's ItemContainer
// makes them in its edit mode.

#pragma once

#include <QBasicTimer>
#include <QElapsedTimer>
#include <QJSValue>
#include <QObject>
#include <QPointF>
#include <QPointer>
#include <QQuickItem>
#include <qqmlregistration.h>

class QPointerEvent;

class WidgetHoldDrag : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    /// The AppletsLayout whose item containers are moved.
    Q_PROPERTY(QQuickItem *layout READ layout WRITE setLayout NOTIFY layoutChanged)
    /// How long a press must stay put before a drag moves the widget.
    Q_PROPERTY(int holdMs READ holdMs WRITE setHoldMs NOTIFY holdMsChanged)
    /// How far (logical pixels) the press may move during the hold.
    Q_PROPERTY(qreal tolerance READ tolerance WRITE setTolerance NOTIFY toleranceChanged)
    /// function (container): bool, whether this widget may move now.
    Q_PROPERTY(QJSValue movable READ movable WRITE setMovable NOTIFY movableChanged)
    Q_PROPERTY(bool enabled READ isEnabled WRITE setEnabled NOTIFY enabledChanged)
    /// A widget is being moved.
    Q_PROPERTY(bool dragging READ isDragging NOTIFY draggingChanged)
    /// The widget held long enough to move, from the hold until it is let go
    /// (dropped, or the hold let go in place): the one to show lifted.
    Q_PROPERTY(QQuickItem *heldItem READ heldItem NOTIFY heldItemChanged)

public:
    explicit WidgetHoldDrag(QObject *parent = nullptr);
    ~WidgetHoldDrag() override;

    QQuickItem *layout() const;
    void setLayout(QQuickItem *layout);
    int holdMs() const;
    void setHoldMs(int ms);
    qreal tolerance() const;
    void setTolerance(qreal tolerance);
    QJSValue movable() const;
    void setMovable(const QJSValue &movable);
    bool isEnabled() const;
    void setEnabled(bool enabled);
    bool isDragging() const;
    QQuickItem *heldItem() const;

Q_SIGNALS:
    void layoutChanged();
    void holdMsChanged();
    void toleranceChanged();
    void movableChanged();
    void enabledChanged();
    void draggingChanged();
    void heldItemChanged();
    /// The press on `container` was held long enough: a drag now moves it.
    void held(QQuickItem *container);
    /// The move began: the container left its place in the layout.
    void started(QQuickItem *container);
    /// The container moved (it is already at its new position).
    void moved(QQuickItem *container);
    /// Let go: the container is to be placed where it is and saved.
    void dropped(QQuickItem *container);

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;
    void timerEvent(QTimerEvent *event) override;

private:
    enum class State { Idle, Pending, Held, Dragging };
    void watchWindow();
    QQuickItem *containerAt(const QPointF &scenePos) const;
    bool press(const QPointF &scenePos, int pointId, bool touch);
    bool move(QPointerEvent *event, const QPointF &scenePos);
    bool release(const QPointF &scenePos);
    void reset();
    void setHeldItem(QQuickItem *item);

    QPointer<QQuickItem> m_layout;
    QPointer<QQuickWindow> m_window;
    QPointer<QQuickItem> m_container;
    QPointer<QQuickItem> m_heldItem;
    QElapsedTimer m_pressTime;
    QJSValue m_movable;
    QBasicTimer m_timer;
    State m_state = State::Idle;
    QPointF m_pressScene;
    QPointF m_startPos; ///< The container's position at the press, in the layout.
    int m_pointId = -1;
    bool m_touch = false;
    int m_holdMs = 500;
    qreal m_tolerance = 12;
    bool m_enabled = true;
};

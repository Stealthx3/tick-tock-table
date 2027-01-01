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
// A finger's hold is also the context summon (rule 2.18: press and hold on
// touch): at the hold time `touchHeld` opens the pie of what is under it, the
// app's, the file's or the widget's. Then one of these:
//   - a pie that takes the stroke (an app's or a file's, and a widget that may
//     not move): the finger goes on through it, and letting go on a slice
//     chooses it (rule 2.17);
//   - a widget's pie, where the widget may move: a drag still moves the widget
//     and only letting go in place leaves the pie open;
//   - nothing, where the widget's own content needs the hold (holdOwner()):
//     the touch stays the widget's, and a drag moves it, as before.
// Once a pie has opened, the widget has lost the touch: it gets no click for
// it. A second finger or a lost touch ends the stroke and chooses nothing (the
// gesture vocabulary's rule 4). A touch's hold is judged by the events' own
// times (rule 5). Mouse presses know nothing of this.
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
#include <QPointingDevice>
#include <QQuickItem>
#include <qqmlregistration.h>

#include <memory>

class QPointerEvent;
class QTouchEvent;

class WidgetHoldDrag : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    /// The AppletsLayout whose item containers are moved.
    Q_PROPERTY(QQuickItem *layout READ layout WRITE setLayout NOTIFY layoutChanged)
    /// Without a layout (Plasma's own desktop): an item of the window to
    /// watch. Touch only, and nothing moves.
    Q_PROPERTY(QQuickItem *surface READ surface WRITE setSurface NOTIFY surfaceChanged)
    /// How long a press must stay put before a drag moves the widget.
    Q_PROPERTY(int holdMs READ holdMs WRITE setHoldMs NOTIFY holdMsChanged)
    /// How far (logical pixels) the press may move during the hold.
    Q_PROPERTY(qreal tolerance READ tolerance WRITE setTolerance NOTIFY toleranceChanged)
    /// function (container): bool, whether this widget may move now.
    Q_PROPERTY(QJSValue movable READ movable WRITE setMovable NOTIFY movableChanged)
    /// function (container, x, y, owner): string. A finger was held at (x, y),
    /// in the window, on `container` (null on a surface); `owner` is what in
    /// the widget needs the hold itself (holdOwner()), or "". It opens a pie
    /// and says what the finger does next: "stroke", through the pie, or
    /// "move", the widget's move where it may move (else the pie's stroke).
    /// "" opened none. It calls takeTouch() before it opens one.
    Q_PROPERTY(QJSValue touchHeld READ touchHeld WRITE setTouchHeld NOTIFY touchHeldChanged)
    /// Whether widgets may be moved now. A finger's hold still opens pies.
    Q_PROPERTY(bool enabled READ isEnabled WRITE setEnabled NOTIFY enabledChanged)
    /// A widget is being moved.
    Q_PROPERTY(bool dragging READ isDragging NOTIFY draggingChanged)
    /// The widget held long enough to move, from the hold until it is let go
    /// (dropped, or the hold let go in place): the one to show lifted.
    Q_PROPERTY(QQuickItem *heldItem READ heldItem NOTIFY heldItemChanged)
    /// A finger is down here and may still become a hold, or has become one.
    Q_PROPERTY(bool touching READ isTouching)

public:
    explicit WidgetHoldDrag(QObject *parent = nullptr);
    ~WidgetHoldDrag() override;

    QQuickItem *layout() const;
    void setLayout(QQuickItem *layout);
    QQuickItem *surface() const;
    void setSurface(QQuickItem *surface);
    int holdMs() const;
    void setHoldMs(int ms);
    qreal tolerance() const;
    void setTolerance(qreal tolerance);
    QJSValue movable() const;
    void setMovable(const QJSValue &movable);
    QJSValue touchHeld() const;
    void setTouchHeld(const QJSValue &touchHeld);
    bool isEnabled() const;
    void setEnabled(bool enabled);
    bool isDragging() const;
    QQuickItem *heldItem() const;
    bool isTouching() const;

    /// The finger is no longer the widget's: what had it is cancelled.
    Q_INVOKABLE void takeTouch();

Q_SIGNALS:
    void layoutChanged();
    void surfaceChanged();
    void holdMsChanged();
    void toleranceChanged();
    void movableChanged();
    void touchHeldChanged();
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
    /// The finger that opened a pie went on to (x, y), in the window; only
    /// once it has left the hold distance.
    void strokeMoved(qreal x, qreal y);
    /// It was let go at (x, y); `moved`: it had left the hold distance, so
    /// what is there is chosen. Otherwise the pie stays open.
    void strokeReleased(qreal x, qreal y, bool moved);
    /// It ended and chooses nothing. `undo`: it was no hold after all (an
    /// event from before the hold time came late), so the pie goes.
    void strokeCancelled(bool undo);

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;
    void timerEvent(QTimerEvent *event) override;

private:
    enum class State {
        Idle,
        Pending, ///< Down; it may become a hold.
        Held, ///< It did: a drag moves the widget.
        Dragging,
        Stroke, ///< Touch: it did, and goes on through the pie it opened.
        Over, ///< Touch: that has ended; fingers may still be down.
    };
    void watchWindow();
    QQuickItem *containerAt(const QPointF &scenePos) const;
    bool isMovable(QQuickItem *container) const;
    bool press(const QPointF &scenePos);
    bool move(QPointerEvent *event, const QPointF &scenePos);
    bool release(const QPointF &scenePos);
    void reset();
    void setHeldItem(QQuickItem *item);

    bool touchPress(QTouchEvent *event);
    bool touchUpdate(QTouchEvent *event);
    void touchHold(); ///< The finger has rested for the hold time.
    void endStroke(bool undo); ///< Ends a taken touch, choosing nothing.
    /// Another window of plasmashell's had a touch event while this finger has
    /// a pie open: the pie's own surface, which covers the screen, gets any
    /// second finger. True to keep it from that window.
    bool otherWindowTouched(QObject *window, QEvent *event);
    void watchOtherWindows();
    qint64 heldFor(const QTouchEvent *event) const;
    bool isFar(const QPointF &scenePos) const;
    /// What in the widget needs the hold itself, by kind ("text", "slider",
    /// "repeat", "press-and-hold", "dragging", "own touch"), or "".
    QString holdOwner() const;

    QPointer<QQuickItem> m_layout;
    QPointer<QQuickItem> m_surface;
    QPointer<QQuickWindow> m_window;
    QPointer<QQuickItem> m_container;
    QPointer<QQuickItem> m_heldItem;
    QElapsedTimer m_pressTime;
    QJSValue m_movable;
    QJSValue m_touchHeld;
    QBasicTimer m_timer;
    State m_state = State::Idle;
    QPointF m_pressScene;
    QPointF m_startPos; ///< The container's position at the press, in the layout.
    int m_pointId = -1; ///< The finger.
    bool m_touch = false;
    QPointer<const QPointingDevice> m_device; ///< The finger's.
    quint64 m_pressStamp = 0; ///< The touch's own time.
    bool m_canMove = false; ///< The widget under the finger may move.
    bool m_taken = false; ///< The widget has lost the finger (takeTouch()).
    bool m_moved = false; ///< The stroke has left the hold distance.
    bool m_late = false; ///< The hold timer has run once.
    std::unique_ptr<QObject> m_others; ///< Hears the other windows, while needed.
    QPointer<QObject> m_otherWindow; ///< Where a second finger is down.
    bool m_cancelling = false; ///< takeTouch()'s own TouchCancel is on its way.
    int m_holdMs = 500;
    qreal m_tolerance = 12;
    bool m_enabled = true;
};

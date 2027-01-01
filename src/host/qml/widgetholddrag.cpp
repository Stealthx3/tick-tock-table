// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "widgetholddrag.h"

#include "tablelog.h"

#include <QCoreApplication>
#include <QEvent>
#include <QJSEngine>
#include <QMetaMethod>
#include <QMouseEvent>
#include <QQuickWindow>
#include <QTimerEvent>
#include <QTouchEvent>
#include <QtMath>

#include <algorithm>
#include <cmath>
#include <functional>
#include <utility>

namespace
{
// isSignalConnected() is QObject's own; a derived class may name it.
struct Connected : QObject {
    using QObject::isSignalConnected;
};

/// Whether `object` has a signal called `name` that something listens to (a
/// QML onPressAndHold included).
bool listensTo(const QObject *object, const char *name)
{
    const QMetaObject *mo = object->metaObject();
    for (int i = 0; i < mo->methodCount(); ++i) {
        const QMetaMethod m = mo->method(i);
        if (m.methodType() == QMetaMethod::Signal && m.name() == name && (object->*(&Connected::isSignalConnected))(m)) {
            return true;
        }
    }
    return false;
}

bool isAny(const QObject *object, std::initializer_list<const char *> classes)
{
    return std::any_of(classes.begin(), classes.end(), [object](const char *c) {
        return object->inherits(c);
    });
}
}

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

QQuickItem *WidgetHoldDrag::surface() const
{
    return m_surface;
}

void WidgetHoldDrag::setSurface(QQuickItem *surface)
{
    if (m_surface == surface) {
        return;
    }
    if (m_surface) {
        disconnect(m_surface, nullptr, this, nullptr);
    }
    reset();
    m_surface = surface;
    if (m_surface) {
        connect(m_surface, &QQuickItem::windowChanged, this, &WidgetHoldDrag::watchWindow);
    }
    watchWindow();
    Q_EMIT surfaceChanged();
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

QJSValue WidgetHoldDrag::touchHeld() const
{
    return m_touchHeld;
}

void WidgetHoldDrag::setTouchHeld(const QJSValue &touchHeld)
{
    m_touchHeld = touchHeld;
    Q_EMIT touchHeldChanged();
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
        if (!m_touch) {
            reset();
        } else if (m_state == State::Held && !m_taken) {
            reset();
        } else if (m_state == State::Held) {
            m_state = State::Stroke; // the pie it opened has it
            setHeldItem(nullptr);
        }
        m_canMove = false;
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

bool WidgetHoldDrag::isTouching() const
{
    return m_touch && m_state != State::Idle;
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
    QQuickItem *in = m_layout ? m_layout.data() : m_surface.data();
    QQuickWindow *window = in ? in->window() : nullptr;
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
    return item;
}

bool WidgetHoldDrag::isMovable(QQuickItem *container) const
{
    if (m_movable.isCallable()) {
        QJSEngine *engine = qjsEngine(this);
        return engine && m_movable.call({engine->toScriptValue(container)}).toBool();
    }
    return true;
}

bool WidgetHoldDrag::press(const QPointF &scenePos)
{
    reset();
    m_touch = false;
    if (!m_enabled) {
        return false;
    }
    QQuickItem *container = containerAt(scenePos);
    if (!container || !isMovable(container)) {
        return false;
    }
    m_container = container;
    m_pressScene = scenePos;
    m_startPos = container->position();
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
    m_taken = false;
    watchOtherWindows();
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
    const bool wasStroke = m_taken && (m_state == State::Held || m_state == State::Stroke);
    if (wasDragging && m_container) {
        // Interrupted (the window went away): placed where it is.
        m_container->setZ(0);
        Q_EMIT dropped(m_container);
    }
    m_state = State::Idle;
    m_container = nullptr;
    m_pointId = -1;
    m_taken = false;
    watchOtherWindows();
    setHeldItem(nullptr);
    if (wasDragging) {
        Q_EMIT draggingChanged();
    }
    if (wasStroke) {
        Q_EMIT strokeCancelled(false);
    }
}

void WidgetHoldDrag::timerEvent(QTimerEvent *event)
{
    if (event->timerId() != m_timer.timerId()) {
        QObject::timerEvent(event);
        return;
    }
    m_timer.stop();
    if (m_touch) {
        if (m_state != State::Pending) {
            return;
        }
        if (!m_late) {
            // On a busy computer a quick tap's lift may be waiting behind this
            // timer: what has already come is handled first, and the finger
            // must still be down after it (the gesture vocabulary's rule 5).
            m_late = true;
            m_timer.start(0, Qt::PreciseTimer, this);
            return;
        }
        touchHold();
        return;
    }
    if (m_state == State::Pending && m_container) {
        m_state = State::Held;
        qCInfo(lcTable).nospace().noquote() << "tick-tock-table: widget " << m_container->property("widgetId").toString() << " held after "
                                  << m_pressTime.elapsed() << " ms";
        setHeldItem(m_container);
        Q_EMIT held(m_container);
    }
}

bool WidgetHoldDrag::touchPress(QTouchEvent *event)
{
    reset();
    m_touch = true;
    if (event->pointCount() != 1) {
        return false;
    }
    const QEventPoint &pt = event->point(0);
    QQuickItem *container = containerAt(pt.scenePosition());
    if (!container && (m_layout || !m_surface || !m_surface->isVisible())) {
        return false; // bare wallpaper is the input surface's
    }
    m_canMove = container && m_enabled && isMovable(container);
    if (!m_canMove && !m_touchHeld.isCallable()) {
        return false;
    }
    m_container = container;
    m_pressScene = pt.scenePosition();
    m_startPos = container ? container->position() : QPointF();
    m_pointId = pt.id();
    m_device = event->pointingDevice();
    m_pressStamp = event->timestamp();
    m_moved = false;
    m_late = false;
    m_state = State::Pending;
    m_pressTime.start();
    m_timer.start(m_holdMs, Qt::PreciseTimer, this);
    return false; // the press goes on to the widget
}

qint64 WidgetHoldDrag::heldFor(const QTouchEvent *event) const
{
    // The compositor's times; a source that sets none falls back to the time
    // between handling the two.
    if (m_pressStamp != 0 && event->timestamp() >= m_pressStamp) {
        return qint64(event->timestamp() - m_pressStamp);
    }
    return m_pressTime.elapsed();
}

bool WidgetHoldDrag::isFar(const QPointF &scenePos) const
{
    const QPointF d = scenePos - m_pressScene;
    return std::hypot(d.x(), d.y()) > m_tolerance;
}

bool WidgetHoldDrag::touchUpdate(QTouchEvent *event)
{
    if (m_state == State::Over) {
        return true;
    }
    if (event->pointCount() != 1 && m_state != State::Dragging) {
        // A second finger: a pinch or the like, neither a move nor a choice.
        if (m_taken) {
            endStroke(false);
            return true;
        }
        reset();
        return false;
    }
    const QEventPoint *pt = nullptr;
    for (const QEventPoint &p : event->points()) {
        if (p.id() == m_pointId) {
            pt = &p;
        }
    }
    if (!pt) {
        return m_state == State::Dragging || m_taken;
    }
    const QPointF at = pt->scenePosition();
    const bool up = event->type() == QEvent::TouchEnd || pt->state() == QEventPoint::Released;
    const bool inTime = heldFor(event) >= m_holdMs;
    if (m_state == State::Pending && inTime && !(up && isFar(at))) {
        touchHold(); // it has rested until now; the timer is late
        if (m_state == State::Idle || m_state == State::Over) {
            return m_state == State::Over;
        }
    }
    if (m_state == State::Pending) {
        // Let go or moved before the hold: a tap, or the widget's own drag.
        if (up || isFar(at)) {
            reset();
        }
        return false;
    }
    if ((m_state == State::Held || m_state == State::Stroke) && !inTime && (up || isFar(at))) {
        // No hold after all: the timer ran before this older event came.
        if (m_taken) {
            endStroke(true);
            return true;
        }
        reset();
        return false;
    }
    if (m_state == State::Stroke || (m_state == State::Held && m_taken && up)) {
        m_moved = m_moved || isFar(at);
        if (up) {
            const bool moved = m_moved;
            m_taken = false; // it ends well
            reset();
            Q_EMIT strokeReleased(at.x(), at.y(), moved);
        } else if (m_moved) {
            Q_EMIT strokeMoved(at.x(), at.y());
        }
        return true;
    }
    const bool taken = m_taken;
    return (up ? release(at) : move(event, at)) || taken;
}

void WidgetHoldDrag::touchHold()
{
    m_timer.stop();
    const QString owner = holdOwner();
    QString next;
    QPointer<QQuickItem> container = m_container;
    if (QJSEngine *engine = m_touchHeld.isCallable() ? qjsEngine(this) : nullptr) {
        m_state = m_canMove ? State::Held : State::Stroke; // for takeTouch()
        const QJSValue answer = m_touchHeld.call({container ? engine->toScriptValue(container.data()) : QJSValue(QJSValue::NullValue),
                                                  m_pressScene.x(), m_pressScene.y(), owner});
        if (answer.isError()) {
            qCWarning(lcTable) << "tick-tock-table: a finger's hold:" << answer.toString();
        } else {
            next = answer.toString();
        }
        if (m_state == State::Idle || m_state == State::Over) {
            return; // ended while the pie opened
        }
    }
    if (next.isEmpty() && !owner.isEmpty()) {
        qCInfo(lcTable).noquote() << "tick-tock-table: the widget keeps the hold:" << owner;
    }
    if (m_canMove && next != QLatin1String("stroke") && container) {
        m_state = State::Held;
        qCInfo(lcTable).nospace().noquote() << "tick-tock-table: widget " << container->property("widgetId").toString() << " held after "
                                  << m_pressTime.elapsed() << " ms";
        setHeldItem(container);
        Q_EMIT held(container);
    } else if (!next.isEmpty()) {
        m_state = State::Stroke;
    } else if (m_taken) {
        m_state = State::Over; // its pie could not open
    } else {
        reset(); // the widget's own to its end
    }
}

namespace
{
/// An event filter on the whole application, by a function.
class Listener : public QObject
{
public:
    explicit Listener(std::function<bool(QObject *, QEvent *)> heard)
        : m_heard(std::move(heard))
    {
    }
    bool eventFilter(QObject *watched, QEvent *event) override
    {
        return m_heard(watched, event);
    }

private:
    std::function<bool(QObject *, QEvent *)> m_heard;
};
}

void WidgetHoldDrag::watchOtherWindows()
{
    // Only from a finger's pie opening until all fingers are up: a filter on
    // the application sees every event of plasmashell's.
    const bool wanted = m_taken || m_otherWindow;
    if (wanted && !m_others) {
        m_others = std::make_unique<Listener>([this](QObject *watched, QEvent *event) {
            return otherWindowTouched(watched, event);
        });
        qApp->installEventFilter(m_others.get());
    } else if (!wanted && m_others) {
        qApp->removeEventFilter(m_others.get());
        m_others.release()->deleteLater(); // it may be the one asking
    }
}

bool WidgetHoldDrag::otherWindowTouched(QObject *window, QEvent *event)
{
    switch (event->type()) {
    case QEvent::TouchBegin:
    case QEvent::TouchUpdate:
    case QEvent::TouchEnd:
    case QEvent::TouchCancel:
        break;
    default:
        return false;
    }
    if (window == m_window || !window->isWindowType()) {
        return false;
    }
    if (event->type() == QEvent::TouchBegin && m_taken && (m_state == State::Held || m_state == State::Stroke)) {
        m_otherWindow = window;
        endStroke(false);
    }
    if (window != m_otherWindow) {
        return false;
    }
    if (event->type() == QEvent::TouchEnd || event->type() == QEvent::TouchCancel) {
        m_otherWindow = nullptr;
        watchOtherWindows();
    }
    return true; // one press, one result: this finger chooses nothing either
}

void WidgetHoldDrag::takeTouch()
{
    if (!isTouching() || m_taken || !m_window || !m_device) {
        return;
    }
    m_taken = true;
    watchOtherWindows();
    // What had the finger hears that it is lost, and Qt Quick forgets it: a
    // button under it is not clicked when it lifts.
    m_cancelling = true;
    QTouchEvent cancel(QEvent::TouchCancel, m_device);
    QCoreApplication::sendEvent(m_window, &cancel);
    m_cancelling = false;
}

void WidgetHoldDrag::endStroke(bool undo)
{
    m_state = State::Over;
    setHeldItem(nullptr);
    Q_EMIT strokeCancelled(undo);
}

QString WidgetHoldDrag::holdOwner() const
{
    if (!m_device) {
        return QString();
    }
    // Who has the finger now: an event of our own asks Qt.
    QTouchEvent probe(QEvent::TouchUpdate, m_device, Qt::NoModifier, {QEventPoint(m_pointId, QEventPoint::Stationary, m_pressScene, m_pressScene)});
    QObject *grabber = probe.exclusiveGrabber(probe.point(0));
    const auto passive = probe.passiveGrabbers(probe.point(0));
    for (const QPointer<QObject> &handler : passive) {
        if (handler && listensTo(handler, "longPressed")) {
            return QStringLiteral("press-and-hold");
        }
    }
    if (!grabber) {
        return QString();
    }
    auto *item = qobject_cast<QQuickItem *>(grabber);
    if (!item) { // an input handler
        if (listensTo(grabber, "longPressed")) {
            return QStringLiteral("press-and-hold");
        }
        return grabber->inherits("QQuickTapHandler") ? QString() : QStringLiteral("own touch");
    }
    if (m_container && !m_container->isAncestorOf(item)) {
        return QString(); // the widget took nothing: the input surface has it
    }
    for (const QQuickItem *i = item; i && i != m_container; i = i->parentItem()) {
        if (isAny(i, {"QQuickTextInput", "QQuickTextEdit"})) {
            return QStringLiteral("text");
        }
        if (isAny(i, {"QQuickSlider", "QQuickRangeSlider", "QQuickDial", "QQuickScrollBar"})) {
            return QStringLiteral("slider");
        }
        if (i->inherits("QQuickSpinBox") || i->property("autoRepeat").toBool()) {
            return QStringLiteral("repeat");
        }
    }
    if (listensTo(item, "pressAndHold")) {
        return QStringLiteral("press-and-hold");
    }
    if (item->keepTouchGrab() || item->keepMouseGrab()) {
        return QStringLiteral("dragging");
    }
    // Kinds known to do nothing with a finger that rests; anything else (a web
    // page, a map, a drawing) reads the touch itself.
    if (isAny(item, {"QQuickMouseArea", "QQuickFlickable", "QQuickAbstractButton", "QQuickControl", "MouseEventListener", "ItemContainer"})) {
        return QString();
    }
    return QStringLiteral("own touch");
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
        return press(me->scenePosition());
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
    case QEvent::TouchBegin:
        return touchPress(static_cast<QTouchEvent *>(event));
    case QEvent::TouchUpdate:
    case QEvent::TouchEnd: {
        if (!m_touch || m_state == State::Idle) {
            return false;
        }
        const bool taken = touchUpdate(static_cast<QTouchEvent *>(event));
        if (event->type() == QEvent::TouchEnd && m_state == State::Over) {
            reset(); // the last finger is up
        }
        return taken;
    }
    case QEvent::TouchCancel:
        if (m_cancelling) {
            return false; // takeTouch()'s, for the widget
        }
        if (m_touch) {
            reset();
        }
        return false;
    default:
        return false;
    }
}

#include "moc_widgetholddrag.cpp"

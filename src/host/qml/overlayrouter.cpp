// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "overlayrouter.h"

#include "tablelog.h"

#include "tableconfig.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusReply>
#include <QDebug>
#include <QJSEngine>
#include <QQmlEngine>
#include <QQmlProperty>

using namespace Qt::StringLiterals;

OverlayRouter *OverlayRouter::instance()
{
    static OverlayRouter *router = [] {
        auto *r = new OverlayRouter;
        if (!QDBusConnection::sessionBus().registerObject(u"/org/ticktock/Table/Overlay"_s, r, QDBusConnection::ExportScriptableSlots)) {
            qWarning() << "tick-tock-table: the overlay's D-Bus entry could not be registered";
        }
        return r;
    }();
    return router;
}

OverlayRouter *OverlayRouter::create(QQmlEngine *, QJSEngine *)
{
    OverlayRouter *r = instance();
    QJSEngine::setObjectOwnership(r, QJSEngine::CppOwnership); // shared by every screen's engine
    return r;
}

OverlayRouter::OverlayRouter(QObject *parent)
    : QObject(parent)
{
    m_hold.setSingleShot(true);
    m_hold.setInterval(HoldMs);
    connect(&m_hold, &QTimer::timeout, this, [this] {
        if (!m_held) {
            return;
        }
        // Held: the overlay rises on every screen at once (rule 5.7), the
        // screens of the activity in use.
        for (const Entry &e : std::as_const(m_overlays)) {
            if (isCurrent(e.overlay) && !e.overlay->property("shown").toBool()) {
                open(e.overlay, u"held: every screen"_s);
            }
        }
    });
    // kglobalaccel (in KWin) announces plasmashell's shortcuts' presses and
    // releases on plasmashell's component.
    auto bus = QDBusConnection::sessionBus();
    const QString service = u"org.kde.kglobalaccel"_s, path = u"/component/plasmashell"_s, iface = u"org.kde.kglobalaccel.Component"_s;
    bus.connect(service, path, iface, u"globalShortcutPressed"_s, this, SLOT(shortcutPressed(QString, QString, qlonglong)));
    bus.connect(service, path, iface, u"globalShortcutReleased"_s, this, SLOT(shortcutReleased(QString, QString, qlonglong)));
}

void OverlayRouter::add(QObject *overlay, int appletId)
{
    remove(overlay);
    m_overlays.append({overlay, appletId});
}

void OverlayRouter::remove(QObject *overlay)
{
    m_overlays.removeIf([overlay](const Entry &e) {
        return !e.overlay || e.overlay == overlay;
    });
}

bool OverlayRouter::isOurs(const QString &shortcut) const
{
    for (const Entry &e : m_overlays) {
        if (shortcut == u"activate widget %1"_s.arg(e.appletId)) {
            return true;
        }
    }
    return false;
}

bool OverlayRouter::refused(bool (*on)(), const char *key) const
{
    // Read afresh: another process may have written it. A summon that is off
    // still closes what is up.
    TableConfig::self()->load();
    if (anyShown() || on()) {
        return false;
    }
    qCInfo(lcTable) << "tick-tock-table: overlay summon ignored: off in [Table]" << key;
    return true;
}

void OverlayRouter::shortcutPressed(const QString &, const QString &shortcut, qlonglong)
{
    if (!isOurs(shortcut) || refused(&TableConfig::overlaySummonKey, "OverlaySummonKey")) {
        return;
    }
    // The same key press also reaches the applet as its activation, in
    // either order: one press, which this signal can make holdable.
    if (m_since.isValid() && m_since.elapsed() < 300) {
        if (m_lastFromActivation && m_lastOpened && m_releaseSeen) {
            m_held = true;
            m_hold.start();
        }
        m_lastFromActivation = false;
        return;
    }
    if (m_held && m_releaseSeen) {
        return; // a key repeat
    }
    press(QString(), m_releaseSeen);
    m_lastFromActivation = false;
}

void OverlayRouter::shortcutReleased(const QString &, const QString &shortcut, qlonglong)
{
    if (isOurs(shortcut)) {
        if (!m_releaseSeen) {
            qCInfo(lcTable) << "tick-tock-table: kglobalaccel reports the summon's release: it can be held";
        }
        m_releaseSeen = true;
        release();
    }
}

void OverlayRouter::activated(int)
{
    if (refused(&TableConfig::overlaySummonKey, "OverlaySummonKey")) {
        return;
    }
    // The press already seen through kglobalaccel's signal, or a key repeat
    // of a held press: neither is a new tap.
    if (m_since.isValid() && (m_since.elapsed() < 300 || (m_held && m_releaseSeen))) {
        return;
    }
    press(QString(), false);
    m_lastFromActivation = true;
}

void OverlayRouter::Summon(const QString &output)
{
    // tick-tock-input's pinch gesture calls this.
    if (refused(&TableConfig::overlaySummonGesture, "OverlaySummonGesture")) {
        return;
    }
    press(output, false);
}

void OverlayRouter::Press(const QString &output)
{
    // The same external triggers as Summon (the gesture setting), held.
    if (refused(&TableConfig::overlaySummonGesture, "OverlaySummonGesture")) {
        return;
    }
    press(output, true, HoldExtraMs);
}

void OverlayRouter::Release()
{
    release();
}

bool OverlayRouter::isCurrent(QObject *overlay)
{
    // An overlay without the property (an older package) counts as current.
    const QVariant current = overlay ? overlay->property("current") : QVariant();
    return overlay && (!current.isValid() || current.toBool());
}

bool OverlayRouter::anyShown() const
{
    for (const Entry &e : m_overlays) {
        if (e.overlay && e.overlay->property("shown").toBool()) {
            return true;
        }
    }
    return false;
}

void OverlayRouter::open(QObject *overlay, const QString &why)
{
    qCInfo(lcTable).noquote() << "tick-tock-table: overlay summoned on" << overlay->property("screenName").toString() << u"("_s + why + u")"_s;
    QMetaObject::invokeMethod(overlay, "open");
}

void OverlayRouter::press(const QString &output, bool releaseWillCome, int holdMs)
{
    m_hold.setInterval(holdMs);
    m_since.start();
    m_held = releaseWillCome;
    // A second summon closes every overlay that is up (rules 5.2, 5.7).
    if (anyShown()) {
        for (const Entry &e : std::as_const(m_overlays)) {
            if (e.overlay && e.overlay->property("shown").toBool()) {
                QMetaObject::invokeMethod(e.overlay, "close");
            }
        }
        m_held = false;
        m_lastOpened = false;
        return;
    }
    m_lastOpened = true;
    const QString name = output.isEmpty() ? screenInUse() : output;
    if (QObject *overlay = overlayOn(name)) {
        open(overlay, u"tap"_s);
    }
    if (m_held) {
        m_hold.start();
    }
}

void OverlayRouter::release()
{
    m_held = false;
    m_hold.stop();
}

QString OverlayRouter::screenInUse() const
{
    // KWin knows the screen in use (the active output: where the pointer or
    // the focused window is, as KWin's own settings say). No QDBusInterface
    // (it introspects KWin first) and a short timeout: on no answer, the
    // first overlay.
    const QDBusMessage call = QDBusMessage::createMethodCall(u"org.kde.KWin"_s, u"/KWin"_s, u"org.kde.KWin"_s, u"activeOutputName"_s);
    const QDBusReply<QString> reply = QDBusConnection::sessionBus().call(call, QDBus::Block, ScreenInUseTimeoutMs);
    if (!reply.isValid()) {
        qCInfo(lcTable) << "tick-tock-table: KWin did not name the screen in use:" << reply.error().message();
        return QString();
    }
    return reply.value();
}

QObject *OverlayRouter::overlayOn(const QString &output) const
{
    QObject *first = nullptr;
    for (const Entry &e : m_overlays) {
        // Another activity's overlay (its Table stays loaded once shown)
        // never opens: it would lift that activity's widgets.
        if (!isCurrent(e.overlay)) {
            continue;
        }
        if (e.overlay->property("screenName").toString() == output) {
            return e.overlay;
        }
        first = first ? first : e.overlay.data();
    }
    return first; // the screen is unknown: the first overlay
}

#include "moc_overlayrouter.cpp"

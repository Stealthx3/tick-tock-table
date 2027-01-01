// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Summoning the widget overlay (artbook rules 5.2, 5.7, 5.9): a tap opens it
// on the screen in use and a second tap closes it; held, it opens on every
// screen at once. One object for the whole plasmashell process, which every
// screen's overlay registers with.
//
// Triggers:
// - Meta+Space, the overlay applet's global shortcut: kglobalaccel tells the
//   press and the release (its D-Bus signals globalShortcutPressed and
//   globalShortcutReleased for plasmashell's component, the same ones the
//   KGlobalAccel library listens to); where it gives no release, the
//   applet's activation counts as a tap. A hold
//   counts only once kglobalaccel has reported a release, so a press whose
//   release never comes (an invoked shortcut) is never taken for a hold.
// - D-Bus, on plasmashell's connection (org.kde.plasmashell), path
//   /org/ticktock/Table/Overlay, interface org.ticktock.Table.Overlay:
//   Summon(output) is a tap, Press(output) and Release() a press that may be
//   held. An empty output means the screen in use. For other triggers, such
//   as a touchpad pinch from a KWin script.

#pragma once

#include <QElapsedTimer>
#include <QList>
#include <QObject>
#include <QPointer>
#include <QTimer>
#include <optional>
#include <qqmlregistration.h>

class QQmlEngine;
class QJSEngine;

class OverlayRouter : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_CLASSINFO("D-Bus Interface", "org.ticktock.Table.Overlay")
    Q_PROPERTY(int holdMs READ holdMs WRITE setHoldMs NOTIFY holdMsChanged)
    Q_PROPERTY(int spreadHoldMs READ spreadHoldMs WRITE setSpreadHoldMs NOTIFY spreadHoldMsChanged)

public:
    static OverlayRouter *instance();
    static OverlayRouter *create(QQmlEngine *, QJSEngine *);

    /// How long Meta+Space must last to count as held: the shared timings'
    /// overlay hold (the gesture vocabulary, approved 2026-12-30). The Table
    /// sets both from tick-tock-input's GestureValues; until then, and without
    /// that module, they are the vocabulary's values.
    int holdMs() const;
    void setHoldMs(int ms);
    /// Press(output) comes from triggers that are already a hold (a pinch
    /// held, a remote's long press): rule 5.7 spreads those to every screen
    /// only when held this much longer, the shared timings' overlay spread
    /// hold.
    int spreadHoldMs() const;
    void setSpreadHoldMs(int ms);
    /// How long a summon waits for KWin to name the screen in use before it
    /// takes the first overlay: plasmashell's interface must not freeze on a
    /// busy compositor.
    static constexpr int ScreenInUseTimeoutMs = 500;

    /// An overlay (the overlay containment's root item, with open(), close(),
    /// `shown` and `screenName`), and the id of its applet, whose global
    /// shortcut summons it.
    Q_INVOKABLE void add(QObject *overlay, int appletId);
    Q_INVOKABLE void remove(QObject *overlay);

    /// The applet's own activation (Plasmoid.onActivated): a tap, unless the
    /// press was already seen through kglobalaccel.
    Q_INVOKABLE void activated(int appletId);

    /// KWin's active output, by name: the screen in use.
    QString screenInUse() const;

public Q_SLOTS:
    Q_SCRIPTABLE void Summon(const QString &output);
    Q_SCRIPTABLE void Press(const QString &output);
    Q_SCRIPTABLE void Release();

Q_SIGNALS:
    void holdMsChanged();
    void spreadHoldMsChanged();

private Q_SLOTS:
    void shortcutPressed(const QString &component, const QString &shortcut, qlonglong timestamp);
    void shortcutReleased(const QString &component, const QString &shortcut, qlonglong timestamp);

private:
    explicit OverlayRouter(QObject *parent = nullptr);
    bool isOurs(const QString &shortcut) const;
    /// True when this summon would open the overlay and is off ([Table]).
    bool refused(bool (*on)(), const char *key) const;
    /// True when the key summon of this shortcut ("activate widget <id>")
    /// would open the overlay and is off: [Table] OverlaySummonKey when the
    /// user's file holds it and it was not moved to Plasma (one more release),
    /// else unbound in Plasma's Shortcuts.
    bool keyRefused(const QString &shortcut) const;
    /// Whether kglobalaccel holds a key for plasmashell's shortcut.
    std::optional<bool> shortcutBound(const QString &shortcut) const;
    bool anyShown() const;
    /// The overlay's Table is in the activity in use (its `current`).
    static bool isCurrent(QObject *overlay);
    void open(QObject *overlay, const QString &why);
    /// `releaseWillCome`: the trigger reports its release, so a hold can be
    /// told from a tap. Otherwise the press is a tap.
    void press(const QString &output, bool releaseWillCome, int holdMs);
    void release();
    QObject *overlayOn(const QString &output) const;

    struct Entry {
        QPointer<QObject> overlay;
        int appletId = 0;
    };
    QList<Entry> m_overlays;
    int m_holdMs = 500;
    int m_spreadHoldMs = 2000;
    QTimer m_hold;
    QElapsedTimer m_since; ///< Since the last press.
    bool m_held = false;
    bool m_lastOpened = false; ///< The last press opened an overlay (not closed them).
    bool m_lastFromActivation = false; ///< The last press came from the applet's activation.
    bool m_releaseSeen = false; ///< kglobalaccel has reported a release: its presses can be held.
};

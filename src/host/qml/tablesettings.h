// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table's user settings for QML (maintainer decision 18, 2026-12-01): the
// [Table] group of ~/.config/ticktockrc, through the KConfigXT class
// generated from table.kcfg. A change written by another process with
// KConfig::Notify (kwriteconfig6 --notify, a KCM) is picked up at once.

#pragma once

#include <QObject>
#include <QStringList>
#include <qqmlregistration.h>

#include "plasmaspeed.h"

#include <KConfigWatcher>

class TableSettings : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(bool wallpaperPerDesktop READ wallpaperPerDesktop WRITE setWallpaperPerDesktop NOTIFY changed)
    Q_PROPERTY(bool overlaySummonPieSlice READ overlaySummonPieSlice NOTIFY changed)
    /// [Table] TableCardShared: one Table card for every screen, not one each.
    Q_PROPERTY(bool tableCardShared READ tableCardShared NOTIFY changed)
    /// The all-effects speed factor: Plasma's kdeglobals [KDE]
    /// AnimationDurationFactor, else the old [Animation] AllEffects until it
    /// is moved to Plasma, else 1. 0 is reduced motion.
    Q_PROPERTY(double allEffects READ allEffectsFactor NOTIFY changed)

public:
    explicit TableSettings(QObject *parent = nullptr);

    bool wallpaperPerDesktop() const;
    /// Writes and saves at once, with KConfig::Notify for other processes.
    void setWallpaperPerDesktop(bool on);

    bool overlaySummonPieSlice() const;
    bool tableCardShared() const;

    // Read afresh from the file at the moment of use: a change whose
    // notification did not reach this process (kwriteconfig6 can lose it)
    // still counts. If a value moved, `changed` is emitted.
    /// TableCardShared, as New or Paste decides.
    Q_INVOKABLE bool tableCardSharedNow();
    /// WallpaperPerDesktop, as the desktop or its wallpaper changes.
    Q_INVOKABLE bool wallpaperPerDesktopNow();
    /// OverlaySummonPieSlice, as the Table pie opens.
    Q_INVOKABLE bool overlaySummonPieSliceNow();

    double allEffectsFactor() const;

    /// The factor for the effect with this [Table] speed key
    /// (WidgetOverlaySpeed, WallpaperChangeSpeed), read afresh.
    Q_INVOKABLE double speedFactor(const QString &key) const;

    /// Opens System Settings > Workspace > Table (kcm_ticktock_table):
    /// `systemsettings kcm_ticktock_table`, else `kcmshell6 kcm_ticktock_table`.
    /// False when neither program is installed.
    Q_INVOKABLE bool openSystemSettings() const;
    /// The one-time move of [Table] OverlaySummonKey into Plasma's binding
    /// (summonkey.h): 0 nothing to do, 1 unbind the overlay's own shortcut
    /// and then mark moved, 2 only mark moved. Read afresh.
    Q_INVOKABLE int summonKeyMove() const;
    /// Writes [Table] OverlaySummonKeyMovedToPlasma=true (Notify).
    Q_INVOKABLE void markSummonKeyMoved();
    /// kglobalshortcutsrc already holds plasmashell's "activate widget <id>",
    /// even with no key: the action was registered once. Read-only.
    Q_INVOKABLE bool overlayShortcutKnown(int appletId) const;

    /// ticktockrc [Layouts] <pie>: the slices as System Settings arranged them,
    /// empty for the default. Read afresh each time, so a change applies to
    /// the next pie.
    Q_INVOKABLE QStringList pieLayout(const QString &pie) const;

Q_SIGNALS:
    void changed();

private:
    /// The [Table] values the properties last announced.
    struct Held {
        bool wallpaperPerDesktop = false;
        bool tableCardShared = false;
        bool overlaySummonPieSlice = false;
        bool operator==(const Held &) const = default;
    };
    static Held current();
    /// Rereads [Table]; logs each value that moved with no notification
    /// heard, and emits `changed` if any did.
    void reread();

    KConfigWatcher::Ptr m_watcher;
    mutable PlasmaSpeed m_speed;
    Held m_held;
};

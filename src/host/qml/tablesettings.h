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

public:
    explicit TableSettings(QObject *parent = nullptr);

    bool wallpaperPerDesktop() const;
    /// Writes and saves at once, with KConfig::Notify for other processes.
    void setWallpaperPerDesktop(bool on);

    bool overlaySummonPieSlice() const;
    bool tableCardShared() const;
    /// TableCardShared read afresh from the file, for the moment New or Paste
    /// decides: a change whose notification did not reach this process still
    /// counts. If it differs from the value held, `changed` is emitted.
    Q_INVOKABLE bool tableCardSharedNow();

    /// The factor for the effect with this [Table] speed key
    /// (WidgetOverlaySpeed, WallpaperChangeSpeed), read afresh.
    Q_INVOKABLE double speedFactor(const QString &key) const;

    /// ticktockrc [Layouts] <pie>: the slices as System Settings arranged them,
    /// empty for the default. Read afresh each time, so a change applies to
    /// the next pie.
    Q_INVOKABLE QStringList pieLayout(const QString &pie) const;

Q_SIGNALS:
    void changed();

private:
    KConfigWatcher::Ptr m_watcher;
};

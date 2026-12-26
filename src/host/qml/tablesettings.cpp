// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "tablesettings.h"

#include "tableconfig.h"
#include "tablelog.h"

#include "summonkeyconfig.h"

#include <KConfigGroup>
#include <KSharedConfig>

#include <QProcess>
#include <QStandardPaths>

TableSettings::TableSettings(QObject *parent)
    : QObject(parent)
{
    TableConfig *config = TableConfig::self();
    // Our own writes notify other processes too (their KConfigWatcher).
    const auto items = config->items();
    for (KConfigSkeletonItem *item : items) {
        item->setWriteFlags(KConfig::Notify);
    }
    m_watcher = KConfigWatcher::create(config->sharedConfig());
    connect(m_watcher.data(), &KConfigWatcher::configChanged, this, [this](const KConfigGroup &group, const QByteArrayList &names) {
        // Test aid: each notification as it reaches the Table. The names are
        // read up to a NUL: some KConfig versions send one at the end, which
        // made the log binary to grep (shell#96, Arch and Ubuntu 26.10).
        QStringList keys;
        for (const QByteArray &name : names) {
            keys << QString::fromUtf8(name.constData());
        }
        qCInfo(lcTable).noquote() << "tick-tock-table: ticktockrc notified:" << group.name() << keys.join(u',');
        if (group.name() == QLatin1String("Table")) {
            TableConfig::self()->read();
            m_held = current();
            Q_EMIT changed();
        } else if (group.name() == QLatin1String("Animation")) {
            Q_EMIT changed();
        }
    });
    // Plasma's global animation speed (kdeglobals) too: a change there is a
    // change of every speed here.
    connect(&m_speed, &PlasmaSpeed::changed, this, [this] {
        qCInfo(lcTable) << "tick-tock-table: animation speed changed: all effects now" << m_speed.allEffects();
        Q_EMIT changed();
    });
    m_held = current();
}

TableSettings::Held TableSettings::current()
{
    return {TableConfig::wallpaperPerDesktop(), TableConfig::tableCardShared(), TableConfig::overlaySummonPieSlice()};
}

void TableSettings::reread()
{
    TableConfig *config = TableConfig::self();
    config->sharedConfig()->reparseConfiguration();
    config->read();
    const Held now = current();
    if (now == m_held) {
        return;
    }
    const auto note = [](const char *key, bool was, bool is) {
        if (was != is) {
            qCInfo(lcTable) << "tick-tock-table:" << key << "changed with no notification heard; now" << is;
        }
    };
    note("WallpaperPerDesktop", m_held.wallpaperPerDesktop, now.wallpaperPerDesktop);
    note("TableCardShared", m_held.tableCardShared, now.tableCardShared);
    note("OverlaySummonPieSlice", m_held.overlaySummonPieSlice, now.overlaySummonPieSlice);
    m_held = now;
    Q_EMIT changed();
}

bool TableSettings::wallpaperPerDesktop() const
{
    return TableConfig::wallpaperPerDesktop();
}

bool TableSettings::tableCardShared() const
{
    return TableConfig::tableCardShared();
}

bool TableSettings::tableCardSharedNow()
{
    reread();
    return TableConfig::tableCardShared();
}

bool TableSettings::wallpaperPerDesktopNow()
{
    reread();
    return TableConfig::wallpaperPerDesktop();
}

bool TableSettings::overlaySummonPieSliceNow()
{
    reread();
    return TableConfig::overlaySummonPieSlice();
}

bool TableSettings::overlaySummonPieSlice() const
{
    return TableConfig::overlaySummonPieSlice();
}

double TableSettings::allEffectsFactor() const
{
    return m_speed.allEffects();
}

double TableSettings::speedFactor(const QString &key) const
{
    m_speed.reparse();
    return m_speed.speedFactor(key);
}

int TableSettings::summonKeyMove() const
{
    return static_cast<int>(SummonKeyConfig::pendingMove());
}

void TableSettings::markSummonKeyMoved()
{
    SummonKeyConfig::markMoved();
    qCInfo(lcTable) << "tick-tock-table: OverlaySummonKey moved to Plasma's shortcut";
}

bool TableSettings::overlayShortcutKnown(int appletId) const
{
    return SummonKeyConfig::shortcutKnown(QStringLiteral("activate widget %1").arg(appletId));
}

bool TableSettings::openSystemSettings() const
{
    for (const QString &program : {QStringLiteral("systemsettings"), QStringLiteral("kcmshell6")}) {
        if (QStandardPaths::findExecutable(program).isEmpty()) {
            continue;
        }
        qCInfo(lcTable) << "tick-tock-table: opening the Table's settings with" << program;
        if (QProcess::startDetached(program, {QStringLiteral("kcm_ticktock_table")})) {
            return true;
        }
    }
    qCWarning(lcTable) << "tick-tock-table: neither systemsettings nor kcmshell6 could be started";
    return false;
}

QStringList TableSettings::pieLayout(const QString &pie) const
{
    const KSharedConfig::Ptr config = KSharedConfig::openConfig(QStringLiteral("ticktockrc"));
    config->reparseConfiguration();
    return config->group(QStringLiteral("Layouts")).readEntry(pie, QStringList());
}

void TableSettings::setWallpaperPerDesktop(bool on)
{
    if (on == TableConfig::wallpaperPerDesktop()) {
        return;
    }
    TableConfig::setWallpaperPerDesktop(on);
    TableConfig::self()->save();
    m_held = current();
    Q_EMIT changed();
}

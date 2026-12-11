// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "tablesettings.h"

#include "tableconfig.h"
#include "tablelog.h"

#include <KConfigGroup>
#include <KSharedConfig>

#include <animationspeed.h>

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
            Q_EMIT changed();
        } else if (group.name() == QLatin1String("Animation")) {
            Q_EMIT changed();
        }
    });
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
    TableConfig *config = TableConfig::self();
    const bool before = TableConfig::tableCardShared();
    config->sharedConfig()->reparseConfiguration();
    config->read();
    const bool now = TableConfig::tableCardShared();
    if (now != before) {
        qCInfo(lcTable) << "tick-tock-table: TableCardShared changed with no notification heard; now" << now;
        Q_EMIT changed();
    }
    return now;
}

bool TableSettings::overlaySummonPieSlice() const
{
    return TableConfig::overlaySummonPieSlice();
}

double TableSettings::speedFactor(const QString &key) const
{
    const KSharedConfig::Ptr config = KSharedConfig::openConfig(QStringLiteral("ticktockrc"));
    config->reparseConfiguration();
    return ticktock::table::speedFactor(config->group(QStringLiteral("Table")).readEntry(key, QString()).toStdString(),
                                        config->group(QStringLiteral("Animation")).readEntry("AllEffects", QString()).toStdString());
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
    Q_EMIT changed();
}

// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "tablesettings.h"

#include "tableconfig.h"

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
    connect(m_watcher.data(), &KConfigWatcher::configChanged, this, [this](const KConfigGroup &group) {
        if (group.name() == QLatin1String("Table")) {
            TableConfig::self()->read();
            Q_EMIT changed();
        }
    });
}

bool TableSettings::wallpaperPerDesktop() const
{
    return TableConfig::wallpaperPerDesktop();
}

bool TableSettings::overlaySummonPieSlice() const
{
    return TableConfig::overlaySummonPieSlice();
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

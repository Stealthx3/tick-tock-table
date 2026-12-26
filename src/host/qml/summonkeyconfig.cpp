// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "summonkeyconfig.h"

#include <KConfig>
#include <KConfigGroup>
#include <KSharedConfig>

namespace SummonKeyConfig
{
ticktock::table::KeyMove pendingMove()
{
    const KSharedConfig::Ptr config = KSharedConfig::openConfig(QStringLiteral("ticktockrc"));
    config->reparseConfiguration();
    const KConfigGroup table = config->group(QStringLiteral("Table"));
    std::optional<bool> userKey;
    if (table.hasKey("OverlaySummonKey")) {
        userKey = table.readEntry("OverlaySummonKey", true);
    }
    return ticktock::table::keyMove(userKey, table.readEntry("OverlaySummonKeyMovedToPlasma", false));
}

void markMoved()
{
    {
        KConfig config(QStringLiteral("ticktockrc"));
        config.group(QStringLiteral("Table")).writeEntry("OverlaySummonKeyMovedToPlasma", true, KConfigBase::Notify);
    } // synced here
    KSharedConfig::openConfig(QStringLiteral("ticktockrc"))->reparseConfiguration();
}

bool shortcutKnown(const QString &actionId)
{
    KConfig config(QStringLiteral("kglobalshortcutsrc"), KConfig::SimpleConfig);
    return config.group(QStringLiteral("plasmashell")).hasKey(actionId);
}
}

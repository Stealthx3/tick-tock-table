// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The config side of the overlay's key summon: the one-time move of
// [Table] OverlaySummonKey into Plasma's binding (summonkey.h has the rule),
// and a read-only look at whether kglobalaccel already knows a shortcut.

#pragma once

#include <summonkey.h>

#include <QString>

namespace SummonKeyConfig
{
/// What the one-time move has to do now, read afresh from ticktockrc.
ticktock::table::KeyMove pendingMove();
/// Writes [Table] OverlaySummonKeyMovedToPlasma=true with KConfig::Notify.
/// OverlaySummonKey itself is never deleted.
void markMoved();
/// Whether kglobalshortcutsrc [plasmashell] has an entry for this action
/// ("activate widget <id>"), even one whose binding is none: the action was
/// registered once, so an empty binding is the person's choice. Read-only.
bool shortcutKnown(const QString &actionId);
}

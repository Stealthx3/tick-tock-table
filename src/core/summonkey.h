// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Whether the widget overlay's key summon is on. Plasma's Shortcuts own the
// key (plasmashell's global shortcut "activate widget <id>", Meta+Space by
// default): unbound there means off. The old [Table] OverlaySummonKey stays
// honoured for one release. C++ standard library only.

#pragma once

#include <optional>

namespace ticktock::table
{

/// `userKey`: [Table] OverlaySummonKey when the user's file holds it (absent
/// is nullopt, not the default). `movedToPlasma`: [Table]
/// OverlaySummonKeyMovedToPlasma is true (written by whoever moves the
/// setting, never by the Table). `boundInPlasma`: whether kglobalaccel holds a
/// key for the shortcut; nullopt when that could not be asked, which counts as
/// bound (a lookup that fails must not switch the summon off).
///
/// A set key that was not moved decides. Otherwise the shortcut's binding does.
inline bool keySummonOn(std::optional<bool> userKey, bool movedToPlasma, std::optional<bool> boundInPlasma)
{
    if (userKey && !movedToPlasma) {
        return *userKey;
    }
    return boundInPlasma.value_or(true);
}

} // namespace ticktock::table

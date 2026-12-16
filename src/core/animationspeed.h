// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The speed of one of the Table's effects (tick-tock-themes
// docs/settings-conventions.md): its own [Table] <Effect>Speed key, else
// [Animation] AllEffects, as the factor the standard duration is scaled by.
// C++ standard library only.

#pragma once

#include <string_view>

namespace ticktock::table
{

/// off 0, faster 0.5, fast 2/3, standard 1, slower 2 (the settings page's
/// Disabled, 2x, 1.5x, 1x and 0.5x). slow is no longer offered: an old stored
/// one is half speed, as slower. A value that is none of these (or absent) in
/// `own` follows `all`; then standard.
inline double speedFactor(std::string_view own, std::string_view all)
{
    for (const std::string_view v : {own, all}) {
        if (v == "off") {
            return 0.0;
        }
        if (v == "faster") {
            return 0.5;
        }
        if (v == "fast") {
            return 2.0 / 3;
        }
        if (v == "standard") {
            return 1.0;
        }
        if (v == "slower" || v == "slow") {
            return 2.0;
        }
    }
    return 1.0;
}

} // namespace ticktock::table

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

/// off 0, faster 0.5, fast 0.75, standard 1, slow 1.5, slower 2. A value that
/// is none of these (or absent) in `own` follows `all`; then standard.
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
            return 0.75;
        }
        if (v == "standard") {
            return 1.0;
        }
        if (v == "slow") {
            return 1.5;
        }
        if (v == "slower") {
            return 2.0;
        }
    }
    return 1.0;
}

} // namespace ticktock::table

// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The speed of one of the Table's effects (tick-tock-themes
// docs/settings-conventions.md): its own [Table] <Effect>Speed key, else the
// all-effects factor, as the factor the standard duration is scaled by.
//
// The all-effects factor is Plasma's: kdeglobals [KDE] AnimationDurationFactor
// when that key is set; else the old [Animation] AllEffects of ticktockrc while
// [Animation] MovedToPlasma is not true; else 1. C++ standard library only.

#pragma once

#include <optional>
#include <string_view>

namespace ticktock::table
{

/// off 0, faster 0.5, fast 2/3, standard 1, slower 2 (the settings page's
/// Disabled, 2x, 1.5x, 1x and 0.5x). slow is no longer offered: an old stored
/// one is half speed, as slower. No value for anything else (or absent).
inline std::optional<double> stepFactor(std::string_view step)
{
    if (step == "off") {
        return 0.0;
    }
    if (step == "faster") {
        return 0.5;
    }
    if (step == "fast") {
        return 2.0 / 3;
    }
    if (step == "standard") {
        return 1.0;
    }
    if (step == "slower" || step == "slow") {
        return 2.0;
    }
    return std::nullopt;
}

/// The all-effects factor. `plasma` is kdeglobals [KDE] AnimationDurationFactor
/// when that key is present (negative reads as 0: instant); `movedToPlasma` is
/// ticktockrc [Animation] MovedToPlasma; `allEffects` is the old
/// [Animation] AllEffects step. Plasma's key wins; the old step counts only
/// while Plasma's key is absent and the setting was not moved to Plasma (the
/// Plasma KCM deletes its key at 1x, so an absent key alone cannot tell "never
/// moved" from "moved back to standard"); else 1.
inline double allEffectsFactor(std::optional<double> plasma, bool movedToPlasma, std::string_view allEffects)
{
    if (plasma) {
        return *plasma < 0 ? 0.0 : *plasma;
    }
    if (!movedToPlasma) {
        if (const std::optional<double> old = stepFactor(allEffects)) {
            return *old;
        }
    }
    return 1.0;
}

/// An effect's own step, else the all-effects factor.
inline double speedFactor(std::string_view own, double allFactor)
{
    return stepFactor(own).value_or(allFactor);
}

/// Older form: both as steps (no Plasma key).
inline double speedFactor(std::string_view own, std::string_view all)
{
    return stepFactor(own).value_or(stepFactor(all).value_or(1.0));
}

} // namespace ticktock::table

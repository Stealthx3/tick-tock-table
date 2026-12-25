// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table's animation speed rule and the overlay's key summon rule
// (settings fold, phase 3): Plasma's keys first, the old Tick-Tock keys
// honoured until moved.

#include <animationspeed.h>
#include <summonkey.h>

#include <cstdio>
#include <optional>

using namespace ticktock::table;

static int failures = 0;

#define CHECK(cond)                                                                                                                                            \
    do {                                                                                                                                                       \
        if (!(cond)) {                                                                                                                                         \
            std::fprintf(stderr, "%s:%d: CHECK failed: %s\n", __FILE__, __LINE__, #cond);                                                                    \
            ++failures;                                                                                                                                        \
        }                                                                                                                                                      \
    } while (false)

int main()
{
    // Plasma's key wins when set, over the old step, moved or not.
    CHECK(allEffectsFactor(2.0, false, "faster") == 2.0);
    CHECK(allEffectsFactor(0.5, true, "slower") == 0.5);
    CHECK(allEffectsFactor(0.0, false, "slower") == 0.0); // 0 is instant, not "unset"
    CHECK(allEffectsFactor(-1.0, false, "slower") == 0.0); // negative reads as 0
    // Absent and not moved: the old AllEffects step.
    CHECK(allEffectsFactor(std::nullopt, false, "off") == 0.0);
    CHECK(allEffectsFactor(std::nullopt, false, "slower") == 2.0);
    CHECK(allEffectsFactor(std::nullopt, false, "slow") == 2.0);
    CHECK(allEffectsFactor(std::nullopt, false, "standard") == 1.0);
    CHECK(allEffectsFactor(std::nullopt, false, "fast") > 0.66 && allEffectsFactor(std::nullopt, false, "fast") < 0.67);
    CHECK(allEffectsFactor(std::nullopt, false, "faster") == 0.5);
    CHECK(allEffectsFactor(std::nullopt, false, "") == 1.0);
    CHECK(allEffectsFactor(std::nullopt, false, "nonsense") == 1.0);
    // Moved to Plasma: the old step is ignored (Plasma's key is deleted at 1x).
    CHECK(allEffectsFactor(std::nullopt, true, "off") == 1.0);
    CHECK(allEffectsFactor(std::nullopt, true, "slower") == 1.0);

    // A per-effect key still wins, else the all-effects factor.
    CHECK(speedFactor("off", 2.0) == 0.0);
    CHECK(speedFactor("faster", 0.0) == 0.5);
    CHECK(speedFactor("", 2.0) == 2.0);
    CHECK(speedFactor("nonsense", 0.5) == 0.5);
    // The step-only form is unchanged.
    CHECK(speedFactor("", "off") == 0.0);
    CHECK(speedFactor("slower", "off") == 2.0);
    CHECK(speedFactor("", "") == 1.0);

    // Key summon: a set, unmoved [Table] OverlaySummonKey decides.
    CHECK(keySummonOn(true, false, false)); // on, though unbound in Plasma
    CHECK(!keySummonOn(false, false, true)); // off, though bound
    CHECK(!keySummonOn(false, false, std::nullopt));
    // Absent, or moved: the shortcut's binding in Plasma decides.
    CHECK(keySummonOn(std::nullopt, false, true));
    CHECK(!keySummonOn(std::nullopt, false, false)); // unbound: off
    CHECK(!keySummonOn(true, true, false));
    CHECK(keySummonOn(false, true, true));
    // A binding that could not be asked counts as bound.
    CHECK(keySummonOn(std::nullopt, false, std::nullopt));

    // The one-time move: absent or moved does nothing; false unbinds; true marks only.
    CHECK(keyMove(std::nullopt, false) == KeyMove::None);
    CHECK(keyMove(false, true) == KeyMove::None);
    CHECK(keyMove(true, true) == KeyMove::None);
    CHECK(keyMove(false, false) == KeyMove::Unbind);
    CHECK(keyMove(true, false) == KeyMove::MarkOnly);

    return failures == 0 ? 0 : 1;
}

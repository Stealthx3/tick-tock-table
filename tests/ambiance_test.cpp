// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table's ambiance volume (artbook rule 1.18).

#include <animationspeed.h>
#include <ambiance.h>

#include <cmath>
#include <cstdio>
#include <limits>

using namespace ticktock::table;

static int failures = 0;

#define CHECK(cond)                                                                                                                                            \
    do {                                                                                                                                                       \
        if (!(cond)) {                                                                                                                                         \
            std::fprintf(stderr, "%s:%d: CHECK failed: %s\n", __FILE__, __LINE__, #cond);                                                                    \
            ++failures;                                                                                                                                        \
        }                                                                                                                                                      \
    } while (false)

static bool near(double a, double b)
{
    return std::fabs(a - b) < 1e-9;
}

static bool speedsFollow()
{
    using ticktock::table::speedFactor;
    return speedFactor("", "") == 1.0 && speedFactor("", "off") == 0.0 && speedFactor("nonsense", "faster") == 0.5 && speedFactor("", "fast") == 2.0 / 3
        && speedFactor("", "standard") == 1.0 && speedFactor("", "slower") == 2.0 && speedFactor("slow", "off") == 2.0;
}

int main()
{
    if (!speedsFollow()) {
        return 1;
    }
    AmbianceState on;
    on.hasSound = true;
    on.themeVolume = 0.25;

    // On by default, at the theme's volume.
    AmbianceLevel l = ambianceLevel(on);
    CHECK(near(l.volume, 0.25) && l.reason == "playing");

    // The settings scale it.
    AmbianceState s = on;
    s.ambianceVolume = 0.5;
    s.allSounds = 0.8;
    CHECK(near(ambianceLevel(s).volume, 0.1));

    // Mutes completely under other playing media (decision 39), and fades:
    // out quickly, back in more slowly.
    s = on;
    s.mediaPlaying = true;
    l = ambianceLevel(s);
    CHECK(l.volume == 0 && l.reason == "media playing");
    CHECK(AmbianceFadeOutMs > 0 && AmbianceFadeOutMs < AmbianceFadeInMs);

    // Silent: no ambiance, the one switch, fullscreen, Do not disturb, level 0.
    s = on;
    s.hasSound = false;
    CHECK(ambianceLevel(s).volume == 0 && ambianceLevel(s).reason == "no sound");
    s = on;
    s.soundOn = false;
    CHECK(ambianceLevel(s).volume == 0 && ambianceLevel(s).reason == "sound off");
    s = on;
    s.fullscreen = true;
    s.mediaPlaying = true;
    CHECK(ambianceLevel(s).volume == 0 && ambianceLevel(s).reason == "fullscreen");
    s = on;
    s.doNotDisturb = true;
    CHECK(ambianceLevel(s).volume == 0 && ambianceLevel(s).reason == "do not disturb");
    s = on;
    s.ambianceVolume = 0;
    CHECK(ambianceLevel(s).volume == 0 && ambianceLevel(s).reason == "volume 0");

    // Out of range and not a number.
    s = on;
    s.themeVolume = 3;
    CHECK(near(ambianceLevel(s).volume, 1));
    s.themeVolume = -1;
    CHECK(ambianceLevel(s).volume == 0);
    s.themeVolume = std::numeric_limits<double>::quiet_NaN();
    CHECK(ambianceLevel(s).volume == 0);

    // Played once (rule 1.18): one Table of the current activity plays it.
    // The lowest screen wins; Tables with no screen number (another
    // activity's, or one waiting after a login) never stack a second player.
    CHECK(ambianceOwner({}) == -1);
    CHECK(ambianceOwner({{5, 1, true}, {3, 0, true}}) == 3);
    CHECK(ambianceOwner({{2, 0, true}, {7, -1, true}}) == 2); // a placed Table before one with no number
    CHECK(ambianceOwner({{7, -1, true}, {4, -1, true}}) == 4); // none placed yet: the lowest id
    CHECK(ambianceOwner({{2, 0, false}, {9, 1, true}, {11, -1, false}}) == 9); // another activity's never plays
    CHECK(ambianceOwner({{2, -1, false}, {11, -1, false}}) == -1);
    // The same screen twice (a moment while outputs change): the lowest id.
    CHECK(ambianceOwner({{8, 0, true}, {6, 0, true}}) == 6);
    // Heard levels to amplitudes (TH-08): the ends stay, halfway is well
    // below half, and the curve only rises.
    CHECK(amplitude(0) == 0 && amplitude(1) == 1 && amplitude(-1) == 0 && amplitude(std::numeric_limits<double>::quiet_NaN()) == 0);
    CHECK(std::fabs(amplitude(0.5) - 0.1505) < 0.001);
    for (int i = 0; i < 20; ++i) {
        CHECK(amplitude((i + 1) / 20.0) > amplitude(i / 20.0));
    }

    if (failures == 0) {
        std::printf("ok: the ambiance volume\n");
    }
    return failures == 0 ? 0 : 1;
}

// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "ambiance.h"

#include <algorithm>
#include <cmath>

namespace ticktock::table
{

static double unit(double v)
{
    return std::isnan(v) ? 0 : std::clamp(v, 0.0, 1.0);
}

AmbianceLevel ambianceLevel(const AmbianceState &state)
{
    if (!state.hasSound) {
        return {0, "no sound"};
    }
    if (!state.soundOn) {
        return {0, "sound off"};
    }
    if (state.fullscreen) {
        return {0, "fullscreen"};
    }
    if (state.doNotDisturb) {
        return {0, "do not disturb"};
    }
    double volume = unit(state.themeVolume) * unit(state.ambianceVolume) * unit(state.allSounds);
    if (volume <= 0) {
        return {0, "volume 0"};
    }
    if (state.mediaPlaying) {
        return {0, "media playing"};
    }
    return {volume, "playing"};
}

double amplitude(double heard)
{
    const double v = unit(heard);
    if (v > 0.99) {
        return 1;
    }
    return -std::log(1 - v) / std::log(100.0);
}

} // namespace ticktock::table

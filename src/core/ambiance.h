// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table's ambiance (artbook rule 1.18; shell settings list, "Sound"): the
// active theme's quiet bed, looped on the Table. On by default. Its volume is
// the theme's, times the Ambiance volume and the All sounds master. One
// switch turns all sound off. The shell goes silent behind fullscreen apps
// and in Do not disturb, and ducks under playing media. C++ standard library
// only; the host says what is going on.

#pragma once

#include <string>

namespace ticktock::table
{

/// How far the ambiance ducks under playing media: a share of its volume.
/// PLACEHOLDER: rule 1.18 says it ducks, no document says how far
/// (docs/status.md, open points).
inline constexpr double AmbianceDuck = 0.25;

struct AmbianceState {
    bool hasSound = false; ///< The active theme has an ambiance (Theme.ambiance).
    double themeVolume = 1; ///< The theme's own volume for it, 0 to 1.
    double ambianceVolume = 1; ///< The Ambiance volume setting, 0 to 1 (default on).
    double allSounds = 1; ///< The All sounds master, 0 to 1.
    bool soundOn = true; ///< The one switch for all sound.
    bool fullscreen = false; ///< A fullscreen app or game is in front on this screen.
    bool doNotDisturb = false; ///< Do not disturb is on.
    bool mediaPlaying = false; ///< Media is playing (ducks, rule 1.18).
};

struct AmbianceLevel {
    double volume = 0; ///< What to play at, 0 to 1; 0 is silent (paused).
    /// Why: "playing", "ducked", or what silences it: "no sound", "sound
    /// off", "fullscreen", "do not disturb", "volume 0". For the host's log.
    std::string reason;
};

/// The ambiance's volume for this state. Levels outside 0 to 1 are clamped,
/// a level that is not a number counts as 0.
AmbianceLevel ambianceLevel(const AmbianceState &state);

} // namespace ticktock::table

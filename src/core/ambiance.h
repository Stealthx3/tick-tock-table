// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table's ambiance (artbook rule 1.18; shell settings list, "Sound"): the
// active theme's quiet bed, looped on the Table. On by default. Its volume is
// the theme's, times the Ambiance volume and the All sounds master. One
// switch turns all sound off. The shell goes silent behind fullscreen apps
// and in Do not disturb. Under playing media it mutes completely, fading out
// quickly and back in when the media stops (maintainer decision 39,
// 2026-12-01). C++ standard library only; the host says what is going on.

#pragma once

#include <string>
#include <vector>

namespace ticktock::table
{

/// How long the ambiance fades out when it goes quieter (media starts, a
/// fullscreen app, ...), and back in when it comes back, in milliseconds.
/// Decision 39 asks for a quick fade out and a fade back in, no abrupt stop
/// or start. PLACEHOLDER durations: no document gives them (motion studies).
inline constexpr int AmbianceFadeOutMs = 400;
inline constexpr int AmbianceFadeInMs = 1500;

struct AmbianceState {
    bool hasSound = false; ///< The active theme has an ambiance (Theme.ambiance).
    double themeVolume = 1; ///< The theme's own volume for it, 0 to 1.
    double ambianceVolume = 1; ///< The Ambiance volume setting, 0 to 1 (default on).
    double allSounds = 1; ///< The All sounds master, 0 to 1.
    bool soundOn = true; ///< The one switch for all sound.
    bool fullscreen = false; ///< A fullscreen app or game is in front on this screen.
    bool doNotDisturb = false; ///< Do not disturb is on.
    bool mediaPlaying = false; ///< Other media is playing (mutes, decision 39).
};

struct AmbianceLevel {
    double volume = 0; ///< What to play at, 0 to 1; 0 is silent (paused).
    /// Why: "playing", or what silences it: "no sound", "sound off",
    /// "fullscreen", "do not disturb", "volume 0", "media playing". For the
    /// host's log.
    std::string reason;
};

/// The ambiance's volume for this state. Levels outside 0 to 1 are clamped,
/// a level that is not a number counts as 0. The volume is a heard level
/// (as the settings' sliders are), not an amplitude: see amplitude().
AmbianceLevel ambianceLevel(const AmbianceState &state);

/// A Table that could play the ambiance: one per screen and activity, all in
/// one plasmashell process.
struct AmbianceCandidate {
    int containmentId = 0; ///< Its containment's id, unique in the session.
    int screen = -1; ///< Its screen number, -1 while plasmashell has given it none.
    bool currentActivity = true; ///< It belongs to the activity in use.
};

/// Which Table plays the ambiance, so it plays once (rule 1.18) however many
/// Tables are loaded: plasmashell keeps another activity's Tables once they
/// were shown, with no screen number, and after a login a Table can wait
/// with none too. Of the current activity's Tables: the one on the lowest
/// screen, else, while none has a number, the lowest containment id. The
/// containment id of the one chosen, or -1 when no Table is in the current
/// activity.
int ambianceOwner(const std::vector<AmbianceCandidate> &candidates);

/// The amplitude to play a heard level at, 0 to 1. Sliders and fades work in
/// heard levels: halfway sounds half as loud, where a linear amplitude of 0.5
/// is only 6 dB down and crowds the useful range into the bottom of the
/// slider (themes audit TH-08). The same curve as Qt's
/// QtAudio::convertVolume(v, LogarithmicVolumeScale, LinearVolumeScale),
/// which the themes' feedback sounds use: -ln(1 - v) / ln(100), 1 from 0.99.
double amplitude(double heard);

} // namespace ticktock::table

// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The clock-dial wallpaper (artbook rule 5.4): "a quiet gradient with one
// oversized clock dial whose faint amber hand follows the hour. The tint warms
// by day and cools at night." The hand's angle and the tint for a time of
// day. C++ standard library only.
//
// PLACEHOLDER colours: the palette is tick-tock-themes'; these only show the
// warm day and the cool night.

#pragma once

namespace ticktock::table
{

struct Rgb {
    double r = 0; ///< 0 to 1.
    double g = 0;
    double b = 0;
};

/// The colours of the dial wallpaper at one time of day, as the artbook draws
/// them (plates dk-empty and dk-wallpaper).
struct DialTint {
    Rgb top; ///< The diagonal gradient: its top left corner,
    Rgb middle; ///< 55 % along it,
    Rgb bottom; ///< and its bottom right corner.
    Rgb glow; ///< The glow around the dial's centre, fading out,
    double glowOpacity = 0; ///< and how strong it is at the centre.
    Rgb dial; ///< The dial's ring and ticks.
    Rgb hand; ///< The hand's fallback colour, amber: the wallpaper draws it in
              ///< Plasma's highlight colour (decision 44).
    double ringOpacity = 0;
    double tickOpacity = 0; ///< The 48 short ticks.
    double markOpacity = 0; ///< The 12 long ones.
    double handOpacity = 0; ///< The hand is very faint.
};

/// The hour hand on a twelve-hour dial, in degrees clockwise from 12
/// o'clock: 0 at 12:00, 90 at 3:00, 195 at 6:30. `hour` 0 to 23, `minute`
/// 0 to 59; out-of-range values wrap.
double hourHandAngle(int hour, int minute);

/// The colours for that time: the artbook's night, morning and day tints,
/// blended in a straight line between 1:00 (night), 7:30 (morning), 13:00
/// (day) and 22:25 (night again, which holds until 1:00).
DialTint dialTint(int hour, int minute);

} // namespace ticktock::table

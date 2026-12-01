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

/// The colours of the dial wallpaper at one time of day.
struct DialTint {
    Rgb top; ///< The gradient's top.
    Rgb bottom; ///< The gradient's bottom.
    Rgb dial; ///< The dial's ring and hour marks.
    Rgb hand; ///< The hand's fallback colour, amber: the wallpaper draws it in
              ///< Plasma's highlight colour (decision 44).
    double dialOpacity = 0; ///< The ring is quiet: mostly see-through.
    double handOpacity = 0; ///< The hand is faint.
};

/// The hour hand on a twelve-hour dial, in degrees clockwise from 12
/// o'clock: 0 at 12:00, 90 at 3:00, 195 at 6:30. `hour` 0 to 23, `minute`
/// 0 to 59; out-of-range values wrap.
double hourHandAngle(int hour, int minute);

/// How warm the tint is: 0 at 1:00 (the coolest, deep night) to 1 at 13:00
/// (the warmest, early afternoon), along a smooth day curve.
double dialWarmth(int hour, int minute);

/// The colours for that time: night and day colours mixed by dialWarmth.
DialTint dialTint(int hour, int minute);

} // namespace ticktock::table

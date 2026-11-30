// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "clockdial.h"

#include <cmath>

namespace ticktock::table
{
namespace
{
constexpr double Pi = 3.14159265358979323846;

/// Minutes since midnight, wrapped into one day.
double dayMinutes(int hour, int minute)
{
    const double m = std::fmod(hour * 60.0 + minute, 24 * 60.0);
    return m < 0 ? m + 24 * 60.0 : m;
}

Rgb mix(Rgb a, Rgb b, double t)
{
    return {a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t};
}

// PLACEHOLDER palette (tick-tock-themes owns it).
constexpr Rgb NightTop{0.09, 0.11, 0.20};
constexpr Rgb NightBottom{0.03, 0.04, 0.09};
constexpr Rgb DayTop{0.86, 0.77, 0.66};
constexpr Rgb DayBottom{0.72, 0.56, 0.45};
constexpr Rgb NightDial{0.70, 0.76, 0.90};
constexpr Rgb DayDial{0.36, 0.26, 0.20};
constexpr Rgb Amber{1.00, 0.69, 0.23};
} // namespace

double hourHandAngle(int hour, int minute)
{
    const double m = std::fmod(dayMinutes(hour, minute), 12 * 60.0);
    return m / (12 * 60.0) * 360.0;
}

double dialWarmth(int hour, int minute)
{
    const double hours = dayMinutes(hour, minute) / 60.0;
    return (1.0 - std::cos(2.0 * Pi * (hours - 1.0) / 24.0)) / 2.0;
}

DialTint dialTint(int hour, int minute)
{
    const double w = dialWarmth(hour, minute);
    DialTint t;
    t.top = mix(NightTop, DayTop, w);
    t.bottom = mix(NightBottom, DayBottom, w);
    t.dial = mix(NightDial, DayDial, w);
    t.hand = Amber;
    t.dialOpacity = 0.14;
    t.handOpacity = 0.45;
    return t;
}

} // namespace ticktock::table

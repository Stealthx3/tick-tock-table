// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "clockdial.h"

#include <cmath>

namespace ticktock::table
{
namespace
{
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

constexpr Rgb rgb(int r, int g, int b)
{
    return {r / 255.0, g / 255.0, b / 255.0};
}

// The artbook's three tints (its plate generator's dialWall).
struct Tint {
    Rgb top, middle, bottom, glow;
    double glowOpacity;
};
constexpr Tint Morning{rgb(0x1d, 0x3a, 0x46), rgb(0x27, 0x38, 0x4a), rgb(0x4a, 0x3a, 0x3c), rgb(255, 190, 120), 0.20};
constexpr Tint Day{rgb(0x16, 0x30, 0x3a), rgb(0x1c, 0x25, 0x33), rgb(0x2b, 0x22, 0x30), rgb(255, 178, 63), 0.14};
constexpr Tint Night{rgb(0x0b, 0x14, 0x22), rgb(0x11, 0x18, 0x27), rgb(0x1a, 0x14, 0x24), rgb(120, 140, 255), 0.10};
constexpr Rgb White{1, 1, 1};
constexpr Rgb Amber = rgb(255, 178, 63);
} // namespace

double hourHandAngle(int hour, int minute)
{
    const double m = std::fmod(dayMinutes(hour, minute), 12 * 60.0);
    return m / (12 * 60.0) * 360.0;
}

DialTint dialTint(int hour, int minute)
{
    struct Key {
        double at; // hours
        const Tint &tint;
    };
    const Key keys[] = {{1.0, Night}, {7.5, Morning}, {13.0, Day}, {22.0 + 25.0 / 60.0, Night}, {25.0, Night}};
    double hours = dayMinutes(hour, minute) / 60.0;
    if (hours < keys[0].at) {
        hours += 24.0;
    }
    int i = 0;
    while (i < 3 && hours >= keys[i + 1].at) {
        ++i;
    }
    const Key &from = keys[i];
    const Key &to = keys[i + 1];
    const double w = (hours - from.at) / (to.at - from.at);

    DialTint t;
    t.top = mix(from.tint.top, to.tint.top, w);
    t.middle = mix(from.tint.middle, to.tint.middle, w);
    t.bottom = mix(from.tint.bottom, to.tint.bottom, w);
    t.glow = mix(from.tint.glow, to.tint.glow, w);
    t.glowOpacity = from.tint.glowOpacity + (to.tint.glowOpacity - from.tint.glowOpacity) * w;
    t.dial = White;
    t.hand = Amber;
    t.ringOpacity = 0.035;
    t.tickOpacity = 0.025;
    t.markOpacity = 0.05;
    t.handOpacity = 0.07;
    return t;
}

} // namespace ticktock::table

// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The clock-dial wallpaper's hand and tint (artbook rule 5.4).

#include <clockdial.h>

#include <cmath>
#include <cstdio>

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
    return std::fabs(a - b) < 1e-6;
}

static double luminance(Rgb c)
{
    return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
}

int main()
{
    // The hand follows the hour on a twelve-hour dial.
    CHECK(near(hourHandAngle(0, 0), 0));
    CHECK(near(hourHandAngle(12, 0), 0));
    CHECK(near(hourHandAngle(3, 0), 90));
    CHECK(near(hourHandAngle(15, 0), 90));
    CHECK(near(hourHandAngle(6, 30), 195));
    CHECK(near(hourHandAngle(23, 59), 359.5));
    CHECK(near(hourHandAngle(24, 0), 0)); // wraps
    CHECK(near(hourHandAngle(-1, 0), 330));

    // The artbook's tints at their hours: day, morning and night.
    const DialTint noon = dialTint(13, 0);
    const DialTint night = dialTint(1, 0);
    CHECK(near(noon.top.r, 0x16 / 255.0) && near(noon.bottom.b, 0x30 / 255.0));
    CHECK(near(dialTint(7, 30).bottom.r, 0x4a / 255.0));
    CHECK(near(night.top.b, 0x22 / 255.0) && near(dialTint(0, 0).top.b, night.top.b));
    // Dark at every hour, with the day warmer than the night.
    bool dark = true;
    for (int m = 0; m < 24 * 60; m += 15) {
        const DialTint t = dialTint(m / 60, m % 60);
        dark = dark && luminance(t.top) < 0.3 && luminance(t.middle) < 0.3 && luminance(t.bottom) < 0.3;
    }
    CHECK(dark);
    CHECK(noon.glow.r > noon.glow.b && night.glow.b > night.glow.r);
    // The hand is amber and faint at any hour; the ticks fainter still.
    CHECK(noon.hand.r > noon.hand.g && noon.hand.g > noon.hand.b);
    CHECK(noon.handOpacity > 0 && noon.handOpacity < 0.6 && noon.tickOpacity < noon.handOpacity);

    if (failures) {
        std::fprintf(stderr, "%d check(s) failed\n", failures);
        return 1;
    }
    std::printf("Clock dial: all checks passed\n");
    return 0;
}

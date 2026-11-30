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

    // Warm by day, cool at night, smoothly.
    CHECK(near(dialWarmth(1, 0), 0));
    CHECK(near(dialWarmth(13, 0), 1));
    CHECK(near(dialWarmth(7, 0), 0.5) && near(dialWarmth(19, 0), 0.5));
    double last = -1;
    bool rising = true;
    for (int m = 60; m <= 13 * 60; m += 15) {
        const double w = dialWarmth(m / 60, m % 60);
        rising = rising && w >= last;
        last = w;
    }
    CHECK(rising);

    const DialTint noon = dialTint(13, 0);
    const DialTint night = dialTint(1, 0);
    // The day tint is warm (more red than blue) and light; the night cool and dark.
    CHECK(noon.top.r > noon.top.b && night.top.b > night.top.r);
    CHECK(luminance(noon.top) > luminance(night.top));
    // A quiet gradient: the top a little lighter than the bottom.
    CHECK(luminance(noon.top) > luminance(noon.bottom) && luminance(night.top) > luminance(night.bottom));
    // The hand is amber and faint at any hour; the dial quieter still.
    CHECK(noon.hand.r > noon.hand.g && noon.hand.g > noon.hand.b);
    CHECK(noon.handOpacity > 0 && noon.handOpacity < 0.6 && noon.dialOpacity < noon.handOpacity);

    if (failures) {
        std::fprintf(stderr, "%d check(s) failed\n", failures);
        return 1;
    }
    std::printf("Clock dial: all checks passed\n");
    return 0;
}

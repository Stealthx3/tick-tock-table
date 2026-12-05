// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "widgetclear.h"

#include <cstdio>

using namespace ticktock::table;

static int failures = 0;
#define CHECK(c) \
    do { \
        if (!(c)) { \
            std::printf("FAIL line %d: %s\n", __LINE__, #c); \
            ++failures; \
        } \
    } while (0)

int main()
{
    const Area screen{0, 0, 1280, 800};
    const Area timepiece{540, 750, 200, 50};
    CHECK(!clearSpot({100, 100, 200, 200}, timepiece, {}, screen));
    CHECK(!clearSpot({540, 550, 200, 200}, timepiece, {}, screen)); // touching is clear
    auto s = clearSpot({540, 600, 200, 200}, timepiece, {}, screen);
    CHECK(s && s->x == 540 && s->y == 550); // up, the nearest
    s = clearSpot({540, 600, 200, 200}, timepiece, {{540, 400, 200, 200}}, screen);
    CHECK(s && s->y == 600 && (s->x == 340 || s->x == 740)); // above is taken: aside
    CHECK(!clearSpot({0, 0, 1280, 800}, timepiece, {}, screen)); // no free spot
    CHECK(!clearSpot({540, 600, 200, 200}, {}, {}, screen)); // no Timepiece
    return failures ? 1 : 0;
}

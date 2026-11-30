// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Screens slice (artbook rule 5.9): Mirror, Extend and Only this as
// layouts planned from the current one, seen from the screen the pie opened on.

#include <screens.h>
#include <tablepie.h>

#include <cstdio>
#include <string>
#include <vector>

using namespace ticktock::table;

static int failures = 0;

#define CHECK(cond)                                                                                                                                            \
    do {                                                                                                                                                       \
        if (!(cond)) {                                                                                                                                         \
            std::fprintf(stderr, "%s:%d: CHECK failed: %s\n", __FILE__, __LINE__, #cond);                                                                    \
            ++failures;                                                                                                                                        \
        }                                                                                                                                                      \
    } while (false)

#define CHECK_DESC(outputs, expected)                                                                                                                          \
    do {                                                                                                                                                       \
        const std::string got = describeScreens(outputs);                                                                                                      \
        if (got != (expected)) {                                                                                                                               \
            std::fprintf(stderr, "%s:%d: got \"%s\"\n    expected \"%s\"\n", __FILE__, __LINE__, got.c_str(), std::string(expected).c_str());              \
            ++failures;                                                                                                                                        \
        }                                                                                                                                                      \
    } while (false)

static Output out(std::string name, bool enabled, int x, int width, unsigned priority, std::string source = {})
{
    Output o;
    o.name = std::move(name);
    o.enabled = enabled;
    o.x = x;
    o.width = width;
    o.height = 1080;
    o.priority = priority;
    o.replicationSource = std::move(source);
    return o;
}

// A laptop panel (eDP-1) left of an external screen (DP-1), extended.
static std::vector<Output> extended()
{
    return {out("eDP-1", true, 0, 1920, 2), out("DP-1", true, 1920, 2560, 1)};
}

static void testCurrentMode()
{
    CHECK(currentScreenMode(extended(), "eDP-1") == ScreenMode::Extend);
    CHECK(currentScreenMode({out("eDP-1", true, 0, 1920, 1), out("DP-1", false, 1920, 2560, 0)}, "eDP-1") == ScreenMode::OnlyThis);
    // Only this is relative to the pie's screen.
    CHECK(!currentScreenMode({out("eDP-1", true, 0, 1920, 1), out("DP-1", false, 1920, 2560, 0)}, "DP-1"));
    CHECK(currentScreenMode({out("eDP-1", true, 0, 1920, 1), out("DP-1", true, 0, 2560, 2, "eDP-1")}, "eDP-1") == ScreenMode::Mirror);
    // Mirroring another screen is not "Mirror" seen from the mirror.
    CHECK(!currentScreenMode({out("eDP-1", true, 0, 1920, 1), out("DP-1", true, 0, 2560, 2, "eDP-1")}, "DP-1"));
    // Two of three on: none of the three.
    CHECK(!currentScreenMode({out("A", true, 0, 100, 1), out("B", true, 100, 100, 2), out("C", false, 200, 100, 0)}, "A"));
    // One output: nothing to change.
    CHECK(!currentScreenMode({out("eDP-1", true, 0, 1920, 1)}, "eDP-1"));
    CHECK(!canChangeScreens({out("eDP-1", true, 0, 1920, 1)}, "eDP-1"));
    CHECK(!canChangeScreens(extended(), "HDMI-1"));
    // A disconnected output does not count.
    std::vector<Output> unplugged = extended();
    unplugged[1].connected = false;
    CHECK(!canChangeScreens(unplugged, "eDP-1"));
}

static void testOnlyThis()
{
    const auto plan = planScreens(extended(), ScreenMode::OnlyThis, "DP-1");
    CHECK(plan.has_value());
    if (plan) {
        CHECK_DESC(*plan, "eDP-1 off; DP-1 on 0,0 2560x1080 primary");
        CHECK(currentScreenMode(*plan, "DP-1") == ScreenMode::OnlyThis);
        CHECK((*plan)[0].priority == 0);
    }
    // From the laptop's own pie, the laptop stays and becomes primary.
    const auto laptop = planScreens(extended(), ScreenMode::OnlyThis, "eDP-1");
    CHECK(laptop && describeScreens(*laptop) == "eDP-1 on 0,0 1920x1080 primary; DP-1 off");
    CHECK(!planScreens({out("eDP-1", true, 0, 1920, 1)}, ScreenMode::OnlyThis, "eDP-1"));
}

static void testMirror()
{
    const auto plan = planScreens(extended(), ScreenMode::Mirror, "eDP-1");
    CHECK(plan.has_value());
    if (plan) {
        CHECK_DESC(*plan, "eDP-1 on 0,0 1920x1080 primary; DP-1 mirrors eDP-1");
        CHECK((*plan)[1].x == 0 && (*plan)[1].enabled && (*plan)[1].priority == 2);
        CHECK(currentScreenMode(*plan, "eDP-1") == ScreenMode::Mirror);
    }
    // From only-this on the laptop, Mirror from the external screen turns
    // the laptop back on as a mirror.
    const auto fromOff = planScreens({out("eDP-1", true, 0, 1920, 1), out("DP-1", false, 1920, 2560, 0)}, ScreenMode::Mirror, "DP-1");
    CHECK(fromOff && describeScreens(*fromOff) == "eDP-1 mirrors DP-1; DP-1 on 0,0 2560x1080 primary");
}

static void testExtend()
{
    // Already extended: nothing moves.
    const auto same = planScreens(extended(), ScreenMode::Extend, "eDP-1");
    CHECK(same && describeScreens(*same) == describeScreens(extended()));
    CHECK(same && (*same)[1].priority == 1);

    // From a mirror: side by side again, in list order (they share a
    // position), top edges aligned; the primary stays.
    const auto fromMirror = planScreens({out("eDP-1", true, 0, 1920, 1), out("DP-1", true, 0, 2560, 2, "eDP-1")}, ScreenMode::Extend, "DP-1");
    CHECK(fromMirror && describeScreens(*fromMirror) == "eDP-1 on 0,0 1920x1080 primary; DP-1 on 1920,0 2560x1080");

    // From only this: the other output comes back where it was last, here on
    // the left; this screen stays primary.
    const auto fromOnly = planScreens({out("eDP-1", false, -1920, 1920, 0), out("DP-1", true, 0, 2560, 1)}, ScreenMode::Extend, "DP-1");
    CHECK(fromOnly && describeScreens(*fromOnly) == "eDP-1 on 0,0 1920x1080; DP-1 on 1920,0 2560x1080 primary");
    CHECK(fromOnly && currentScreenMode(*fromOnly, "eDP-1") == ScreenMode::Extend);

    // From a mirror whose source is listed last: the primary still goes left.
    const auto sourceLast = planScreens({out("DP-1", true, 0, 2560, 2, "eDP-1"), out("eDP-1", true, 0, 1920, 1)}, ScreenMode::Extend, "DP-1");
    CHECK(sourceLast && describeScreens(*sourceLast) == "DP-1 on 1920,0 2560x1080; eDP-1 on 0,0 1920x1080 primary");

    // A disconnected output is left alone.
    std::vector<Output> three = {out("A", true, 0, 100, 1), out("B", false, 100, 100, 0), out("C", false, 300, 100, 0)};
    three[2].connected = false;
    const auto plan = planScreens(three, ScreenMode::Extend, "A");
    CHECK(plan && describeScreens(*plan) == "A on 0,0 100x1080 primary; B on 100,0 100x1080; C disconnected");
}

static void testNames()
{
    for (const ScreenMode m : {ScreenMode::Mirror, ScreenMode::Extend, ScreenMode::OnlyThis}) {
        CHECK(screenModeFromName(screenModeName(m)) == m);
    }
    CHECK(!screenModeFromName("arrange"));
}

static void testPies()
{
    TableState st;
    st.canChangeScreens = true;
    st.screenMode = "extend";
    const Slice pie = tablePie(st);
    const Slice &screens = pie.items[4];
    CHECK(screens.id == "screens");
    CHECK(screens.items[1].id == "extend" && screens.items[1].description == "Current");
    CHECK(screens.items[0].description.empty() && screens.items[3].description.empty());

    WidgetState w;
    w.id = "5";
    CHECK(!widgetPie(w).items[3].enabled); // no other screen
    w.otherScreens = {"DP-1"};
    const Slice one = widgetPie(w);
    CHECK(one.items[3].id == "other-screen" && one.items[3].enabled && one.items[3].items.empty());
    CHECK(one.items[3].actionArgs.at("screen") == "DP-1" && one.items[3].actionArgs.at("widget") == "5");
    w.otherScreens = {"DP-1", "HDMI-1"};
    const Slice two = widgetPie(w);
    CHECK(two.items[3].items.size() == 2 && two.items[3].items[1].label == "HDMI-1");
    CHECK(two.items[3].items[1].actionArgs.at("screen") == "HDMI-1");
    w.widgetsLocked = true;
    CHECK(!widgetPie(w).items[3].enabled);
}

int main()
{
    testCurrentMode();
    testOnlyThis();
    testMirror();
    testExtend();
    testNames();
    testPies();
    if (failures) {
        std::fprintf(stderr, "%d check(s) failed\n", failures);
        return 1;
    }
    std::printf("Screens: all checks passed\n");
    return 0;
}

// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table pie against artbook rule 5.5 and the atlas page (p. 73): eight
// slices in their clockwise order, Paste at 3 o'clock, the three submenus,
// every virtual desktop plus New, and dimming that keeps every slot in place.
// With the pie engine in the same build (TICKTOCK_WITH_PIEENGINE), the menu
// document also goes through the engine's own reader and layout.

#include <tablepie.h>

#ifdef TICKTOCK_WITH_PIEENGINE
#include <geometry.h>
#include <menuformat.h>
#include <statemachine.h>
#endif

#include <formlayouts.h>

#include <cmath>
#include <cstdio>
#include <fstream>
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

static std::vector<std::string> ids(const Slice &s)
{
    std::vector<std::string> out;
    for (const auto &i : s.items) {
        out.push_back(i.id);
    }
    return out;
}

static std::vector<std::string> labels(const Slice &s)
{
    std::vector<std::string> out;
    for (const auto &i : s.items) {
        out.push_back(i.label);
    }
    return out;
}

static const Slice *child(const Slice &s, const std::string &id)
{
    for (const auto &i : s.items) {
        if (i.id == id) {
            return &i;
        }
    }
    return nullptr;
}

static TableState everythingPossible()
{
    TableState st;
    st.screenName = "Screen 1";
    st.desktops = {{"d1", "Desktop 1"}, {"d2", "Desktop 2"}, {"d3", "Desktop 3"}};
    st.currentDesktop = "d2";
    st.overlayAvailable = true;
    st.widgets = {{"7", "Clock"}, {"9", "Notes"}};
    st.canPaste = true;
    st.canCreateFiles = true;
    st.screenCount = 2;
    st.canChangeScreens = true;
    st.canArrangeScreens = true;
    st.canCreateDesktop = true;
    st.slideshow = true;
    st.dialAvailable = true;
    return st;
}

static void testOrder()
{
    const Slice pie = tablePie(everythingPossible());
    // Rule 5.5: clockwise from the top.
    CHECK((labels(pie) == std::vector<std::string>{"Widgets", "Edit widgets", "Paste", "New", "Screens", "Desktops", "Settings", "Wallpaper"}));
    // No slice shows placeholder text (live walk LW-33): the freed slot is a gap.
    for (const Slice &s : pie.items) {
        CHECK(s.label.empty() == s.gap && (s.label.empty() || s.label[0] != '('));
    }
    CHECK((ids(pie) == std::vector<std::string>{"widgets", "edit-widgets", "paste", "new", "screens", "desktops", "settings", "wallpaper"}));
    // Paste keeps its anchored slot on the right: item 2 of 8 points to 3 o'clock.
    CHECK(pie.items.size() == 8 && pie.items[2].id == "paste");

    const Slice *wallpaper = child(pie, "wallpaper");
    CHECK(wallpaper && (labels(*wallpaper) == std::vector<std::string>{"Next", "Choose…", "Dial", "Slideshow"}));
    const Slice *screens = child(pie, "screens");
    CHECK(screens && (labels(*screens) == std::vector<std::string>{"Mirror", "Extend", "Arrange", "Only this"}));
    const Slice *desktops = child(pie, "desktops");
    CHECK(desktops && (labels(*desktops) == std::vector<std::string>{"Desktop 1", "Desktop 2", "Desktop 3", "New"}));
    CHECK(desktops && desktops->items[1].description.empty()); // the preview's amber outline marks it (rule 5.8)
    CHECK(desktops && desktops->items[1].actionArgs.at("desktop") == "d2");
    const Slice *newMenu = child(pie, "new");
    CHECK(newMenu && (labels(*newMenu) == std::vector<std::string>{"Folder", "File"}));

    // The hub names the virtual desktop and the screen, each only when
    // there is more than one (rule 5.5, artbook ed. 5.12).
    CHECK(pie.label == "The Table");
    CHECK(pie.description == "Desktop 2 · Screen 1");
    {
        TableState one = everythingPossible();
        one.screenCount = 1;
        CHECK(tablePie(one).description == "Desktop 2");
        one.desktops = {{"d2", "Desktop 2"}};
        one.screenCount = 3;
        CHECK(tablePie(one).description == "Screen 1");
    }

    // Leaves carry the host's action types; submenus carry none.
    // Widgets, a category (maintainer decision, 2026-11-30): Add widget…
    // in line with it (the first of three: 0°, so a straight stroke reaches
    // it), Manage widgets and Remove at 120° and 240°, none facing back.
    const Slice *widgets = child(pie, "widgets");
    CHECK(widgets && widgets->enabled && (ids(*widgets) == std::vector<std::string>{"add-widget", "manage", "remove"}));
    CHECK(widgets && (labels(*widgets) == std::vector<std::string>{"Add widget…", "Manage widgets", "Remove"}));
    CHECK(widgets && widgets->items[0].actionType == std::string(actions::AddWidget));
    CHECK(widgets && widgets->items[1].actionType == std::string(actions::ToggleOverlay) && widgets->items[1].enabled);
    // Remove: the Table's widgets, each pulled past the rim to run.
    const Slice *remove = widgets ? child(*widgets, "remove") : nullptr;
    CHECK(remove && (ids(*remove) == std::vector<std::string>{"widget:7", "widget:9"}));
    CHECK(remove && (labels(*remove) == std::vector<std::string>{"Clock", "Notes"}));
    CHECK(remove && remove->items[0].pull && remove->items[0].enabled && remove->items[0].actionType == std::string(actions::RemoveTableWidget));
    CHECK(remove && remove->items[1].actionArgs.at("widget") == "9");
    CHECK(tablePieDocument(everythingPossible()).find("\"id\":\"widget:7\",\"label\":\"Clock\",\"control\":{\"type\":\"pull\"}") != std::string::npos);
    // The freed 1:30 slot: an empty gap.
    CHECK(child(pie, "edit-widgets") && child(pie, "edit-widgets")->enabled && child(pie, "edit-widgets")->actionType == std::string(actions::EditWidgets));
    CHECK(child(pie, "settings")->actionType == std::string(actions::Settings));
    CHECK(wallpaper && wallpaper->actionType.empty());

    // The icon set's glyphs (artbook edition 5.17, p. 18; plate dk-pie, p. 120).
    std::vector<std::string> icons;
    for (const Slice &s : pie.items) {
        icons.push_back(s.icon);
    }
    CHECK((icons == std::vector<std::string>{"tt-addwidget", "tt-resize", "tt-paste", "tt-new", "tt-desktop", "tt-nextdesk", "tt-settings", "tt-picture"}));
    std::vector<std::string> screenIcons;
    for (const Slice &s : screens->items) {
        screenIcons.push_back(s.icon);
    }
    CHECK((screenIcons == std::vector<std::string>{"tt-mirror", "tt-extend", "tt-arrange", "tt-onlythis"}));
    CHECK(widgets && widgets->items[0].icon == "tt-addwidget" && widgets->items[1].icon.empty() && widgets->items[2].icon == "tt-delete");
}

static void testDimmingKeepsSlots()
{
    TableState st; // nothing possible, widgets locked
    st.widgetsLocked = true;
    st.desktops = {{"d1", "Desktop 1"}};
    st.currentDesktop = "d1";
    const Slice pie = tablePie(st);
    // Same eight slots in the same order (rules 2.28, 2.30): nothing closes up.
    CHECK((ids(pie) == std::vector<std::string>{"widgets", "edit-widgets", "paste", "new", "screens", "desktops", "settings", "wallpaper"}));
    // Locked, with no overlay: nothing in Widgets can run, so it dims whole;
    // with no widgets, Remove stays in its place, dimmed.
    CHECK(!child(pie, "widgets")->enabled);
    CHECK(child(pie, "widgets")->items.size() == 3 && !child(pie, "widgets")->items[2].enabled && child(pie, "widgets")->items[2].items.empty());
    CHECK(!child(pie, "edit-widgets")->enabled); // locked widgets: no edit mode
    CHECK(!child(pie, "paste")->enabled);
    CHECK(!child(pie, "new")->enabled); // nothing to create: New dims whole
    CHECK(child(pie, "settings")->enabled);
    // Paste lands files in ~/Desktop, as New does: locked widgets dim neither.
    {
        TableState locked = st;
        locked.canPaste = true;
        locked.canCreateFiles = true;
        const Slice p = tablePie(locked);
        CHECK(child(p, "paste")->enabled && child(p, "new")->enabled);
    }
    const Slice *wallpaper = child(pie, "wallpaper");
    CHECK(wallpaper && wallpaper->items.size() == 4 && !wallpaper->items[0].enabled && wallpaper->items[1].enabled && !wallpaper->items[2].enabled);
    const Slice *desktops = child(pie, "desktops");
    CHECK(desktops && desktops->items.size() == 2 && !desktops->items[1].enabled);
    CHECK(pie.description.empty()); // one desktop, one screen: neither is named (rule 5.5)
}

static void testDocument()
{
    TableState st = everythingPossible();
    st.screenName = "Odd \"name\"\\\n";
    const std::string doc = tablePieDocument(st);
    CHECK(doc.rfind("{\"format\":\"org.ticktock.menu\",\"version\":2,\"menu\":{\"id\":\"table\"", 0) == 0);
    CHECK(doc.find("Odd \\\"name\\\"\\\\\\n") != std::string::npos);
    CHECK(doc.find("\"enabled\":false") == std::string::npos); // everything possible: nothing dimmed
    CHECK(doc.find("{\"id\":\"edit-widgets\",\"label\":\"Edit widgets\"") != std::string::npos);

#ifdef TICKTOCK_WITH_PIEENGINE
    namespace pe = ticktock::pieengine;
    // A stored "table@fan" is the order of the Table pie opened as an edge fan.
    {
        const std::string rc = "table-pie-test-ticktockrc";
        std::ofstream(rc) << "[Layouts]\ntable@fan=item:wallpaper,item:settings,item:widgets\n";
        const pe::MenuReadResult stored = pe::readMenu(withFormLayouts(doc, "table", rc));
        CHECK(stored.menu.has_value());
        if (stored.menu) {
            pe::PieStateMachine pie;
            pie.summon(*stored.menu, {960, 1075}, {0, 0, 1920, 1080}, pe::Mode::NodeChain, false, false);
            const pe::PieGeometry g = pie.levels().back().geometry;
            CHECK(g.form == pe::PieForm::EdgeFan);
            const char *order[] = {"wallpaper", "settings", "widgets"};
            for (int k = 0; k < 3; ++k) {
                const double a = (g.spanStart + g.span / 3 * (k + 0.5)) * 3.14159265358979323846 / 180;
                pie.pointerMoved({g.center.x + (g.radius - 5) * std::sin(a), g.center.y - (g.radius - 5) * std::cos(a)});
                CHECK(pie.aimed() && stored.menu->root.items[*pie.aimed()].id == order[k]);
            }
        }
        std::remove(rc.c_str());
    }
    const pe::MenuReadResult read = pe::readMenu(doc);
    for (const auto &e : read.errors) {
        std::fprintf(stderr, "engine refused the Table pie: %s\n", e.c_str());
    }
    for (const auto &w : read.warnings) {
        std::fprintf(stderr, "engine warned: %s\n", w.c_str());
    }
    CHECK(read.menu.has_value());
    CHECK(read.warnings.empty());
    if (read.menu) {
        CHECK(pe::validate(*read.menu).empty());
        CHECK(read.menu->root.items.size() == 8);
        CHECK(read.menu->root.items[2].id == "paste");
        // Laid out by the engine in the middle of a screen: Widgets at
        // 12 o'clock and Paste at 3 o'clock (rule 5.5, rule 2.31).
        const pe::PieGeometry g = pe::layoutLevel(read.menu->root.items.size(), {}, {960, 540}, {0, 0, 1920, 1080}, 1.0, 0, 0, pe::Metrics{});
        CHECK(g.form == pe::PieForm::Full);
        CHECK(g.slices.size() == 8);
        if (g.slices.size() == 8) {
            CHECK(std::fabs(g.slices[0].center - 0) < 0.01 || std::fabs(g.slices[0].center - 360) < 0.01);
            CHECK(std::fabs(g.slices[2].center - 90) < 0.01);
            CHECK(std::fabs(g.slices[7].center - 315) < 0.01);
        }
    }
    // A locked Table: dimmed items go through the reader as disabled.
    TableState locked;
    locked.widgetsLocked = true;
    const pe::MenuReadResult lockedRead = pe::readMenu(tablePieDocument(locked));
    CHECK(lockedRead.menu.has_value());
    if (lockedRead.menu) {
        CHECK(!lockedRead.menu->root.items[0].enabled);
        CHECK(lockedRead.menu->root.items[6].enabled);
    }
    std::printf("validated with the pie engine's reader and layout\n");
#endif
}

static void testWidgetPie()
{
    WidgetState st;
    st.id = "42";
    st.name = "Weather";
    st.actions = {{"Refresh", "view-refresh", true}, {"Details", "", false}};
    const Slice pie = widgetPie(st);
    // Rule 2.39 / atlas p. 74: clockwise from the top; Remove at 6 o'clock.
    CHECK((labels(pie) == std::vector<std::string>{"Configure…", "Resize", "Lock in place", "Other screen", "Remove", "Add widget", "Widget actions", "Overlay only"}));
    CHECK(pie.items.size() == 8 && pie.items[4].id == "remove");
    CHECK(pie.label == "Weather");
    CHECK(child(pie, "remove")->actionArgs.at("widget") == "42");
    CHECK(child(pie, "lock")->flip && !child(pie, "lock")->checked);
    CHECK(child(pie, "lock")->actionArgs.at("widget") == "42");
    CHECK(child(pie, "overlay-only")->flip && !child(pie, "overlay-only")->checked);
    CHECK(!child(pie, "remove")->flip && child(pie, "remove")->pull);
    CHECK(widgetPieDocument(st).find("\"id\":\"remove\",\"label\":\"Remove\",\"icon\":\"tt-delete\",\"control\":{\"type\":\"pull\"}") != std::string::npos);
    CHECK(!child(pie, "other-screen")->enabled);
    const Slice *own = child(pie, "widget-actions");
    CHECK(own && own->items.size() == 2 && own->items[0].label == "Refresh" && own->items[0].actionArgs.at("action") == "Refresh");
    CHECK(own && own->items[0].id == "action:refresh" && own->items[1].id == "action:details");
    // Stable keys: the action's name where it has one, else its label;
    // repeats are numbered, so a key never depends on the list's order.
    {
        WidgetState named;
        named.actions = {{"Open Calendar", "", true, "open_calendar"}, {"Save", "", true, ""}, {"Save", "", true, ""}};
        const Slice p = widgetPie(named);
        const Slice *acts = child(p, "widget-actions");
        CHECK(acts && acts->items[0].id == "action:open-calendar" && acts->items[0].actionArgs.at("action") == "open_calendar");
        CHECK(acts && acts->items[1].actionArgs.at("action") == "Save" && acts->items[2].actionArgs.at("action") == "Save#2");
        CHECK(acts && acts->items[1].id != acts->items[2].id);
    }
    CHECK(own && !own->items[1].enabled);

    // Locked in place: Resize dims, Lock flips back; nothing moves.
    st.locked = true;
    st.overlayOnly = true;
    st.actions.clear();
    const Slice locked = widgetPie(st);
    CHECK((ids(locked) == ids(pie)));
    CHECK(!child(locked, "resize")->enabled);
    CHECK(child(locked, "lock")->checked && child(locked, "overlay-only")->checked);
    const std::string lockedDoc = widgetPieDocument(st);
    CHECK(lockedDoc.find("\"id\":\"lock\",\"label\":\"Lock in place\",\"icon\":\"tt-lock\",\"checked\":true,\"control\":{\"type\":\"flip\"}") != std::string::npos);
    CHECK(!child(locked, "widget-actions")->enabled && child(locked, "widget-actions")->items.empty());

    // A locked Table: only Configure… and Widget actions can run.
    WidgetState frozen;
    frozen.widgetsLocked = true;
    const Slice f = widgetPie(frozen);
    CHECK(f.label == "Widget");
    CHECK(child(f, "configure")->enabled && !child(f, "remove")->enabled && !child(f, "add-widget")->enabled && !child(f, "lock")->enabled);

#ifdef TICKTOCK_WITH_PIEENGINE
    namespace pe = ticktock::pieengine;
    const pe::MenuReadResult read = pe::readMenu(widgetPieDocument(st));
    for (const auto &e : read.errors) {
        std::fprintf(stderr, "engine refused the widget pie: %s\n", e.c_str());
    }
    CHECK(read.menu.has_value() && read.warnings.empty());
    if (read.menu) {
        CHECK(read.menu->root.items[2].isFlip() && read.menu->root.items[2].checked);
        CHECK(read.menu->root.items[7].isFlip() && read.menu->root.items[7].checked);
        CHECK(!read.menu->root.items[4].isFlip());
        CHECK(read.menu->root.items[4].control.type == pe::ControlType::Pull);
    }
#endif
}

// A widget's separators and actions with no text (Plasma's contextual
// actions have both) are left out; one bad item never refuses the pie.
static void testBadOwnActions()
{
    WidgetState st;
    st.id = "7";
    st.actions = {{"", "", true, ""}, {"   ", "edit-delete", true, ""}, {"Ping", "view-refresh", true, ""}};
    CHECK((ownActionKeys(st.actions) == std::vector<std::string>{"", "", "Ping"}));
    const Slice pie = widgetPie(st);
    const Slice *own = child(pie, "widget-actions");
    CHECK(own && own->items.size() == 1 && own->items[0].id == "action:ping" && own->items[0].actionArgs.at("action") == "Ping");
    CHECK(widgetPieDocument(st).find("\"label\":\"\"") == std::string::npos);

    // Only blank ones: Widget actions stays in its place, dimmed.
    st.actions = {{"", "", true, ""}, {"", "", true, "sep"}};
    const Slice none = widgetPie(st);
    CHECK(none.items.size() == 8 && !child(none, "widget-actions")->enabled && child(none, "widget-actions")->items.empty());

    // sanitizeMenu, for any menu: a blank label is dropped, a taken id renamed,
    // a submenu left empty dimmed in its place.
    Slice root;
    root.id = "r";
    root.label = "Root";
    Slice a;
    a.id = "a";
    a.label = "A";
    a.actionType = "x";
    Slice blankItem = a;
    blankItem.id = "b";
    blankItem.label = " ";
    Slice sub;
    sub.id = "sub";
    sub.label = "Sub";
    sub.items = {blankItem};
    root.items = {a, a, blankItem, sub};
    const std::vector<std::string> changes = sanitizeMenu(root);
    CHECK((ids(root) == std::vector<std::string>{"a", "a-2", "sub"}));
    CHECK(root.items[2].items.empty() && !root.items[2].enabled && !root.items[2].actionType.empty());
    CHECK(changes.size() == 4);

#ifdef TICKTOCK_WITH_PIEENGINE
    namespace pe = ticktock::pieengine;
    st.actions = {{"", "", true, ""}, {"Ping", "", true, ""}, {"ping", "", true, ""}};
    const pe::MenuReadResult read = pe::readMenu(widgetPieDocument(st));
    for (const auto &e : read.errors) {
        std::fprintf(stderr, "engine refused the widget pie with blank actions: %s\n", e.c_str());
    }
    CHECK(read.menu.has_value());
    const pe::MenuReadResult readRoot = pe::readMenu(toMenuDocument(root));
    for (const auto &e : readRoot.errors) {
        std::fprintf(stderr, "engine refused a sanitized menu: %s\n", e.c_str());
    }
    CHECK(readRoot.menu.has_value());
#endif
}

// System Settings' arrangement (tick-tock-themes docs/pie-layouts.md).
static void testLayout()
{
    TableState state = everythingPossible();
    const std::vector<std::string> normal = ids(tablePie(state));
    state.layout = {"item:settings", "empty", "item:paste", "item:paste", "item:nothing", "app:org.kde.dolphin"};
    const Slice arranged = tablePie(state);
    if (ids(arranged) != std::vector<std::string>{"settings", "gap-1", "paste"} || arranged.items[1].enabled) {
        std::fprintf(stderr, "FAIL: a stored layout is not applied\n");
        ++failures;
    }
    // Without the fixed slice, or with no slice at all: the default.
    for (const std::vector<std::string> &bad : {std::vector<std::string>{"item:paste"}, std::vector<std::string>{"empty"}}) {
        state.layout = bad;
        if (ids(tablePie(state)) != normal) {
            std::fprintf(stderr, "FAIL: a layout without its fixed slice did not give the default\n");
            ++failures;
        }
    }
    WidgetState widget;
    widget.layout = {"item:remove", "item:resize"};
    if (ids(widgetPie(widget)) != std::vector<std::string>{"remove", "resize"}) {
        std::fprintf(stderr, "FAIL: the widget pie's layout is not applied\n");
        ++failures;
    }
}

// On Plasma's own desktop (the screen's layout set to Plasma's Desktop or
// Folder View): the same eight slots; what only the Table has is dimmed and
// says why; Settings opens the desktop's settings and Plasma's own menu.
static void testPlasmaDesktop()
{
    TableState st = everythingPossible();
    st.plasmaDesktop = true;
    const Slice pie = tablePie(st);
    CHECK((ids(pie) == std::vector<std::string>{"widgets", "edit-widgets", "paste", "new", "screens", "desktops", "settings", "wallpaper"}));
    const Slice *widgets = child(pie, "widgets");
    CHECK(widgets && widgets->enabled);
    const Slice *manage = widgets ? child(*widgets, "manage") : nullptr;
    CHECK(manage && !manage->enabled && manage->description == OnlyOnTheTable);
    CHECK(child(*widgets, "add-widget")->enabled && child(*widgets, "remove")->enabled);
    CHECK(child(pie, "paste")->enabled && child(pie, "new")->enabled && child(pie, "edit-widgets")->enabled);
    const Slice *settings = child(pie, "settings");
    CHECK(settings && (ids(*settings) == std::vector<std::string>{"desktop-settings", "plasma-menu"}));
    CHECK(settings && settings->items[0].actionType == std::string(actions::Settings) && settings->items[0].enabled);
    CHECK(settings && settings->items[1].actionType == std::string(actions::PlasmaMenu) && settings->items[1].enabled);
    // On the Table nothing changes: Settings is one slice, Manage widgets has no reason.
    st.plasmaDesktop = false;
    const Slice table = tablePie(st);
    CHECK(child(table, "settings")->items.empty() && child(table, "settings")->actionType == std::string(actions::Settings));
    CHECK(child(*child(table, "widgets"), "manage")->enabled && child(*child(table, "widgets"), "manage")->description.empty());
    // The document keeps the reason, for the engine's dim record.
    st.plasmaDesktop = true;
    CHECK(tablePieDocument(st).find("\"description\":\"Only on the Table\"") != std::string::npos);
    // A layout from System Settings still finds Settings, the fixed slice.
    st.layout = {"item:settings", "item:widgets"};
    CHECK((ids(tablePie(st)) == std::vector<std::string>{"settings", "widgets"}));

    WidgetState w;
    w.id = "5";
    w.name = "Notes";
    w.locked = true;
    w.plasmaDesktop = true;
    w.otherScreens = {"Screen 2"};
    const Slice wp = widgetPie(w);
    CHECK(wp.items.size() == 8);
    CHECK(!child(wp, "lock")->enabled && child(wp, "lock")->description == OnlyOnTheTable);
    CHECK(!child(wp, "overlay-only")->enabled && child(wp, "overlay-only")->description == OnlyOnTheTable);
    // A lock kept from the Table does not hold here: Resize stays.
    CHECK(child(wp, "resize")->enabled && child(wp, "configure")->enabled && child(wp, "other-screen")->enabled);
    CHECK(child(wp, "other-screen")->icon == "tt-otherscreen"); // as in the window pie
    CHECK(child(wp, "remove")->enabled && child(wp, "remove")->pull);
}

int main()
{
    testPlasmaDesktop();
    testLayout();
    testBadOwnActions();
    testOrder();
    testDimmingKeepsSlots();
    testDocument();
    testWidgetPie();
    if (failures) {
        std::fprintf(stderr, "%d check(s) failed\n", failures);
        return 1;
    }
    std::printf("Table pie: all checks passed\n");
    return 0;
}

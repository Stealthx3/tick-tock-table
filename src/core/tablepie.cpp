// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "tablepie.h"

#include <algorithm>
#include <cctype>
#include <cstdio>
#include <utility>

namespace ticktock::table
{
namespace
{

Slice leaf(std::string id, std::string label, const char *type, std::map<std::string, std::string> args = {}, bool enabled = true)
{
    Slice s;
    s.id = std::move(id);
    s.label = std::move(label);
    s.actionType = type;
    s.actionArgs = std::move(args);
    s.enabled = enabled;
    return s;
}

Slice gapSlot(std::string id)
{
    Slice s;
    s.id = std::move(id);
    s.gap = true;
    s.enabled = false;
    return s;
}

Slice submenu(std::string id, std::string label, std::vector<Slice> items)
{
    Slice s;
    s.id = std::move(id);
    s.label = std::move(label);
    s.items = std::move(items);
    return s;
}

void appendEscaped(std::string &out, const std::string &text)
{
    out += '"';
    for (const unsigned char c : text) {
        switch (c) {
        case '"':
            out += "\\\"";
            break;
        case '\\':
            out += "\\\\";
            break;
        case '\n':
            out += "\\n";
            break;
        case '\r':
            out += "\\r";
            break;
        case '\t':
            out += "\\t";
            break;
        default:
            if (c < 0x20) {
                char buffer[8];
                std::snprintf(buffer, sizeof buffer, "\\u%04x", c);
                out += buffer;
            } else {
                out += char(c); // UTF-8 passes through unchanged.
            }
        }
    }
    out += '"';
}

void appendItem(std::string &out, const Slice &s)
{
    out += "{\"id\":";
    appendEscaped(out, s.id);
    if (s.gap) {
        out += ",\"gap\":true}";
        return;
    }
    out += ",\"label\":";
    appendEscaped(out, s.label);
    if (!s.icon.empty()) {
        out += ",\"icon\":";
        appendEscaped(out, s.icon);
    }
    if (!s.description.empty()) {
        out += ",\"description\":";
        appendEscaped(out, s.description);
    }
    if (!s.enabled) {
        out += ",\"enabled\":false";
    }
    if (s.flip) {
        out += s.checked ? ",\"checked\":true" : ",\"checked\":false";
        out += ",\"control\":{\"type\":\"flip\"}";
    }
    if (s.pull) {
        out += ",\"control\":{\"type\":\"pull\"}";
    }
    if (s.items.empty() && !s.actionType.empty()) {
        out += ",\"action\":{\"type\":";
        appendEscaped(out, s.actionType);
        out += ",\"args\":{";
        bool first = true;
        for (const auto &[key, value] : s.actionArgs) {
            if (!first) {
                out += ',';
            }
            first = false;
            appendEscaped(out, key);
            out += ':';
            appendEscaped(out, value);
        }
        out += "}}";
    }
    if (!s.items.empty()) {
        out += ",\"items\":[";
        for (std::size_t i = 0; i < s.items.size(); ++i) {
            if (i > 0) {
                out += ',';
            }
            appendItem(out, s.items[i]);
        }
        out += ']';
    }
    out += '}';
}

} // namespace

void applyLayout(Slice &root, const std::vector<std::string> &layout, const std::string &fixed)
{
    std::vector<Slice> out;
    std::vector<std::string> used;
    bool hasFixed = fixed.empty();
    int gaps = 0;
    for (const std::string &entry : layout) {
        if (out.size() == 8) {
            break;
        }
        if (entry == "empty") {
            out.push_back(gapSlot("gap-" + std::to_string(++gaps)));
            continue;
        }
        if (entry.rfind("item:", 0) != 0) {
            continue;
        }
        const std::string id = entry.substr(5);
        const auto it = std::find_if(root.items.begin(), root.items.end(), [&id](const Slice &s) {
            return s.id == id;
        });
        if (it == root.items.end() || std::find(used.begin(), used.end(), id) != used.end()) {
            continue;
        }
        used.push_back(id);
        hasFixed = hasFixed || id == fixed;
        out.push_back(*it);
    }
    if (!used.empty() && hasFixed) {
        root.items = std::move(out);
    }
}

Slice tablePie(const TableState &state)
{
    std::string desktopName;
    for (const auto &d : state.desktops) {
        if (d.id == state.currentDesktop) {
            desktopName = d.name;
        }
    }

    Slice root;
    root.id = "table";
    // Rule 5.5 (artbook ed. 5.12): "The Table", second line "Desktop 2 ·
    // Screen 1": the desktop by its Plasma name, the screen by its number,
    // each part only when there is more than one.
    root.label = "The Table";
    std::vector<std::string> parts;
    if (state.desktops.size() > 1 && !desktopName.empty()) {
        parts.push_back(desktopName);
    }
    if (state.screenCount > 1 && !state.screenName.empty()) {
        parts.push_back(state.screenName);
    }
    for (std::size_t i = 0; i < parts.size(); ++i) {
        root.description += (i ? " · " : "") + parts[i];
    }

    const bool unlocked = !state.widgetsLocked;

    // New: Folder and File (rule 5.5, artbook ed. 5.12), created at once in
    // the Table card with the name ready to edit.
    Slice newMenu = submenu("new",
                            "New",
                            {
                                leaf("folder", "Folder", actions::New, {{"kind", "folder"}}, state.canCreateFiles),
                                leaf("file", "File", actions::New, {{"kind", "file"}}, state.canCreateFiles),
                            });
    // Dimmed as a whole when neither can be made (rules 2.28, 2.30).
    newMenu.enabled = state.canCreateFiles;

    Slice screens = submenu("screens",
                            "Screens",
                            {
                                leaf("mirror", "Mirror", actions::Screens, {{"mode", "mirror"}}, state.canChangeScreens),
                                leaf("extend", "Extend", actions::Screens, {{"mode", "extend"}}, state.canChangeScreens),
                                leaf("arrange", "Arrange", actions::Screens, {{"mode", "arrange"}}, state.canArrangeScreens),
                                leaf("only-this", "Only this", actions::Screens, {{"mode", "only-this"}}, state.canChangeScreens),
                            });
    // The icon set's glyphs for them (artbook edition 5.17, p. 18, "The Table
    // and widgets"; tick-tock-themes docs/icons.md).
    for (auto &item : screens.items) {
        item.icon = "tt-" + (item.id == "only-this" ? std::string("onlythis") : item.id);
    }
    for (auto &item : screens.items) {
        if (!state.screenMode.empty() && item.actionArgs.at("mode") == state.screenMode) {
            item.description = "Current"; // PLACEHOLDER wording, as for the current desktop.
        }
    }

    // Every virtual desktop plus New (rules 5.5, 5.8). Past eight the engine
    // shows a list until the A to Z reel exists (rule 2.21, the engine's job).
    std::vector<Slice> desktopItems;
    for (const auto &d : state.desktops) {
        Slice s = leaf("desktop:" + d.id, d.name, actions::ActivateDesktop, {{"desktop", d.id}});
        // The current desktop is marked by an outline on its preview,
        // with no "Current" label (rule 5.8, artbook ed. 5.12).
        desktopItems.push_back(std::move(s));
    }
    desktopItems.push_back(leaf("new-desktop", "New", actions::NewDesktop, {}, state.canCreateDesktop));
    Slice desktops = submenu("desktops", "Desktops", std::move(desktopItems));

    Slice wallpaper = submenu("wallpaper",
                              "Wallpaper",
                              {
                                  leaf("next", "Next", actions::Wallpaper, {{"do", "next"}}, state.slideshow),
                                  leaf("choose", "Choose…", actions::Wallpaper, {{"do", "choose"}}),
                                  leaf("dial", "Dial", actions::Wallpaper, {{"do", "dial"}}, state.dialAvailable),
                                  leaf("slideshow", "Slideshow", actions::Wallpaper, {{"do", "slideshow"}}),
                              });

    // Widgets, a category (maintainer decision, 2026-11-30): Add widget…,
    // the default, sits in line with the category (0°), so a straight stroke
    // through Widgets reaches it; Manage widgets (the overlay) and Remove ▸
    // at 120° and 240°, so nothing sits in the slot facing back (180°).
    // PLACEHOLDER layout until the artbook draws it.
    std::vector<Slice> removeItems;
    for (const auto &w : state.widgets) {
        Slice s = leaf("widget:" + w.id, w.name.empty() ? "Widget" : w.name, actions::RemoveTableWidget, {{"widget", w.id}}, unlocked);
        s.pull = true; // removed only when pulled past the rim, as on the widget pie (rule 2.14)
        removeItems.push_back(std::move(s));
    }
    Slice remove = removeItems.empty() ? leaf("remove", "Remove", actions::RemoveTableWidget, {}, false) : submenu("remove", "Remove", std::move(removeItems));
    Slice widgets = submenu("widgets",
                            "Widgets",
                            {
                                leaf("add-widget", "Add widget…", actions::AddWidget, {}, unlocked),
                                leaf("manage", "Manage widgets", actions::ToggleOverlay, {}, state.overlayAvailable),
                                std::move(remove),
                            });
    if (state.plasmaDesktop) {
        // The widget overlay is the Table's: it lifts the Table's widgets.
        Slice &manage = widgets.items[1];
        manage.enabled = false;
        manage.description = OnlyOnTheTable;
    }
    // Add widget and Remove are the icon set's (edition 5.17, p. 18); Manage
    // widgets has no glyph there and keeps its label (rule 1.14).
    widgets.items[0].icon = "tt-addwidget";
    widgets.items[2].icon = "tt-delete";
    // Dimmed as a whole when nothing inside can run (rules 2.28, 2.30).
    widgets.enabled = std::any_of(widgets.items.begin(), widgets.items.end(), [](const Slice &i) {
        return i.enabled;
    });

    // Settings opens the Table's settings (Plasma's dialog for the desktop,
    // where its layout is chosen). On Plasma's own desktop it is a category
    // (PLACEHOLDER placement, by the session that built it, 2026-12-17):
    // Desktop settings… (the default, in line) and Plasma's menu, so what
    // Plasma's own right-click menu offers stays reachable.
    Slice settings = leaf("settings", "Settings", actions::Settings);
    if (state.plasmaDesktop) {
        settings = submenu("settings",
                           "Settings",
                           {
                               leaf("desktop-settings", "Desktop settings…", actions::Settings),
                               leaf("plasma-menu", "Plasma's menu", actions::PlasmaMenu),
                           });
    }

    root.items = {
        std::move(widgets),
        // Slot 2, freed by the Widgets category (maintainer decision,
        // 2026-11-30), holds Edit widgets (maintainer decision, 2026-12-08):
        // Plasma's edit mode, for moving and changing the widgets.
        leaf("edit-widgets", "Edit widgets", actions::EditWidgets, {}, unlocked),
        // Files land in ~/Desktop, as New's do: locked widgets do not stop
        // either (the card is then not added).
        leaf("paste", "Paste", actions::Paste, {}, state.canPaste),
        std::move(newMenu),
        std::move(screens),
        std::move(desktops),
        std::move(settings),
        std::move(wallpaper),
    };

    // The artbook's icons, from tick-tock-themes (its docs/icons.md), as plate
    // dk-pie draws them (edition 5.17, p. 120: Paste's clipboard, New's plus).
    // Submenu items without a glyph in the icon set use their labels (rule 1.14).
    const char *icons[] = {"tt-addwidget", "tt-resize", "tt-paste", "tt-new", "tt-desktop", "tt-nextdesk", "tt-settings", "tt-picture"};
    for (std::size_t i = 0; i < root.items.size(); ++i) {
        root.items[i].icon = icons[i];
    }
    applyLayout(root, state.layout, "settings");
    return root;
}

bool ownActionShown(const WidgetOwnAction &action)
{
    for (const unsigned char c : action.label) {
        if (!std::isspace(c)) {
            return true;
        }
    }
    return false;
}

std::vector<std::string> ownActionKeys(const std::vector<WidgetOwnAction> &actions)
{
    std::vector<std::string> keys;
    std::map<std::string, int> seen;
    for (const auto &a : actions) {
        if (!ownActionShown(a)) {
            keys.emplace_back();
            continue;
        }
        std::string key = a.name.empty() ? a.label : a.name;
        const int n = ++seen[key];
        if (n > 1) {
            key += "#" + std::to_string(n);
        }
        keys.push_back(std::move(key));
    }
    return keys;
}

namespace
{
/// A key as an item id: lower case letters, digits and dashes.
std::string slug(const std::string &key)
{
    std::string out;
    for (const unsigned char c : key) {
        if (std::isalnum(c)) {
            out += char(std::tolower(c));
        } else if (c >= 0x80) {
            out += char(c); // UTF-8 passes through
        } else if (!out.empty() && out.back() != '-') {
            out += '-';
        }
    }
    while (!out.empty() && out.back() == '-') {
        out.pop_back();
    }
    return out.empty() ? "action" : out;
}
} // namespace

Slice widgetPie(const WidgetState &state)
{
    Slice root;
    root.id = "widget";
    root.label = state.name.empty() ? "Widget" : state.name;

    const bool movable = !state.widgetsLocked;
    const std::map<std::string, std::string> w{{"widget", state.id}};
    auto with = [&w](std::map<std::string, std::string> more) {
        more.insert(w.begin(), w.end());
        return more;
    };

    // Lock in place and Overlay only are flip slices (atlas p. 74; shell
    // settings list, "Per widget"): switches that show their state. The pie
    // reports each flip with the new state; the action names the widget.
    auto flip = [&](std::string id, std::string label, const char *type, bool on) {
        Slice s = leaf(std::move(id), std::move(label), type, w, movable);
        s.flip = true;
        s.checked = on;
        return s;
    };
    Slice lock = flip("lock", "Lock in place", actions::LockWidget, state.locked);
    Slice overlayOnly = flip("overlay-only", "Overlay only", actions::OverlayOnly, state.overlayOnly);
    if (state.plasmaDesktop) {
        // Both flips are kept in the Table's own settings and only the
        // Table's layout follows them.
        for (Slice *s : {&lock, &overlayOnly}) {
            s->enabled = false;
            s->description = OnlyOnTheTable;
        }
    }

    // Widget actions: the widget's own actions, in its order. With none, the
    // slice stays in place, dimmed (rules 2.28, 2.30).
    // Separators and actions with no label are not shown.
    Slice own;
    std::vector<Slice> ownItems;
    // Ids stable per applet (maintainer decision, open point 15): from the
    // action's name or label, not its place in the list.
    const std::vector<std::string> keys = ownActionKeys(state.actions);
    for (std::size_t i = 0; i < state.actions.size(); ++i) {
        const auto &a = state.actions[i];
        if (!ownActionShown(a)) {
            continue;
        }
        Slice s = leaf("action:" + slug(keys[i]), a.label, actions::WidgetAction, with({{"action", keys[i]}}), a.enabled);
        s.icon = a.icon;
        ownItems.push_back(std::move(s));
    }
    if (ownItems.empty()) {
        own = leaf("widget-actions", "Widget actions", actions::WidgetAction, w, false);
    } else {
        own = submenu("widget-actions", "Widget actions", std::move(ownItems));
    }

    // Other screen (atlas p. 74: "Moves it to another screen"). INTERPRETATION:
    // with one other screen the slice moves it there; with more it opens them
    // by name. With none it stays in place, dimmed.
    Slice otherScreen;
    if (state.otherScreens.size() > 1) {
        std::vector<Slice> items;
        for (const auto &name : state.otherScreens) {
            items.push_back(leaf("screen:" + name, name, actions::WidgetToOtherScreen, with({{"screen", name}}), movable));
        }
        otherScreen = submenu("other-screen", "Other screen", std::move(items));
        otherScreen.enabled = movable;
    } else {
        auto args = w;
        if (!state.otherScreens.empty()) {
            args["screen"] = state.otherScreens.front();
        }
        otherScreen = leaf("other-screen", "Other screen", actions::WidgetToOtherScreen, args, movable && !state.otherScreens.empty());
    }

    // Remove is pulled past the rim (atlas p. 74, rule 2.14): a pull slice,
    // which tick-tock-controls' ControlHost follows; a click only aims it.
    Slice remove = leaf("remove", "Remove", actions::RemoveWidget, w, movable);
    remove.pull = true;

    root.items = {
        leaf("configure", "Configure…", actions::ConfigureWidget, w, state.hasSettings),
        leaf("resize", "Resize", actions::ResizeWidget, w, movable && (state.plasmaDesktop || !state.locked)),
        std::move(lock),
        std::move(otherScreen),
        std::move(remove),
        leaf("add-widget", "Add widget", actions::AddWidget, {}, movable),
        std::move(own),
        std::move(overlayOnly),
    };
    // Themes' icons (its docs/icons.md).
    const char *icons[] = {"tt-settings", "tt-resize", "tt-lock", "tt-otherscreen", "tt-delete", "tt-addwidget", "tt-widgetactions", "tt-overlayonly"};
    for (std::size_t i = 0; i < root.items.size(); ++i) {
        root.items[i].icon = icons[i];
    }
    applyLayout(root, state.layout);
    return root;
}

std::string toMenuDocument(const Slice &root)
{
    std::string out = "{\"format\":\"org.ticktock.menu\",\"version\":2,\"menu\":";
    appendItem(out, root);
    out += '}';
    return out;
}

namespace
{
bool blank(const std::string &text)
{
    for (const unsigned char c : text) {
        if (!std::isspace(c)) {
            return false;
        }
    }
    return true;
}

void sanitizeItems(Slice &parent, const std::string &path, std::vector<std::string> &changes)
{
    std::vector<Slice> kept;
    std::map<std::string, int> ids;
    for (Slice &item : parent.items) {
        const std::string where = path + "/" + item.id;
        if (blank(item.label) && !item.gap) {
            changes.push_back("dropped " + where + ": no label");
            continue;
        }
        if (const int n = ++ids[item.id]; n > 1) {
            std::string id;
            int k = n;
            do {
                id = item.id + "-" + std::to_string(k++);
            } while (ids.count(id));
            ids[id] = 1;
            changes.push_back("renamed " + where + " to " + id + ": the id was taken");
            item.id = id;
        }
        if (!item.items.empty()) {
            sanitizeItems(item, path + "/" + item.id, changes);
            if (item.items.empty()) {
                // Kept in its place, dimmed (rules 2.28, 2.30).
                item.enabled = false;
                if (item.actionType.empty()) {
                    item.actionType = "table.none";
                }
                changes.push_back("dimmed " + path + "/" + item.id + ": no items left");
            }
        }
        kept.push_back(std::move(item));
    }
    parent.items = std::move(kept);
}

std::string sanitizedDocument(Slice root, std::vector<std::string> *changes)
{
    std::vector<std::string> made = sanitizeMenu(root);
    if (changes) {
        *changes = std::move(made);
    }
    return toMenuDocument(root);
}
} // namespace

std::vector<std::string> sanitizeMenu(Slice &root)
{
    std::vector<std::string> changes;
    sanitizeItems(root, root.id, changes);
    return changes;
}

std::string tablePieDocument(const TableState &state, std::vector<std::string> *changes)
{
    return sanitizedDocument(tablePie(state), changes);
}

std::string widgetPieDocument(const WidgetState &state, std::vector<std::string> *changes)
{
    return sanitizedDocument(widgetPie(state), changes);
}

} // namespace ticktock::table

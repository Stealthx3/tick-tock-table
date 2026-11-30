// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "tablepie.h"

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
    // INTERPRETATION: the atlas diagram (p. 73) writes "The Table" in the hub,
    // and rule 5.5 says the hub names the screen and the virtual desktop, so
    // the label is the Table and the metadata line names the desktop and the
    // screen. The order and the separator are placeholders.
    root.label = "The Table";
    if (!desktopName.empty() && !state.screenName.empty()) {
        root.description = desktopName + " · " + state.screenName;
    } else {
        root.description = desktopName.empty() ? state.screenName : desktopName;
    }

    const bool unlocked = !state.widgetsLocked;

    // New: "New folder, file or note" (atlas p. 73). The submenu and its
    // order follow that line (interpretation; no plate draws it).
    Slice newMenu = submenu("new",
                            "New",
                            {
                                leaf("folder", "Folder", actions::New, {{"kind", "folder"}}, state.canCreateFiles),
                                leaf("file", "File", actions::New, {{"kind", "file"}}, state.canCreateFiles),
                                leaf("note", "Note", actions::New, {{"kind", "note"}}, state.canCreateNote && unlocked),
                            });

    Slice screens = submenu("screens",
                            "Screens",
                            {
                                leaf("mirror", "Mirror", actions::Screens, {{"mode", "mirror"}}, state.canChangeScreens),
                                leaf("extend", "Extend", actions::Screens, {{"mode", "extend"}}, state.canChangeScreens),
                                leaf("arrange", "Arrange", actions::Screens, {{"mode", "arrange"}}, state.canArrangeScreens),
                                leaf("only-this", "Only this", actions::Screens, {{"mode", "only-this"}}, state.canChangeScreens),
                            });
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
        if (d.id == state.currentDesktop) {
            s.description = "Current"; // PLACEHOLDER wording; the plate shows previews, not text.
        }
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

    root.items = {
        leaf("add-widget", "Add widget", actions::AddWidget, {}, unlocked),
        leaf("widgets", "Widgets", actions::ToggleOverlay, {}, state.overlayAvailable),
        leaf("paste", "Paste", actions::Paste, {}, state.canPaste && unlocked),
        std::move(newMenu),
        std::move(screens),
        std::move(desktops),
        leaf("settings", "Settings", actions::Settings),
        std::move(wallpaper),
    };

    // PLACEHOLDER icons (freedesktop names from Breeze): the default icon set
    // is tick-tock-themes' (artbook section 1.2). Submenu items use their
    // labels (rule 1.14) until it exists.
    const char *icons[] = {"list-add",
                           "view-grid",
                           "edit-paste",
                           "document-new",
                           "video-display",
                           "virtual-desktops",
                           "configure",
                           "preferences-desktop-wallpaper"};
    for (std::size_t i = 0; i < root.items.size(); ++i) {
        root.items[i].icon = icons[i];
    }
    return root;
}

std::vector<std::string> ownActionKeys(const std::vector<WidgetOwnAction> &actions)
{
    std::vector<std::string> keys;
    std::map<std::string, int> seen;
    for (const auto &a : actions) {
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

    // Widget actions: the widget's own actions, in its order. With none, the
    // slice stays in place, dimmed (rules 2.28, 2.30).
    Slice own;
    if (state.actions.empty()) {
        own = leaf("widget-actions", "Widget actions", actions::WidgetAction, w, false);
    } else {
        std::vector<Slice> items;
        // Ids stable per applet (maintainer decision, open point 15): from
        // the action's name or label, not its place in the list.
        const std::vector<std::string> keys = ownActionKeys(state.actions);
        for (std::size_t i = 0; i < state.actions.size(); ++i) {
            const auto &a = state.actions[i];
            Slice s = leaf("action:" + slug(keys[i]), a.label, actions::WidgetAction, with({{"action", keys[i]}}), a.enabled);
            s.icon = a.icon;
            items.push_back(std::move(s));
        }
        own = submenu("widget-actions", "Widget actions", std::move(items));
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
        leaf("resize", "Resize", actions::ResizeWidget, w, movable && !state.locked),
        std::move(lock),
        std::move(otherScreen),
        std::move(remove),
        leaf("add-widget", "Add widget", actions::AddWidget, {}, movable),
        std::move(own),
        std::move(overlayOnly),
    };
    // PLACEHOLDER icons (Breeze), as for the Table pie.
    const char *icons[] = {"configure", "transform-scale", "object-locked", "video-display", "edit-delete", "list-add", "view-more-symbolic", "view-grid"};
    for (std::size_t i = 0; i < root.items.size(); ++i) {
        root.items[i].icon = icons[i];
    }
    return root;
}

std::string toMenuDocument(const Slice &root)
{
    std::string out = "{\"format\":\"org.ticktock.menu\",\"version\":2,\"menu\":";
    appendItem(out, root);
    out += '}';
    return out;
}

std::string tablePieDocument(const TableState &state)
{
    return toMenuDocument(tablePie(state));
}

std::string widgetPieDocument(const WidgetState &state)
{
    return toMenuDocument(widgetPie(state));
}

} // namespace ticktock::table

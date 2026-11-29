// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "tablepie.h"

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

std::string toMenuDocument(const Slice &root)
{
    std::string out = "{\"format\":\"org.ticktock.menu\",\"version\":1,\"menu\":";
    appendItem(out, root);
    out += '}';
    return out;
}

std::string tablePieDocument(const TableState &state)
{
    return toMenuDocument(tablePie(state));
}

} // namespace ticktock::table

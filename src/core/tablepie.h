// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table pie (artbook rule 5.5, atlas p. 73): the context pie of the empty
// Table, as a menu in the menu model of tick-tock-pie-engine
// (docs/menu-model.md there, format version 1). C++ standard library only.
//
// Eight slices, clockwise from the top: Add widget, Widgets, Paste, New,
// Screens, Desktops, Settings and Wallpaper. Paste keeps its anchored slot on
// the right (3 o'clock, rule 2.31). Wallpaper opens Next, Choose…, Dial and
// Slideshow; Screens opens Mirror, Extend, Arrange and Only this; Desktops
// opens every virtual desktop plus New (rules 5.5, 5.8, 5.9). The hub names
// the screen and the virtual desktop.
//
// Slices never move or disappear: what the host cannot do right now stays in
// its slot, dimmed (rules 2.28, 2.30). The host says what it can do in
// TableState; this file never asks Plasma itself.

#pragma once

#include <map>
#include <string>
#include <vector>

namespace ticktock::table
{

/// Action types the Table pie hands to its host (the `action.type` of a leaf).
namespace actions
{
inline constexpr const char *AddWidget = "table.add-widget"; ///< Opens the widget picker.
inline constexpr const char *ToggleOverlay = "table.overlay.toggle"; ///< Opens or closes the widget overlay.
inline constexpr const char *Paste = "table.paste"; ///< Pastes onto the Table.
inline constexpr const char *New = "table.new"; ///< args.kind: folder, file or note.
inline constexpr const char *Screens = "table.screens"; ///< args.mode: mirror, extend, arrange or only-this.
inline constexpr const char *ActivateDesktop = "table.desktop.activate"; ///< args.desktop: the virtual desktop's id.
inline constexpr const char *NewDesktop = "table.desktop.new";
inline constexpr const char *Settings = "table.settings"; ///< The Table's settings.
inline constexpr const char *Wallpaper = "table.wallpaper"; ///< args.do: next, choose, dial or slideshow.
}

struct VirtualDesktop {
    std::string id; ///< Stable id from the window manager.
    std::string name;
};

/// What the host knows and can do when the pie opens.
struct TableState {
    std::string screenName; ///< The screen the pie opens on (rule 5.9).
    std::vector<VirtualDesktop> desktops; ///< In the window manager's order.
    std::string currentDesktop; ///< Id of the current virtual desktop.

    bool widgetsLocked = false; ///< Widgets cannot be added or removed.
    bool overlayAvailable = false; ///< The widget overlay containment exists on this screen.
    bool canPaste = false; ///< Something on the clipboard can land on the Table.
    bool canCreateFiles = false; ///< New folder and New file (they land in the Table card, rule 5.6).
    bool canCreateNote = false; ///< A note widget is installed.
    bool canChangeScreens = false; ///< Mirror, Extend and Only this.
    bool canArrangeScreens = false; ///< Arrange: the display settings.
    bool canCreateDesktop = false;
    bool slideshow = false; ///< The wallpaper is a slideshow, so Next has a next image.
    bool dialAvailable = false; ///< The clock-dial wallpaper (rule 5.4) is installed.
};

/// One item of the menu, in the shape of the menu model's items.
struct Slice {
    std::string id;
    std::string label;
    std::string icon;
    std::string description;
    bool enabled = true;
    std::string actionType;
    std::map<std::string, std::string> actionArgs;
    std::vector<Slice> items;
};

/// The Table pie for this state. The root is the hub.
Slice tablePie(const TableState &state);

/// The same menu as a menu document (org.ticktock.menu, version 1), UTF-8 JSON.
std::string toMenuDocument(const Slice &root);

/// Shorthand: toMenuDocument(tablePie(state)).
std::string tablePieDocument(const TableState &state);

} // namespace ticktock::table

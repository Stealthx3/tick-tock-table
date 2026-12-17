// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table pie (artbook rule 5.5, atlas p. 73): the context pie of the empty
// Table, as a menu in the menu model of tick-tock-pie-engine
// (docs/menu-model.md there, format version 2). C++ standard library only.
//
// Eight slices, clockwise from the top: Widgets, (open), Paste, New, Screens,
// Desktops, Settings and Wallpaper (rule 5.5, with the maintainer's decision
// of 2026-11-30: Add widget and Widgets became the Widgets category, which
// opens Add widget…, Manage widgets and Remove; the freed 1:30 slot is a
// dimmed placeholder until it is decided). Paste keeps its anchored slot on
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
inline constexpr const char *ToggleOverlay = "table.overlay.toggle"; ///< Opens or closes the widget overlay (Widgets ▸ Manage widgets).
inline constexpr const char *EditWidgets = "table.widgets.edit"; ///< Plasma's edit mode, for moving and changing widgets (slot 2, maintainer decision 2026-12-08).
inline constexpr const char *RemoveTableWidget = "table.widget.remove"; ///< Widgets ▸ Remove ▸ a widget; args.widget: its id. A pull slice (rule 2.14).
inline constexpr const char *None = "table.none"; ///< A placeholder slot: always dimmed, never runs.
inline constexpr const char *Paste = "table.paste"; ///< Pastes onto the Table.
inline constexpr const char *New = "table.new"; ///< args.kind: folder or file.
inline constexpr const char *Screens = "table.screens"; ///< args.mode: mirror, extend, arrange or only-this.
inline constexpr const char *ActivateDesktop = "table.desktop.activate"; ///< args.desktop: the virtual desktop's id.
inline constexpr const char *NewDesktop = "table.desktop.new";
inline constexpr const char *Settings = "table.settings"; ///< The Table's settings.
inline constexpr const char *Wallpaper = "table.wallpaper"; ///< args.do: next, choose, dial or slideshow.
/// Plasma's own desktop menu (its standard menu and the folder view's own
/// actions), at the pie's place. Only on Plasma's desktop (TableState::plasmaDesktop).
inline constexpr const char *PlasmaMenu = "table.plasma-menu";

// The widget pie (rule 2.39). args.widget: the widget's id on its Table.
inline constexpr const char *ConfigureWidget = "widget.configure";
inline constexpr const char *ResizeWidget = "widget.resize";
inline constexpr const char *LockWidget = "widget.lock"; ///< A flip slice: the host reads the new state from the pie's toggle.
inline constexpr const char *WidgetToOtherScreen = "widget.other-screen"; ///< args.screen: the other screen's name.
inline constexpr const char *RemoveWidget = "widget.remove"; ///< A pull slice: runs only when pulled past the rim (rule 2.14).
inline constexpr const char *WidgetAction = "widget.action"; ///< args.action: the widget's own action, by its key (WidgetOwnAction::key).
inline constexpr const char *OverlayOnly = "widget.overlay-only"; ///< A flip slice, like LockWidget.
}

struct VirtualDesktop {
    std::string id; ///< Stable id from the window manager.
    std::string name;
};

/// What the host knows and can do when the pie opens.
/// A widget on this Table, for Widgets ▸ Remove.
struct TableWidget {
    std::string id; ///< The applet's id on this Table.
    std::string name; ///< Its title.
};

struct TableState {
    std::string screenName; ///< The screen the pie opens on, by its number: "Screen 1" (rule 5.5, artbook ed. 5.12).
    int screenCount = 1; ///< How many screens there are: the hub names the screen only when there is more than one.
    std::vector<VirtualDesktop> desktops; ///< In the window manager's order.
    std::string currentDesktop; ///< Id of the current virtual desktop.

    bool widgetsLocked = false; ///< Widgets cannot be added or removed.
    std::vector<TableWidget> widgets; ///< The widgets on this Table, in its order.
    bool overlayAvailable = false; ///< The widget overlay containment exists on this screen.
    bool canPaste = false; ///< Something on the clipboard can land on the Table.
    bool canCreateFiles = false; ///< New folder and New file (they land in the Table card, rule 5.6).
    bool canChangeScreens = false; ///< Mirror, Extend and Only this.
    bool canArrangeScreens = false; ///< Arrange: the display settings.
    std::string screenMode; ///< "mirror", "extend" or "only-this" when the layout is one of them (screens.h).
    bool canCreateDesktop = false;
    bool slideshow = false; ///< The wallpaper is a slideshow, so Next has a next image.
    bool dialAvailable = false; ///< The clock-dial wallpaper (rule 5.4) is installed.
    std::vector<std::string> layout; ///< ticktockrc [Layouts] table; empty: the default.
    /// The pie opens on Plasma's own desktop, not on the Table: the screen's
    /// layout in the Table's settings is Plasma's Desktop or Folder View.
    /// What only the Table has (the widget overlay) stays in its slot,
    /// dimmed, saying why; Settings opens the desktop's settings and
    /// Plasma's own menu.
    bool plasmaDesktop = false;
};

/// Why a slice is dimmed on Plasma's own desktop: it needs the Table
/// (TableState::plasmaDesktop, WidgetState::plasmaDesktop). PLACEHOLDER wording.
inline constexpr const char *OnlyOnTheTable = "Only on the Table";

/// One item of the menu, in the shape of the menu model's items.
struct Slice {
    std::string id;
    std::string label;
    std::string icon;
    std::string description;
    bool enabled = true;
    bool flip = false; ///< A flip slice: a switch (menu format 2, control type "flip").
    bool checked = false; ///< A flip slice's switch is on.
    bool pull = false; ///< A pull slice: pulled past the rim to run (menu format 2, control type "pull", rule 2.14).
    /// An empty slot (menu format 2 `gap`, rule 2.30): it keeps its place and
    /// direction, but nothing is drawn, aimed or read out. Only `id` counts.
    bool gap = false;
    std::string actionType;
    std::map<std::string, std::string> actionArgs;
    std::vector<Slice> items;
};

/// One of a widget's own actions (Plasma's contextual actions), such as Refresh.
struct WidgetOwnAction {
    std::string label; ///< Without the keyboard accelerator marker.
    std::string icon;
    bool enabled = true;
    /// What names the action across opens and restarts: the QAction's
    /// objectName where the widget sets one, else empty (the label stands in).
    std::string name;
};

/// What the host knows about the widget the pie opens on.
struct WidgetState {
    std::string id; ///< The widget's id on its Table.
    std::string name; ///< The hub names the widget (atlas p. 74).
    bool widgetsLocked = false; ///< The whole Table is locked: nothing moves, nothing is added or removed.
    bool locked = false; ///< This widget is locked in place.
    bool overlayOnly = false; ///< It lives only in the overlay.
    bool hasSettings = true;
    /// The other screens whose Table can take it, by name, in screen order.
    /// One: Other screen moves it there. More: Other screen opens them.
    std::vector<std::string> otherScreens;
    std::vector<WidgetOwnAction> actions;
    std::vector<std::string> layout; ///< ticktockrc [Layouts] widget; empty: the default.
    /// The widget is on Plasma's own desktop, not on the Table: Lock in place
    /// and Overlay only, which only the Table keeps, are dimmed and say why.
    bool plasmaDesktop = false;
};

/// The stable key of a widget's own action: its name, else its label;
/// a second action with the same key gets "#2", a third "#3", and so on.
/// An action the pie does not show (ownActionShown) gets an empty key, so
/// the keys stay in step with the list.
std::vector<std::string> ownActionKeys(const std::vector<WidgetOwnAction> &actions);

/// Whether the widget pie shows this own action: only with a label that is
/// not blank (a separator, or an icon-only action, has none).
bool ownActionShown(const WidgetOwnAction &action);

/// Makes a menu one the pie engine takes, so one bad item never refuses the
/// whole pie: drops every item below the root with a blank label, makes
/// sibling ids unique (a "-2", "-3" suffix), and dims a submenu left with no
/// items. Returns a line for each change, for the host's log.
std::vector<std::string> sanitizeMenu(Slice &root);

/// Arranges `root`'s slices as the person did in System Settings
/// (tick-tock-themes docs/pie-layouts.md): "item:<id>" is one of root's own
/// slices, "empty" a gap. Other and repeated entries are ignored, and more than
/// eight are cut. An empty list, one with no slice, or one without `fixed`
/// (when given) leaves the default.
void applyLayout(Slice &root, const std::vector<std::string> &layout, const std::string &fixed = {});

/// The widget pie (rule 2.39, atlas p. 74): eight slices, clockwise from the
/// top: Configure…, Resize, Lock in place, Other screen, Remove, Add widget,
/// Widget actions and Overlay only. The hub names the widget.
Slice widgetPie(const WidgetState &state);

/// The Table pie for this state. The root is the hub.
Slice tablePie(const TableState &state);

/// The same menu as a menu document (org.ticktock.menu, version 2), UTF-8 JSON.
std::string toMenuDocument(const Slice &root);

/// toMenuDocument(tablePie(state)), sanitized (sanitizeMenu); what was
/// changed goes to `changes` when given.
std::string tablePieDocument(const TableState &state, std::vector<std::string> *changes = nullptr);

/// toMenuDocument(widgetPie(state)), sanitized (sanitizeMenu); what was
/// changed goes to `changes` when given.
std::string widgetPieDocument(const WidgetState &state, std::vector<std::string> *changes = nullptr);

} // namespace ticktock::table

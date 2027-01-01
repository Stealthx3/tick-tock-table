// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table (artbook rules 5.1 to 5.9, plates pp. 105 to 119): the desktop
// containment of the Tick-Tock shell. Empty by default: the wallpaper and
// nothing else until asked (rule 5.3). Any Plasma widget can be added and
// runs unchanged (rule 5.1), placed by Plasma's own AppletsLayout, as on
// Plasma's desktop containment. A right-click, a press and hold, a pen's
// barrel button or the Menu key on bare wallpaper opens the Table pie
// (rules 5.3, 5.5), drawn by org.ticktock.pieengine and driven by
// org.ticktock.input. The widget overlay is a second containment
// (org.ticktock.table.overlay) that this Table holds; it lifts the Table's
// widgets over the windows (rules 5.2, 5.7).
//
// Milestone M4 prototype. The look is a placeholder until tick-tock-themes.

pragma ComponentBehavior: Bound

import QtQml
import QtQuick
import QtQuick.Window
import QtQuick.Effects

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.draganddrop as DragDrop
import org.kde.taskmanager as TaskManager
import org.kde.plasma.workspace.dbus as DBus
import org.kde.kcmutils as KCM
import org.kde.plasma.private.containmentlayoutmanager as ContainmentLayoutManager

import org.ticktock.table as Table
import org.ticktock.table.host as Host
import org.ticktock.themes as Themes
// Imported here, not only by the pie window (loaded on first use), so that
// its context-menu guard is in place before the first press: a right-press on
// the screen's top-left pixel crashes Qt 6.11 and 6.12 with no active focus
// item (tick-tock-pie-engine's ContextMenuGuard, installed when it loads).
import org.ticktock.pieengine as PieEngine

ContainmentItem {
    // Test and debugging output ("tick-tock-table: ..."), off unless
    // QT_LOGGING_RULES turns org.ticktock.table.info on (the e2e tests do).
    LoggingCategory {
        id: tableLog
        name: "org.ticktock.table"
        defaultLogLevel: LoggingCategory.Warning
    }

    id: root

    readonly property string overlayPlugin: "org.ticktock.table.overlay"
    /// The overlay containment's root item, once it exists (see ensureOverlay).
    property Item overlay: null
    /// True while the overlay has lifted this Table's widgets (rule 5.2).
    property bool lifted: false
    /// The widget container showing its resize handles, if any.
    property Item resizing: null
    /// The Table pie window (TablePieWindow.qml), loaded on first use.
    readonly property var pieWindow: pieLoader.item
    /// Test and debugging aid: the last Table pie opened, as "x,y:id,id,...".
    property string lastPie: ""
    /// Which pie opened last: "Table", "widget" or "Screens".
    property string lastPieKind: ""
    /// Test and debugging aid: how many levels of the open pie are logged.
    property int loggedDepth: 0

    // The screen by its number, for the hub (rule 5.5, artbook ed. 5.12).
    /// Plasmoid.screen is -1 until plasmashell assigns the Table to its screen
    /// (right after a login, and on the Dell it stayed -1 though the Table was
    /// shown). A Table with no number yet counts as the first, and every
    /// reader is a binding or reacts to onScreenChanged, never reads it once.
    readonly property bool firstScreen: Plasmoid.screen <= 0
    /// The screen's number from 1, from the output the Table is on while it has none.
    readonly property string screenName: {
        let n = Plasmoid.screen;
        if (n < 0) {
            n = Qt.application.screens.findIndex(s => s.name === root.Screen.name);
        }
        return i18ndc("tick-tock-table", "a screen by its number", "Screen %1", Math.max(n, 0) + 1);
    }
    /// This Table's output by connector name (such as DP-1), as KWin names it.
    readonly property string outputName: root.Screen.name
    /// This Table belongs to the activity in use. plasmashell keeps another
    /// activity's Tables loaded once it was shown (with screen -1), so the
    /// overlay router, AddLauncher and the ambiance leave those alone.
    /// Without an activity manager every Table counts as current.
    readonly property bool onCurrentActivity: {
        const current = Host.TableActivities.currentActivity;
        const mine = Plasmoid.activity ?? "";
        return current === "" || mine === "" || mine === current;
    }
    /// The ambiance plays once (rule 1.18): on the Table elected among the
    /// current activity's (the lowest screen, see ambiance.h).
    readonly property bool playsAmbiance: Host.TableActivities.ambianceOwner === root
    function enrollActivity() {
        Host.TableActivities.enroll(root, Plasmoid.id, Plasmoid.screen, root.onCurrentActivity);
    }
    onOnCurrentActivityChanged: root.enrollActivity()

    TaskManager.VirtualDesktopInfo {
        id: virtualDesktops
    }

    // Mirror, Extend and Only this (rule 5.9), seen from this Table's screen.
    Host.ScreenLayout {
        id: screenLayout
        screenName: root.Screen.name
        onAvailableChanged: if (available) console.info(tableLog, "tick-tock-table: screens", description)
        onApplied: (ok, description) => {
            console.info(tableLog, "tick-tock-table: screens", ok ? "now" : "refused; still", description);
            if (ok && (root.screensAsked === "mirror" || root.screensAsked === "only-this")) {
                root.askKeepScreens();
            }
            root.screensAsked = "";
        }
        onReverted: (ok, description) => console.info(tableLog, "tick-tock-table: screens reverted", ok ? "to" : "refused; still", description)
    }

    // Keep or Revert after Mirror or Only this (maintainer decision,
    // 2026-12-08; audit M-01): a two-slice pie under the pointer, and the
    // old layout comes back after 15 s with no answer, as System Settings'
    // Display page does. Closing the pie is no answer.
    property string screensAsked: ""
    Timer {
        id: screensRevert
        interval: 15000
        onTriggered: {
            console.info(tableLog, "tick-tock-table: screens: no answer in 15 s; reverting");
            if (root.pieWindow && root.pieWindow.controller.open && root.lastPieKind === "Screens") {
                root.pieWindow.controller.dismiss();
            }
            screenLayout.revert();
        }
    }
    function askKeepScreens() {
        const doc = {
            format: "org.ticktock.menu",
            version: 2,
            menu: {
                id: "screens-confirm",
                label: i18ndc("tick-tock-table", "the pie after a screen change", "Keep this layout?"), // PLACEHOLDER wording: no document gives it
                description: i18ndc("tick-tock-table", "the pie after a screen change", "Reverts in 15 seconds"),
                items: [
                    { id: "keep", label: i18ndc("tick-tock-table", "keeps the new screen layout", "Keep"), icon: "tt-check", action: { type: "table.screens.keep", args: {} } },
                    { id: "revert", label: i18ndc("tick-tock-table", "goes back to the old screen layout", "Revert"), icon: "tt-undo", action: { type: "table.screens.revert", args: {} } },
                ],
            },
        };
        // Where the Table pie was opened, kept on this screen (its size may
        // have changed with the layout).
        const x = Math.max(0, Math.min(root.width - 1, root.pieAt.x));
        const y = Math.max(0, Math.min(root.height - 1, root.pieAt.y));
        root.pieWidget = null;
        root.openPie("Screens", JSON.stringify(doc), x, y, root.widgetPieMode(), false);
        screensRevert.restart();
    }

    // ---- the Table pie ------------------------------------------------------

    function tableState() {
        const ids = virtualDesktops.desktopIds;
        const names = virtualDesktops.desktopNames;
        const desktops = [];
        for (let i = 0; i < ids.length; ++i) {
            desktops.push({ id: String(ids[i]), name: names[i] || ("Desktop " + (i + 1)) });
        }
        return {
            // System Settings' arrangement of this pie's slices.
            layout: Host.TableSettings.pieLayout("table"),
            screenName: root.screenName,
            screenCount: Qt.application.screens.length,
            desktops: desktops,
            currentDesktop: String(virtualDesktops.currentDesktop),
            widgetsLocked: Plasmoid.immutable,
            // Widgets ▸ Remove: every widget on this Table, the card included.
            widgets: Host.TableScreens.widgets(Plasmoid),
            // Dimmed too when this summon is off ([Table] OverlaySummonPieSlice).
            overlayAvailable: root.overlay !== null && Host.TableSettings.overlaySummonPieSliceNow(),
            // Paste, New folder and New file land in the Table card (rule 5.6).
            // Dimmed while no card can show them: one removed stays removed,
            // and with widgets locked none is added. They would land in
            // ~/Desktop unseen (live walk LW-68).
            canPaste: root.cardCanShow() && Host.TableCard.canPaste(),
            canCreateFiles: root.cardCanShow(),
            // Arrange opens the display settings.
            canChangeScreens: screenLayout.canChange,
            screenMode: screenLayout.mode,
            canArrangeScreens: true,
            canCreateDesktop: true,
            slideshow: Plasmoid.wallpaperPlugin === "org.kde.slideshow",
            dialAvailable: root.dialInstalled,
        };
    }

    /// Where the Table pie last opened: a card the pie adds goes there.
    property point pieAt: Qt.point(0, 0)

    function openTablePie(x, y, held, mode) {
        root.pieWidget = null;
        root.pieAt = Qt.point(x, y);
        root.openPie("Table", Host.TableI18n.menu(Table.TablePieMenu.document(root.tableState())), x, y, mode, held);
    }

    /// ShowTablePieAt (org.ticktock.Table, through Host.TableLaunchers): the
    /// pie a right-click at the global logical point (gx, gy) gives, when that
    /// point is on this Table: the Table pie on bare wallpaper, the widget's
    /// pie on a widget. The home pie's Context slice calls it where context
    /// pies found no window. It opens as clicked, in the mouse row's mode, at
    /// the same place a right-click there opens it. False off this Table's
    /// screen, on another activity's Table, while the overlay is up, or where
    /// a window covers the Table.
    function showTablePieAt(gx, gy) {
        const x = gx - root.Screen.virtualX;
        const y = gy - root.Screen.virtualY;
        if (!root.onCurrentActivity || x < 0 || y < 0 || x >= root.width || y >= root.height) {
            return false;
        }
        const covering = root.windowAt(gx, gy);
        if (covering !== null) {
            console.info(tableLog, "tick-tock-table: ShowTablePieAt", gx + "," + gy, "on", root.screenName + ": a window covers the Table there:", covering);
            return false;
        }
        if (root.lifted) {
            console.info(tableLog, "tick-tock-table: ShowTablePieAt", gx + "," + gy, "on", root.screenName + ": the widget overlay is up");
            return false;
        }
        const a = root.mapToItem(appletsLayout, x, y);
        const widget = root.widgetAt(a.x, a.y);
        console.info(tableLog, "tick-tock-table: ShowTablePieAt", gx + "," + gy, "on", root.screenName, "at", Math.round(x) + "," + Math.round(y) + ":", widget ? "widget pie" : "Table pie");
        if (widget) {
            root.openWidgetPie(widget, Math.round(x), Math.round(y), false, root.widgetPieMode());
        } else {
            root.openTablePie(Math.round(x), Math.round(y), false, root.widgetPieMode());
        }
        return true;
    }

    /// The title of a window on this Table's desktop and activity that covers
    /// the global point (gx, gy), else null.
    function windowAt(gx, gy) {
        for (let i = 0; i < windowsHere.count; ++i) {
            const index = windowsHere.index(i, 0);
            const g = windowsHere.data(index, TaskManager.AbstractTasksModel.Geometry);
            if (g && g.width > 0 && gx >= g.x && gx < g.x + g.width && gy >= g.y && gy < g.y + g.height) {
                return String(windowsHere.data(index, Qt.DisplayRole) ?? "");
            }
        }
        return null;
    }
    TaskManager.TasksModel {
        id: windowsHere
        groupMode: TaskManager.TasksModel.GroupDisabled
        filterByVirtualDesktop: true
        virtualDesktop: virtualDesktops.currentDesktop
        filterByActivity: Host.TableActivities.currentActivity !== ""
        activity: Host.TableActivities.currentActivity
        // Not by screen: a window mostly on the next screen can still cover
        // this one; the geometry test decides.
        filterHidden: true
        filterMinimized: true
    }

    /// Menu or Shift+F10 on the Table (rules 1.8, 2.18: "at the focused item
    /// or text caret"): the widget pie at the centre of the widget that holds
    /// the focus, else the Table pie at the centre of the Table's free area.
    function openFromKeyboard(held, mode) {
        let item = root.Window.activeFocusItem;
        while (item && item.parent !== appletsLayout) {
            item = item.parent;
        }
        if (item && item.applet !== undefined && item.visible) {
            root.openWidgetPieAtCentre(item, held, mode);
            return;
        }
        const c = widgetLayer.mapToItem(root, widgetLayer.width / 2, widgetLayer.height / 2);
        root.openTablePie(Math.round(c.x), Math.round(c.y), held, mode);
    }

    /// The widget pie at the centre of the widget in `container`: Menu or
    /// Shift+F10 on a widget reached with Tab (audit P-06).
    function openWidgetPieAtCentre(container, held, mode) {
        const c = container.mapToItem(root, container.width / 2, container.height / 2);
        root.openWidgetPie(container, Math.round(c.x), Math.round(c.y), held, mode);
    }
    /// A hold timing value from the input matrix, else `fallback`.
    function timingValue(value, fallback) {
        return typeof value === "number" && value >= 0 ? value : fallback;
    }
    /// The keyboard row's pie mode (tick-tock-input's modeFor), else a node chain.
    function keyboardPieMode() {
        const area = inputLoader.item;
        const mode = area && typeof area.modeFor === "function" ? area.modeFor("keyboard") : -1;
        return mode >= 0 ? mode : 0;
    }

    /// The widget pie (rule 2.39) on the widget in `container`, on the Table
    /// or lifted into the overlay. PLACEHOLDER: always a full pie at the
    /// pointer; the hollow ring around a small widget (atlas p. 74) needs a
    /// pie form the engine does not have yet.
    function openWidgetPie(container, x, y, held, mode) {
        root.pieWidget = container;
        root.openPie("widget", Host.TableI18n.menu(Table.TablePieMenu.widgetDocument(root.widgetState(container))), x, y, mode, held);
    }

    /// The mode the widget pie's right-button catcher opens it in: the
    /// input matrix's mouse row (tick-tock-input's `modeFor`; a Wayland client
    /// cannot tell a touchpad's pointer from a mouse's, and both rows are node
    /// chains). NodeChain (0) when the input module is older or has no row.
    function widgetPieMode() {
        const area = inputLoader.item;
        const mode = area && typeof area.modeFor === "function" ? area.modeFor("mouse") : -1;
        return mode >= 0 ? mode : 0;
    }

    /// Passes a held stroke from the widget pie's right-button catcher to the
    /// pie: "move" and "release" at `p` (in root's coordinates), or "cancel".
    function pieStroke(what, p) {
        const win = pieLoader.item;
        const c = win ? win.controller : null;
        if (!c || !win.visible || !c.held) {
            return;
        }
        if (what === "move") {
            c.pointerMoved(p.x, p.y);
        } else if (what === "release") {
            c.pointerReleased(p.x, p.y);
        } else {
            c.pointerReleased(c.pointer.x, c.pointer.y);
        }
    }

    /// A finger was held on the widget in `container`, at `p` (in root's
    /// coordinates; holdDrag below): it opens what a right-click there opens,
    /// the file's pie, the app's, else the widget's. What it does next, for
    /// holdDrag: "stroke" on through an app's or a file's pie (rule 2.17);
    /// "move" the widget, whose pie stays only if the finger lifts where it is.
    /// "" where the widget's own content needs the hold (`owner`): no pie.
    function touchHeld(container, p, owner) {
        if (container.editMode || Plasmoid.corona.editMode || root.resizing) {
            return "";
        }
        const plugin = container.applet.plasmoid.pluginName;
        // Plasma's folder view has a menu of its own on a hold on a file,
        // which the file's pie replaces, as it does on a right-click.
        if (owner !== "" && !(plugin === root.cardPlugin && owner === "press-and-hold")) {
            return "";
        }
        holdDrag.takeTouch();
        if (plugin === root.cardPlugin || plugin === root.launcherPlugin) {
            contextStroke.begin(root.mapToGlobal(p.x, p.y));
            if (root.openFilePie(container, p.x, p.y) || root.openAppPie(container, p.x, p.y)) {
                root.touchStrokeOf = "context";
                return "stroke";
            }
            contextStroke.cancel(false); // neither: context pies was not asked
        }
        const area = inputLoader.item;
        const mode = area && typeof area.modeFor === "function" ? area.modeFor("touch-screen") : -1;
        root.openWidgetPie(container, p.x, p.y, true, mode >= 0 ? mode : 0);
        root.touchStrokeOf = "pie";
        return "move";
    }
    /// What the finger that opened a pie drives: "context", context pies', or
    /// "pie", the widget pie.
    property string touchStrokeOf: ""
    Host.ContextStroke {
        id: contextStroke
    }
    /// The finger, still down: "move" on to `p` (in root's coordinates),
    /// lifted there ("choose") or where it was held ("rest"), or ended with
    /// nothing chosen ("cancel"; "undo" when it was no hold after all).
    function touchStroke(what, p) {
        if (root.touchStrokeOf === "context") {
            if (what === "move") {
                contextStroke.move(root.mapToGlobal(p.x, p.y));
            } else if (what === "choose" || what === "rest") {
                contextStroke.release(root.mapToGlobal(p.x, p.y), what === "choose");
            } else {
                contextStroke.cancel(what === "undo");
            }
            return;
        }
        const c = pieLoader.item ? pieLoader.item.controller : null;
        if (what === "move" || what === "choose") {
            root.pieStroke(what === "move" ? "move" : "release", p);
        } else if (what === "undo" && c && c.open) {
            c.dismiss();
        } else if (c && c.held) {
            c.pointerCancelled(); // it stays open, for taps
        }
    }

    /// The widget's own actions the pie offers, with their place in its list.
    function ownActions(applet) {
        const actions = [];
        const own = applet.contextualActions;
        for (let i = 0; i < own.length; ++i) {
            const a = own[i];
            // Separators and actions with no text are not shown (the core
            // drops them too; open point 15).
            if (a && a.visible && !a.separator && !a.isSeparator && String(a.text || "").replace(/&/g, "").trim() !== "") {
                actions.push({ label: a.text, icon: a.icon.name, enabled: a.enabled, name: a.objectName, index: i });
            }
        }
        return actions;
    }

    function widgetState(container) {
        const applet = container.applet.plasmoid;
        const actions = root.ownActions(applet);
        const keys = Table.TablePieMenu.ownActionKeys(actions);
        for (let k = 0; k < actions.length; ++k) {
            actions[k].key = keys[k];
        }
        root.pieWidgetActions = actions;
        const id = String(applet.id);
        return {
            layout: Host.TableSettings.pieLayout("widget"),
            id: id,
            name: applet.title,
            widgetsLocked: Plasmoid.immutable,
            locked: root.lockedWidgets.indexOf(id) >= 0,
            overlayOnly: root.overlayOnlyWidgets.indexOf(id) >= 0,
            hasSettings: applet.hasConfigurationInterface,
            otherScreens: Host.TableScreens.otherScreens(applet),
            actions: actions,
        };
    }

    /// The remembered zoom's key for a pie of this kind (docs/zoom.md in
    /// tick-tock-pie-engine lists them).
    function zoomKey(kind) {
        return kind === "widget" ? "widget" : "table";
    }

    function openPie(kind, json, x, y, mode, held) {
        root.lastPieKind = kind;
        if (!pieLoader.item) {
            console.warn("tick-tock-table: the pie cannot open:", pieLoader.errorString);
            return;
        }
        const win = pieLoader.item;
        // On this Table's screen: the one under the pointer (rule 5.9). Its
        // geometry moves there too, or a new surface would go to the first
        // output (Host.TableSurfaces).
        Host.TableSurfaces.watch(win, "pie");
        if (!win.visible) {
            Host.TableSurfaces.place(win, root.Screen.name);
        }
        win.width = root.width;
        win.height = root.height;
        // A held summon opens as held (rule 1.10, one stroke): the stroke
        // stays with the Table's own surface, which the press grabbed and
        // whose input surface drives the pie. The pie's surface takes the
        // keyboard only once the stroke ends (TablePieWindow.strokeHeld).
        // The widget pie's right-button catcher passes its stroke on the
        // same way (pieStroke).
        const ids = virtualDesktops.desktopIds;
        win.desktops = ids.map((id, i) => ({ id: String(id), name: virtualDesktops.desktopNames[i] || ("Desktop " + (i + 1)) }));
        win.currentDesktop = root.currentDesktopId;
        win.screenGeometry = Qt.rect(root.Screen.virtualX, root.Screen.virtualY, root.width, root.height);
        // The desktops strip's tiles show the wallpaper (LW-48): an image
        // wallpaper's own file, else a small picture of the wallpaper taken
        // as the Table pie opens (the dial). A grab can fail where nothing is
        // rendered yet (Arch CI), so the file comes first.
        if (kind === "Table") {
            win.backdropOnAll = !Host.TableSettings.wallpaperPerDesktopNow();
            const image = root.wallpaperImage;
            if (image !== "") {
                win.backdrop = image.indexOf(":") > 0 ? image : "file://" + image;
            } else if (root.wallpaper && root.wallpaper.visible && typeof root.wallpaper.grabToImage === "function") {
                const asked = root.wallpaper.grabToImage(result => {
                    win.backdropGrab = result; // its url lives as long as it does
                    win.backdrop = result.url;
                }, Qt.size(Math.max(1, Math.round(root.width / 4)), Math.max(1, Math.round(root.height / 4))));
                if (!asked) {
                    console.info(tableLog, "tick-tock-table: desktops strip backdrop: the wallpaper cannot be grabbed");
                }
            }
        }
        root.loggedDepth = 1; // the first level is logged below, as the pie
        win.strokeHeld = held === true;
        // Each pie remembers its own zoom, an accessibility setting
        // (tick-tock-pie-engine docs/zoom.md): "table" for the Table pie,
        // "widget" for every widget's pie. Set on the controller, which
        // engines before the remembered zoom do not have.
        if ("zoomKey" in win.controller) {
            win.controller.zoomKey = root.zoomKey(kind);
        }
        if (!win.controller.summonJson(json, x, y, mode, false, held === true)) {
            console.warn("tick-tock-table: the", kind, "pie was refused:", win.controller.lastError);
            return;
        }
        win.visible = true;
        if (!win.strokeHeld) {
            win.takeKeyboard();
        }
        // If KWin does not hand the pie window the keyboard (seen on a CI
        // runner for a pie opened by a press on a widget), it stays with this
        // window: the input surface takes the focus here, away from the widget
        // the press may have focused, so Esc and the pie's keys still reach it.
        if (inputLoader.item) {
            inputLoader.item.forceActiveFocus();
        }
        console.info(tableLog, "tick-tock-table:", kind, "pie opened", held ? "held" : "as clicked", "mode", mode);
        console.info(tableLog, "tick-tock-table:", kind, "pie zoom", Math.round(win.controller.zoom * 1000) / 1000, "key", win.controller.activeZoomKey || "-");
        const levels = win.controller.levels;
        const slices = levels.length > 0 ? levels[levels.length - 1].slices : [];
        const items = JSON.parse(json).menu.items;
        root.lastPie = Math.round(x) + "," + Math.round(y) + ":" + slices.map(s => items[s.index].id + "@" + Math.round(s.center)).join(",");
        console.info(tableLog, "tick-tock-table:", kind, "pie open at", root.lastPie, "hub", JSON.parse(json).menu.label);
        // Test and debugging aid: the slices that open dimmed.
        console.info(tableLog, "tick-tock-table:", kind, "pie dimmed:", JSON.parse(json).menu.items.filter(i => i.enabled === false).map(i => i.id).join(",") || "-");
        root.loggedDepth = levels.length;
    }

    function runAction(path, type, args) {
        console.info(tableLog, "tick-tock-table: chose", path.join("/"), type, JSON.stringify(args));
        switch (type) {
        case "table.add-widget":
            Plasmoid.internalAction("add widgets").trigger();
            break;
        case "table.widgets.edit":
            // Slot 2 (maintainer decision, 2026-12-08): Plasma's edit mode,
            // where widgets are moved and changed.
            Plasmoid.corona.editMode = true;
            console.info(tableLog, "tick-tock-table: Plasma's edit mode on");
            break;
        case "table.overlay.toggle":
            root.toggleOverlay();
            break;
        case "table.widget.remove": {
            // Widgets ▸ Remove, pulled past the rim (rule 2.14).
            // Never the Table's own overlay applet.
            const applet = Plasmoid.applets.find(a => String(a.id) === args.widget && a.pluginName !== root.overlayPlugin);
            if (applet) {
                console.info(tableLog, "tick-tock-table: removing widget", args.widget, applet.title);
                applet.internalAction("remove").trigger();
            } else {
                console.warn("tick-tock-table: the widget is gone:", args.widget);
            }
            break;
        }
        case "table.settings":
            // The Table's settings are System Settings > Workspace > Table.
            Host.TableSettings.openSystemSettings();
            break;
        case "table.wallpaper":
            root.wallpaperAction(args.do);
            break;
        case "table.desktop.activate": {
            const index = virtualDesktops.desktopIds.map(String).indexOf(args.desktop);
            if (index >= 0) {
                callKWin("/KWin", "org.kde.KWin", "setCurrentDesktop", [new DBus.int32(index + 1)], "(i)");
            }
            break;
        }
        case "table.desktop.new":
            callKWin("/VirtualDesktopManager", "org.kde.KWin.VirtualDesktopManager", "createDesktop",
                     [new DBus.uint32(virtualDesktops.numberOfDesktops), new DBus.string("")], "(us)");
            break;
        case "table.screens":
            if (args.mode === "arrange") {
                // The display settings (kscreen's module), as Plasma's own
                // "Configure Display Settings" action does.
                KCM.KCMLauncher.openSystemSettings("kcm_kscreen");
            } else if (screenLayout.apply(args.mode)) {
                root.screensAsked = args.mode;
            } else {
                console.warn("tick-tock-table: the screens cannot change to", args.mode);
            }
            break;
        case "table.screens.keep":
            screensRevert.stop();
            screenLayout.keep();
            console.info(tableLog, "tick-tock-table: screens kept");
            break;
        case "table.screens.revert":
            screensRevert.stop();
            screenLayout.revert();
            break;
        case "widget.configure":
        case "widget.resize":
        case "widget.remove":
        case "widget.action":
        case "widget.other-screen":
            root.widgetAction(type, args);
            break;
        case "table.new":
            // Created at once, then named in place (maintainer decision,
            // 2026-11-30; rule 5.5): the card's folder view opens its inline
            // rename on the new item, as a file manager does. With the card
            // removed, the item keeps its placeholder name.
            root.renameWhenLanded = root.ensureTableCard();
            if (args.kind === "folder") {
                Host.TableCard.createFolder();
            } else {
                Host.TableCard.createFile();
            }
            break;
        case "table.paste":
            root.ensureTableCard();
            if (Host.TableCard.paste(root.Window.window)) {
                console.info(tableLog, "tick-tock-table: pasting into the Table card");
            } else {
                console.warn("tick-tock-table: nothing to paste");
            }
            break;
        default:
            console.warn("tick-tock-table: no host action for", type);
        }
    }

    /// The widget the open pie is on, and its own actions as offered.
    property Item pieWidget: null
    property var pieWidgetActions: []

    function widgetAction(type, args) {
        const container = root.pieWidget;
        if (!container || String(container.applet.plasmoid.id) !== args.widget) {
            console.warn("tick-tock-table: the widget is gone:", args.widget);
            return;
        }
        const applet = container.applet.plasmoid;
        switch (type) {
        case "widget.configure":
            applet.internalAction("configure").trigger();
            break;
        case "widget.resize":
            // Plasma's own corner handles; a press anywhere else ends it.
            container.editMode = true;
            break;
        case "widget.remove":
            applet.internalAction("remove").trigger();
            break;
        case "widget.other-screen":
            // Each screen keeps its own widgets (rule 5.9): the widget and its
            // settings move to that screen's Table. INTERPRETATION: it arrives
            // unlocked and on the Table, as any widget added there.
            if (root.lifted && root.overlay) {
                root.overlay.close();
            }
            root.setListed("lockedWidgets", args.widget, false);
            root.setListed("overlayOnlyWidgets", args.widget, false);
            console.info(tableLog, "tick-tock-table: widget", args.widget, "to screen", args.screen,
                         Host.TableScreens.moveToScreen(applet, args.screen) ? "moved" : "not moved");
            break;
        case "widget.action": {
            // By its stable key over the widget's actions as they are now,
            // not its place when the pie opened: a widget may change its
            // actions while the pie is open (Play becomes Pause).
            const now = root.ownActions(applet);
            const keys = Table.TablePieMenu.ownActionKeys(now);
            const at = keys.indexOf(args.action);
            if (at >= 0) {
                applet.contextualActions[now[at].index].trigger();
            } else {
                console.warn("tick-tock-table: the widget no longer has the action", args.action);
            }
            break;
        }
        }
    }

    // Per-widget flips, kept in the Table's own settings (config/main.xml).
    readonly property var lockedWidgets: Plasmoid.configuration.lockedWidgets || []
    readonly property var overlayOnlyWidgets: Plasmoid.configuration.overlayOnlyWidgets || []
    /// Lock in place flipped while the widget pie stays open (rule 2.26):
    /// Resize dims or lights at once (open point 13), as the widget's menu
    /// now has it. Needs tick-tock-pie-engine's setEnabled (#22); an older
    /// engine dims it the next time the pie opens.
    function redimWidgetPie(locked) {
        const c = pieLoader.item ? pieLoader.item.controller : null;
        if (!c || typeof c.setEnabled !== "function" || !root.pieWidget) {
            return;
        }
        const state = root.widgetState(root.pieWidget);
        state.locked = locked;
        const items = JSON.parse(Table.TablePieMenu.widgetDocument(state)).menu.items;
        const resize = items.find(i => i.id === "resize");
        if (resize) {
            const enabled = resize.enabled !== false;
            console.info(tableLog, "tick-tock-table: widget pie resize", enabled ? "enabled" : "dimmed", c.setEnabled(["resize"], enabled));
        }
    }

    function setListed(key, id, on) {
        const list = (Plasmoid.configuration[key] || []).filter(x => x !== id);
        if (on) {
            list.push(id);
        }
        Plasmoid.configuration[key] = list;
        Plasmoid.configuration.writeConfig();
        console.info(tableLog, "tick-tock-table: widget", id, key, on);
    }

    // ---- the clock-dial wallpaper (rule 5.4) ---------------------------------

    readonly property string dialPlugin: "org.ticktock.table.dial"
    readonly property bool dialInstalled: Host.TablePackages.installed("Plasma/Wallpaper", root.dialPlugin)

    /// The dial is the Table's default wallpaper (shell settings list). Plasma
    /// starts every new desktop on its image wallpaper, so the Table switches
    /// to the dial once, the first time it starts there; a wallpaper chosen
    /// later is left alone.
    function defaultToDial() {
        if (Plasmoid.configuration.dialDefaulted) {
            return;
        }
        if (Plasmoid.wallpaperPlugin === "org.kde.image" && root.dialInstalled) {
            Plasmoid.wallpaperPlugin = root.dialPlugin;
            console.info(tableLog, "tick-tock-table: the clock-dial wallpaper is the default");
        }
        Plasmoid.configuration.dialDefaulted = true;
        Plasmoid.configuration.writeConfig();
    }

    // The wallpaper change's cross-fade (rule 5.5; Next, Choose, Slideshow) is
    // Plasma's own, in its image and slideshow wallpapers. The Table scales
    // its duration by [Table] WallpaperChangeSpeed, else [Animation]
    // AllEffects. PLACEHOLDER: no motion study times it, so standard is
    // Plasma's duration. A wallpaper plugin built another way keeps its own.
    property var fadeView: null
    property int fadeStandardMs: 0
    function wallpaperFadeView(item) {
        if (!item) {
            return null;
        }
        if (item.replaceEnter && item.replaceExit) {
            return item;
        }
        for (let i = 0; i < item.children.length; ++i) {
            const found = root.wallpaperFadeView(item.children[i]);
            if (found) {
                return found;
            }
        }
        return null;
    }
    function scaleWallpaperFade() {
        const view = root.wallpaperFadeView(root.wallpaper);
        const fade = view && view.replaceEnter.animations[0];
        const hold = view && view.replaceExit.animations[0];
        if (!fade) {
            return;
        }
        if (view !== root.fadeView) {
            root.fadeView = view;
            root.fadeStandardMs = fade.duration;
        }
        const ms = Math.round(root.fadeStandardMs * Host.TableSettings.speedFactor("WallpaperChangeSpeed"));
        fade.duration = ms;
        // Where Plasma holds the old image until the new one is in (some
        // releases), the hold follows.
        if (hold) {
            hold.duration = ms + 500;
        }
        console.info(tableLog, "tick-tock-table: wallpaper cross-fade", ms, "ms");
    }
    readonly property var shownWallpaper: root.wallpaper
    onShownWallpaperChanged: wallpaperFadeTimer.restart()
    Timer {
        id: wallpaperFadeTimer
        interval: 1000 // the wallpaper builds its view after it is set
        running: true
        onTriggered: root.scaleWallpaperFade()
    }
    Connections {
        target: Host.TableSettings
        function onChanged() {
            root.scaleWallpaperFade();
        }
    }

    function wallpaperAction(what) {
        switch (what) {
        case "dial":
            Plasmoid.wallpaperPlugin = root.dialPlugin;
            break;
        case "choose":
            Plasmoid.internalAction("configure").trigger();
            break;
        case "slideshow":
            Plasmoid.wallpaperPlugin = "org.kde.slideshow";
            break;
        case "next": {
            // The slideshow wallpaper's own actions are Open and Next, in that
            // order (plasma-workspace, wallpapers/image).
            const actions = root.wallpaper ? root.wallpaper.contextualActions : [];
            if (actions.length > 0) {
                actions[actions.length - 1].trigger();
            }
            break;
        }
        }
    }

    // ---- a wallpaper per virtual desktop (rule 5.8) ---------------------------

    // Wallpaper scope "per virtual desktop" (shell settings list, rules 5.8 and
    // 5.9): the image wallpaper follows the current desktop. The Table keeps
    // each desktop's image and puts it back when that desktop comes up; an
    // image chosen while a desktop is current (Choose…, or any other way) is
    // that desktop's from then on. A desktop with none keeps the image it
    // found. PLACEHOLDER: only the image wallpaper (org.kde.image) follows;
    // a slideshow or another plugin is the same on every desktop.
    // The scope is a user setting in ticktockrc's [Table] group (decision 18).
    readonly property bool wallpaperPerDesktop: Host.TableSettings.wallpaperPerDesktop
    // Before decision 18 it was the applet's own: carried over once, then
    // cleared there (at start, from Component.onCompleted).
    function carryOverWallpaperScope() {
        if (Plasmoid.configuration.wallpaperPerDesktop === true) {
            Host.TableSettings.wallpaperPerDesktop = true;
            Plasmoid.configuration.wallpaperPerDesktop = false;
            console.info(tableLog, "tick-tock-table: wallpaper scope carried over to ticktockrc");
        }
    }
    readonly property string currentDesktopId: String(virtualDesktops.currentDesktop)
    readonly property var wallpaperConfig: root.wallpaper && Plasmoid.wallpaperPlugin === "org.kde.image" ? root.wallpaper.configuration : null
    property bool applyingWallpaper: false

    function desktopWallpapers() {
        const map = {};
        for (const line of (Plasmoid.configuration.desktopWallpapers || [])) {
            const space = line.indexOf(" ");
            if (space > 0) {
                map[line.slice(0, space)] = line.slice(space + 1);
            }
        }
        return map;
    }
    function saveDesktopWallpapers(map) {
        const known = virtualDesktops.desktopIds.map(String);
        Plasmoid.configuration.desktopWallpapers = Object.keys(map).filter(id => known.indexOf(id) >= 0).map(id => id + " " + map[id]);
        Plasmoid.configuration.writeConfig();
    }
    // The scope is read afresh here and as the Table pie opens: a change
    // whose notification was lost still counts.
    function recordDesktopWallpaper() {
        if (root.applyingWallpaper || !root.wallpaperConfig || !Host.TableSettings.wallpaperPerDesktopNow()) {
            return;
        }
        const image = root.wallpaperImage;
        const map = root.desktopWallpapers();
        if (image === "" || map[root.currentDesktopId] === image) {
            return;
        }
        map[root.currentDesktopId] = image;
        root.saveDesktopWallpapers(map);
        console.info(tableLog, "tick-tock-table: wallpaper of desktop", root.currentDesktopId, "is", image);
    }
    function showDesktopWallpaper() {
        // The scope as last read: reread here, a scope turned on mid-switch
        // would record the image of the desktop just left on every screen.
        // The Desktops ring reads it afresh as the Table pie opens.
        if (!root.wallpaperPerDesktop || !root.wallpaperConfig) {
            return;
        }
        const image = root.desktopWallpapers()[root.currentDesktopId];
        if (!image) {
            root.recordDesktopWallpaper(); // a new desktop keeps what it found
            return;
        }
        if (String(root.wallpaperConfig.Image) !== image) {
            root.applyingWallpaper = true;
            root.wallpaperConfig.Image = image;
            root.wallpaperConfig.writeConfig();
            root.applyingWallpaper = false;
        }
        // What the wallpaper now shows, read back from its own settings.
        // NOTE: after a wallpaper set by script (plasma-apply-wallpaperimage,
        // as Gwenview's "Set as wallpaper" does), the image wallpaper's saved
        // Image can lag behind what it shows. The Table puts each desktop's
        // image back whenever the wallpaper loads, which should cover a
        // restart (not tested end to end; docs/status.md).
        console.info(tableLog, "tick-tock-table: wallpaper for desktop", root.currentDesktopId, "shows", String(root.wallpaperConfig.Image));
    }
    onCurrentDesktopIdChanged: root.showDesktopWallpaper()
    onWallpaperPerDesktopChanged: root.recordDesktopWallpaper()
    onWallpaperConfigChanged: root.showDesktopWallpaper()
    // A binding, not valueChanged: that signal misses changes made outside
    // QML (the settings dialog, a script).
    readonly property string wallpaperImage: root.wallpaperConfig ? String(root.wallpaperConfig.Image || "") : ""
    onWallpaperImageChanged: root.recordDesktopWallpaper()

    // ---- the Table card (rule 5.6) ------------------------------------------

    // Files live in a Table card, not on the wallpaper: Plasma's folder view
    // widget on ~/Desktop, added the first time a file is dropped on bare
    // wallpaper. It is a widget like any other (it moves, resizes, rides the
    // overlay and has its widget pie). It is added once only, ever: once the
    // user removes it, it stays removed (Dell test, 2026-12-01). New, Paste
    // and drops still land their files in ~/Desktop; the card comes back only
    // when the user adds a folder view widget themself (Add widget).
    // `tableCardAdded` is the marker; a `tableCard` id left over from before
    // it counts too.
    readonly property string cardPlugin: "org.kde.plasma.folder"

    function tableCard() {
        const id = Plasmoid.configuration.tableCard;
        const applets = Plasmoid.applets;
        for (let i = 0; i < applets.length; ++i) {
            if (applets[i].id === id && applets[i].pluginName === root.cardPlugin) {
                return applets[i];
            }
        }
        return null;
    }

    /// Adds the card at (x, y) unless it is there, as the widget picker adds
    /// a widget, showing the desktop folder.
    // Where the card first appears (rule 5.6, plate "Files live in a Table
    // card", artbook ed. 5.12): the top right, 620 × 420 px, 120 px from the
    // right edge and 150 px from the top.
    // Smaller on a small or portrait screen, so it stays on it (audit C-02).
    readonly property size cardSize: Qt.size(Math.max(200, Math.min(620, root.width - 32)), Math.max(160, Math.min(420, root.height - 150 - 16)))
    readonly property point cardPlace: Qt.point(Math.max(0, root.width - 120 - root.cardSize.width), 150)

    /// True when the card is there (added now or before), false when the
    /// user removed it.
    /// This Table shows its card.
    function hasCardShown() {
        return root.tableCard() !== null;
    }
    /// This Table added a card once (it may have been removed since).
    function hasCardAdded() {
        return Plasmoid.configuration.tableCardAdded === true || Plasmoid.configuration.tableCard >= 0;
    }
    /// [Table] TableCardShared (maintainer decision, 2026-12-08; audit C-01):
    /// every screen shares one card, so another screen's card counts here.
    /// Read afresh: a change must take effect even if its notification was
    /// not heard (shell#80, shell#96).
    function sharedCardElsewhere(method) {
        return Host.TableSettings.tableCardSharedNow() && Host.TableLaunchers.anyOther(root, method);
    }
    readonly property bool tableCardShared: Host.TableSettings.tableCardShared
    // Test aid: the setting as this Table now reads it (it changes on
    // KConfig's notification, a moment after the write).
    onTableCardSharedChanged: console.info(tableLog, "tick-tock-table: Table card shared", root.tableCardShared)

    /// The Table card is there, or can be added for what New or Paste makes.
    function cardCanShow() {
        if (root.tableCard() || root.sharedCardElsewhere("hasCardShown")) {
            return true;
        }
        if (root.sharedCardElsewhere("hasCardAdded")) {
            return false; // the shared card was removed on another screen
        }
        const removed = Plasmoid.configuration.tableCardAdded === true || Plasmoid.configuration.tableCard >= 0;
        return !removed && !Plasmoid.immutable;
    }

    function ensureTableCard() {
        if (root.tableCard()) {
            return true;
        }
        // Locked widgets: the files still land in ~/Desktop, no card is added.
        if (Plasmoid.immutable) {
            console.info(tableLog, "tick-tock-table: widgets are locked; not adding the Table card");
            return false;
        }
        if (Plasmoid.configuration.tableCardAdded === true || Plasmoid.configuration.tableCard >= 0) {
            console.info(tableLog, "tick-tock-table: the Table card was removed; not adding it again");
            return false;
        }
        // One shared card: another screen has it (or had it); the files land
        // in ~/Desktop, which that card shows.
        if (root.sharedCardElsewhere("hasCardAdded")) {
            console.info(tableLog, "tick-tock-table: the shared Table card is on another screen; not adding one here");
            return false;
        }
        const out = Plasmoid.corona.evaluateScript("var t = desktopById(" + Plasmoid.id + "); if (t) { "
            + "var w = t.addWidget('" + root.cardPlugin + "', " + Math.round(root.cardPlace.x) + ", " + Math.round(root.cardPlace.y)
            + ", " + root.cardSize.width + ", " + root.cardSize.height + "); "
            + "w.currentConfigGroup = ['General']; w.writeConfig('url', 'desktop:/'); print(w.id); }");
        const id = parseInt(String(out).trim());
        if (isNaN(id)) {
            console.warn("tick-tock-table: the Table card could not be added:", out);
            return false;
        }
        Plasmoid.configuration.tableCard = id;
        Plasmoid.configuration.tableCardAdded = true;
        Plasmoid.configuration.writeConfig();
        console.info(tableLog, "tick-tock-table: Table card added, widget", id);
        cardPlaced.restart();
        return true;
    }

    /// The card's folder view (plasma-desktop's folder package: its root's
    /// folderViewLayer holds the FolderView, with `model` and `view`, the
    /// GridView), or null.
    function cardView(applet) {
        const item = applet ? root.itemFor(applet) : null;
        const layer = item && item.folderViewLayer ? item.folderViewLayer.item : null;
        const view = layer ? layer.view : null;
        return view && view.model && view.view ? view : null;
    }
    // FolderModel's UrlRole (Qt.UserRole + 6; plasma-desktop's foldermodel.h,
    // the same in Plasma 6.6 and 6.8).
    readonly property int folderUrlRole: 256 + 6

    /// The row of the card's item at (x, y) on the Table, or -1.
    function cardRowAt(view, x, y) {
        const gv = view.view;
        const q = gv.mapFromItem(root, x, y);
        if (q.x < 0 || q.y < 0 || q.x >= gv.width || q.y >= gv.height) {
            return -1;
        }
        return gv.indexAt(q.x + gv.contentX, q.y + gv.contentY);
    }

    /// A right-press on a file or folder in the Table card: context pies'
    /// file pie (or folder pie) for it, or for the selection it is part of,
    /// as a hollow ring around the item (rule 2.32; context pies'
    /// ShowFileActionsAround, at the middle with an older context pies).
    /// It opens as clicked: a held press cannot drive a pie in another
    /// process. False when the press is not on an item, or context pies is
    /// not running: the widget pie opens instead.
    function openFilePie(container, x, y) {
        const applet = container.applet ? container.applet.plasmoid : null;
        if (!applet || applet.pluginName !== root.cardPlugin) {
            return false;
        }
        const view = root.cardView(applet);
        const row = view ? root.cardRowAt(view, x, y) : -1;
        if (row < 0) {
            return false;
        }
        const model = view.model;
        if (!model.isSelected(row)) {
            // For this one alone: setSelected() adds to what is selected.
            model.clearSelection();
            model.setSelected(row);
        }
        const urls = [];
        for (let r = 0; r < model.rowCount(); ++r) {
            if (model.isSelected(r)) {
                urls.push(Host.TableCard.localUrl(String(model.data(model.index(r, 0), root.folderUrlRole))));
            }
        }
        const cell = view.view.itemAtIndex(row);
        const local = cell ? cell.mapToItem(root, 0, 0) : Qt.point(x, y);
        const tl = root.mapToGlobal(local.x, local.y);
        const rect = Qt.rect(tl.x, tl.y, cell ? cell.width : 0, cell ? cell.height : 0);
        const at = Qt.point(rect.x + rect.width / 2, rect.y + rect.height / 2);
        if (!Host.TableCard.showFileActions(urls, rect)) {
            return false;
        }
        root.filePieFallback = Qt.point(x, y);
        root.filePieContainer = container;
        root.contextPieAskedAt = Date.now();
        console.info(tableLog, "tick-tock-table: file pie asked for", urls.length, "item(s) around", Math.round(rect.x) + "," + Math.round(rect.y) + " " + Math.round(rect.width) + "x" + Math.round(rect.height) + ", middle " + Math.round(at.x) + "," + Math.round(at.y) + ":", urls.map(u => root.fileName(u)).join(", "));
        return true;
    }
    property point filePieFallback
    property Item filePieContainer: null

    /// When context pies was last asked for a pie. Its answer comes within
    /// 5 s (TableCard, TableLaunchers; a first call on a slow machine takes
    /// more than 1.5 s); the widget pie stands in for a
    /// failed one only while the user can still be waiting for it, and not
    /// once another pie has opened.
    property double contextPieAskedAt: 0
    function fallbackWanted() {
        return Date.now() - root.contextPieAskedAt < 6000 && !(pieLoader.item && pieLoader.item.controller.open);
    }

    /// The desktop file id of the app a launcher widget starts, or "" when it
    /// starts something else.
    function launcherApp(container) {
        const applet = container && container.applet ? container.applet.plasmoid : null;
        if (!applet || applet.pluginName !== root.launcherPlugin) {
            return "";
        }
        const name = root.fileName(String(applet.configuration.url || ""));
        if (!name.endsWith(".desktop")) {
            return "";
        }
        const id = name.slice(0, -8);
        return Host.TableLaunchers.desktopFile(id) !== "" ? id : "";
    }

    /// A right-press on an app's launcher (maintainer decision, 2026-12-03):
    /// context pies' app-icon pie, whose More has the launcher's widget pie
    /// (ShowWidgetPie). It opens as clicked, like the file pie. False when
    /// this is no app launcher, or context pies is not running: the widget
    /// pie opens instead.
    function openAppPie(container, x, y) {
        const app = root.launcherApp(container);
        if (app === "") {
            return false;
        }
        const at = root.mapToGlobal(x, y);
        if (!Host.TableLaunchers.showAppPie(root, app, at)) {
            return false;
        }
        root.appPieContainer = container;
        root.appPieAt = Qt.point(x, y);
        root.contextPieAskedAt = Date.now();
        console.info(tableLog, "tick-tock-table: app pie asked for", app, "at", Math.round(x) + "," + Math.round(y));
        return true;
    }
    property Item appPieContainer: null
    property point appPieAt

    /// ShowWidgetPie: the widget pie of the launcher of `app` last
    /// right-clicked here.
    function showLauncherWidgetPie(app) {
        if (!root.appPieContainer || root.launcherApp(root.appPieContainer) !== app) {
            return false;
        }
        root.openWidgetPie(root.appPieContainer, root.appPieAt.x, root.appPieAt.y, false, root.widgetPieMode());
        return true;
    }

    /// CanRemoveLauncher and RemoveLauncher: the launcher of `app` last
    /// right-clicked here goes off this Table as its widget pie's Remove takes
    /// it (Plasma's notification can undo it). Its "remove" action, or null
    /// when there is no such launcher, or with widgets locked.
    function launcherRemoval(app) {
        const container = root.appPieContainer;
        if (Plasmoid.immutable || !container || root.launcherApp(container) !== app) {
            return null;
        }
        const remove = container.applet.plasmoid.internalAction("remove");
        return remove && remove.enabled ? remove : null;
    }
    function canRemoveLauncher(app) {
        return root.launcherRemoval(app) !== null;
    }
    function removeLauncher(app) {
        const remove = root.launcherRemoval(app);
        if (!remove) {
            return false;
        }
        console.info(tableLog, "tick-tock-table: RemoveLauncher", app, "on", root.screenName + ": widget", root.appPieContainer.applet.plasmoid.id);
        root.appPieContainer = null; // gone: a second call needs a new right-click
        remove.trigger();
        return true;
    }

    Connections {
        target: Host.TableLaunchers
        function onAppPieShown(opened, how) {
            // Every Table hears this; only the one that asked has a container.
            if (!root.appPieContainer) {
                return;
            }
            console.info(tableLog, "tick-tock-table: app pie", opened ? "opened by" : "not opened:", how);
            if (!opened && root.fallbackWanted()) {
                root.openWidgetPie(root.appPieContainer, root.appPieAt.x, root.appPieAt.y, false, root.widgetPieMode());
            }
        }
    }

    /// Test and debugging aid: where the card's container landed, once laid out.
    Timer {
        id: cardPlaced
        interval: 800
        onTriggered: {
            const kids = appletsLayout.children;
            for (let i = 0; i < kids.length; ++i) {
                const k = kids[i];
                if (k.applet && k.applet.plasmoid && k.applet.plasmoid.id === Plasmoid.configuration.tableCard) {
                    const p = k.mapToItem(root, 0, 0);
                    console.info(tableLog, "tick-tock-table: Table card at " + Math.round(p.x) + "," + Math.round(p.y) + " " + Math.round(k.width) + "x" + Math.round(k.height));
                    root.logCardItems();
                }
            }
        }
    }

    /// New ▸ Folder and New ▸ File: the next item to land is renamed in place.
    property bool renameWhenLanded: false
    property string pendingRename: ""
    property int renameTries: 0

    /// Opens the card's own inline rename on the item at `url`, once its folder
    /// view lists it (the folder's lister catches up a moment later).
    function renameInCard(url) {
        root.pendingRename = url;
        root.renameTries = 0;
        renameTimer.restart();
    }

    Timer {
        id: renameTimer
        interval: 150
        repeat: true
        onTriggered: {
            if (root.tryRenameInCard(root.pendingRename)) {
                stop();
            } else if (++root.renameTries > 30) {
                stop();
                console.warn("tick-tock-table: the Table card does not list", root.pendingRename, "to rename it");
            }
        }
    }

    function fileName(url) {
        return decodeURIComponent(url.replace(/\/+$/, "").split("/").pop());
    }

    function tryRenameInCard(url) {
        const card = root.tableCard();
        const item = card ? root.itemFor(card) : null;
        // Plasma's folder view widget (plasma-desktop's folder package): its
        // root's folderViewLayer holds the FolderView, with the model and
        // rename() that its own F2 uses.
        const layer = item && item.folderViewLayer ? item.folderViewLayer.item : null;
        const view = layer ? layer.view : null;
        if (!view || !view.model) {
            return false;
        }
        const model = view.model;
        // FolderModel's UrlRole: Qt.UserRole + 6 (plasma-desktop's foldermodel.h,
        // the same in Plasma 6.6 and 6.8).
        const urlRole = 256 + 6;
        for (let row = 0; row < model.rowCount(); ++row) {
            // By file name: the card lists ~/Desktop as desktop:/<name>, the
            // job reports file:///…/Desktop/<name>, percent-encoded.
            if (root.fileName(String(model.data(model.index(row, 0), urlRole))) === root.fileName(url)) {
                view.view.currentIndex = row;
                model.clearSelection();
                model.setSelected(row);
                view.rename();
                console.info(tableLog, "tick-tock-table: renaming in the Table card:", url);
                return true;
            }
        }
        return false;
    }

    /// A drop on bare wallpaper: local files land in the card's folder
    /// (true); anything else is Plasma's to handle (false).
    function landInTableCard(event) {
        const data = event.mimeData;
        const formats = data ? Array.from(data.formats || []) : [];
        if (!data || formats.indexOf("text/x-plasmoidservicename") >= 0 || formats.indexOf("text/uri-list") < 0) {
            return false;
        }
        const urls = Array.from(data.urls || [], String);
        const files = Host.TableCard.filesToLand(urls);
        console.info(tableLog, "tick-tock-table: drop on bare wallpaper:", urls.length, "URL(s),", files.length, "file(s) to land");
        if (files.length === 0) {
            return false;
        }
        root.ensureTableCard();
        const at = root.mapToGlobal(event.x, event.y);
        Host.TableCard.land(files, event.possibleActions, event.proposedAction, event.modifiers, at, root.Window.window);
        console.info(tableLog, "tick-tock-table: landing", files.length, "file(s) in the Table card");
        return true;
    }

    /// Test and debugging aid: each item the card shows, with its middle on
    /// the Table, as "name@x,y".
    property var loggedModel: null
    function logCardItems() {
        const view = root.cardView(root.tableCard());
        if (!view) {
            return;
        }
        // Log again when the card's items change or move (a rename sorts
        // them anew), or the places logged go stale.
        if (view.model !== root.loggedModel) {
            root.loggedModel = view.model;
            for (const signal of [view.model.layoutChanged, view.model.rowsInserted, view.model.rowsRemoved, view.model.rowsMoved, view.model.dataChanged, view.model.modelReset]) {
                signal.connect(() => cardItemsLog.restart());
            }
        }
        const out = [];
        for (let r = 0; r < view.model.rowCount(); ++r) {
            const cell = view.view.itemAtIndex(r);
            if (cell) {
                const m = cell.mapToItem(root, cell.width / 2, cell.height / 2);
                out.push(root.fileName(String(view.model.data(view.model.index(r, 0), root.folderUrlRole))) + "@" + Math.round(m.x) + "," + Math.round(m.y));
            }
        }
        console.info(tableLog, "tick-tock-table: card items:", out.join("; "));
    }
    Timer {
        id: cardItemsLog
        interval: 1200
        onTriggered: root.logCardItems()
    }

    Connections {
        target: Host.TableCard
        function onFilePieShown(opened, error) {
            console.info(tableLog, "tick-tock-table: file pie", opened ? "opened" : "not opened", error);
            // Context pies could not read the item: the widget pie instead.
            if (!opened && root.filePieContainer && root.fallbackWanted()) {
                root.openWidgetPie(root.filePieContainer, root.filePieFallback.x, root.filePieFallback.y, false, root.widgetPieMode());
            }
            root.filePieContainer = null;
        }
        function onLanded(url) {
            console.info(tableLog, "tick-tock-table: landed in the Table card:", url);
            cardItemsLog.restart();
            if (root.renameWhenLanded) {
                root.renameWhenLanded = false;
                root.renameInCard(String(url));
            }
        }
        // Test and debugging aid: each card job's result (drop, paste, new).
        function onFinished(ok, error) {
            if (ok) {
                console.info(tableLog, "tick-tock-table: card job finished");
            } else {
                console.warn("tick-tock-table: card job failed:", error);
            }
        }
    }

    function callKWin(path, iface, member, args, signature) {
        DBus.SessionBus.asyncCall({
            service: "org.kde.KWin",
            path: path,
            interface: iface,
            member: member,
            arguments: args,
            signature: signature,
        });
    }

    // ---- widgets ------------------------------------------------------------

    /// Adds a widget through plasmashell's scripting API, which is what the
    /// shell package's layout.js uses too.
    function addWidget(plugin) {
        return Plasmoid.corona.evaluateScript("var t = desktopById(" + Plasmoid.id + "); if (t) t.addWidget('" + plugin + "');");
    }

    /// The widget container at (x, y) in the widget layer, if any.
    function widgetAt(x, y) {
        const kids = appletsLayout.children;
        for (let i = 0; i < kids.length; ++i) {
            const k = kids[i];
            if (k.visible && k.applet !== undefined && x >= k.x && x < k.x + k.width && y >= k.y && y < k.y + k.height) {
                return k;
            }
        }
        return null;
    }

    function widgetCount() {
        const kids = appletsLayout.children;
        let n = 0;
        for (let i = 0; i < kids.length; ++i) {
            if (kids[i].applet !== undefined && !kids[i].isOverlayHost) {
                ++n;
            }
        }
        return n;
    }

    function findOverlay() {
        const applets = Plasmoid.applets;
        for (let i = 0; i < applets.length; ++i) {
            if (applets[i].pluginName === root.overlayPlugin) {
                return root.itemFor(applets[i]);
            }
        }
        return null;
    }

    function ensureOverlay() {
        let item = root.findOverlay();
        if (!item && !Plasmoid.immutable) {
            // A Table made after the first start (a new screen) has no
            // overlay from layout.js; add it the same way.
            root.addWidget(root.overlayPlugin);
            item = root.findOverlay();
        }
        if (item && item !== root.overlay) {
            item.table = root;
            root.overlay = item;
            console.info(tableLog, "tick-tock-table: widget overlay ready on", root.screenName);
        }
        if (item) {
            root.ensureOverlayShortcut();
        }
    }

    /// Meta+Space (rule 5.7) on the first screen's overlay when no overlay
    /// holds a shortcut. A Table with no screen number (Plasmoid.screen is -1
    /// on the Dell after a login, though the Table is shown) counts as the
    /// first: only a Table on a later screen leaves it to the first. layout.js sets it only when it first lays out the
    /// Table, so an overlay added again later (one removed as a card on the
    /// Dell) had none. A shortcut an overlay already has is left alone, and so is
    /// one kglobalaccel knows with no key (the person unbound it).
    function ensureOverlayShortcut() {
        if (!root.firstScreen || Plasmoid.immutable) {
            return;
        }
        const scriptHead = "var p = '" + root.overlayPlugin + "'; ";
        // The one-time move of [Table] OverlaySummonKey into Plasma's binding:
        // false unbinds this Table's own overlay shortcut (nothing else in
        // Plasma's shortcuts), true leaves it; then the move is marked done
        // and only Plasma's binding decides.
        const move = Host.TableSettings.summonKeyMove();
        if (move === 1) {
            Plasmoid.corona.evaluateScript(scriptHead + "var ds = desktops(); for (var i = 0; i < ds.length; ++i) { var ws = ds[i].widgets(p); "
                + "for (var j = 0; j < ws.length; ++j) { ws[j].globalShortcut = ''; } }");
            console.info(tableLog, "tick-tock-table: widget overlay shortcut unbound: [Table] OverlaySummonKey was off");
        }
        if (move !== 0) {
            Host.TableSettings.markSummonKeyMoved();
            if (move === 1) {
                return; // do not bind it again in the same breath
            }
        }
        // Meta+Space only for an overlay whose action kglobalaccel has never
        // known: one the person unbound in System Settings, Shortcuts, is
        // known with no key, and stays unbound. Nothing is read or written in
        // kglobalshortcutsrc but the read.
        const ids = String(Plasmoid.corona.evaluateScript(scriptHead + "var held = false; var ids = []; "
            + "var ds = desktops(); for (var i = 0; i < ds.length; ++i) { var ws = ds[i].widgets(p); "
            + "for (var j = 0; j < ws.length; ++j) { if (ws[j].globalShortcut != '') { held = true; } ids.push(ws[j].id); } } "
            + "print(held ? 'held' : ids.join(','))")).trim();
        if (ids === "held" || ids === "") {
            return;
        }
        for (const id of ids.split(",")) {
            if (Host.TableSettings.overlayShortcutKnown(Number(id))) {
                return;
            }
        }
        const out = String(Plasmoid.corona.evaluateScript(scriptHead + "var t = desktopById(" + Plasmoid.id + "); "
            + "if (t && t.widgets(p).length > 0) { t.widgets(p)[0].globalShortcut = 'Meta+Space'; print('set'); }")).trim();
        if (out === "set") {
            console.info(tableLog, "tick-tock-table: widget overlay shortcut Meta+Space set on", root.screenName);
        }
    }

    function toggleOverlay() {
        if (root.overlay) {
            root.overlay.toggle();
        }
    }

    /// Called by the overlay: hands it the widget layer, or takes it back.
    /// Takes the overlay applet's container, if the layout made one, out of
    /// the widget layer. That container holds the overlay itself, so lifting
    /// the layer into the overlay would put the overlay inside its own window:
    /// Kirigami's theme then propagates in a circle and plasmashell dies of a
    /// stack overflow (the maintainer's session, 2026-12-04, after a restart).
    function parkOverlayHost() {
        const kids = appletsLayout.children;
        for (let i = kids.length - 1; i >= 0; --i) {
            if (kids[i].isOverlayHost === true) {
                kids[i].parent = overlayHolder;
                console.info(tableLog, "tick-tock-table: overlay's own container set aside");
            }
        }
    }

    /// Never shown (see parkOverlayHost).
    Item {
        id: overlayHolder
        visible: false
    }

    function liftInto(target) {
        root.parkOverlayHost();
        widgetLayer.parent = target;
        root.lifted = true;
        shownLog.restart();
    }
    function putBack() {
        widgetLayer.parent = tableArea;
        root.lifted = false;
        shownLog.restart();
    }

    Connections {
        target: Plasmoid
        function onScreenChanged() {
            // Assigned late (or moved): the first screen's Table holds Meta+Space.
            Qt.callLater(root.ensureOverlayShortcut);
            root.enrollActivity();
        }
        function onAppletsChanged() {
            Qt.callLater(root.ensureOverlay);
            shownLog.restart();
        }
    }

    Timer {
        // Applets are restored after the containment; look once the Table has
        // settled.
        interval: 1500
        running: true
        onTriggered: {
            root.ensureOverlay();
            shownLog.restart();
        }
    }

    // ---- app launchers (exit check 5.5) ---------------------------------------

    // Plasma's own launcher widget, set from an app's desktop file.
    readonly property string launcherPlugin: "org.kde.plasma.icon"
    Component.onDestruction: {
        Host.TableLaunchers.remove(root);
        Host.TableActivities.withdraw(root);
    }

    /// AddLauncher (org.ticktock.Table, through Host.TableLaunchers): adds a
    /// launcher for the app whose desktop file is `path`, unless this Table
    /// has one for it. Where Plasma places a new widget (PLACEHOLDER: no
    /// document says where a pinned launcher lands).
    function addLauncher(path, id) {
        const url = "file://" + path;
        const out = String(Plasmoid.corona.evaluateScript("var t = desktopById(" + Plasmoid.id + "); if (t) { "
            + "var ws = t.widgets('" + root.launcherPlugin + "'); var dup = false; "
            + "for (var i = 0; i < ws.length; ++i) { ws[i].currentConfigGroup = ['General']; "
            + "if (ws[i].readConfig('url') == " + JSON.stringify(url) + ") { dup = true; } } "
            + "if (dup) { print('duplicate'); } else { var w = t.addWidget('" + root.launcherPlugin + "'); "
            + "w.currentConfigGroup = ['General']; w.writeConfig('url', " + JSON.stringify(url) + "); w.reloadConfig(); print('added ' + w.id); } }")).trim();
        console.info(tableLog, "tick-tock-table: AddLauncher", id, "on", root.screenName + ":", out || "no Table");
        return out.indexOf("added") === 0;
    }

    /// Test and debugging aid: every widget container the Table shows, as
    /// "plugin@x,y wxh", once laid out after start and after any change.
    function logShownWidgets() {
        const kids = appletsLayout.children;
        const shown = [];
        for (let i = 0; i < kids.length; ++i) {
            const k = kids[i];
            if (k.applet !== undefined && k.applet && k.visible) {
                shown.push(k.applet.plasmoid.pluginName + "@" + Math.round(k.x) + "," + Math.round(k.y) + " " + Math.round(k.width) + "x" + Math.round(k.height));
            }
        }
        console.info(tableLog, "tick-tock-table: widgets shown:", shown.length > 0 ? shown.join("; ") : "none");
        cardItemsLog.restart(); // the card's too, if it is there
    }
    Timer {
        id: shownLog
        interval: 1000
        onTriggered: root.logShownWidgets()
    }

    // ---- layout ---------------------------------------------------------------

    Item {
        id: tableArea
        anchors.fill: parent

        // The widget layer keeps fixed geometry, so lifting it into the overlay
        // window and putting it back never relayouts the widgets.
        Item {
            id: widgetLayer
            x: root.availableScreenRect ? root.availableScreenRect.x : 0
            y: root.availableScreenRect ? root.availableScreenRect.y : 0
            width: root.availableScreenRect ? root.availableScreenRect.width : root.width
            height: root.availableScreenRect ? root.availableScreenRect.height : root.height

            DragDrop.DropArea {
                id: dropArea
                anchors.fill: parent
                preventStealing: true
                onDragEnter: event => {
                    if (Plasmoid.immutable) {
                        event.ignore();
                    }
                }
                onDragMove: event => {
                    appletsLayout.showPlaceHolderAt(Qt.rect(event.x - appletsLayout.minimumItemWidth / 2,
                                                            event.y - appletsLayout.minimumItemHeight / 2,
                                                            appletsLayout.minimumItemWidth,
                                                            appletsLayout.minimumItemHeight));
                }
                onDragLeave: appletsLayout.hidePlaceHolder()
                onDrop: event => {
                    // Files land in the Table card (rule 5.6); widgets from
                    // the picker and anything else are Plasma's.
                    appletsLayout.hidePlaceHolder();
                    if (root.landInTableCard(event)) {
                        event.accept(event.proposedAction);
                        return;
                    }
                    root.processMimeData(event.mimeData,
                                         event.x - appletsLayout.placeHolder.width / 2,
                                         event.y - appletsLayout.placeHolder.height / 2);
                    event.accept(event.proposedAction);
                    appletsLayout.hidePlaceHolder();
                }
            }

            ContainmentLayoutManager.AppletsLayout {
                id: appletsLayout
                anchors.fill: parent
                relayoutLock: width !== root.availableScreenRect.width || height !== root.availableScreenRect.height || keySize.width <= 0
                // The layout is keyed by the screen's size. A Table with no
                // screen yet (-1) has a 0x0 screenGeometry; the output's own
                // size stands in, so nothing is saved under 0x0 (the Dell,
                // 2026-12-05: positions saved there were lost, and the widgets
                // packed into the corner once the screen was real).
                readonly property size keySize: root.screenGeometry.width > 0 && root.screenGeometry.height > 0
                    ? Qt.size(root.screenGeometry.width, root.screenGeometry.height) : Qt.size(root.Screen.width, root.Screen.height)
                configKey: "ItemGeometries-" + Math.round(keySize.width) + "x" + Math.round(keySize.height)
                // What a size with no layout of its own starts from. The
                // 0x0 key is where earlier versions saved layouts made before
                // the Table had a screen, so they are found again.
                fallbackConfigKey: "ItemGeometries-0x0"
                containment: Plasmoid
                containmentItem: root
                // The overlay is a containment held by the Table, not a widget
                // on it.
                acceptsAppletCallback: (applet, x, y) => applet.pluginName !== root.overlayPlugin
                // The pie replaces Plasma's edit mode as the way in (case study
                // p. 58): a press and hold on bare wallpaper opens the Table pie.
                // Widgets still move after a press and hold on themselves until
                // the widget pie (rule 2.39) takes over.
                editModeCondition: Plasmoid.immutable ? ContainmentLayoutManager.AppletsLayout.Locked : ContainmentLayoutManager.AppletsLayout.Manual
                minimumItemWidth: Kirigami.Units.gridUnit * 3
                minimumItemHeight: minimumItemWidth
                cellWidth: Kirigami.Units.iconSizes.small
                cellHeight: cellWidth
                defaultItemWidth: cellWidth * 6
                defaultItemHeight: cellHeight * 6

                appletContainerComponent: ContainmentLayoutManager.BasicAppletContainer {
                    id: container
                    readonly property string widgetId: applet ? String(applet.plasmoid.id) : ""
                    // The overlay's own applet is the overlay's host, never a
                    // widget on the Table. acceptsAppletCallback refuses it
                    // only when it is added; at start the layout makes a
                    // container for every applet the Table already has,
                    // without asking (plasma-workspace appletslayout.cpp,
                    // componentComplete, 6.6 and 6.8). On the Dell that drew
                    // it at 0,0 as a 96 x 96 card the user could remove.
                    // Such a container is never shown and takes no input.
                    readonly property bool isOverlayHost: !!applet && applet.plasmoid.pluginName === root.overlayPlugin
                    // The widget pie is the way in (rule 2.39): no edit mode
                    // on a press and hold; Resize turns the handles on.
                    editModeCondition: Plasmoid.immutable || root.lockedWidgets.indexOf(widgetId) >= 0
                                       ? ContainmentLayoutManager.ItemContainer.Locked : ContainmentLayoutManager.ItemContainer.Manual
                    configOverlaySource: "ResizeOverlay.qml"
                    // Overlay only (rule 2.39): shown only while lifted.
                    visible: !isOverlayHost && (root.lifted || root.overlayOnlyWidgets.indexOf(widgetId) < 0)
                    enabled: !isOverlayHost
                    onAppletChanged: {
                        applet.visible = true;
                        Qt.callLater(root.parkOverlayHost);
                    }
                    onEditModeChanged: root.resizing = editMode ? container : (root.resizing === container ? null : root.resizing)

                    // A keyboard path to each widget's pie (rules 1.8, 2.18;
                    // audit P-06): Tab and Shift+Tab move a focus ring over
                    // the widgets, and Menu or Shift+F10 opens the focused
                    // one's pie at its centre. A widget that takes focus
                    // itself keeps its keys; Tab leaves it as usual.
                    activeFocusOnTab: !isOverlayHost && visible
                    // A group named for its widget, so a screen reader says
                    // which widget Tab reached (Phase 7.1; with no role it is
                    // a "filler" and says nothing). The widget's own controls
                    // are inside it.
                    Accessible.role: Accessible.Grouping
                    Accessible.name: applet ? applet.plasmoid.title : ""
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Menu || (event.key === Qt.Key_F10 && (event.modifiers & Qt.ShiftModifier))) {
                            event.accepted = true;
                            root.openWidgetPieAtCentre(container, false, root.keyboardPieMode());
                        }
                    }
                    onActiveFocusChanged: {
                        if (activeFocus) {
                            const c = container.mapToItem(root, container.width / 2, container.height / 2);
                            console.info(tableLog, "tick-tock-table: keyboard focus on widget", applet ? applet.plasmoid.title : "", "at", Math.round(c.x) + "," + Math.round(c.y));
                        }
                    }
                    // Lifted while held to move (the integration session's
                    // decision, 2026-12-10): from the moment the hold is
                    // reached until it is let go, the widget scales up a
                    // little over a soft shadow, and drops back on release.
                    // With reduced motion (Plasma's animation speed off) only
                    // the shadow, no scale. PLACEHOLDER values (no theme key
                    // for a lift yet): 1.04 times, a 120 ms ease, the shadow
                    // in the theme's shadow colour, blurred and 6 px down.
                    readonly property bool lifted: holdDrag.heldItem === container
                    readonly property real liftScale: lifted && Host.TableSettings.allEffects > 0 ? 1.04 : 1
                    scale: liftScale
                    transformOrigin: Item.Center
                    Behavior on scale {
                        NumberAnimation {
                            duration: 120 * Host.TableSettings.allEffects
                            easing.type: Easing.OutCubic
                        }
                    }
                    layer.enabled: lifted
                    layer.smooth: true
                    layer.effect: MultiEffect {
                        autoPaddingEnabled: true
                        shadowEnabled: true
                        shadowColor: Themes.ActiveTheme.theme?.colors?.shadow ?? "#73000000"
                        shadowBlur: 0.8
                        shadowVerticalOffset: 6
                    }
                    onLiftedChanged: console.info(tableLog, "tick-tock-table: widget", widgetId, lifted ? "lifted, scale" : "set down, scale",
                                                  lifted && Host.TableSettings.allEffects > 0 ? 1.04 : 1, "shadow", lifted)

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -3
                        z: 1001
                        visible: container.activeFocus
                        color: "transparent"
                        radius: 6
                        antialiasing: true
                        border.width: 2
                        border.color: Kirigami.Theme.highlightColor
                    }

                    // The pie wins (maintainer decision, open point 15): a
                    // right-click on any widget opens its widget pie, even on
                    // a widget that takes right-clicks itself. Only the right
                    // button: left clicks, the wheel, touch and pen still
                    // reach the widget (a finger's hold: holdDrag below). Off
                    // while the resize handles are up.
                    MouseArea {
                        anchors.fill: parent
                        z: 1000
                        acceptedButtons: Qt.RightButton
                        enabled: !container.editMode && !container.isOverlayHost
                        // One stroke (rule 1.10): the press grabs this area,
                        // so the button's moves and release come here and
                        // drive the pie, as the input surface does on bare
                        // wallpaper.
                        onPressed: mouse => {
                            const p = mapToItem(root, mouse.x, mouse.y);
                            // A file or folder in the Table card opens its
                            // file pie (context pies), as in Dolphin.
                            if (root.openFilePie(container, p.x, p.y)) {
                                return;
                            }
                            // A launcher opens its app-icon pie.
                            if (root.openAppPie(container, p.x, p.y)) {
                                return;
                            }
                            root.openWidgetPie(container, p.x, p.y, true, root.widgetPieMode());
                        }
                        onPositionChanged: mouse => root.pieStroke("move", mapToItem(root, mouse.x, mouse.y))
                        onReleased: mouse => root.pieStroke("release", mapToItem(root, mouse.x, mouse.y))
                        // A lost grab ends the stroke where it was: the pie
                        // stays open as clicked.
                        onCanceled: root.pieStroke("cancel", null)
                    }
                }
                placeHolder: ContainmentLayoutManager.PlaceHolder {}

                // Bare wallpaper: every input here belongs to the Table pie.
                // Below the widgets, so a widget keeps its own input: the
                // layout makes their containers after this item, so they
                // stack above it at the same z. Not below the layout itself
                // (a negative z): the layout comes first then, and it takes
                // every touch (it ignores mouse presses, not touches), so a
                // touch press and hold never reached the pie (audit I-02).
                Loader {
                    id: inputLoader
                    z: 0
                    anchors.fill: parent
                    // While lifted, only the widgets' input comes here (their
                    // pie); empty space belongs to the overlay's closer below.
                    // Loaded by path, so a missing org.ticktock.input module
                    // leaves the Table working without its pie.
                    source: pieLoader.status === Loader.Ready ? "PieInputSurface.qml" : ""
                    onLoaded: {
                        // Meta+Space's holds are the shared ones too.
                        if (item.timings) {
                            Host.OverlayRouter.holdMs = item.timings.overlayHoldMs;
                            Host.OverlayRouter.spreadHoldMs = item.timings.overlaySpreadHoldMs;
                            console.info(tableLog, "tick-tock-table: overlay hold", Host.OverlayRouter.holdMs, "ms, spread hold", Host.OverlayRouter.spreadHoldMs, "ms");
                        }
                        item.controller = Qt.binding(() => pieLoader.item ? pieLoader.item.controller : null);
                        item.containmentMask = bareWallpaper;
                    }
                }
                // Which input this surface takes: none while a widget shows
                // its resize handles (a press elsewhere ends that, in
                // AppletsLayout); while lifted, only input over widgets;
                // otherwise all of it. A widget that takes a press itself
                // keeps it; one that does not passes it here, to its pie.
                QtObject {
                    id: bareWallpaper
                    function contains(point: point): bool {
                        if (root.resizing) {
                            return false;
                        }
                        return root.lifted ? root.widgetAt(point.x, point.y) !== null : true;
                    }
                }
                Connections {
                    target: inputLoader.item
                    function onSummonRequested(kind, x, y, held, mode) {
                        if (kind !== "context") {
                            return;
                        }
                        // Another process's pie is open (the Timepiece's, a
                        // context pie): this press fell through it, so it
                        // closes that pie and opens nothing here, as a click
                        // outside a menu does (live walk LW-13).
                        if (Host.TableActivePie.open && !(pieLoader.item && pieLoader.item.controller.open)) {
                            Host.TableActivePie.dismissOthers();
                            return;
                        }
                        // Menu and Shift+F10 have no position (the intent's
                        // 0,0): the pie opens at the focused item (rule 2.18).
                        if (inputLoader.item.activeInput === "keyboard") {
                            root.openFromKeyboard(held, mode);
                            return;
                        }
                        const p = inputLoader.item.mapToItem(root, x, y);
                        const widget = root.widgetAt(x, y);
                        // A finger on a widget that takes no touch itself: its
                        // hold is holdDrag's, like every widget's.
                        if (widget && inputLoader.item.activeInput === "touch-screen" && holdDrag.touching) {
                            return;
                        }
                        if (widget) {
                            root.openWidgetPie(widget, p.x, p.y, held, mode);
                        } else {
                            root.openTablePie(p.x, p.y, held, mode);
                        }
                    }
                }

                // Moving a widget (maintainer decision, 2026-12-10): press and
                // hold on it, then drag; letting go drops it, and the layout
                // saves the place. Mouse and touch, with the shell's one press
                // and hold: the input matrix's touch-screen timing. A press
                // that moves or lets go sooner stays the widget's own.
                Host.WidgetHoldDrag {
                    id: holdDrag
                    layout: appletsLayout
                    readonly property var timing: inputLoader.item && typeof inputLoader.item.holdTiming === "function"
                        ? inputLoader.item.holdTiming("touch-screen") : ({})
                    // The shared press and hold where the matrix's touch row
                    // gives none of its own; the vocabulary's 500 ms and 12 px
                    // with no input module at all.
                    readonly property var shared: inputLoader.item ? inputLoader.item.timings : undefined
                    holdMs: root.timingValue(timing.ms, root.timingValue(shared?.pressHoldMs, 500))
                    tolerance: root.timingValue(timing.tolerance, root.timingValue(shared?.pressHoldDistance, 12))
                    // On the Table only, not lifted into the overlay; never
                    // with the widgets locked, a widget locked in place, the
                    // overlay's host, or a widget showing its resize handles.
                    enabled: !root.lifted && !Plasmoid.immutable
                    movable: container => !container.isOverlayHost && !container.editMode && root.resizing === null
                        && root.lockedWidgets.indexOf(container.widgetId) < 0
                    // A finger held on a widget, an app icon or a file (rule
                    // 2.18): the pie its right-click opens.
                    touchHeld: (container, x, y, owner) => root.touchHeld(container, appletsLayout.mapToItem(root, appletsLayout.mapFromItem(null, x, y)), owner)
                    onStrokeMoved: (x, y) => root.touchStroke("move", appletsLayout.mapToItem(root, appletsLayout.mapFromItem(null, x, y)))
                    onStrokeReleased: (x, y, moved) => root.touchStroke(moved ? "choose" : "rest", appletsLayout.mapToItem(root, appletsLayout.mapFromItem(null, x, y)))
                    onStrokeCancelled: undo => root.touchStroke(undo ? "undo" : "cancel", null)
                    onHeld: container => console.info(tableLog, "tick-tock-table: widget", container.widgetId, "held; a drag moves it")
                    onStarted: container => {
                        // A touch hold opened the widget's pie: the drag is a
                        // move, not a pick.
                        const c = pieLoader.item ? pieLoader.item.controller : null;
                        if (c && c.open) {
                            c.dismiss();
                        }
                        appletsLayout.releaseSpace(container);
                    }
                    onMoved: container => appletsLayout.showPlaceHolderForItem(container)
                    onDropped: container => {
                        appletsLayout.hidePlaceHolder();
                        appletsLayout.positionItem(container);
                        appletsLayout.save();
                        console.info(tableLog, "tick-tock-table: widget", container.widgetId, "placed at",
                                     Math.round(container.x) + "," + Math.round(container.y));
                    }
                }

                // While lifted into the overlay, a click on empty space puts
                // everything back (rule 5.2).
                MouseArea {
                    z: -2 // below the input surface, which takes input over widgets
                    anchors.fill: parent
                    enabled: root.lifted
                    visible: root.lifted
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: root.toggleOverlay()
                }
            }
        }
    }

    // The theme's ambiance (rule 1.18), played once: by the one Table
    // elected for it (Host.TableActivities). Loaded by path, so a missing
    // module only silences it.
    Loader {
        id: ambianceLoader
        active: root.playsAmbiance
        source: "TableAmbiance.qml"
        onLoaded: item.screenGeometry = Qt.binding(() => Qt.rect(root.Screen.virtualX, root.Screen.virtualY, root.width, root.height))
        onStatusChanged: {
            if (status === Loader.Error) {
                console.warn("tick-tock-table: the ambiance needs org.kde.taskmanager, org.kde.plasma.private.mpris, org.kde.plasma.workspace.dbus and org.ticktock.themes; the Table stays silent");
            }
        }
    }

    Loader {
        id: pieLoader
        source: "TablePieWindow.qml"
        onStatusChanged: {
            if (status === Loader.Error) {
                console.warn("tick-tock-table: the Table pie needs the QML modules org.ticktock.pieengine, org.ticktock.input, org.ticktock.controls and org.ticktock.themes");
            }
        }
    }

    Connections {
        target: pieLoader.item ? pieLoader.item.controller : null
        function onActivated(path, type, args) {
            // After the pie's surface is gone, so a surface the action opens
            // (the overlay) gets the keyboard focus. A closure of its own:
            // Qt.callLater(f, ...) runs f once per event-loop turn with the
            // last arguments, which would drop an earlier activation.
            Qt.callLater(() => root.runAction(path, type, args));
        }
        // Test and debugging aid: each submenu as it opens, as "x,y:id@angle,...".
        function onChanged() {
            const levels = pieLoader.item.controller.levels;
            if (levels.length > root.loggedDepth) {
                const l = levels[levels.length - 1];
                console.info(tableLog, "tick-tock-table: submenu", l.label, "open at", Math.round(l.x) + "," + Math.round(l.y) + ":"
                             + l.slices.map(s => s.id + "@" + Math.round(s.center)).join(","));
                // Where each slice is, whatever the level's form: a child
                // arc turns to stay on screen (tick-tock-pie-engine#94), so
                // a direction from the level's point does not find it.
                console.info(tableLog, "tick-tock-table: submenu", l.label, "points:",
                             l.slices.filter(s => s.iconX !== undefined).map(s => s.id + "=" + Math.round(s.iconX) + "," + Math.round(s.iconY)).join(";"));
            }
            root.loggedDepth = levels.length;
        }
        // Lock in place and Overlay only are switches (menu format 2): the pie
        // reports the new state and, on a click, stays open (rule 2.26).
        function onToggled(path, checked, binding, type, args) {
            switch (type) {
            case "widget.lock":
                root.setListed("lockedWidgets", args.widget, checked);
                root.redimWidgetPie(checked);
                break;
            case "widget.overlay-only":
                root.setListed("overlayOnlyWidgets", args.widget, checked);
                break;
            default:
                console.warn("tick-tock-table: no host switch for", type);
            }
        }
        function onClosed(reason) {
            console.info(tableLog, "tick-tock-table: pie closed, reason", reason);
        }
    }

    Component.onCompleted: {
        root.defaultToDial();
        root.carryOverWallpaperScope();
        Host.TableLaunchers.add(root);
        root.enrollActivity();
        console.info(tableLog, "tick-tock-table: the Table is ready on", root.screenName);
    }
}

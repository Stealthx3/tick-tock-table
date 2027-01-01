// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table pie on Plasma's own desktop (the maintainer, 2026-12-17): when a
// screen's layout in the Table's settings is Plasma's Desktop or Folder View
// instead of the Table, the same summons open the same Table pie there.
//
// Plasma's containment is not changed or copied. The Table's containment
// action (org.ticktock.tablepie, the shell package's right-button action for
// desktops) puts this item over it when it loads, as a child of Plasma's own
// containment item, and takes it away with it:
//   - bare desktop: tick-tock-input's PieInputArea, so a right-click, a
//     two-finger tap, a press and hold, the pen's barrel button open the
//     Table pie in each input's mode, and one stroke can choose; a left
//     click, the wheel and drops go on to Plasma's folder view below;
//   - a file or folder icon: context pies' file pie (as in the Table card),
//     else Plasma's own menu for it;
//   - a widget: the widget pie, as on the Table;
//   - the Menu key: Plasma's containment passes it to the containment
//     action, which calls summonFromAction here.
// What only the Table has (the widget overlay, a widget's Lock in place and
// Overlay only) stays in its slot, dimmed, and says why. Settings opens the
// desktop's settings (where the layout goes back to the Table) and Plasma's
// own menu.

pragma ComponentBehavior: Bound

import QtQml
import QtQuick
import QtQuick.Window

import org.kde.taskmanager as TaskManager
import org.kde.plasma.workspace.dbus as DBus
import org.kde.kcmutils as KCM

import org.ticktock.table as Table
import org.ticktock.table.host as Host
import org.ticktock.input
// Its context-menu guard for this process (see the Table's main.qml).
import org.ticktock.pieengine as PieEngine

Item {
    id: guest

    LoggingCategory {
        id: tableLog
        name: "org.ticktock.table"
        defaultLogLevel: LoggingCategory.Warning
    }

    /// Plasma's containment item (the root of its package's main.qml) and
    /// the containment, set by the containment action that made this.
    property Item containmentItem: null
    property QtObject containment: null
    /// That containment action (TablePieAction): Plasma's own menu.
    property QtObject plugin: null

    anchors.fill: parent
    // Over everything Plasma's containment draws; where this takes nothing
    // (containmentMask below), input goes on to it.
    z: 100000

    readonly property string overlayPlugin: "org.ticktock.table.overlay"
    readonly property string launcherPlugin: "org.kde.plasma.icon"
    /// The Table pie window, loaded on first use.
    readonly property var pieWindow: pieLoader.item
    property string lastPieKind: ""
    property int loggedDepth: 0
    /// Where the Table pie last opened, in this item's coordinates.
    property point pieAt: Qt.point(0, 0)

    readonly property string screenName: {
        let n = guest.containment ? guest.containment.screen : -1;
        if (n < 0) {
            n = Qt.application.screens.findIndex(s => s.name === guest.Screen.name);
        }
        return i18ndc("tick-tock-table", "a screen by its number", "Screen %1", Math.max(n, 0) + 1);
    }
    readonly property string outputName: guest.Screen.name
    readonly property bool onCurrentActivity: {
        const current = Host.TableActivities.currentActivity;
        const mine = guest.containment ? (guest.containment.activity ?? "") : "";
        return current === "" || mine === "" || mine === current;
    }
    readonly property bool editMode: !!guest.containment && !!guest.containment.corona && guest.containment.corona.editMode

    TaskManager.VirtualDesktopInfo {
        id: virtualDesktops
    }

    Host.ScreenLayout {
        id: screenLayout
        screenName: guest.Screen.name
        onApplied: (ok, description) => {
            console.info(tableLog, "tick-tock-table: screens", ok ? "now" : "refused; still", description);
            if (ok && (guest.screensAsked === "mirror" || guest.screensAsked === "only-this")) {
                guest.askKeepScreens();
            }
            guest.screensAsked = "";
        }
        onReverted: (ok, description) => console.info(tableLog, "tick-tock-table: screens reverted", ok ? "to" : "refused; still", description)
    }
    property string screensAsked: ""
    Timer {
        id: screensRevert
        interval: 15000
        onTriggered: {
            if (guest.pieWindow && guest.pieWindow.controller.open && guest.lastPieKind === "Screens") {
                guest.pieWindow.controller.dismiss();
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
                label: i18ndc("tick-tock-table", "the pie after a screen change", "Keep this layout?"),
                description: i18ndc("tick-tock-table", "the pie after a screen change", "Reverts in 15 seconds"),
                items: [
                    { id: "keep", label: i18ndc("tick-tock-table", "keeps the new screen layout", "Keep"), icon: "tt-check", action: { type: "table.screens.keep", args: {} } },
                    { id: "revert", label: i18ndc("tick-tock-table", "goes back to the old screen layout", "Revert"), icon: "tt-undo", action: { type: "table.screens.revert", args: {} } },
                ],
            },
        };
        const x = Math.max(0, Math.min(guest.width - 1, guest.pieAt.x));
        const y = Math.max(0, Math.min(guest.height - 1, guest.pieAt.y));
        guest.pieWidget = null;
        guest.openPie("Screens", JSON.stringify(doc), x, y, guest.pieMode("mouse"), false);
        screensRevert.restart();
    }

    // ---- Plasma's folder view ------------------------------------------------

    /// Plasma's folder view on this desktop (plasma-desktop's folder package,
    /// the Desktop and Folder View layouts: its root's folderViewLayer holds
    /// the FolderView, with `model`, `view` (the GridView) and rename()), or
    /// null on a desktop that shows no folder.
    function folderView() {
        return guest.shownFolder;
    }
    // Plasma's Folder View layout shows ~/Desktop; its Desktop layout (the
    // same package) loads no folder view at all. A binding: the layer loads
    // once the screen's panels are in.
    readonly property var shownFolder: {
        const c = guest.containmentItem;
        const layer = c && c.folderViewLayer ? c.folderViewLayer.item : null;
        const view = layer ? layer.view : null;
        return view && view.model && view.view ? view : null;
    }
    // FolderModel's UrlRole (Qt.UserRole + 6; plasma-desktop's foldermodel.h,
    // the same in Plasma 6.6 and 6.8).
    readonly property int folderUrlRole: 256 + 6

    /// The folder view shows ~/Desktop, where New and Paste put their files.
    function showsDesktopFolder() {
        const view = guest.folderView();
        if (!view) {
            return false;
        }
        const url = String(view.url || "");
        return url.startsWith("desktop:") || url.replace(/\/+$/, "") === String(Host.TableCard.folder()).replace(/\/+$/, "");
    }

    /// The model row of the file or folder icon at (x, y) in this item, or -1.
    function fileRowAt(x, y) {
        const view = guest.folderView();
        if (!view || !view.visible) {
            return -1;
        }
        const gv = view.view;
        const q = gv.mapFromItem(guest, x, y);
        if (q.x < 0 || q.y < 0 || q.x >= gv.width || q.y >= gv.height) {
            return -1;
        }
        const index = gv.indexAt(q.x + gv.contentX, q.y + gv.contentY);
        if (index < 0) {
            return -1;
        }
        const cell = gv.itemAtIndex(index);
        if (!cell || cell.blank) {
            return -1;
        }
        // The desktop places its icons freely through Plasma's positioner,
        // which is the view's model there: map its index to the folder's row.
        const positioner = gv.model;
        const row = positioner && typeof positioner.map === "function" ? positioner.map(index) : index;
        return row >= 0 ? row : -1;
    }

    function fileName(url) {
        return decodeURIComponent(url.replace(/\/+$/, "").split("/").pop());
    }

    // ---- widgets on Plasma's desktop ----------------------------------------

    /// The container Plasma's layout made for `applet`, or null.
    function containerFor(applet) {
        const item = guest.containmentItem && typeof guest.containmentItem.itemFor === "function" ? guest.containmentItem.itemFor(applet) : null;
        const container = item ? item.parent : null;
        return container && container.applet === item ? container : null;
    }

    /// The widget container at (x, y) in this item, if any (not the Table's
    /// overlay applet, which a layout switch brings along unseen).
    function widgetAt(x, y) {
        const applets = guest.containment ? guest.containment.applets : [];
        for (let i = 0; i < applets.length; ++i) {
            const a = applets[i];
            if (!a || a.pluginName === guest.overlayPlugin) {
                continue;
            }
            const k = guest.containerFor(a);
            if (!k || !k.visible) {
                continue;
            }
            const p = k.mapToItem(guest, 0, 0);
            if (x >= p.x && x < p.x + k.width && y >= p.y && y < p.y + k.height) {
                return k;
            }
        }
        return null;
    }

    /// The Table's overlay applet came along with the layout switch (Plasma
    /// moves every applet to the new containment). It is the Table's and does
    /// nothing here: its container is never shown and takes no input. It is
    /// kept, so the Table finds it again when the layout goes back.
    function hideOverlayHost() {
        const applets = guest.containment ? guest.containment.applets : [];
        for (let i = 0; i < applets.length; ++i) {
            const a = applets[i];
            if (a && a.pluginName === guest.overlayPlugin) {
                const k = guest.containerFor(a);
                if (k && k.visible) {
                    k.visible = false;
                    k.enabled = false;
                    console.info(tableLog, "tick-tock-table: on Plasma's desktop: the Table's overlay applet is hidden");
                }
            }
        }
    }
    Connections {
        target: guest.containment
        function onAppletAdded() {
            Qt.callLater(guest.hideOverlayHost);
        }
    }
    Timer {
        // Plasma's layout makes the containers after the applets load.
        running: true
        interval: 500
        repeat: true
        property int tries: 0
        onTriggered: {
            guest.hideOverlayHost();
            if (++tries >= 10) {
                stop();
            }
        }
    }

    // ---- input ----------------------------------------------------------------

    /// A hold timing value from the input matrix, else `fallback`.
    function pieMode(input) {
        const area = inputArea;
        const mode = typeof area.modeFor === "function" ? area.modeFor(input) : -1;
        return mode >= 0 ? mode : (input === "keyboard" ? 1 : 0);
    }

    /// Bare desktop: not an icon, not a widget, and not while Plasma's own
    /// edit mode is on (its handles and toolbox are Plasma's).
    function bareAt(x, y) {
        return !guest.editMode && guest.widgetAt(x, y) === null && guest.fileRowAt(x, y) < 0;
    }

    // Bare desktop: every input here belongs to the Table pie. Input it has
    // no binding for (a left click, the wheel) goes on to the folder view.
    // It takes the keyboard focus only while a pie is open (see openPie):
    // otherwise the folder view keeps it, for its own keys, and the Menu key
    // comes through the containment action.
    PieInputArea {
        id: inputArea
        anchors.fill: parent
        controller: pieLoader.item ? pieLoader.item.controller : null
        containmentMask: QtObject {
            function contains(point: point): bool {
                // While a pie of the Table's is open, it holds every input.
                if (pieLoader.item && pieLoader.item.controller.open) {
                    return true;
                }
                return guest.bareAt(point.x, point.y);
            }
        }
        onSummonRequested: (kind, x, y, held, mode) => {
            if (kind !== "context") {
                return;
            }
            // Another process's pie is open: this press closes it and
            // opens nothing, as on the Table (live walk LW-13).
            if (Host.TableActivePie.open && !(pieLoader.item && pieLoader.item.controller.open)) {
                Host.TableActivePie.dismissOthers();
                return;
            }
            if (inputArea.activeInput === "keyboard") {
                guest.openFromKeyboard(held, mode);
                return;
            }
            guest.openTablePie(x, y, held, mode);
        }
    }

    // Icons and widgets: a right-press opens the file pie or the widget pie,
    // as in the Table card and on the Table. Only the right button: left
    // clicks, the wheel, touch and pen reach Plasma's folder view and the
    // widgets as before (a finger's hold on an icon: iconHold below).
    MouseArea {
        id: itemCatcher
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        enabled: !guest.editMode
        containmentMask: QtObject {
            function contains(point: point): bool {
                return !guest.editMode && (guest.widgetAt(point.x, point.y) !== null || guest.fileRowAt(point.x, point.y) >= 0);
            }
        }
        onPressed: mouse => {
            const widget = guest.widgetAt(mouse.x, mouse.y);
            if (widget) {
                if (guest.openAppPie(widget, mouse.x, mouse.y)) {
                    return;
                }
                guest.openWidgetPie(widget, mouse.x, mouse.y, true, guest.pieMode("mouse"));
                return;
            }
            guest.openFilePie(mouse.x, mouse.y, mouse.modifiers);
        }
        onPositionChanged: mouse => guest.pieStroke("move", Qt.point(mouse.x, mouse.y))
        onReleased: mouse => guest.pieStroke("release", Qt.point(mouse.x, mouse.y))
        onCanceled: guest.pieStroke("cancel", null)
    }

    // A finger held on a file, folder or app icon (rule 2.18): the pie its
    // right-click opens, and on through it in one stroke (rule 2.17). Plasma's
    // own hold there (its menu, or moving the launcher) comes later and is
    // replaced. Plasma's other widgets keep Plasma's hold, which moves them.
    Host.WidgetHoldDrag {
        id: iconHold
        surface: guest
        readonly property var timing: typeof inputArea.holdTiming === "function" ? inputArea.holdTiming("touch-screen") : ({})
        holdMs: timing.ms ?? GestureValues.pressHoldMs
        tolerance: timing.tolerance ?? GestureValues.pressHoldDistance
        touchHeld: (container, x, y, owner) => {
            const p = guest.mapFromItem(null, x, y);
            if (guest.editMode || (owner !== "" && owner !== "press-and-hold") || (pieLoader.item && pieLoader.item.controller.open)) {
                return "";
            }
            const widget = guest.widgetAt(p.x, p.y);
            const file = !widget && guest.fileRowAt(p.x, p.y) >= 0;
            if (!file && !(widget && guest.isLauncher(widget))) {
                return "";
            }
            iconHold.takeTouch();
            contextStroke.begin(guest.mapToGlobal(p.x, p.y));
            if (file) {
                guest.openFilePie(p.x, p.y, 0);
                if (!guest.filePieAsked) {
                    contextStroke.cancel(false); // Plasma's own menu for it
                }
            } else if (!guest.openAppPie(widget, p.x, p.y)) {
                contextStroke.cancel(false);
                guest.openWidgetPie(widget, p.x, p.y, false, guest.pieMode("touch-screen"));
            }
            return "stroke";
        }
        onStrokeMoved: (x, y) => contextStroke.move(guest.mapToGlobal(guest.mapFromItem(null, x, y)))
        onStrokeReleased: (x, y, moved) => contextStroke.release(guest.mapToGlobal(guest.mapFromItem(null, x, y)), moved)
        onStrokeCancelled: undo => contextStroke.cancel(undo)
    }
    Host.ContextStroke {
        id: contextStroke
    }
    function isLauncher(container) {
        const applet = container.applet ? container.applet.plasmoid : null;
        return !!applet && applet.pluginName === guest.launcherPlugin && String(applet.configuration.url || "").endsWith(".desktop");
    }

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

    /// The containment action (Plasma's right-button action for this
    /// desktop): a press Plasma's containment gets itself. That is the Menu
    /// key (Plasma passes it on as a right-press with no position), or a
    /// right-click while Plasma's edit mode is on. (x, y) in this item.
    function summonFromAction(x, y, keyboard) {
        console.info(tableLog, "tick-tock-table: on Plasma's desktop: the containment action at", Math.round(x) + "," + Math.round(y), keyboard ? "(keyboard)" : "");
        if (keyboard) {
            guest.openFromKeyboard(false, guest.pieMode("keyboard"));
            return;
        }
        const widget = guest.widgetAt(x, y);
        if (widget) {
            guest.openWidgetPie(widget, x, y, false, guest.pieMode("mouse"));
        } else {
            guest.openTablePie(x, y, false, guest.pieMode("mouse"));
        }
    }

    /// Menu or Shift+F10 with nothing selected: the Table pie at the middle of
    /// the desktop (rule 2.18, as on the Table's free area).
    function openFromKeyboard(held, mode) {
        guest.openTablePie(Math.round(guest.width / 2), Math.round(guest.height / 2), held, mode);
    }

    // ---- the file pie ------------------------------------------------------

    property double contextPieAskedAt: 0
    property bool filePieAsked: false
    property point filePieAt

    /// A right-press on a file or folder icon: context pies' file pie (or
    /// folder pie) for it, or for the selection it is part of, as a ring
    /// around the icon; as in the Table card. Without context pies, Plasma's
    /// own menu for it, as before.
    function openFilePie(x, y, modifiers) {
        const view = guest.folderView();
        const row = guest.fileRowAt(x, y);
        if (!view || row < 0) {
            console.info(tableLog, "tick-tock-table: on Plasma's desktop: no icon at", Math.round(x) + "," + Math.round(y));
            return;
        }
        const model = view.model;
        if (!model.isSelected(row)) {
            model.clearSelection();
            model.setSelected(row);
        }
        const urls = [];
        for (let r = 0; r < model.rowCount(); ++r) {
            if (model.isSelected(r)) {
                urls.push(Host.TableCard.localUrl(String(model.data(model.index(r, 0), guest.folderUrlRole))));
            }
        }
        const gv = view.view;
        const q = gv.mapFromItem(guest, x, y);
        const cell = gv.itemAtIndex(gv.indexAt(q.x + gv.contentX, q.y + gv.contentY));
        const local = cell ? cell.mapToItem(guest, 0, 0) : Qt.point(x, y);
        const tl = guest.mapToGlobal(local.x, local.y);
        const rect = Qt.rect(tl.x, tl.y, cell ? cell.width : 0, cell ? cell.height : 0);
        guest.filePieAt = Qt.point(x, y);
        if (Host.TableCard.showFileActions(urls, rect)) {
            guest.filePieAsked = true;
            guest.contextPieAskedAt = Date.now();
            console.info(tableLog, "tick-tock-table: on Plasma's desktop: file pie asked for", urls.length, "item(s) around",
                         Math.round(rect.x) + "," + Math.round(rect.y) + " " + Math.round(rect.width) + "x" + Math.round(rect.height) + ":",
                         urls.map(u => guest.fileName(u)).join(", "));
            return;
        }
        guest.openPlasmaFileMenu(cell, modifiers);
    }

    /// Plasma's own menu for the selected icons (the folder view's), the
    /// fallback when context pies is not there or opened nothing.
    function openPlasmaFileMenu(cell, modifiers) {
        const view = guest.folderView();
        if (!view) {
            return;
        }
        console.info(tableLog, "tick-tock-table: on Plasma's desktop: Plasma's own menu for the icon");
        view.model.openContextMenu(cell ? cell : view, modifiers || 0);
    }

    Connections {
        target: Host.TableCard
        function onFilePieShown(opened, error) {
            if (!guest.filePieAsked) {
                return;
            }
            guest.filePieAsked = false;
            console.info(tableLog, "tick-tock-table: on Plasma's desktop: file pie", opened ? "opened" : "not opened", error);
            if (!opened && Date.now() - guest.contextPieAskedAt < 6000) {
                const view = guest.folderView();
                if (view) {
                    const gv = view.view;
                    const q = gv.mapFromItem(guest, guest.filePieAt.x, guest.filePieAt.y);
                    guest.openPlasmaFileMenu(gv.itemAtIndex(gv.indexAt(q.x + gv.contentX, q.y + gv.contentY)), 0);
                }
            }
        }
        function onLanded(url) {
            if (guest.renameWhenLanded) {
                guest.renameWhenLanded = false;
                guest.renameInFolder(String(url));
            }
        }
    }

    // ---- New: named in place in Plasma's folder view ------------------------

    property bool renameWhenLanded: false
    property string pendingRename: ""
    property int renameTries: 0
    Timer {
        id: renameTimer
        interval: 150
        repeat: true
        onTriggered: {
            if (guest.tryRename(guest.pendingRename)) {
                stop();
            } else if (++guest.renameTries > 30) {
                stop();
                console.warn("tick-tock-table: Plasma's folder view does not list", guest.pendingRename, "to rename it");
            }
        }
    }
    function renameInFolder(url) {
        guest.pendingRename = url;
        guest.renameTries = 0;
        renameTimer.restart();
    }
    function tryRename(url) {
        const view = guest.folderView();
        if (!view) {
            return false;
        }
        const model = view.model;
        const gv = view.view;
        for (let row = 0; row < model.rowCount(); ++row) {
            if (guest.fileName(String(model.data(model.index(row, 0), guest.folderUrlRole))) === guest.fileName(url)) {
                // The view's index of the row: through the positioner, when
                // it places the icons (it maps the view's index to a row only).
                const positioner = gv.model;
                let index = row;
                if (positioner && typeof positioner.map === "function") {
                    index = -1;
                    for (let i = 0; i < gv.count; ++i) {
                        if (positioner.map(i) === row) {
                            index = i;
                            break;
                        }
                    }
                }
                if (index < 0) {
                    return false;
                }
                gv.currentIndex = index;
                model.clearSelection();
                model.setSelected(row);
                view.rename();
                console.info(tableLog, "tick-tock-table: on Plasma's desktop: renaming", url);
                return true;
            }
        }
        return false;
    }

    // ---- the Table pie ------------------------------------------------------

    function tableState() {
        const ids = virtualDesktops.desktopIds;
        const names = virtualDesktops.desktopNames;
        const desktops = [];
        for (let i = 0; i < ids.length; ++i) {
            desktops.push({ id: String(ids[i]), name: names[i] || ("Desktop " + (i + 1)) });
        }
        const folder = guest.showsDesktopFolder();
        return {
            layout: Host.TableSettings.pieLayout("table"),
            screenName: guest.screenName,
            screenCount: Qt.application.screens.length,
            desktops: desktops,
            currentDesktop: String(virtualDesktops.currentDesktop),
            widgetsLocked: guest.containment.immutable,
            widgets: Host.TableScreens.widgets(guest.containment),
            // The widget overlay is the Table's (the core dims it and says why).
            overlayAvailable: false,
            // Paste and New land in ~/Desktop, which Plasma's folder view shows
            // here; dimmed on a desktop that shows another folder or none.
            canPaste: folder && Host.TableCard.canPaste(),
            canCreateFiles: folder,
            canChangeScreens: screenLayout.canChange,
            screenMode: screenLayout.mode,
            canArrangeScreens: true,
            canCreateDesktop: true,
            slideshow: guest.containment.wallpaperPlugin === "org.kde.slideshow",
            dialAvailable: Host.TablePackages.installed("Plasma/Wallpaper", "org.ticktock.table.dial"),
            plasmaDesktop: true,
        };
    }

    function openTablePie(x, y, held, mode) {
        guest.pieWidget = null;
        guest.pieAt = Qt.point(x, y);
        guest.openPie("Table", Host.TableI18n.menu(Table.TablePieMenu.document(guest.tableState())), x, y, mode, held);
    }

    /// ShowTablePieAt (org.ticktock.Table): the home pie's Context slice
    /// where no window is, as on the Table.
    function showTablePieAt(gx, gy) {
        const x = gx - guest.Screen.virtualX;
        const y = gy - guest.Screen.virtualY;
        if (!guest.onCurrentActivity || x < 0 || y < 0 || x >= guest.width || y >= guest.height) {
            return false;
        }
        if (guest.windowAt(gx, gy) !== null) {
            return false;
        }
        const widget = guest.widgetAt(x, y);
        console.info(tableLog, "tick-tock-table: ShowTablePieAt", gx + "," + gy, "on Plasma's desktop on", guest.screenName + ":", widget ? "widget pie" : "Table pie");
        if (widget) {
            guest.openWidgetPie(widget, Math.round(x), Math.round(y), false, guest.pieMode("mouse"));
        } else {
            guest.openTablePie(Math.round(x), Math.round(y), false, guest.pieMode("mouse"));
        }
        return true;
    }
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
        filterHidden: true
        filterMinimized: true
    }

    /// Pin ▸ Add to Table (AddLauncher) when this screen's desktop is Plasma's:
    /// the launcher goes on it, as Plasma's widget explorer would add it.
    function addLauncher(path, id) {
        const url = "file://" + path;
        const out = String(guest.containment.corona.evaluateScript("var t = desktopById(" + guest.containment.id + "); if (t) { "
            + "var ws = t.widgets('" + guest.launcherPlugin + "'); var dup = false; "
            + "for (var i = 0; i < ws.length; ++i) { ws[i].currentConfigGroup = ['General']; "
            + "if (ws[i].readConfig('url') == " + JSON.stringify(url) + ") { dup = true; } } "
            + "if (dup) { print('duplicate'); } else { var w = t.addWidget('" + guest.launcherPlugin + "'); "
            + "w.currentConfigGroup = ['General']; w.writeConfig('url', " + JSON.stringify(url) + "); w.reloadConfig(); print('added ' + w.id); } }")).trim();
        console.info(tableLog, "tick-tock-table: AddLauncher", id, "on Plasma's desktop on", guest.screenName + ":", out || "no desktop");
        return out.indexOf("added") === 0;
    }

    // ---- the widget pie -----------------------------------------------------

    property Item pieWidget: null
    property var pieWidgetActions: []

    function ownActions(applet) {
        const actions = [];
        const own = applet.contextualActions;
        for (let i = 0; i < own.length; ++i) {
            const a = own[i];
            if (a && a.visible && !a.separator && !a.isSeparator && String(a.text || "").replace(/&/g, "").trim() !== "") {
                actions.push({ label: a.text, icon: a.icon.name, enabled: a.enabled, name: a.objectName, index: i });
            }
        }
        return actions;
    }

    function widgetState(container) {
        const applet = container.applet.plasmoid;
        const actions = guest.ownActions(applet);
        const keys = Table.TablePieMenu.ownActionKeys(actions);
        for (let k = 0; k < actions.length; ++k) {
            actions[k].key = keys[k];
        }
        guest.pieWidgetActions = actions;
        return {
            layout: Host.TableSettings.pieLayout("widget"),
            id: String(applet.id),
            name: applet.title,
            widgetsLocked: guest.containment.immutable,
            locked: false,
            overlayOnly: false,
            hasSettings: applet.hasConfigurationInterface,
            otherScreens: Host.TableScreens.otherScreens(applet),
            actions: actions,
            plasmaDesktop: true,
        };
    }

    function openWidgetPie(container, x, y, held, mode) {
        guest.pieWidget = container;
        guest.openPie("widget", Host.TableI18n.menu(Table.TablePieMenu.widgetDocument(guest.widgetState(container))), x, y, mode, held);
    }

    /// The desktop file id of the app a launcher widget starts, or "" when it
    /// starts something else, as on the Table.
    function launcherApp(container) {
        const applet = container && container.applet ? container.applet.plasmoid : null;
        if (!applet || applet.pluginName !== guest.launcherPlugin) {
            return "";
        }
        const name = guest.fileName(String(applet.configuration.url || ""));
        if (!name.endsWith(".desktop")) {
            return "";
        }
        const id = name.slice(0, -8);
        return Host.TableLaunchers.desktopFile(id) !== "" ? id : "";
    }

    /// A launcher's right-press: context pies' app-icon pie, as on the Table.
    property Item appPieContainer: null
    property point appPieAt
    function openAppPie(container, x, y) {
        const app = guest.launcherApp(container);
        if (app === "" || !Host.TableLaunchers.showAppPie(guest, app, guest.mapToGlobal(x, y))) {
            return false;
        }
        guest.appPieContainer = container;
        guest.appPieAt = Qt.point(x, y);
        guest.contextPieAskedAt = Date.now();
        return true;
    }
    function showLauncherWidgetPie(app) {
        if (!guest.appPieContainer) {
            return false;
        }
        guest.openWidgetPie(guest.appPieContainer, guest.appPieAt.x, guest.appPieAt.y, false, guest.pieMode("mouse"));
        return true;
    }
    /// CanRemoveLauncher and RemoveLauncher: the launcher of `app` last
    /// right-clicked here goes off this desktop as its widget pie's Remove takes
    /// it (Plasma's notification can undo it). Its "remove" action, or null
    /// when there is no such launcher, or with widgets locked.
    function launcherRemoval(app) {
        const container = guest.appPieContainer;
        if (guest.containment.immutable || !container || guest.launcherApp(container) !== app) {
            return null;
        }
        const remove = container.applet.plasmoid.internalAction("remove");
        return remove && remove.enabled ? remove : null;
    }
    function canRemoveLauncher(app) {
        return guest.launcherRemoval(app) !== null;
    }
    function removeLauncher(app) {
        const remove = guest.launcherRemoval(app);
        if (!remove) {
            return false;
        }
        console.info(tableLog, "tick-tock-table: RemoveLauncher", app, "on Plasma's desktop on", guest.screenName + ": widget", guest.appPieContainer.applet.plasmoid.id);
        guest.appPieContainer = null; // gone: a second call needs a new right-click
        remove.trigger();
        return true;
    }
    Connections {
        target: Host.TableLaunchers
        function onAppPieShown(opened, how) {
            if (!guest.appPieContainer) {
                return;
            }
            console.info(tableLog, "tick-tock-table: on Plasma's desktop: app pie", opened ? "opened by" : "not opened:", how);
            if (!opened && Date.now() - guest.contextPieAskedAt < 6000 && !(pieLoader.item && pieLoader.item.controller.open)) {
                guest.openWidgetPie(guest.appPieContainer, guest.appPieAt.x, guest.appPieAt.y, false, guest.pieMode("mouse"));
            }
        }
    }

    // ---- opening the pie and running its actions -------------------------------

    function openPie(kind, json, x, y, mode, held) {
        guest.lastPieKind = kind;
        if (!pieLoader.item) {
            console.warn("tick-tock-table: the pie cannot open:", pieLoader.errorString);
            return;
        }
        const win = pieLoader.item;
        Host.TableSurfaces.watch(win, "pie");
        if (!win.visible) {
            Host.TableSurfaces.place(win, guest.Screen.name);
        }
        win.width = guest.width;
        win.height = guest.height;
        const ids = virtualDesktops.desktopIds;
        win.desktops = ids.map((id, i) => ({ id: String(id), name: virtualDesktops.desktopNames[i] || ("Desktop " + (i + 1)) }));
        win.currentDesktop = String(virtualDesktops.currentDesktop);
        win.screenGeometry = Qt.rect(guest.Screen.virtualX, guest.Screen.virtualY, guest.width, guest.height);
        if (kind === "Table") {
            win.backdropOnAll = true;
            const wallpaper = guest.containmentItem ? guest.containmentItem.wallpaper : null;
            const image = wallpaper && guest.containment.wallpaperPlugin === "org.kde.image" && wallpaper.configuration ? String(wallpaper.configuration.Image || "") : "";
            if (image !== "") {
                win.backdrop = image.indexOf(":") > 0 ? image : "file://" + image;
            } else if (wallpaper && wallpaper.visible && typeof wallpaper.grabToImage === "function") {
                wallpaper.grabToImage(result => {
                    win.backdropGrab = result;
                    win.backdrop = result.url;
                }, Qt.size(Math.max(1, Math.round(guest.width / 4)), Math.max(1, Math.round(guest.height / 4))));
            }
        }
        guest.loggedDepth = 1;
        win.strokeHeld = held === true;
        if ("zoomKey" in win.controller) {
            win.controller.zoomKey = kind === "widget" ? "widget" : "table";
        }
        if (!win.controller.summonJson(json, x, y, mode, false, held === true)) {
            console.warn("tick-tock-table: the", kind, "pie was refused:", win.controller.lastError);
            return;
        }
        win.visible = true;
        if (!win.strokeHeld) {
            win.takeKeyboard();
        }
        // If KWin does not hand the pie's surface the keyboard (as on the
        // Table, seen for a pie opened by a press on a widget), it stays with
        // this window: the input area takes the focus while the pie is open,
        // so Esc and the pie's keys still reach it, and gives it back to
        // what had it (the folder view) when the pie closes.
        if (!inputArea.activeFocus) {
            guest.focusBefore = guest.Window.activeFocusItem;
            inputArea.forceActiveFocus();
        }
        const levels = win.controller.levels;
        const slices = levels.length > 0 ? levels[levels.length - 1].slices : [];
        const doc = JSON.parse(json).menu;
        const at = Math.round(x) + "," + Math.round(y) + ":" + slices.map(s => doc.items[s.index].id + "@" + Math.round(s.center)).join(",");
        // The same lines as the Table's, so its tests read both.
        console.info(tableLog, "tick-tock-table: on Plasma's desktop:", kind, "pie opened", held ? "held" : "as clicked", "mode", mode);
        console.info(tableLog, "tick-tock-table:", kind, "pie open at", at, "hub", doc.label);
        console.info(tableLog, "tick-tock-table:", kind, "pie dimmed:", doc.items.filter(i => i.enabled === false).map(i => i.id).join(",") || "-");
        guest.loggedDepth = levels.length;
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

    function runAction(path, type, args) {
        console.info(tableLog, "tick-tock-table: chose", path.join("/"), type, JSON.stringify(args));
        const c = guest.containment;
        switch (type) {
        case "table.add-widget":
            c.internalAction("add widgets").trigger();
            break;
        case "table.widgets.edit":
            c.corona.editMode = true;
            break;
        case "table.widget.remove": {
            const applet = c.applets.find(a => String(a.id) === args.widget && a.pluginName !== guest.overlayPlugin);
            if (applet) {
                applet.internalAction("remove").trigger();
            }
            break;
        }
        case "table.settings":
            c.internalAction("configure").trigger();
            break;
        case "table.plasma-menu":
            // Once the pie's surface is gone: a menu that opens while it is
            // still up closes when it goes, as it takes the focus back.
            guest.plasmaMenuPending = true;
            guest.showPendingPlasmaMenu();
            break;
        case "table.wallpaper":
            if (args.do === "dial") {
                c.wallpaperPlugin = "org.ticktock.table.dial";
            } else if (args.do === "choose") {
                c.internalAction("configure").trigger();
            } else if (args.do === "slideshow") {
                c.wallpaperPlugin = "org.kde.slideshow";
            } else if (args.do === "next") {
                const wallpaper = guest.containmentItem ? guest.containmentItem.wallpaper : null;
                const actions = wallpaper ? wallpaper.contextualActions : [];
                if (actions.length > 0) {
                    actions[actions.length - 1].trigger();
                }
            }
            break;
        case "table.desktop.activate": {
            const index = virtualDesktops.desktopIds.map(String).indexOf(args.desktop);
            if (index >= 0) {
                guest.callKWin("/KWin", "org.kde.KWin", "setCurrentDesktop", [new DBus.int32(index + 1)], "(i)");
            }
            break;
        }
        case "table.desktop.new":
            guest.callKWin("/VirtualDesktopManager", "org.kde.KWin.VirtualDesktopManager", "createDesktop",
                           [new DBus.uint32(virtualDesktops.numberOfDesktops), new DBus.string("")], "(us)");
            break;
        case "table.screens":
            if (args.mode === "arrange") {
                KCM.KCMLauncher.openSystemSettings("kcm_kscreen");
            } else if (screenLayout.apply(args.mode)) {
                guest.screensAsked = args.mode;
            }
            break;
        case "table.screens.keep":
            screensRevert.stop();
            screenLayout.keep();
            break;
        case "table.screens.revert":
            screensRevert.stop();
            screenLayout.revert();
            break;
        case "table.new":
            // Created at once, then named in place in Plasma's folder view,
            // as on the Table's card (maintainer decision, 2026-11-30).
            guest.renameWhenLanded = true;
            if (args.kind === "folder") {
                Host.TableCard.createFolder();
            } else {
                Host.TableCard.createFile();
            }
            break;
        case "table.paste":
            if (!Host.TableCard.paste(guest.Window.window)) {
                console.warn("tick-tock-table: nothing to paste");
            }
            break;
        case "widget.configure":
        case "widget.resize":
        case "widget.remove":
        case "widget.action":
        case "widget.other-screen":
            guest.widgetAction(type, args);
            break;
        default:
            console.warn("tick-tock-table: on Plasma's desktop: no host action for", type);
        }
    }

    /// The item that had the keyboard focus before a pie opened.
    property Item focusBefore: null
    property bool plasmaMenuPending: false
    function showPendingPlasmaMenu() {
        if (!guest.plasmaMenuPending || (pieLoader.item && pieLoader.item.visible)) {
            return;
        }
        guest.plasmaMenuPending = false;
        if (!guest.plugin || !guest.plugin.showPlasmaMenu(guest.pieAt.x, guest.pieAt.y)) {
            console.warn("tick-tock-table: Plasma's menu cannot open here");
        }
    }
    Connections {
        target: pieLoader.item
        function onVisibleChanged() {
            Qt.callLater(guest.showPendingPlasmaMenu);
        }
    }

    function widgetAction(type, args) {
        const container = guest.pieWidget;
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
            // Plasma's own handles on its own container.
            container.editMode = true;
            break;
        case "widget.remove":
            applet.internalAction("remove").trigger();
            break;
        case "widget.other-screen":
            console.info(tableLog, "tick-tock-table: widget", args.widget, "to screen", args.screen,
                         Host.TableScreens.moveToScreen(applet, args.screen) ? "moved" : "not moved");
            break;
        case "widget.action": {
            const now = guest.ownActions(applet);
            const keys = Table.TablePieMenu.ownActionKeys(now);
            const at = keys.indexOf(args.action);
            if (at >= 0) {
                applet.contextualActions[now[at].index].trigger();
            }
            break;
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
            Qt.callLater(() => guest.runAction(path, type, args));
        }
        function onChanged() {
            const levels = pieLoader.item.controller.levels;
            if (levels.length > guest.loggedDepth) {
                const l = levels[levels.length - 1];
                console.info(tableLog, "tick-tock-table: submenu", l.label, "open at", Math.round(l.x) + "," + Math.round(l.y) + ":"
                             + l.slices.map(s => s.id + "@" + Math.round(s.center)).join(","));
                console.info(tableLog, "tick-tock-table: submenu", l.label, "points:",
                             l.slices.filter(s => s.iconX !== undefined).map(s => s.id + "=" + Math.round(s.iconX) + "," + Math.round(s.iconY)).join(";"));
            }
            guest.loggedDepth = levels.length;
        }
        function onToggled(path, checked, binding, type, args) {
            console.warn("tick-tock-table: on Plasma's desktop: no host switch for", type);
        }
        function onClosed(reason) {
            console.info(tableLog, "tick-tock-table: pie closed, reason", reason);
            if (inputArea.activeFocus) {
                if (guest.focusBefore) {
                    guest.focusBefore.forceActiveFocus();
                } else {
                    inputArea.focus = false; // nothing had it
                }
            }
            guest.focusBefore = null;
        }
    }

    /// Test and debugging aid: each icon the folder view shows, with its
    /// middle in this item, as "name@x,y".
    function logIcons() {
        const view = guest.folderView();
        if (!view) {
            console.info(tableLog, "tick-tock-table: on Plasma's desktop: no folder view");
            return;
        }
        const gv = view.view;
        const out = [];
        for (let i = 0; i < gv.count; ++i) {
            const cell = gv.itemAtIndex(i);
            if (cell && !cell.blank) {
                const positioner = gv.model;
                const row = positioner && typeof positioner.map === "function" ? positioner.map(i) : i;
                if (row >= 0) {
                    const m = cell.mapToItem(guest, cell.width / 2, cell.height / 2);
                    out.push(guest.fileName(String(view.model.data(view.model.index(row, 0), guest.folderUrlRole))) + "@" + Math.round(m.x) + "," + Math.round(m.y));
                }
            }
        }
        console.info(tableLog, "tick-tock-table: on Plasma's desktop: icons:", out.join("; ") || "none");
    }
    Timer {
        id: iconsLog
        interval: 1500
        onTriggered: guest.logIcons()
    }
    onShownFolderChanged: iconsLog.restart()
    Connections {
        target: guest.shownFolder ? guest.shownFolder.model : null
        function onRowsInserted() {
            iconsLog.restart();
        }
        function onRowsRemoved() {
            iconsLog.restart();
        }
        function onLayoutChanged() {
            iconsLog.restart();
        }
        function onDataChanged() {
            iconsLog.restart();
        }
    }

    Component.onCompleted: {
        Host.TableLaunchers.add(guest);
        iconsLog.start();
        console.info(tableLog, "tick-tock-table: the Table pie is ready on Plasma's desktop",
                     guest.containment ? guest.containment.pluginName : "?", "on", guest.screenName);
    }
    Component.onDestruction: Host.TableLaunchers.remove(guest)
}

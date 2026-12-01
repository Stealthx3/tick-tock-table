// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The widget overlay (artbook rules 5.2 and 5.7, plate p. 119; case study
// "The widget overlay"): a second containment, held by each screen's Table,
// shown on a layer-shell surface above the windows. Summoning it dims the
// windows and lifts the Table's widgets to the front, fully usable; the
// windows never move. Summoning it again, Esc or a click on empty space puts
// everything back.
//
// Summons: the Table pie's Widgets slice (the Table calls toggle()) and
// Meta+Space, which layout.js sets as this containment's global shortcut
// (Plasma's own "activate widget" shortcut, through kglobalaccel), routed
// by org.ticktock.table.host's OverlayRouter: a tap on the screen in use,
// held on every screen. Other triggers (the four-finger pinch) reach the
// router over D-Bus (see overlayrouter.h and docs/status.md).
//
// Look (artbook ed. 5.12/5.13): the dim rgba(6,8,12,0.62) over KWin's blur
// (24 px in the book; KWin's blur strength is its own global setting).

import QtQuick
import QtQuick.Window

import org.kde.plasma.plasmoid
import org.kde.layershell as LayerShell

import org.ticktock.table as Table
import org.ticktock.table.host as Host

ContainmentItem {
    id: root

    /// The Table that holds this overlay; set by the Table.
    property Item table: null
    readonly property bool shown: overlayWindow.visible
    /// The screen of its Table, by name: where a summon on that screen opens it.
    readonly property string screenName: root.table ? root.table.Screen.name : ""

    // Every screen's overlay registers with the one router, which knows the
    // screen in use and the held summon (rules 5.2, 5.7, 5.9).
    onTableChanged: {
        if (root.table) {
            Host.OverlayRouter.add(root, Plasmoid.id);
        }
    }
    Component.onDestruction: Host.OverlayRouter.remove(root)

    function open() {
        if (overlayWindow.visible || !root.table) {
            return;
        }
        overlayWindow.width = root.table.width;
        overlayWindow.height = root.table.height;
        // On its Table's screen (rule 5.9).
        const screen = root.table.qscreen();
        if (screen) {
            overlayWindow.screen = screen;
        }
        root.table.liftInto(liftArea);
        overlayWindow.visible = true;
        // The windows behind are blurred as well as dimmed (case study p. 59:
        // KWin's blur effect). The book's 24 px cannot be asked per window:
        // KWin's blur strength is one setting for all (docs/status.md).
        Host.TableEffects.blurBehind(overlayWindow, true);
        console.info("tick-tock-table: overlay blur behind requested, KWin blur", Host.TableEffects.blurAvailable() ? "available" : "not available");
        overlayWindow.requestActivate();
        liftArea.forceActiveFocus();
        console.info("tick-tock-table: widget overlay shown, lifting " + root.table.widgetCount() + " widget(s)");
    }

    function close() {
        if (!overlayWindow.visible) {
            return;
        }
        overlayWindow.visible = false;
        if (root.table) {
            root.table.putBack();
        }
        console.info("tick-tock-table: widget overlay hidden");
    }

    function toggle() {
        if (overlayWindow.visible) {
            root.close();
        } else {
            root.open();
        }
    }

    // Meta+Space, through the applet's global shortcut (rule 5.7: a tap brings
    // it up on the screen in use and a second tap closes it; held, it opens on
    // every screen). The router sees the press and the release through
    // kglobalaccel; this activation is its fallback.
    Connections {
        target: Plasmoid
        function onActivated() {
            Host.OverlayRouter.activated(Plasmoid.id);
        }
    }

    Window {
        id: overlayWindow
        visible: false
        // Qt 6.11 crashes on a context-menu event at (0, 0) (ContextMenuGuard).
        Table.ContextMenuGuard {
            window: overlayWindow
        }
        // This containment's item is in no window (the Table holds it but
        // never draws it); without this the window would wait for one.
        transientParent: null
        color: "transparent"
        flags: Qt.FramelessWindowHint

        LayerShell.Window.scope: "tick-tock-widget-overlay"
        // Above the windows; the pie (overlay layer) still opens above it.
        LayerShell.Window.layer: LayerShell.Window.LayerTop
        LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
        LayerShell.Window.exclusionZone: -1
        // Exclusive, so Esc works at once (rule 5.2). PLACEHOLDER: a widget's own
        // popup windows cannot take keys while it is shown; revisit with the
        // widget pie.
        LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityExclusive

        // The dim (rule 5.2 "over dimmed windows"; artbook ed. 5.12, drawn):
        // rgba(6, 8, 12, 0.62).
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(6 / 255, 8 / 255, 12 / 255, 0.62)
        }

        Item {
            id: liftArea
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: root.close()
        }

        // Esc wherever the focus is inside the overlay, a lifted widget included.
        Shortcut {
            sequence: "Escape"
            context: Qt.WindowShortcut
            onActivated: root.close()
        }
    }
}

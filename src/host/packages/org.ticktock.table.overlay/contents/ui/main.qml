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

import QtQml
import QtQuick
import QtQuick.Window

import org.kde.plasma.plasmoid
import org.kde.layershell as LayerShell

import org.ticktock.table.host as Host
// Installs its context-menu guard for this process when it loads (Qt 6.11 and
// 6.12 crash on a right-press at (0, 0) with no active focus item).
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

    /// The Table that holds this overlay; set by the Table.
    property Item table: null
    readonly property bool shown: overlayWindow.visible && !root.closing
    property bool closing: false
    /// How far the overlay has risen, 0 to 1 (rule 5.7).
    property real rise: 0
    /// The screen of its Table, by name: where a summon on that screen opens it.
    readonly property string screenName: root.table ? root.table.Screen.name : ""
    /// Its Table is in the activity in use: only then does a summon open it.
    readonly property bool current: !!root.table && root.table.onCurrentActivity !== false

    // Every screen's overlay registers with the one router, which knows the
    // screen in use and the held summon (rules 5.2, 5.7, 5.9).
    onTableChanged: {
        if (root.table) {
            Host.OverlayRouter.add(root, Plasmoid.id);
        }
    }
    Component.onDestruction: Host.OverlayRouter.remove(root)

    // The motion studies' guesses, doubled for the default speed: the dim and
    // the widgets come in 140 ms, and sink and fade faster, in 120 ms. Scaled
    // by [Table] WidgetOverlaySpeed, else Plasma's animation speed.
    readonly property int riseMs: 280
    readonly property int fallMs: 240

    NumberAnimation {
        id: motion
        target: root
        property: "rise"
        easing.type: Easing.OutCubic // PLACEHOLDER: no document gives the curve
        onFinished: {
            if (root.closing) {
                root.hide();
            }
        }
    }
    function moveTo(to, ms) {
        motion.stop();
        motion.duration = Math.round(ms * Host.TableSettings.speedFactor("WidgetOverlaySpeed"));
        console.info(tableLog, "tick-tock-table: widget overlay", to > 0 ? "rises in" : "falls in", motion.duration, "ms");
        motion.to = to;
        motion.start();
    }

    // The windows behind are blurred as well as dimmed (case study p. 59:
    // KWin's blur effect). The book's 24 px cannot be asked per window: KWin's
    // blur strength is one setting for all (docs/status.md). Nor can it fade:
    // KWin draws the blur whole, whatever the opacity of the picture over it.
    // So on closing it goes first, while the picture is still dark, and the
    // dim and the widgets fade after it (motion study of 2026-12-16).
    function blur(on) {
        Host.TableEffects.blurBehind(overlayWindow, on);
        if (on) {
            console.info(tableLog, "tick-tock-table: overlay blur behind requested, KWin blur", Host.TableEffects.blurAvailable() ? "available" : "not available");
        } else {
            console.info(tableLog, "tick-tock-table: overlay blur behind let go");
        }
    }

    function open() {
        if (root.shown || !root.table) {
            return;
        }
        if (root.closing) { // summoned again on its way down
            root.closing = false;
            shield.lower();
            root.blur(true);
            root.moveTo(1, root.riseMs);
            return;
        }
        root.rise = 0;
        // On its Table's screen (rule 5.9), on a surface made for that
        // output's place and scale (Host.TableSurfaces).
        Host.TableSurfaces.watch(overlayWindow, "widget overlay");
        Host.TableSurfaces.place(overlayWindow, root.table.Screen.name);
        overlayWindow.width = root.table.width;
        overlayWindow.height = root.table.height;
        root.table.liftInto(liftArea);
        overlayWindow.visible = true;
        root.blur(true);
        overlayWindow.requestActivate();
        liftArea.forceActiveFocus();
        root.moveTo(1, root.riseMs);
        liftArea.Accessible.announce(i18nd("tick-tock-table", "Widget overlay opened. Escape closes it."));
        console.info(tableLog, "tick-tock-table: widget overlay shown, lifting " + root.table.widgetCount() + " widget(s)");
    }

    function close() {
        if (!root.shown) {
            return;
        }
        shield.raise();
        root.closing = true;
        root.blur(false);
        root.moveTo(0, root.fallMs);
    }

    function hide() {
        root.closing = false;
        shield.lower();
        overlayWindow.visible = false;
        liftArea.Accessible.announce(i18nd("tick-tock-table", "Widget overlay closed."));
        if (root.table) {
            root.table.putBack();
        }
        console.info(tableLog, "tick-tock-table: widget overlay hidden");
    }

    function toggle() {
        if (root.shown) {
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
        // rgba(6, 8, 12, 0.62). Decoration: nothing for a screen reader.
        Rectangle {
            Accessible.ignored: true
            anchors.fill: parent
            color: Qt.rgba(6 / 255, 8 / 255, 12 / 255, 0.62)
            opacity: root.rise
        }

        // A click on empty space puts everything back (rule 5.2). The Table's
        // own closer covers only its free area; this one takes the rest of
        // the screen, such as a strip under a band or panel.
        MouseArea {
            anchors.fill: parent
            enabled: root.shown
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: root.close()
        }

        Item {
            id: liftArea
            anchors.fill: parent
            focus: true
            // During the rise and fall the widgets fade as one picture, not
            // each through the others; at rest they are drawn directly.
            layer.enabled: motion.running
            enabled: !shield.disables
            opacity: root.rise
            // For screen readers (plan task 7.1): one named pane holding the
            // lifted widgets, which are Plasma's own and say their own names.
            Accessible.role: Accessible.Pane
            Accessible.ignored: !root.shown
            Accessible.name: i18nd("tick-tock-table", "Widget overlay")
            Accessible.description: i18nd("tick-tock-table", "Your widgets, brought to the front. Press Escape to put them back.")
            // PLACEHOLDER distance: the widgets rise to the front.
            transform: Translate { y: Math.round((1 - root.rise) * 24) }
            Keys.onEscapePressed: root.close()
        }

        // On its way down the overlay gives its widgets no more input. Not by
        // disabling them: in KDE's theming that recolors every one first.
        Host.OverlayShield {
            id: shield
            anchors.fill: parent
            covered: liftArea
            onLowered: kept => console.info(tableLog, "tick-tock-table: overlay kept", kept, "input event(s) from its widgets while closing")
        }

        // Esc wherever the focus is inside the overlay, a lifted widget included.
        Shortcut {
            sequence: "Escape"
            context: Qt.WindowShortcut
            onActivated: root.close()
        }
    }
}

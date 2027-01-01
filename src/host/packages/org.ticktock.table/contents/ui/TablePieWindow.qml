// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The surface the Table pie is drawn on: a full-screen layer-shell surface on
// the overlay layer, transparent outside the pie, with exclusive keyboard
// focus so an open pie holds every input (rule 1.11). The pie engine draws
// it in the active theme's look (tick-tock-themes' ActiveTheme; Ember by
// default).

import QtQml
import QtQuick
import org.kde.layershell as LayerShell
import org.ticktock.pieengine
import org.ticktock.input
import org.ticktock.controls
import org.ticktock.controls.desktop
import org.ticktock.themes

Window {
    // Test and debugging output ("tick-tock-table: ..."), off unless
    // QT_LOGGING_RULES turns org.ticktock.table.info on (the e2e tests do).
    LoggingCategory {
        id: tableLog
        name: "org.ticktock.table"
        defaultLogLevel: LoggingCategory.Warning
    }

    id: win
    color: "transparent"
    // While the closed pie's look plays out (pie engine docs/looks.md,
    // "Closing") the surface only draws: clicks and keys go past it, to the
    // Table or to what the chosen action opened.
    flags: view.closing ? Qt.FramelessWindowHint | Qt.WindowTransparentForInput : Qt.FramelessWindowHint
    visible: false

    LayerShell.Window.scope: "tick-tock-table-pie"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    // While a held stroke from the Table goes on, the pie takes no keyboard:
    // taking it would deactivate the Table's window, and Qt then cancels the
    // press's grab there, so the release would reach no one (open point 1).
    LayerShell.Window.keyboardInteractivity: strokeHeld || view.closing ? LayerShell.Window.KeyboardInteractivityNone : LayerShell.Window.KeyboardInteractivityExclusive

    /// The pie was opened by a held press on the Table, whose surface keeps
    /// the stroke; false once the stroke ends.
    property bool strokeHeld: false

    property alias controller: pie

    // The ring of desktops' strip of previews (rule 5.8); set by the Table.
    property var desktops: []
    property string currentDesktop: ""
    property rect screenGeometry: Qt.rect(0, 0, width, height)
    /// This screen's wallpaper as a picture, for the desktops strip's tiles.
    property url backdrop
    property var backdropGrab: null
    property bool backdropOnAll: true
    // Test and debugging aid.
    onBackdropChanged: console.info(tableLog, "tick-tock-table: desktops strip backdrop", String(backdrop) !== "" ? "taken" : "none")

    /// The newest level when it is the ring of desktops, else null.
    readonly property var desktopRing: {
        const levels = pie.levels;
        const l = levels.length > 0 ? levels[levels.length - 1] : null;
        return l && l.slices.length > 0 && String(l.slices[0].id).startsWith("desktop:") ? l : null;
    }
    readonly property string aimedDesktop: {
        if (!desktopRing) {
            return "";
        }
        const aimed = desktopRing.slices.find(s => s.aimed);
        return aimed && String(aimed.id).startsWith("desktop:") ? String(aimed.id).slice(8) : "";
    }
    readonly property var newDesktopSlice: desktopRing ? desktopRing.slices.find(s => s.id === "new-desktop") ?? null : null
    property bool ringShown: false
    onDesktopRingChanged: {
        if (desktopRing && !ringShown) {
            Qt.callLater(() => console.info(tableLog, "tick-tock-table: desktop previews:", previews.summary()));
        }
        ringShown = desktopRing !== null;
    }

    /// Asks KWin for the keyboard (rule 1.11: an open pie holds every input)
    /// until the window is active, or the pie closes or a second passes.
    /// One request can be lost: a pie opened by a held press on a widget
    /// switches to exclusive keyboard only when the stroke ends, and KWin's
    /// activation of the window that was pressed can land after that one
    /// request (seen on a CI runner: Esc never reached the widget pie).
    function takeKeyboard() {
        activateRetry.tries = 0;
        win.requestActivate();
        activateRetry.restart();
    }
    Timer {
        id: activateRetry
        property int tries: 0
        interval: 100
        repeat: true
        onTriggered: {
            if (win.active || !win.visible || view.closing || win.strokeHeld || ++tries > 10) {
                stop();
                return;
            }
            win.requestActivate();
        }
    }
    /// The mode of a pie that a finger opens: the touch screen's in the input
    /// matrix, child rings on a PC handheld and a node chain elsewhere, as with
    /// an input module that does not say. The host asks as it opens the pie.
    function modeByFinger() {
        const mode = typeof pieInput.modeFor === "function" ? pieInput.modeFor("touch-screen") : -1;
        if (mode !== PieController.ChildRing) {
            return PieController.NodeChain;
        }
        // The press stays with the Table's window, so this surface's input
        // layer does not see the finger: the pie is told here. And a mouse
        // left alone under this surface says nothing until it moves.
        if ("input" in pie) {
            pie.input = "touch";
            win.toldFinger = true;
        }
        if (typeof pieInput.openedByKey === "function") {
            pieInput.openedByKey();
        }
        return mode;
    }
    property bool toldFinger: false
    /// Another input opens the next pie: a right-press on a widget goes past
    /// this input layer too, and is not the finger told of before.
    function forgetFinger() {
        if (win.toldFinger && pie.input === "touch") {
            pie.input = "mouse";
        }
        win.toldFinger = false;
    }
    /// The input used last in the pie was a finger.
    function usedByFinger() {
        return pie.input === "touch";
    }

    onActiveChanged: {
        console.info(tableLog, "tick-tock-table: pie window", active ? "active" : "inactive");
        // Lost while the pie is open and not held: ask again, within the
        // same ten tries.
        if (!active && visible && !view.closing && !strokeHeld && pie.open && activateRetry.tries <= 10) {
            activateRetry.start();
        }
    }

    PieController {
        id: pie
        screen: Qt.rect(0, 0, win.width, win.height)
        onClosed: win.strokeHeld = false
        onChanged: {
            if (win.strokeHeld && !held) {
                // Released on the pie: it stays open as clicked and now
                // takes every input (rule 1.11).
                win.strokeHeld = false;
                console.info(tableLog, "tick-tock-table: stroke released, pie", open ? "open" : "closed");
                if (open) {
                    win.takeKeyboard();
                }
            }
        }
    }
    // tick-tock-controls' host between the input and the pie: it runs the
    // widget pie's Remove, pulled past the rim (rule 2.14), and draws it.
    ControlHost {
        id: controls
        pie: pie
    }
    PieView {
        id: view
        anchors.fill: parent
        // After the close motion and the selection's flash; not sent when the
        // pie is summoned again first.
        onCloseFinished: {
            win.visible = false;
            console.info(tableLog, "tick-tock-table: pie window hidden");
        }
        controller: pie
        look: ActiveTheme.look
    }
    ControlLayer {
        anchors.fill: parent
        host: controls
        // The controls' animation speed ([Controls] ControlsSpeed, else
        // [Animation] AllEffects in ticktockrc; tick-tock-controls#24). The
        // pie's own effects follow the engine's reading of the same setting.
        motionScale: AnimationSpeed.motionScale
    }
    DesktopPreviews {
        id: previews
        visible: win.desktopRing !== null
        desktops: win.desktops
        currentDesktop: win.currentDesktop
        aimedDesktop: win.aimedDesktop
        screenGeometry: win.screenGeometry
        aimedNew: win.newDesktopSlice?.aimed ?? false
        backdrop: win.backdrop
        backdropOnAll: win.backdropOnAll
        canCreate: win.newDesktopSlice?.enabled ?? false
        // Below the ring, or above it when there is no room below.
        readonly property real ringX: win.desktopRing ? win.desktopRing.x : 0
        readonly property real ringY: win.desktopRing ? win.desktopRing.y : 0
        readonly property real ringRadius: win.desktopRing ? win.desktopRing.radius : 0
        x: Math.round(Math.max(8, Math.min(win.width - width - 8, ringX - width / 2)))
        readonly property real gap: Math.max(24, win.height * 35 / 1080)
        y: Math.round(ringY + ringRadius + gap + height <= win.height - 8 ? ringY + ringRadius + gap : Math.max(8, ringY - ringRadius - gap - height))
    }
    PieInputArea {
        id: pieInput
        anchors.fill: parent
        controller: controls
        focus: true
    }
}

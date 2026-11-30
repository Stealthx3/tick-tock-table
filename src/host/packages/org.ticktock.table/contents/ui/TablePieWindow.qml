// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The surface the Table pie is drawn on: a full-screen layer-shell surface on
// the overlay layer, transparent outside the pie, with exclusive keyboard
// focus so an open pie holds every input (rule 1.11). The pie engine draws
// it in the active theme's look (tick-tock-themes' ActiveTheme; Ember by
// default).

import QtQuick
import org.kde.layershell as LayerShell
import org.ticktock.pieengine
import org.ticktock.input
import org.ticktock.controls
import org.ticktock.themes

Window {
    id: win
    color: "transparent"
    flags: Qt.FramelessWindowHint
    visible: false

    LayerShell.Window.scope: "tick-tock-table-pie"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityExclusive

    property alias controller: pie

    // The ring of desktops' strip of previews (rule 5.8); set by the Table.
    property var desktops: []
    property string currentDesktop: ""
    property rect screenGeometry: Qt.rect(0, 0, width, height)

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
    property bool ringShown: false
    onDesktopRingChanged: {
        if (desktopRing && !ringShown) {
            Qt.callLater(() => console.info("tick-tock-table: desktop previews:", previews.summary()));
        }
        ringShown = desktopRing !== null;
    }

    PieController {
        id: pie
        screen: Qt.rect(0, 0, win.width, win.height)
        onClosed: win.visible = false
    }
    // tick-tock-controls' host between the input and the pie: it runs the
    // widget pie's Remove, pulled past the rim (rule 2.14), and draws it.
    ControlHost {
        id: controls
        pie: pie
    }
    PieView {
        anchors.fill: parent
        controller: pie
        look: ActiveTheme.look
    }
    ControlLayer {
        anchors.fill: parent
        host: controls
    }
    DesktopPreviews {
        id: previews
        visible: win.desktopRing !== null
        desktops: win.desktops
        currentDesktop: win.currentDesktop
        aimedDesktop: win.aimedDesktop
        screenGeometry: win.screenGeometry
        // Below the ring, or above it when there is no room below.
        readonly property real ringX: win.desktopRing ? win.desktopRing.x : 0
        readonly property real ringY: win.desktopRing ? win.desktopRing.y : 0
        readonly property real ringRadius: win.desktopRing ? win.desktopRing.radius : 0
        x: Math.max(8, Math.min(win.width - width - 8, ringX - width / 2))
        y: ringY + ringRadius + 16 + height <= win.height - 8 ? ringY + ringRadius + 16 : Math.max(8, ringY - ringRadius - 16 - height)
    }
    PieInputArea {
        anchors.fill: parent
        controller: controls
        focus: true
    }
}

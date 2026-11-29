// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The surface the Table pie is drawn on: a full-screen layer-shell surface on
// the overlay layer, transparent outside the pie, with exclusive keyboard
// focus so an open pie holds every input (rule 1.11). The pie itself is
// org.ticktock.pieengine's placeholder renderer; its look belongs to
// tick-tock-themes.

import QtQuick
import org.kde.layershell as LayerShell
import org.ticktock.pieengine
import org.ticktock.input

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

    PieController {
        id: pie
        screen: Qt.rect(0, 0, win.width, win.height)
        onClosed: win.visible = false
    }
    PieView {
        anchors.fill: parent
        controller: pie
    }
    PieInputArea {
        anchors.fill: parent
        controller: pie
        focus: true
    }
}

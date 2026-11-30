// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// End-to-end test fixture: a plain third-party Plasma widget with no
// Tick-Tock code in it. It reports that it runs, and keeps ticking. Like
// many widgets, it takes left and right presses itself and reports them, so
// the tests can show that left clicks still reach it and that a right-click
// opens its widget pie instead (open point 15, the pie wins).

import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore

PlasmoidItem {
    id: root
    property int ticks: 0

    preferredRepresentation: fullRepresentation

    // One action of its own, as widgets offer in Plasma's widget menu, after
    // a separator and an action with no text, which the widget pie leaves
    // out (neither may refuse the pie).
    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            isSeparator: true
        },
        PlasmaCore.Action {
            icon.name: "edit-delete"
            onTriggered: console.warn("tick-tock-test-widget: the action with no text ran")
        },
        PlasmaCore.Action {
            text: "&Ping"
            icon.name: "view-refresh"
            onTriggered: console.warn("tick-tock-test-widget: pinged")
        }
    ]
    fullRepresentation: Rectangle {
        implicitWidth: 160
        implicitHeight: 80
        color: "#335577"
        Text {
            anchors.centerIn: parent
            color: "white"
            text: "Test widget " + root.ticks
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPressed: mouse => console.warn("tick-tock-test-widget: took a", mouse.button === Qt.RightButton ? "right" : "left", "press")
        }
    }

    Timer {
        interval: 500
        running: true
        repeat: true
        onTriggered: {
            root.ticks++;
            if (root.ticks === 2) {
                console.warn("tick-tock-test-widget: running in", Plasmoid.containment ? Plasmoid.containment.pluginName : "no containment");
            }
        }
    }
}

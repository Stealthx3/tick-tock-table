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
    // With `shifted` set (by the test, while the pie is open), an action with
    // no text comes first, so every other action moves one place on, as in
    // a widget that changes its actions while its pie is open.
    PlasmaCore.Action {
        id: shiftedIn
        icon.name: "edit-delete"
        onTriggered: console.warn("tick-tock-test-widget: the shifted-in action ran")
    }
    PlasmaCore.Action {
        id: separator
        isSeparator: true
    }
    PlasmaCore.Action {
        id: noText
        icon.name: "edit-delete"
        onTriggered: console.warn("tick-tock-test-widget: the action with no text ran")
    }
    PlasmaCore.Action {
        id: ping
        text: "&Ping"
        icon.name: "view-refresh"
        onTriggered: console.warn("tick-tock-test-widget: pinged")
    }
    readonly property bool shifted: Plasmoid.configuration.shifted === true
    onShiftedChanged: console.warn("tick-tock-test-widget: actions shifted", shifted)
    Plasmoid.contextualActions: root.shifted ? [shiftedIn, separator, noText, ping] : [separator, noText, ping]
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
            onClicked: mouse => console.warn("tick-tock-test-widget: clicked")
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

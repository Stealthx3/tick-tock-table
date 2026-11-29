// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// End-to-end test fixture: a plain third-party Plasma widget with no
// Tick-Tock code in it. It reports that it runs, and keeps ticking.

import QtQuick
import org.kde.plasma.plasmoid

PlasmoidItem {
    id: root
    property int ticks: 0

    preferredRepresentation: fullRepresentation
    fullRepresentation: Rectangle {
        implicitWidth: 160
        implicitHeight: 80
        color: "#335577"
        Text {
            anchors.centerIn: parent
            color: "white"
            text: "Test widget " + root.ticks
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

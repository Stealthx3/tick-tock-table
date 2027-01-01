// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// End-to-end test fixture: a widget that takes touch itself, in five columns
// of the same width: a button, a list, a slider, a text field and an area with
// its own press and hold. It reports what reaches them.

import QtQuick
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    function say(what) {
        console.warn("tick-tock-touch-widget:", what);
    }
    fullRepresentation: Item {
        implicitWidth: 480
        implicitHeight: 160
        Component.onCompleted: root.say("running")
        Row {
            id: row
            anchors.fill: parent
            readonly property real column: width / 5
            QQC2.Button {
                width: row.column
                height: row.height
                text: "Button"
                onClicked: root.say("button clicked")
            }
            ListView {
                id: list
                width: row.column
                height: row.height
                clip: true
                model: 60
                delegate: QQC2.ItemDelegate {
                    width: list.width
                    height: 32
                    text: index
                    onClicked: root.say("list clicked")
                }
                // How far it goes is the computer's: a busy one gets fewer moves.
                onMovementStarted: root.say("list scrolled on")
                onMovementEnded: root.say("list rests at " + Math.round(contentY))
            }
            QQC2.Slider {
                width: row.column
                height: row.height
                orientation: Qt.Vertical
                onMoved: root.say("slider moved")
            }
            QQC2.TextField {
                width: row.column
                height: row.height
            }
            MouseArea {
                width: row.column
                height: row.height
                onPressAndHold: root.say("own hold")
            }
        }
    }
}

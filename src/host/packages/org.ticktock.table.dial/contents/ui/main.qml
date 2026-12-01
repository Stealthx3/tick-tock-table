// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The clock-dial wallpaper (artbook rule 5.4, plate p. 107): the Table's
// default wallpaper keeps time. A quiet gradient with one oversized clock
// dial whose faint hand follows the hour; the tint warms by day and cools at
// night. The hand is in Plasma's highlight colour (decision 44, 2026-12-01). The numbers come from org.ticktock.table's ClockDial (the
// core's clockdial.h). It ticks on the minute, aligned to the wall clock.
//
// PLACEHOLDER look: sizes, the ring, the marks and the colours wait for
// tick-tock-themes and a measured plate. The tint changes in steps once a
// minute, too small to see; the cross-fade of a wallpaper change (shell
// settings list, rule 5.5) is not drawn.

import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.ticktock.table as Table

WallpaperItem {
    id: root

    property date now: new Date()
    readonly property var tint: Table.ClockDial.tint(root.now)
    readonly property real handAngle: Table.ClockDial.handAngle(root.now)

    /// "Oversized": wider than the screen is tall, so the ring runs off the
    /// top and bottom edges of a landscape screen.
    readonly property real dialSize: Math.min(width, height) * 1.25

    function tick() {
        root.now = new Date();
        console.info("tick-tock-table: dial wallpaper at", Qt.formatTime(root.now, "hh:mm"), "hand", Math.round(root.handAngle));
        // To the next whole minute, a little after it.
        minute.interval = 60000 - (root.now.getSeconds() * 1000 + root.now.getMilliseconds()) + 50;
        minute.restart();
    }

    Timer {
        id: minute
        repeat: false
        onTriggered: root.tick()
    }

    Component.onCompleted: root.tick()

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: root.tint.top }
            GradientStop { position: 1; color: root.tint.bottom }
        }
    }

    Item {
        id: dial
        width: root.dialSize
        height: root.dialSize
        anchors.centerIn: parent

        Shape {
            anchors.fill: parent
            opacity: root.tint.dialOpacity
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: root.tint.dial
                strokeWidth: Math.max(2, root.dialSize / 400)
                fillColor: "transparent"
                PathAngleArc {
                    centerX: dial.width / 2
                    centerY: dial.height / 2
                    radiusX: dial.width / 2 - 4
                    radiusY: dial.height / 2 - 4
                    startAngle: 0
                    sweepAngle: 360
                }
            }
        }

        // Twelve hour marks.
        Repeater {
            model: 12
            delegate: Item {
                required property int index
                anchors.fill: parent
                rotation: index * 30
                opacity: root.tint.dialOpacity
                Rectangle {
                    x: (parent.width - width) / 2
                    y: 12
                    width: Math.max(2, root.dialSize / 300)
                    height: root.dialSize * (index % 3 === 0 ? 0.05 : 0.03)
                    radius: width / 2
                    color: root.tint.dial
                }
            }
        }

        // The hour hand: faint, in Plasma's highlight colour, from the centre.
        Item {
            anchors.fill: parent
            rotation: root.handAngle
            Rectangle {
                width: Math.max(4, root.dialSize / 120)
                height: root.dialSize * 0.36
                radius: width / 2
                x: (parent.width - width) / 2
                y: parent.height / 2 - height
                color: Kirigami.Theme.highlightColor
                opacity: root.tint.handOpacity
                antialiasing: true
            }
        }
    }
}

// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The clock-dial wallpaper (artbook rule 5.4, plate p. 107): the Table's
// default wallpaper keeps time. A quiet gradient with one oversized clock
// dial whose faint hand follows the hour; the tint warms by day and cools at
// night. The hand is in Plasma's highlight colour (decision 44, 2026-12-01). The numbers come from org.ticktock.table's ClockDial (the
// core's clockdial.h). It ticks on the minute, aligned to the wall clock.
//
// Sizes and colours are the artbook's plates'. The tint changes in steps once a
// minute, too small to see; the cross-fade of a wallpaper change (shell
// settings list, rule 5.5) is not drawn.

import QtQml
import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.ticktock.table as Table

WallpaperItem {
    // Test and debugging output ("tick-tock-table: ..."), off unless
    // QT_LOGGING_RULES turns org.ticktock.table.info on (the e2e tests do).
    LoggingCategory {
        id: tableLog
        name: "org.ticktock.table"
        defaultLogLevel: LoggingCategory.Warning
    }

    id: root

    property date now: new Date()
    readonly property var tint: Table.ClockDial.tint(root.now)
    readonly property real handAngle: Table.ClockDial.handAngle(root.now)

    // As the artbook draws it (plates dk-empty, dk-wallpaper): the dial's
    // centre right of and above the middle, its radius 0.78 of the height, so
    // the ring runs off the edges.
    readonly property real centreX: width * 0.74
    readonly property real centreY: height * 0.3
    readonly property real radius: height * 0.78
    readonly property real unit: height / 1080

    function tick() {
        root.now = new Date();
        console.info(tableLog, "tick-tock-table: dial wallpaper at", Qt.formatTime(root.now, "hh:mm"), "hand", Math.round(root.handAngle));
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

    // The diagonal gradient, and the glow around the dial's centre.
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: root.width; y2: root.height
                GradientStop { position: 0; color: root.tint.top }
                GradientStop { position: 0.55; color: root.tint.middle }
                GradientStop { position: 1; color: root.tint.bottom }
            }
            PathRectangle { width: root.width; height: root.height }
        }
        ShapePath {
            strokeWidth: -1
            fillGradient: RadialGradient {
                centerX: root.centreX; centerY: root.centreY
                focalX: centerX; focalY: centerY
                centerRadius: root.width * 0.7
                GradientStop { position: 0; color: Qt.alpha(root.tint.glow, root.tint.glowOpacity) }
                GradientStop { position: 1; color: Qt.alpha(root.tint.glow, 0) }
            }
            PathRectangle { width: root.width; height: root.height }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: Qt.alpha(root.tint.dial, root.tint.ringOpacity)
            strokeWidth: Math.max(1, 2 * root.unit)
            PathAngleArc {
                centerX: root.centreX; centerY: root.centreY
                radiusX: root.radius; radiusY: root.radius
                startAngle: 0; sweepAngle: 360
            }
        }
    }

    // Sixty ticks, every fifth long.
    Repeater {
        model: 60
        delegate: Item {
            id: tickItem
            required property int index
            readonly property bool mark: index % 5 === 0
            x: root.centreX
            y: root.centreY
            rotation: index * 6
            Rectangle {
                width: Math.max(1, (tickItem.mark ? 3 : 1.5) * root.unit)
                height: root.radius * (tickItem.mark ? 0.06 : 0.025)
                x: -width / 2
                y: -root.radius
                antialiasing: true
                color: Qt.alpha(root.tint.dial, tickItem.mark ? root.tint.markOpacity : root.tint.tickOpacity)
            }
        }
    }

    // The hour hand: very faint, in Plasma's highlight colour. One shape with
    // no pivot disc (the maintainer, 2026-12-04: the hand must not be
    // distinguishable from its pivot): its round end sits on the centre.
    Item {
        x: root.centreX
        y: root.centreY
        rotation: root.handAngle
        Rectangle {
            width: Math.max(3, root.radius * 0.012)
            height: root.radius * 0.92 + width / 2
            radius: width / 2
            x: -width / 2
            y: -root.radius * 0.92
            antialiasing: true
            color: Kirigami.Theme.highlightColor
            opacity: root.tint.handOpacity
        }
    }
}

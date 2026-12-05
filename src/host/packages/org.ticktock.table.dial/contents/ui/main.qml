// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The clock-dial wallpaper (artbook rule 5.4, plate p. 107): the Table's
// default wallpaper keeps time. A quiet gradient with one oversized clock
// dial whose faint hand follows the hour; the tint warms by day and cools at
// night. The hand is in Plasma's highlight colour (decision 44, 2026-12-01). The numbers come from org.ticktock.table's ClockDial (the
// core's clockdial.h). It ticks on the minute, aligned to the wall clock.
//
// Colours are the artbook's plates'; the dial is smaller and fainter. The tint changes in steps once a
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

    // Centred and wholly on screen, so it stays background (the maintainer,
    // 2026-12-04, over plates dk-empty and dk-wallpaper, which draw it larger
    // and off-centre).
    readonly property real centreX: width / 2
    readonly property real centreY: height / 2
    readonly property real radius: Math.min(width, height) * 0.42
    readonly property real unit: height / 1080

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
            strokeWidth: 1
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
                width: Math.max(1, (tickItem.mark ? 2 : 1) * root.unit)
                height: root.radius * (tickItem.mark ? 0.06 : 0.025)
                x: -width / 2
                y: -root.radius
                antialiasing: true
                color: Qt.alpha(root.tint.dial, tickItem.mark ? root.tint.markOpacity : root.tint.tickOpacity)
            }
        }
    }

    // The hour hand: very faint, in Plasma's highlight colour.
    Item {
        x: root.centreX
        y: root.centreY
        rotation: root.handAngle
        Rectangle {
            width: Math.max(2, root.radius * 0.005)
            height: root.radius * 0.92
            radius: width / 2
            x: -width / 2
            y: -height
            antialiasing: true
            color: Kirigami.Theme.highlightColor
            opacity: root.tint.handOpacity
        }
    }
    Rectangle {
        width: root.radius * 0.025
        height: width
        radius: width / 2
        x: root.centreX - radius
        y: root.centreY - radius
        color: Kirigami.Theme.highlightColor
        opacity: root.tint.handOpacity * 1.6
    }
}

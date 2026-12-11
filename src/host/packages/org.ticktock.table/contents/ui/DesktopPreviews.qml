// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The strip of previews below the ring of desktops (rule 5.8, plate
// dk-desktops): one miniature per virtual desktop, in the ring's order, with
// that desktop's windows on this screen drawn as outlines, as Plasma's pager
// draws them, then a dashed "New" tile. Names stand below the tiles. The
// current desktop has its outline and name in Plasma's highlight colour
// (decision 43, 2026-12-01), the one the pie aims at a white outline. Sizes are
// the plate's, as shares of the screen's width.

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import org.ticktock.themes

Row {
    id: strip

    // A picture of what the Desktops slices already say: the pie's slices are
    // the controls, so nothing here is read out (plan task 7.1).
    Accessible.ignored: true

    // The active theme's colours (audit V-03), so the strip reads on
    // Petal's light surfaces as on Ember's dark ones; Ember's values when a
    // theme leaves a token out. The current desktop keeps Plasma's
    // highlight (decision 43).
    readonly property var tones: ActiveTheme.theme ? ActiveTheme.theme.colors : null
    readonly property color label: tones && tones.label ? tones.label : "white"
    readonly property color labelMuted: tones && tones.labelMuted ? tones.labelMuted : Qt.rgba(1, 1, 1, 0.6)
    readonly property color edge: tones && tones.surfaceEdge ? tones.surfaceEdge : Qt.rgba(1, 1, 1, 0.25)
    readonly property color tile: tones && tones.surface ? tones.surface : Qt.rgba(0.1, 0.1, 0.12, 0.85)
    readonly property color pill: tones && tones.hub ? tones.hub : Qt.rgba(0.06, 0.06, 0.08, 0.72)

    /// [{ id, name }] in the window manager's order.
    property var desktops: []
    property string currentDesktop: ""
    property string aimedDesktop: ""
    /// This screen, in global coordinates (window geometries are global).
    property rect screenGeometry: Qt.rect(0, 0, 1, 1)

    /// The pie aims at New.
    property bool aimedNew: false
    /// A desktop can be added; else the New tile is dimmed, as its slice is.
    property bool canCreate: true
    /// A picture of this screen's wallpaper, drawn under the windows (live
    /// walk LW-48: the tiles were blank). On the current desktop's tile, and
    /// on every tile when all desktops share the wallpaper.
    property url backdrop
    property bool backdropOnAll: true

    // 300 of 1920 wide, 60 apart; narrower when many desktops need the room.
    // On whole pixels, so the tiles' 1 px outlines and the windows' mask stay
    // crisp (audit V-02).
    readonly property real previewWidth: Math.floor(Math.min(screenGeometry.width * 300 / 1920,
                                                  (screenGeometry.width - 16 - desktops.length * spacing) / (desktops.length + 1)))
    readonly property real previewHeight: Math.round(previewWidth * screenGeometry.height / Math.max(1, screenGeometry.width))

    spacing: Math.round(screenGeometry.width * (desktops.length > 4 ? 24 : 60) / 1920)

    /// "Desktop 1 (2 windows), Desktop 2 (0 windows)": logs and tests.
    function summary() {
        const parts = [];
        for (let i = 0; i < repeater.count; ++i) {
            const p = repeater.itemAt(i);
            parts.push(p.name + " (" + p.windows + " windows)");
        }
        return parts.join(", ");
    }

    Repeater {
        id: repeater
        model: strip.desktops

        delegate: Column {
            id: entry
            required property var modelData
            readonly property string name: modelData.name
            readonly property int windows: tasks.count
            readonly property bool current: modelData.id === strip.currentDesktop
            spacing: 8

            Rectangle {
            id: preview
            width: strip.previewWidth
            height: strip.previewHeight
            radius: 10
            antialiasing: true
            color: strip.tile
            // The current desktop: an outline in Plasma's highlight colour (rule
            // 5.8; decision 43, 2026-12-01, which accepts the overlap with rule
            // 1.17's aim accent); the aimed one: white.

            TaskManager.TasksModel {
                id: tasks
                groupMode: TaskManager.TasksModel.GroupDisabled
                filterByVirtualDesktop: true
                virtualDesktop: entry.modelData.id
                filterByScreen: true
                screenGeometry: strip.screenGeometry
                filterHidden: true
                filterMinimized: true
            }

            // The windows, masked to the tile's rounded corners (a plain clip
            // is a square scissor).
            Item {
                id: windowsLayer
                anchors.fill: parent
                layer.enabled: true
                layer.smooth: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: tileMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }

            Image {
                anchors.fill: parent
                visible: String(strip.backdrop) !== "" && (strip.backdropOnAll || entry.current)
                source: visible ? strip.backdrop : ""
                fillMode: Image.PreserveAspectCrop
                smooth: true
                opacity: 0.85
            }

            Repeater {
                model: tasks
                delegate: Rectangle {
                    required property var model
                    readonly property rect g: model.Geometry
                    readonly property real sx: preview.width / Math.max(1, strip.screenGeometry.width)
                    readonly property real sy: preview.height / Math.max(1, strip.screenGeometry.height)
                    x: (g.x - strip.screenGeometry.x) * sx
                    y: (g.y - strip.screenGeometry.y) * sy
                    width: g.width * sx
                    height: g.height * sy
                    // Fractional places and sizes: smooth edges, not snapped ones.
                    antialiasing: true
                    color: Qt.alpha(strip.label, 0.12)
                    border.width: 1
                    border.color: Qt.alpha(strip.label, 0.5)
                }
            }
            }

            Item {
                id: tileMask
                anchors.fill: parent
                visible: false
                layer.enabled: true
                layer.smooth: true
                Rectangle {
                    anchors.fill: parent
                    radius: preview.radius
                    antialiasing: true
                    color: "black"
                }
            }

            // The current desktop: an outline in Plasma's highlight colour (rule
            // 5.8; decision 43, 2026-12-01, which accepts the overlap with rule
            // 1.17's aim accent); the aimed one: white. Over the windows.
            Rectangle {
                anchors.fill: parent
                radius: preview.radius
                antialiasing: true
                color: "transparent"
                border.width: entry.modelData.id === strip.aimedDesktop || entry.current ? 3 : 1
                border.color: entry.modelData.id === strip.aimedDesktop ? strip.label
                            : entry.current ? Kirigami.Theme.highlightColor : strip.edge
            }

            }

            // The name on a dark pill, so it reads on any wallpaper behind
            // the pie, the current one's highlight colour included (LW-48).
            Item {
                width: strip.previewWidth
                height: nameText.implicitHeight + 6
                Rectangle {
                    anchors.centerIn: parent
                    width: Math.min(parent.width, Math.round(nameText.implicitWidth) + 16)
                    height: parent.height
                    radius: height / 2
                    antialiasing: true
                    color: strip.pill
                }
                Text {
                    id: nameText
                    anchors.centerIn: parent
                    width: Math.min(implicitWidth, parent.width - 16)
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: entry.name
                    color: entry.current ? Kirigami.Theme.highlightColor : strip.label
                    font.family: Kirigami.Theme.defaultFont.family
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }
            }
        }
    }

    Column {
        spacing: 8
        opacity: strip.canCreate ? 1 : 0.4

        Item {
            width: strip.previewWidth
            height: strip.previewHeight
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: Qt.alpha(strip.label, 0.03)
                    strokeColor: strip.aimedNew ? strip.label : strip.edge
                    strokeWidth: strip.aimedNew ? 3 : 2
                    strokeStyle: ShapePath.DashLine
                    dashPattern: [5, 4]
                    // Inset by half the stroke, so it stays inside the tile.
                    PathRectangle {
                        x: strip.aimedNew ? 1.5 : 1
                        y: strip.aimedNew ? 1.5 : 1
                        width: strip.previewWidth - (strip.aimedNew ? 3 : 2)
                        height: strip.previewHeight - (strip.aimedNew ? 3 : 2)
                        radius: 10
                    }
                }
            }
            Text {
                anchors.centerIn: parent
                text: "+"
                color: strip.labelMuted
                font.pixelSize: parent.height * 0.35
                font.weight: Font.Light
            }
        }
        Text {
            width: strip.previewWidth
            horizontalAlignment: Text.AlignHCenter
            text: i18ndc("tick-tock-table", "the desktops strip's tile that adds a desktop", "New")
            color: strip.label
            font.family: Kirigami.Theme.defaultFont.family
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }
    }
}

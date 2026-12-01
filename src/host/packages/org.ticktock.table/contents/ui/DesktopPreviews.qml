// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The strip of previews below the ring of desktops (rule 5.8): one miniature
// per virtual desktop, in the ring's order, with that desktop's windows on
// this screen drawn as outlines, as Plasma's pager draws them. The current
// desktop has an outline in Plasma's highlight colour (decision 43, 2026-12-01), the one the pie aims at a
// white one. PLACEHOLDER look (tick-tock-themes); the
// atlas does not draw the strip, so its size and place are guesses.

import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager

Row {
    id: strip

    /// [{ id, name }] in the window manager's order.
    property var desktops: []
    property string currentDesktop: ""
    property string aimedDesktop: ""
    /// This screen, in global coordinates (window geometries are global).
    property rect screenGeometry: Qt.rect(0, 0, 1, 1)

    readonly property real previewWidth: 144
    readonly property real previewHeight: previewWidth * screenGeometry.height / Math.max(1, screenGeometry.width)

    spacing: 12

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

        delegate: Rectangle {
            id: preview
            required property var modelData
            readonly property string name: modelData.name
            readonly property int windows: tasks.count
            width: strip.previewWidth
            height: strip.previewHeight
            radius: 4
            color: Qt.rgba(0.1, 0.1, 0.12, 0.85)
            // The current desktop: an outline in Plasma's highlight colour (rule
            // 5.8; decision 43, 2026-12-01, which accepts the overlap with rule
            // 1.17's aim accent); the aimed one: white.
            readonly property bool current: modelData.id === strip.currentDesktop
            border.width: modelData.id === strip.aimedDesktop || current ? 3 : 1
            border.color: modelData.id === strip.aimedDesktop ? "white"
                        : current ? Kirigami.Theme.highlightColor : Qt.rgba(1, 1, 1, 0.25)
            clip: true

            TaskManager.TasksModel {
                id: tasks
                groupMode: TaskManager.TasksModel.GroupDisabled
                filterByVirtualDesktop: true
                virtualDesktop: preview.modelData.id
                filterByScreen: true
                screenGeometry: strip.screenGeometry
                filterHidden: true
                filterMinimized: true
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
                    color: Qt.rgba(1, 1, 1, 0.12)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.5)
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 4
                text: preview.name
                color: "white"
                font.pixelSize: 11
            }
        }
    }
}

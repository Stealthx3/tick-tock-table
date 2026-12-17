// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// End-to-end test fixture: a plain third-party Plasma widget with a text
// field over a button, KDE's own controls. It reports what is typed and
// pressed, so the tests can tell when the widget overlay lets input through.
// A tool button: a screen reader can press one even when it is disabled.

import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents

PlasmoidItem {
    preferredRepresentation: fullRepresentation
    fullRepresentation: Item {
        implicitWidth: 192
        implicitHeight: 96
        PlasmaComponents.TextField {
            width: parent.width
            height: parent.height / 2
            onTextChanged: console.warn("tick-tock-typing-widget: text is", text)
            onActiveFocusChanged: console.warn("tick-tock-typing-widget: focus", activeFocus)
        }
        PlasmaComponents.ToolButton {
            y: parent.height / 2
            width: parent.width
            height: parent.height / 2
            text: "Typing widget button"
            onClicked: console.warn("tick-tock-typing-widget: button pressed")
        }
        Component.onCompleted: console.warn("tick-tock-typing-widget: running")
    }
}

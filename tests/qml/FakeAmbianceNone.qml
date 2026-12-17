// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// An ambiance output that cannot play here (as the shell's sound stream
// without a backend that loops): tst_ambianceplayer.qml.

import QtQuick

Item {
    property url source
    property real volume: 0
    property bool playing: false
    readonly property bool available: false
    readonly property string way: "none"
}

// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// An ambiance output (AmbiancePlayer.qml's contract) that only writes down
// what it is told: tst_ambianceplayer.qml.

import QtQuick

Item {
    property url source
    property real volume: 0
    property bool playing: false
    property bool available: true
    property string way: "fake"
    /// Each new source, with the volume and state it met.
    property var sources: []
    onSourceChanged: sources.push(String(source).replace(/.*\//, "") + " at " + volume.toFixed(3) + (playing ? " playing" : " paused"))
}

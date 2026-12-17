// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The ambiance's first way out (AmbiancePlayer.qml): a loop in the shell's own
// sound stream, the one the feedback sounds play in (tick-tock-themes'
// LoopSound, its PipeWire backend). Decoded once and mixed there, so while it
// plays plasmashell wakes once a cycle of the graph. Qt's media player decodes
// the 4 s file again and again: 189 wakeups and 15 ms of processor a second
// (sounds audit, 2026-12-16). Not `available` where the themes module has no
// LoopSound or no backend that loops (no PipeWire): AmbianceMedia.qml plays.

import QtQml
import QtQuick
import org.ticktock.themes as Themes

Item {
    LoggingCategory {
        id: tableLog
        name: "org.ticktock.table"
        defaultLogLevel: LoggingCategory.Warning
    }

    id: output

    // The output contract (AmbiancePlayer.qml): what to play, its amplitude,
    // playing or paused, and whether this way can play at all.
    property url source
    property real volume: 0
    property bool playing: false
    readonly property bool available: loop.available
    /// How it plays, for the log.
    readonly property string way: "the shell's sound stream"

    Themes.LoopSound {
        id: loop
        source: output.source
        volume: output.volume
        playing: output.playing
        onErrorStringChanged: {
            if (errorString !== "") {
                console.warn("tick-tock-table: the ambiance cannot play:", errorString);
            }
        }
    }

    // Test and debugging aid, as Qt's media player's states: 1 playing, 2 paused, 0 stopped.
    readonly property int state: String(source) === "" ? 0 : playing ? 1 : 2
    onStateChanged: console.info(tableLog, "tick-tock-table: ambiance player state", state)
}

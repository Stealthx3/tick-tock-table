// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Loops the theme's ambiance (rule 1.18). Loaded by path from
// TableAmbiance.qml. The volume never jumps (decision 39): it fades to each
// new level, out in fadeOutMs and in over fadeInMs, and pauses once faded to
// silence. A new sound (a theme change) is no exception: the old one fades
// out first, then the new one fades in from silence.
//
// Where the sound goes is the first of `outputs` that can play it: the
// shell's own sound stream (AmbianceStream.qml; about a quarter of the
// wakeups of Qt's media player, docs/status/2026-12-16-ambiance-stream.md),
// else Qt's media player (AmbianceMedia.qml). A system with neither only goes
// without the ambiance. The fades stay here, so both sound the same.

import QtQml
import QtQuick

Item {
    // Test and debugging output ("tick-tock-table: ..."), off unless
    // QT_LOGGING_RULES turns org.ticktock.table.info on (the e2e tests do).
    LoggingCategory {
        id: tableLog
        name: "org.ticktock.table"
        defaultLogLevel: LoggingCategory.Warning
    }

    id: player

    property url source
    /// The level to reach, as heard (0 to 1).
    property real volume: 0
    property int fadeOutMs: 400
    property int fadeInMs: 1500
    /// What it plays at now, on the way to `volume`, as heard. The fades
    /// move this, so they sound even rather than dropping fast and lingering.
    property real heard: 0
    /// Heard level to the output's amplitude (TableAmbiance sets the
    /// core's curve; the identity until then).
    property var toAmplitude: v => v

    /// The source playing now; `source` waits here while the old one fades out.
    property url playing
    /// Playing (true) or paused (false) on the output.
    property bool running: false

    /// The ways out, first first: each a QML file with `source`, `volume` (an
    /// amplitude), `playing`, `available` and `way`. One that does not load
    /// or is not available gives way to the next.
    property var outputs: ["AmbianceStream.qml", "AmbianceMedia.qml"]
    property int outputIndex: 0
    /// How it plays now (the output's `way`), empty while none can.
    readonly property string way: output.status === Loader.Ready && output.item.available ? output.item.way : ""

    // Set (in Component.onCompleted, below) once the player and its log
    // category are complete. The Loader
    // waits for it: loading during construction ran `next()` and `onLoaded`
    // before tableLog had its name, and on Qt 6.8 console.info then threw
    // ("A QmlLoggingCategory was provided without a valid name"), so the
    // player never moved on to the next output (Debian 13 in the shell's CI).
    property bool complete: false

    Loader {
        id: output
        objectName: "ambianceOutput"
        active: player.complete
        source: player.outputIndex < player.outputs.length ? player.outputs[player.outputIndex] : ""
        function next(why) {
            console.info(tableLog, "tick-tock-table: ambiance output", player.outputs[player.outputIndex], why);
            if (player.outputIndex + 1 >= player.outputs.length) {
                console.warn("tick-tock-table: the ambiance has no way to play (no sound stream that loops, no QtMultimedia); the Table stays silent");
            }
            player.outputIndex += 1;
        }
        onStatusChanged: {
            if (status === Loader.Error) {
                next("does not load");
            }
        }
        onLoaded: {
            if (!item.available) {
                next("cannot play here");
                return;
            }
            item.source = Qt.binding(() => player.playing);
            item.volume = Qt.binding(() => player.toAmplitude(player.heard));
            item.playing = Qt.binding(() => player.running);
            console.info(tableLog, "tick-tock-table: ambiance plays through", item.way);
        }
    }

    NumberAnimation {
        id: fade
        target: player
        property: "heard"
        onFinished: {
            if (player.heard > 0) {
                return;
            }
            player.running = false;
            if (String(player.playing) !== String(player.source)) {
                // Faded out for a new sound: swap, then fade it in.
                player.playing = player.source;
                player.update();
            }
        }
    }

    function update() {
        fade.stop();
        if (String(player.playing) !== String(player.source)) {
            if (player.heard > 0 && String(player.playing) !== "") {
                // Another sound, or none: the old one fades out first.
                fade.to = 0;
                fade.duration = player.fadeOutMs;
                fade.start();
                return;
            }
            player.playing = player.source;
        }
        const to = String(player.playing) !== "" ? player.volume : 0;
        if (to > 0) {
            player.running = true;
        }
        fade.to = to;
        fade.duration = to < player.heard ? player.fadeOutMs : player.fadeInMs;
        fade.start();
    }

    onVolumeChanged: update()
    onSourceChanged: update()
    // Test and debugging aid: each player's life, so a test can count them
    // (one in the whole session, rule 1.18).
    Component.onCompleted: {
        complete = true;
        console.info(tableLog, "tick-tock-table: ambiance player created");
        update();
    }
    Component.onDestruction: console.info(tableLog, "tick-tock-table: ambiance player destroyed")
    // Test and debugging aid: each sound as it starts, and the level heard
    // then (0 after a theme change: the old sound faded out first).
    onPlayingChanged: console.info(tableLog, "tick-tock-table: ambiance player source", String(player.playing).replace(/.*\//, "") || "-", "from heard", Math.round(player.heard * 1000) / 1000)
}

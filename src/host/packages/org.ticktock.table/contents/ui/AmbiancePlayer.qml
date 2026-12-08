// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Loops the theme's ambiance (rule 1.18). Loaded by path from
// TableAmbiance.qml, so a system without Qt Multimedia only goes without it.
// The volume never jumps (decision 39): it fades to each new level, out in
// fadeOutMs and in over fadeInMs, and pauses once faded to silence. A new
// sound (a theme change) is no exception: the old one fades out first, then
// the new one fades in from silence.

import QtQml
import QtQuick
import QtMultimedia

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

    MediaPlayer {
        id: media
        source: player.playing
        loops: MediaPlayer.Infinite
        audioOutput: AudioOutput {
            volume: player.toAmplitude(player.heard)
        }
        onErrorOccurred: (error, errorString) => console.warn("tick-tock-table: the ambiance cannot play:", errorString)
        // Test and debugging aid: 1 playing, 2 paused, 0 stopped.
        onPlaybackStateChanged: console.info(tableLog, "tick-tock-table: ambiance player state", playbackState)
    }

    NumberAnimation {
        id: fade
        target: player
        property: "heard"
        onFinished: {
            if (player.heard > 0) {
                return;
            }
            media.pause();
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
            media.play();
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
        console.info(tableLog, "tick-tock-table: ambiance player created");
        update();
    }
    Component.onDestruction: console.info(tableLog, "tick-tock-table: ambiance player destroyed")
    // Test and debugging aid: each sound as it starts, and the level heard
    // then (0 after a theme change: the old sound faded out first).
    onPlayingChanged: console.info(tableLog, "tick-tock-table: ambiance player source", String(player.playing).replace(/.*\//, "") || "-", "from heard", Math.round(player.heard * 1000) / 1000)
}

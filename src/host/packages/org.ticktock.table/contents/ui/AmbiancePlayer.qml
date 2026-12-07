// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Loops the theme's ambiance (rule 1.18). Loaded by path from
// TableAmbiance.qml, so a system without Qt Multimedia only goes without it.
// The volume never jumps (decision 39): it fades to each new level, out in
// fadeOutMs and in over fadeInMs, and pauses once faded to silence.

import QtQuick
import QtMultimedia

Item {
    id: player

    property url source
    /// The level to reach.
    property real volume: 0
    property int fadeOutMs: 400
    property int fadeInMs: 1500
    /// What it plays at now, on the way to `volume`.
    property real heard: 0

    MediaPlayer {
        id: media
        source: player.source
        loops: MediaPlayer.Infinite
        audioOutput: AudioOutput {
            volume: player.heard
        }
        onErrorOccurred: (error, errorString) => console.warn("tick-tock-table: the ambiance cannot play:", errorString)
    }

    NumberAnimation {
        id: fade
        target: player
        property: "heard"
        onFinished: {
            if (player.heard <= 0) {
                media.pause();
            }
        }
    }

    function update() {
        const to = String(player.source) !== "" ? player.volume : 0;
        fade.stop();
        if (to > 0 && String(player.source) !== "") {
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
        console.info("tick-tock-table: ambiance player created");
        update();
    }
    Component.onDestruction: console.info("tick-tock-table: ambiance player destroyed")
}

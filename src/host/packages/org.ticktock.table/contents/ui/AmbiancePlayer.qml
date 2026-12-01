// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Loops the theme's ambiance (rule 1.18). Loaded by path from
// TableAmbiance.qml, so a system without Qt Multimedia only goes without it.

import QtQuick
import QtMultimedia

Item {
    id: player

    property url source
    property real volume: 0

    MediaPlayer {
        id: media
        source: player.source
        loops: MediaPlayer.Infinite
        audioOutput: AudioOutput {
            volume: player.volume
        }
        onErrorOccurred: (error, errorString) => console.warn("tick-tock-table: the ambiance cannot play:", errorString)
    }

    function update() {
        if (player.volume > 0 && String(player.source) !== "") {
            media.play();
        } else {
            media.pause();
        }
    }

    onVolumeChanged: update()
    onSourceChanged: update()
    Component.onCompleted: update()
}

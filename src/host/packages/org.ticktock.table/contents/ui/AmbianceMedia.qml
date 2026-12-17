// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The ambiance's second way out (AmbiancePlayer.qml), where the shell's own
// sound stream cannot loop it (AmbianceStream.qml): Qt's media player. It
// costs more while it plays (it decodes the loop again and again), and a
// system without Qt Multimedia only goes without it.

import QtQml
import QtQuick
import QtMultimedia

Item {
    LoggingCategory {
        id: tableLog
        name: "org.ticktock.table"
        defaultLogLevel: LoggingCategory.Warning
    }

    id: output

    // The output contract (AmbiancePlayer.qml).
    property url source
    property real volume: 0
    property bool playing: false
    readonly property bool available: true
    readonly property string way: "Qt's media player"

    MediaPlayer {
        id: media
        objectName: "ambianceMediaPlayer" // for tst_ambianceplayer.qml
        source: output.source
        loops: MediaPlayer.Infinite
        audioOutput: AudioOutput {
            volume: output.volume
        }
        // A new source stops the player: on again if it was playing.
        onSourceChanged: {
            if (output.playing) {
                play();
            }
        }
        // play() while the source still loads can come to nothing: in
        // plasmashell, Qt 6.12's FFmpeg backend then loads it and stays
        // stopped, so the ambiance never started where this way plays (the
        // shell's CI, e2e.table's LW-58 step). Once it has loaded, it follows
        // `playing` again.
        onMediaStatusChanged: {
            if (mediaStatus !== MediaPlayer.LoadedMedia && mediaStatus !== MediaPlayer.BufferedMedia) {
                return;
            }
            if (output.playing && playbackState !== MediaPlayer.PlayingState) {
                play();
            } else if (!output.playing && playbackState === MediaPlayer.PlayingState) {
                pause();
            }
        }
        onErrorOccurred: (error, errorString) => console.warn("tick-tock-table: the ambiance cannot play:", errorString)
        // Test and debugging aid: 1 playing, 2 paused, 0 stopped.
        onPlaybackStateChanged: console.info(tableLog, "tick-tock-table: ambiance player state", playbackState)
    }
    onPlayingChanged: playing ? media.play() : media.pause()
}

// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Qt Multimedia's MediaPlayer, as far as AmbianceMedia.qml uses it (qmldir),
// with no sound. A new source loads for `loadMs`, as a real one does in the
// background, and the player stops. While it loads, play() and pause() come
// to nothing, as play() did in plasmashell with Qt 6.12's FFmpeg backend (it
// loaded the sound and stayed stopped: e2e.table's LW-58 step in the shell's
// CI); `lost` counts them.

import QtQml
import QtQuick

Item {
    id: media

    // The values are Qt Multimedia's.
    enum MediaStatus { NoMedia, LoadingMedia, LoadedMedia, StalledMedia, BufferingMedia, BufferedMedia, EndOfMedia, InvalidMedia }
    enum PlaybackState { StoppedState, PlayingState, PausedState }
    enum Loops { Infinite = -1, Once = 1 }

    /// For a test to tell this stand-in from the real player.
    readonly property bool fake: true
    property url source
    property int loops: 1
    property QtObject audioOutput
    property int mediaStatus: MediaPlayer.NoMedia
    property int playbackState: MediaPlayer.StoppedState
    property int loadMs: 50
    /// play() and pause() calls that came to nothing (while loading).
    property int lost: 0

    signal errorOccurred(int error, string errorString)

    function play() {
        if (mediaStatus === MediaPlayer.LoadingMedia) {
            ++lost;
        } else if (mediaStatus !== MediaPlayer.NoMedia) {
            playbackState = MediaPlayer.PlayingState;
            mediaStatus = MediaPlayer.BufferedMedia;
        }
    }
    function pause() {
        if (mediaStatus === MediaPlayer.LoadingMedia) {
            ++lost;
        } else if (mediaStatus !== MediaPlayer.NoMedia) {
            playbackState = MediaPlayer.PausedState;
        }
    }
    function stop() {
        playbackState = MediaPlayer.StoppedState;
    }

    onSourceChanged: {
        playbackState = MediaPlayer.StoppedState;
        loading.stop();
        if (String(source) === "") {
            mediaStatus = MediaPlayer.NoMedia;
        } else {
            mediaStatus = MediaPlayer.LoadingMedia;
            loading.start();
        }
    }
    Timer {
        id: loading
        interval: media.loadMs
        onTriggered: media.mediaStatus = MediaPlayer.LoadedMedia
    }
}

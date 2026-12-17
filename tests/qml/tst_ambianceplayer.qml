// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table's ambiance player (AmbiancePlayer.qml) with outputs that only
// write down what they are told: it plays through the first output that can,
// fades in and out, pauses at silence, and fades a theme's sound out before
// the next one starts (decision 39, audit T-04), whichever output plays. Qt's
// media player output (AmbianceMedia.qml) plays here too, on a stand-in for
// Qt Multimedia (fakes/QtMultimedia).

import QtQuick
import QtTest
import "../../src/host/packages/org.ticktock.table/contents/ui"

TestCase {
    id: testCase
    name: "AmbiancePlayer"
    when: windowShown

    Component {
        id: playerComponent
        AmbiancePlayer {
            fadeInMs: 150
            fadeOutMs: 60
        }
    }

    readonly property url fake: Qt.resolvedUrl("FakeAmbianceOutput.qml")
    readonly property url none: Qt.resolvedUrl("FakeAmbianceNone.qml")
    readonly property url media: Qt.resolvedUrl("../../src/host/packages/org.ticktock.table/contents/ui/AmbianceMedia.qml")
    // Qt Multimedia's playback states.
    readonly property int stoppedState: 0
    readonly property int playingState: 1
    readonly property int pausedState: 2

    function make(outputs) {
        const player = createTemporaryObject(playerComponent, testCase, { outputs: outputs });
        verify(player);
        const loader = findChild(player, "ambianceOutput");
        verify(loader);
        return [player, loader];
    }

    // The shell's sound stream first; where it cannot play (no backend that
    // loops) or does not load (no LoopSound in the themes module), the next.
    function test_firstOutputThatCanPlay() {
        let [player, loader] = make([none, fake]);
        tryCompare(player, "way", "fake");
        compare(player.outputIndex, 1);
        [player, loader] = make([Qt.resolvedUrl("NoSuchOutput.qml"), fake]);
        tryCompare(player, "way", "fake");
        [player, loader] = make([none]);
        tryCompare(player, "outputIndex", 1);
        compare(player.way, "");
        // The real list: the stream, then Qt's media player.
        const real = createTemporaryObject(playerComponent, testCase);
        compare(real.outputs, ["AmbianceStream.qml", "AmbianceMedia.qml"]);
    }

    // It fades in from silence while playing, fades out and then pauses.
    function test_fadesAndPauses() {
        const [player, loader] = make([fake]);
        tryCompare(player, "way", "fake");
        player.toAmplitude = v => v * v;
        player.source = "file:///room.wav";
        player.volume = 0.5;
        const out = loader.item;
        compare(out.playing, true);
        compare(String(out.source), "file:///room.wav");
        verify(player.heard < 0.5, "it fades in, not at once");
        tryCompare(player, "heard", 0.5);
        compare(out.volume, 0.25); // through toAmplitude
        player.volume = 0;
        compare(out.playing, true); // on its way down
        tryCompare(out, "playing", false);
        compare(player.heard, 0);
        compare(out.volume, 0);
        player.volume = 0.5;
        compare(out.playing, true);
        tryCompare(player, "heard", 0.5);
    }

    // A theme change mid-play: the old sound fades to silence and pauses,
    // and only then does the new one start, from silence.
    function test_aThemeChangeFadesOver() {
        const [player, loader] = make([fake]);
        tryCompare(player, "way", "fake");
        player.source = "file:///room.wav";
        player.volume = 0.5;
        tryCompare(player, "heard", 0.5);
        const out = loader.item;
        player.source = "file:///breeze.wav";
        compare(String(out.source), "file:///room.wav"); // still the old one, fading out
        tryVerify(() => String(out.source) === "file:///breeze.wav");
        compare(out.sources[out.sources.length - 1], "breeze.wav at 0.000 paused");
        compare(out.playing, true);
        tryCompare(player, "heard", 0.5);
        // To none: faded out, then nothing.
        player.source = "";
        tryVerify(() => String(out.source) === "");
        compare(out.sources[out.sources.length - 1], " at 0.000 paused");
        compare(out.playing, false);
    }

    // The theme's sound goes and comes back (the Pies theme source to
    // Plasma's and back, live walk LW-58): it plays again, on any output.
    // Also when it comes back before the old one has faded out.
    function test_aSourceRoundTrip() {
        const [player, loader] = make([fake]);
        tryCompare(player, "way", "fake");
        player.source = "file:///room.wav";
        player.volume = 0.5;
        tryCompare(player, "heard", 0.5);
        const out = loader.item;
        player.source = "";
        tryVerify(() => String(out.source) === "");
        compare(out.playing, false);
        player.source = "file:///room.wav";
        compare(String(out.source), "file:///room.wav");
        compare(out.playing, true);
        tryCompare(player, "heard", 0.5);
        // Gone and back while it still fades out: it never stopped.
        player.source = "";
        player.source = "file:///room.wav";
        compare(out.playing, true);
        tryCompare(player, "heard", 0.5);
        compare(String(out.source), "file:///room.wav");
    }

    // Qt's media player (AmbianceMedia.qml, the way out in the shell's CI),
    // here a stand-in (fakes/QtMultimedia) that loads each new source for a
    // while and lets play() come to nothing meanwhile, as Qt 6.12's FFmpeg
    // backend did in plasmashell. It plays all the same: at the start, after
    // the sound went and came back (LW-58), after a theme change, and again
    // after a pause at silence.
    function test_mediaPlaysOnceLoaded() {
        const [player, loader] = make([media]);
        tryCompare(player, "way", "Qt's media player");
        const mp = findChild(loader.item, "ambianceMediaPlayer");
        verify(mp && mp.fake, "Qt Multimedia's stand-in is not in use (tests/qml/fakes on the import path)");
        player.source = "file:///room.wav";
        player.volume = 0.5;
        compare(loader.item.playing, true);
        tryCompare(mp, "playbackState", playingState);
        verify(mp.lost > 0, "the stand-in let play() come to nothing while it loaded");
        compare(String(mp.source), "file:///room.wav");
        tryCompare(player, "heard", 0.5);
        // Gone and back: it stops, then plays the same sound again.
        player.source = "";
        tryVerify(() => String(mp.source) === "");
        compare(mp.playbackState, stoppedState);
        player.source = "file:///room.wav";
        tryCompare(mp, "playbackState", playingState);
        compare(String(mp.source), "file:///room.wav");
        tryCompare(player, "heard", 0.5);
        // Another sound: the old one fades out, the new one plays.
        player.source = "file:///breeze.wav";
        tryVerify(() => String(mp.source) === "file:///breeze.wav");
        tryCompare(mp, "playbackState", playingState);
        tryCompare(player, "heard", 0.5);
        // To silence it pauses; back up it plays.
        player.volume = 0;
        tryCompare(mp, "playbackState", pausedState);
        player.volume = 0.5;
        tryCompare(mp, "playbackState", playingState);
        // The volume reaches the player's output.
        tryCompare(player, "heard", 0.5);
        compare(mp.audioOutput.volume, 0.5);
    }

    // An output that loads after the player has started still gets what
    // plays now.
    function test_aLateOutputGetsTheState() {
        const [player, loader] = make([none]);
        player.source = "file:///room.wav";
        player.volume = 0.5;
        tryCompare(player, "heard", 0.5);
        player.outputs = [fake];
        player.outputIndex = 0;
        tryCompare(player, "way", "fake");
        compare(String(loader.item.source), "file:///room.wav");
        compare(loader.item.playing, true);
        compare(loader.item.volume, 0.5);
    }
}

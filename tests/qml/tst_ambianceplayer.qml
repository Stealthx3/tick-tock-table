// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table's ambiance player (AmbiancePlayer.qml) with outputs that only
// write down what they are told: it plays through the first output that can,
// fades in and out, pauses at silence, and fades a theme's sound out before
// the next one starts (decision 39, audit T-04), whichever output plays.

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

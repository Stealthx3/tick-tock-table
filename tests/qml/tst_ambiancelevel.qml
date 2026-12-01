// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// org.ticktock.table's AmbianceLevel gives the Table's ambiance its volume
// (rule 1.18), as the core does.

import QtQuick
import QtTest
import org.ticktock.table

TestCase {
    name: "AmbianceLevel"

    function test_level() {
        compare(AmbianceLevel.level({ hasSound: true, themeVolume: 0.25 }).volume, 0.25);
        compare(AmbianceLevel.level({ hasSound: true, themeVolume: 0.25 }).reason, "playing");
        compare(AmbianceLevel.level({ hasSound: true, themeVolume: 0.5, mediaPlaying: true }).reason, "media playing");
        compare(AmbianceLevel.level({ hasSound: true, themeVolume: 0.5, mediaPlaying: true }).volume, 0);
        verify(AmbianceLevel.level({}).fadeOutMs < AmbianceLevel.level({}).fadeInMs, "a quick fade out, a slower fade in");
        compare(AmbianceLevel.level({ hasSound: true, themeVolume: 0.5, fullscreen: true }).volume, 0);
        compare(AmbianceLevel.level({ hasSound: true, themeVolume: 0.5, doNotDisturb: true }).reason, "do not disturb");
        compare(AmbianceLevel.level({}).reason, "no sound");
    }
}

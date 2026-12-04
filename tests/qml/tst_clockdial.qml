// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// org.ticktock.table's ClockDial gives the clock-dial wallpaper its hand and
// tint (rule 5.4).

import QtQuick
import QtTest
import org.ticktock.table

TestCase {
    name: "ClockDial"

    function test_hand() {
        compare(ClockDial.handAngle(new Date(2026, 10, 30, 3, 0)), 90);
        compare(ClockDial.handAngle(new Date(2026, 10, 30, 18, 30)), 195);
    }

    function test_tint() {
        const noon = ClockDial.tint(new Date(2026, 10, 30, 13, 0));
        const night = ClockDial.tint(new Date(2026, 10, 30, 1, 0));
        verify(noon.glow.r > noon.glow.b, "warm by day");
        verify(night.glow.b > night.glow.r, "cool at night");
        verify(noon.handOpacity > 0 && noon.handOpacity < 1, "a faint hand");
        verify(noon.hand.r > noon.hand.b, "an amber hand");
    }
}

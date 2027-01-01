// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Bare wallpaper as an input surface: every pointer, touch, pen and key event
// on it goes through tick-tock-input's matrix rows (PieInputArea), so the
// Table pie opens with whatever each input's context trigger is (right-click,
// two-finger tap, press and hold, the barrel button, Menu or Shift+F10) in
// that input's pie mode (rules 1.9, 1.12). While the summoning button is
// still held, its moves and release arrive here (the press grabbed this
// surface) and drive the pie, so one stroke can choose a slice.

import QtQuick
import org.ticktock.input

PieInputArea {
    id: area

    // The shared timings (the gesture vocabulary, approved 2026-12-30; the
    // matrix's `timings`), for the Table, which loads this file by path and
    // does not import the module itself. Undefined with a module older than
    // GestureValues.
    readonly property var timings: typeof GestureValues !== "undefined" ? GestureValues : undefined

    // A press on bare wallpaper gives the Table the keyboard focus, as a
    // click on a desktop does, so Menu and Shift+F10 then open the Table pie
    // (rule 2.18) rather than going to the widget clicked last (live walk
    // LW-52). Passive: the press still reaches the input area itself.
    PointHandler {
        acceptedButtons: Qt.AllButtons
        onActiveChanged: {
            if (active && !area.activeFocus) {
                area.forceActiveFocus(Qt.MouseFocusReason);
            }
        }
    }
}

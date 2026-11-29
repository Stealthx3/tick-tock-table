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
}

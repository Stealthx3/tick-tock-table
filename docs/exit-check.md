<!-- SPDX-FileCopyrightText: Tick-Tock contributors -->
<!-- SPDX-License-Identifier: GPL-2.0-or-later -->

# Exit check: the Table and widgets (plan 5.9, task 7.6)

Run 2026-12-06 on the Dell, nested and headless (`~/tt-work/table`, main with PRs #81 and #82's tests): 14 of 14 `tick-tock-table.*` tests pass (5 core, 1 renderer, 8 end-to-end).

**Second pass, 2026-12-12** (Phase 7 after the audit): main at 3e1fe24 in the whole shell's build on the Dell, nested and headless. 15 of 15 `tick-tock-table.*` tests pass: 5 core, 1 renderer, 1 host (`host.i18n`) and 8 end-to-end, none skipped. Every row below still passes as it did. Rows the audit's fixes changed are marked "(re-run 12-12)". New behaviour since 6 December is in its own table after them.

**Done when:** any widget from the KDE Store installs and runs unchanged on the Table and in the overlay.
**Check first:** shortcuts other apps register against Meta+Space, on a real system.

| # | Check | Result | How proven |
|---|---|---|---|
| 1 | The shell package's `layout.js` makes an empty Table: no panels, no widgets, the overlay a second containment | pass | `e2e.table` (`panels=0`, `type=org.ticktock.table widgets=1 overlays=1` with the test widget) |
| 2 | A widget installed the way the KDE Store installs one (`kpackagetool6`) runs on the Table | pass | `e2e.table`: the test widget runs and takes a left click, its own action runs |
| 3 | The same widget runs unchanged in the overlay | pass | `e2e.table`: the overlay opens with the widget lifted into it (`lifting 1 widget`), it has its pie there, it survives the overlay; `e2e.summon`: positions are the same on the Table and in the overlay |
| 4 | A real download from the KDE Store (Get New Widgets, the network, a real third-party package) | hand check | Dell: right-click the Table, Widgets ▸ Add widget…, Get New Widgets…, install one widget, put it on the Table, open the overlay (Meta+Space), use it there; remove it |
| 5 | Right-click on bare wallpaper opens the Table pie, eight slices in order | pass (re-run 12-12) | `e2e.table`, `core.table-pie`; slot 2 is now Edit widgets (#104), no longer the dimmed "(open)" (audit P-01) |
| 6 | The widget pie on a widget: Configure, Resize, Lock, Other screen, Remove, Add widget, Widget actions, Overlay only | pass | `e2e.table` |
| 7 | The overlay summons from the Widgets slice, Meta+Space (tap, second tap, held on every screen), over D-Bus; Esc and a click on empty space close it; one surface while open, none when dismissed | pass | `e2e.summon`, `e2e.table` |
| 8 | The overlay's look: dim rgba(6,8,12,0.62) over a blur, widgets lifted at the same places | pass (blur strength: hand) | `e2e.summon`, pixel check 2026-12-06; the blur asked for (`e2e.table`) but its strength is KWin's own setting: hand check, see below |
| 9 | Meta+Space belongs to the overlay on a real login | pass | Dell real login 2026-12-05 (`activate widget 10=Meta+Space`); `e2e.summon` restart and late-screen cases |
| 10 | Check first: other apps' shortcuts against Meta+Space | partly | read-only on the Dell, 2026-11-29: nothing holds it (`docs/status.md`). Hand: IBus and Fcitx 5 as the virtual keyboard, and `grp:win_space_toggle` |
| 11 | The clock-dial wallpaper, hand, tint, per-desktop wallpapers | pass | `e2e.dial`, `e2e.desktops`, `core.clockdial` |
| 12 | The Table card (`~/Desktop`), drops, Paste, New | pass (re-run 12-12) | `e2e.card`; one card per screen by default, or one shared by every screen with `TableCardShared` (#105, audit C-01): `e2e.summon` |
| 13 | Virtual desktops: the ring, the previews, New, switching | pass | `e2e.desktops` |
| 14 | Screens: Mirror, Extend, Only this, Other screen | pass (re-run 12-12) | `e2e.screens`, `core.screens`; after Mirror or Only this, a Keep or Revert pie that reverts after 15 s with no answer (#103, audit M-01) |
| 15 | Crash recovery: SIGSEGV on plasmashell, the Table comes back with a screen, widgets in place, Meta+Space, working overlay | pass nested (re-run 12-12) | `e2e.crash` (back in 4 s on 12-12), with no core and no DrKonqi for the intended crash (#114). Loop guard: plasmashell's own unit, `Restart=always` with `StartLimitBurst=3` in 60 s, read on the Dell 12-12 (three restarts in a minute, then it stays down). Hand: DrKonqi's report and the real unit (below) |
| 16 | Screen readers: the overlay is a named pane | pass (re-run 12-12) | `e2e.atspi`; the Table pie by the pie engine's survey. Since 12-06 it also checks a widget reached by Tab (a focused node with the widget's name and a role) and a widget held to move (the same node, nothing added) |
| 17 | Anti-aliasing of the previews, tile masks, wallpaper, on GPU | pass | by eye, Dell nested on hardware GL, 2026-12-05 |
| 18 | Real multi-monitor hardware, hot-plug | not provable yet | needs two real displays; nested outputs stand in for them |
| 19 | Table ambiance sound on real audio | hand check | Dell: log in, the theme's room tone plays once, at its own volume, on the first screen's Table |

## Since 6 December (second pass, 2026-12-12)

| # | Check | Result | How proven |
|---|---|---|---|
| 20 | Press and hold a widget, then drag: it moves (maintainer decision, 2026-12-10; #111) | pass | `e2e.table` (`move_hold`) |
| 21 | A widget held to move is lifted (1.04 times over a shadow); with reduced motion, the shadow alone (#113) | pass | `e2e.table` (`lift_mouse`, `lift_reduced`). The look itself (PLACEHOLDER values): hand check 6 |
| 22 | Tab reaches each widget; Menu or Shift+F10 opens its pie at its centre (audit P-06; #101) | pass | `e2e.table` (`tab_widget`), `e2e.atspi` |
| 23 | Edit widgets turns Plasma's edit mode on (#104) | pass | `e2e.table` (`edit_widgets`), `core.table-pie` |
| 24 | The Table's words can be translated (audit P-07; #108) | pass | `host.i18n` (skipped where only the C locale is installed) |
| 25 | The ambiance follows Theme sounds, All sounds and its own volume (audit T-01; #99, #109) | pass | `e2e.table` (`all_sounds_half`), `core.ambiance`. On real audio: row 19 |
| 26 | The desktops strip takes its colours and type from the active theme (audit V-03; #107) | hand check | by eye, hand check 7 |
| 27 | Table settings changed with no notification still take effect (`TableCardShared`, `WallpaperPerDesktop`, `OverlaySummonPieSlice`; #117, #119) | pass | `e2e.summon` (`card_shared_reread`), `e2e.desktops` (`perdesktop_reread`) |

## Hand checks for the Dell sheet

1. **Store widget (row 4):** as in the row.
2. **Meta+Space and input methods (row 10):** with IBus, then Fcitx 5, as the virtual keyboard (System Settings ▸ Keyboard ▸ Virtual Keyboard) and with `grp:win_space_toggle` set, press Meta+Space on the Table: the overlay opens, the input method does not switch (or note which wins).
3. **Crash (row 15):** `kill -SEGV $(pidof plasmashell)` on a spare session: the Table is back within a few seconds with the widgets where they were; DrKonqi offers its report; Meta+Space opens the overlay.
4. **Overlay blur (row 8):** with windows open behind, Meta+Space: the windows are blurred and dimmed, the Table's widgets sharp in front.
5. **Two displays (row 18):** plug and unplug a second display; the Tables and the overlay follow; Meta+Space opens on the screen in use. With both plugged in, Screens ▸ Only this: a Keep or Revert pie opens; leave it, and after 15 s both screens come back.
6. **Widget lift (row 21):** press and hold a widget on the Table, then drag it: it rises a little over a soft shadow while held, moves, and settles back where it was dropped. On a touch screen too, if the Dell has one.
7. **Desktops strip colours (row 26):** in Ember, then in another theme, open the Table pie's Desktops ring: the strip's tiles, names and highlight follow the theme.

## Fixes made for the second pass (2026-12-12)

A widget reached by Tab had a name but no role (AT-SPI "filler", which a screen reader announces as nothing). Each widget's container is now a group named for its widget (`Accessible.Grouping`). `e2e.atspi` gains the widget checks of row 16.

## Fixes made for this check

None new: the Dell findings of 2026-12-05 (Meta+Space not registered, widgets packed in the corner) were fixed in #76, #78 and #79 before this run.

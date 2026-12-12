<!-- SPDX-FileCopyrightText: Tick-Tock contributors -->
<!-- SPDX-License-Identifier: GPL-2.0-or-later -->

# Artbook walk: the Table (plan task 7.5, 4 Dec 2026)

Plates from artbook ed. 5.13, compared with screenshots of a headless nested Plasma 6.7.5 session in Ember. The Timepiece in the plates is not the Table's.

| Plate | Result |
|---|---|
| dk-empty | Matches after this change: dark gradient, glow, off-centre 60-tick dial, faint hour hand. |
| dk-wallpaper | Matches after this change: night, morning and day tints, blended through the day. |
| dk-pie | Differs by rule 5.5: set and order follow the written rule, which wins over the plate. Hub reads "The Table" on one screen, the plate "Next / Table". Submenus open as a node chain, the plate draws an outer child ring (pie engine). Slices name the artbook's icons. "(open)" is a placeholder. |
| dk-desktops | Matches in the strip: tiles, names below, current in the highlight colour, dashed "New" tile. Differs: previews draw window outlines, not their contents; the child ring as above; the hub stroke is a dropped feature (maintainer, 2026-12-04). |
| dk-screens | Matches in content (Mirror, Extend, Arrange, Only this; dimmed on one screen). Child ring as above. Two screens are covered by e2e only, not compared by eye. |
| dk-files | Differs: the card is Plasma's folder view, titled "Desktop Folder", with no item count (theme and widget look). Not compared during a drag. |
| dk-summon | Pie slice, key and gesture exist. The plate's Widgets slice is now Widgets ▸ Manage widgets. Gesture not tried on hardware. |
| wdg-overlay | Matches in behaviour: widgets rise, the rest dims. Widget looks are Plasma's (themes). |
| wdg-add | Not compared: Plasma's own widget explorer, not captured in the walk. |
| dial-desk | Not the Table's: the volume dial inside a pie (controls). |
| dk-handheld, dk-tv-xr | Later releases; not compared. |

Widget pie (atlas, not a plate here): drawn as a full pie, not the hollow ring (known placeholder); the hub shows the switch count ("0 on") under the widget's name, the engine's rule for pies with flip slices (pie engine to confirm for mixed pies). Lock, Widget actions and Overlay only use themes' placeholder glyphs.

## Motion

| Motion | Result |
|---|---|
| Widget overlay rise and fall | 280 ms in, 240 ms out, scaled by the speed keys. |
| Wallpaper cross-fade | Plasma's, scaled by the speed keys. |
| Dial hand and tint | Steps once a minute; too small to see. |
| Pie open, submenu, aim | The pie engine's. |
| Desktop preview strip | No motion of its own. |
| Desktop step by a sideways stroke on the hub (dk-desktops) | Differs: the hub stroke is a dropped feature (maintainer, 2026-12-04); a slice changes the desktop. |

## Close-out (plan task 7.5, 6 Dec 2026)

Each row marked "differs" above, re-checked against main on 6 Dec (code, decisions and the tests; no new screenshots for the rows that did not change):

| Row | Now | Why |
|---|---|---|
| dk-empty, dk-wallpaper | matches | The dial is unchanged except that the hour hand and its pivot are one shape (maintainer, 2026-12-04; #67). |
| dk-pie: slice set and order | decided | Rule 5.5 wins over the plate; recorded as "differs by rule 5.5" in Decisions-answered-2026-12-01.md ("N on" on mixed pies, 2026-12-04). |
| dk-pie, dk-desktops, dk-screens: child rings | decided | Child rings are a short arc outside the chosen slice, as in the plates (maintainer's walk answers, 2026-12-04); drawn by the pie engine. |
| dk-pie: hub text | decided | The hub's second line stays empty when the aimed slice has no description (walk answers, 2026-12-04). |
| dk-desktops: hub stroke | decided | Dropped (maintainer, 2026-12-04). A slice changes the desktop. |
| dk-desktops: previews | still differs | They draw window outlines, not the windows' contents (as Plasma's pager does). Now anti-aliased and masked to the tile's rounded corners (#74, #75). Contents would need live window thumbnails: not planned for release 1. |
| dk-screens | matches | Two real screens by eye are a hand check (`docs/exit-check.md`, row 18). |
| dk-files: card frame and title | decided, routed | The card frame is the theme's (Ember `widgets/background.svg`; Decisions-answered, "Widget card frame: themes"). |
| dk-summon | matches | The plate's Widgets slice is now Widgets ▸ Manage widgets (maintainer, 2026-11-30). Gesture on hardware: hand check. |
| wdg-overlay | matches | Widgets rise at their own places, the rest dims (rgba 6,8,12,0.62, checked by pixels 6 Dec), the overlay surface exists only while called, and it covers The Timepiece like any window (maintainer, 2026-12-04). |
| Widget pie: full pie, not a hollow ring | still differs | Known placeholder until the artbook draws the hollow ring. |
| Widget pie: hub "0 on" | decided | A mixed pie shows no count (integration default, 2026-12-04, open to the maintainer). |
| Motion: hub sideways stroke | decided | As above. |
| wdg-add | not compared | Plasma's own widget explorer. |

## Second close-out (Phase 7 after the audit, 12 Dec 2026)

The rows the 2026-12-06 audit and its fixes touched, re-checked against main at 3e1fe24 (code, decisions and the Dell's test run of 12 Dec; no new screenshots):

| Row | Now | Why |
|---|---|---|
| Widget move (no plate; audit I-02, the maintainer's Dell report of 10 Dec) | decided, fixed (#111, #113) | Press and hold, then drag (maintainer decision, 2026-12-10). While held the widget is lifted, 1.04 times over a soft shadow, then drops back (integration decision, 2026-12-10, open to the maintainer). The values are PLACEHOLDERs until the artbook or a theme key gives a lift. `e2e.table` covers the move and the lift. The look is a hand check (`docs/exit-check.md`, hand check 6). |
| dk-files: a card per screen (audit C-01) | decided, fixed (#105) | Each screen's Table adds its own card by default. With `[Table] TableCardShared`, one card is shared by every screen (maintainer decision, 2026-12-08; the switch is in themes' Table settings page). The plate shows one screen, so it shows either case. The card's frame and title are as in the first close-out. |
| dk-pie: the "(open)" slot | fixed (#104) | Slot 2 is Edit widgets (audit P-01), so the placeholder is gone. The set and order still follow rule 5.5. |
| dk-desktops: strip colours | fixed (#107) | The strip takes its colours and type from the active theme (audit V-03), as the plate's highlight colour does. By eye in a second theme: hand check 7. |
| dk-screens: after Mirror or Only this | decided, fixed (#103) | A Keep or Revert pie, which reverts after 15 s (maintainer decision, 2026-12-08, audit M-01). No plate draws it, and its look is the pie engine's. |

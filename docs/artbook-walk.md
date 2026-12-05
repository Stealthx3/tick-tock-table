<!-- SPDX-FileCopyrightText: Tick-Tock contributors -->
<!-- SPDX-License-Identifier: GPL-2.0-or-later -->

# Artbook walk: the Table (plan task 7.5, 4 Dec 2026)

Plates from artbook ed. 5.13, compared with screenshots of a headless nested Plasma 6.7.5 session in Ember. The Timepiece in the plates is not the Table's.

| Plate | Result |
|---|---|
| dk-empty | Differs by the maintainer's request (2026-12-04): the dial is centred, wholly on screen, thinner and fainter than the plate's off-centre one. Gradient, glow and ticks match. Widget card frames are the desktop theme's (themes). |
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

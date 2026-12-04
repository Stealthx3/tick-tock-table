<!-- SPDX-FileCopyrightText: Tick-Tock contributors -->
<!-- SPDX-License-Identifier: GPL-2.0-or-later -->

# Artbook walk: the Table (plan task 7.5, 4 Dec 2026)

Plates from artbook ed. 5.13, compared with screenshots of a headless nested Plasma 6.7.5 session in Ember. The Timepiece in the plates is not the Table's.

| Plate | Result |
|---|---|
| dk-empty | Matches after this change: dark gradient, glow, off-centre 60-tick dial, faint hour hand. |
| dk-wallpaper | Matches after this change: night, morning and day tints, blended through the day. |
| dk-pie | Differs: slice order and set follow rule 5.5 and the 2026-11-30 decision, the plate is older (decision: redraw the plate?). Hub reads "The Table" on one screen, the plate "Next / Table". Submenus open as a node chain, the plate draws an outer child ring (pie engine). Slices now name the artbook icons (Widgets excepted: themes has no `addwidget` glyph); the walk build carried an older themes without the glyphs, so it showed labels, and "Wallpaper" wraps mid-word there (pie engine). "(open)" is a placeholder. |
| dk-desktops | Differs: the preview strip sits tight under the pie, previews carry no window thumbnails, and "New" has no dashed tile. Child ring as above. |
| dk-screens | Matches in content (Mirror, Extend, Arrange, Only this; dimmed on one screen). Child ring as above. Two screens are covered by e2e only, not compared by eye. |
| dk-files | Differs: the card is Plasma's folder view, titled "Desktop Folder", with no item count (theme and widget look). Not compared during a drag. |
| dk-summon | Pie slice, key and gesture exist. The plate's Widgets slice is now Widgets ▸ Manage widgets. Gesture not tried on hardware. |
| wdg-overlay | Matches in behaviour: widgets rise, the rest dims. Widget looks are Plasma's (themes). |
| wdg-add | Not compared: Plasma's own widget explorer, not captured in the walk. |
| dial-desk | Not the Table's: the volume dial inside a pie (controls). |
| dk-handheld, dk-tv-xr | Later releases; not compared. |

Widget pie (atlas, not a plate here): drawn as a full pie, not the hollow ring (known placeholder); the hub shows the switch count ("0 on") under the widget's name, the engine's rule for pies with flip slices (pie engine to confirm for mixed pies). Lock, Add widget, Widget actions and Overlay only keep Breeze icons (no artbook glyph).

## Motion

| Motion | Result |
|---|---|
| Widget overlay rise and fall | 280 ms in, 240 ms out, scaled by the speed keys. |
| Wallpaper cross-fade | Plasma's, scaled by the speed keys. |
| Dial hand and tint | Steps once a minute; too small to see. |
| Pie open, submenu, aim | The pie engine's. |
| Desktop preview strip | No motion of its own. |
| Desktop step by a sideways stroke on the hub (dk-desktops) | Not implemented here; needs the engine's hub gesture. |

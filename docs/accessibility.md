<!-- SPDX-FileCopyrightText: Tick-Tock contributors -->
<!-- SPDX-License-Identifier: GPL-2.0-or-later -->

# Screen readers on the Table (plan task 7.1)

The Table pie follows the slice convention of tick-tock-pie-engine (`docs/accessibility.md` there) and passes its AT-SPI survey. This page covers what is not a pie.

| Surface | Exposed as | Notes |
|---|---|---|
| Widget overlay | `Pane` "Widget overlay", described "Your widgets, brought to the front. Press Escape to put them back." | Only while it is open (`Accessible.ignored` otherwise, so the hidden overlay windows of the other screens are not on the tree). Opening and closing are announced ("Widget overlay opened. Escape closes it.", "Widget overlay closed."). The dim is ignored. |
| Lifted widgets | Plasma's own | Each widget says its own name; the overlay does not wrap them. |
| Widgets on the Table, reached by Tab (#101) | `Grouping`, named for the widget (its title) | Focused by Tab and Shift+Tab; Menu or Shift+F10 opens its pie. The widget's own controls are inside the group. Before 12 Dec it had no role (AT-SPI "filler"), so it was announced as nothing. |
| A widget held to move (#111, #113) | the same group | The lift is a scale and a shadow on the same item: nothing is added to the tree while held. |
| Keep or Revert after Mirror or Only this (#103) | a pie | Pie engine slices ("Keep", "Revert"); the hub says "Reverts in 15 seconds". |
| Desktop previews | ignored | A picture of what the Desktops slices say; the pie's slices are the controls. |
| Clock-dial wallpaper | not exposed | Decoration; plain items have no role. |
| Table settings page | Plasma's controls | The check box is named by its text and described. |
| Resize handles | Plasma's own | |

Keyboard: unchanged. Esc closes the overlay; no new focus behaviour.

## Check

`tick-tock-table.e2e.atspi` starts plasmashell in a headless nested KWin with its own accessibility bus (needs at-spi2-core and python-gobject; skipped without them), summons the overlay and walks plasmashell's AT-SPI tree: one named, described pane while open, none when dismissed. Then it puts the test widget on the Table and reaches it by Tab. The focused node must carry the widget's name and a grouping role. While the widget is held to move, the same node must still be there and nothing new on the tree.

The Table's own names and announcements (the overlay's) are translated with its other words (`i18nd`, `host.i18n`). A widget's name is its own title, translated by the widget.

Not covered: the announcements themselves (no listener in the test); the pie (the engine's survey).

# The Table pie draws the artbook's glyphs (2026-12-18, branch `feat/artbook-glyphs`)

Artbook edition 5.17 draws the Table's glyphs on its icon page (p. 18, "The Table and widgets") and on plate dk-pie (p. 120); tick-tock-themes now has them all (its `docs/icons.md`).

- **Paste** is the clipboard, `tt-paste` (was Copy's `tt-copy`); **New** the plus in a circle, `tt-new` (was `tt-files`); in the pie and its descriptor.
- **Screens:** Mirror, Extend, Arrange and Only this draw `tt-mirror`, `tt-extend`, `tt-arrange` and `tt-onlythis`.
- **Widgets:** Add widget… `tt-addwidget`, Remove `tt-delete`; Manage widgets has no glyph in the icon set and keeps its label (rule 1.14).
- **Test:** `table_pie` `testOrder`: the top level's, Screens' and Widgets' icons.

## Interface needs

tick-tock-themes' artbook glyphs pull request first (`tt-paste`, `tt-new`, the screen glyphs).

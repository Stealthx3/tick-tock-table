# Child rings for a finger on a PC handheld (2026-12-31, branch `feat/handheld-rings`)

The device matrix gives a handheld's touch screen child rings. The Table's own pies already asked for that mode on a hold, but did not tell the pie that a finger opened it. So the rings were not always fitted to the screen, and a mouse left alone under the pie could aim in it.

- **Every pie a finger opens** takes the touch screen's mode in one place, `modeByFinger()` in `TablePieWindow.qml`, which also tells the pie and its input layer: the Table pie, the widget pie (on the Table, in the overlay, and where it stands in for an app's or a file's pie), and both on Plasma's own desktop.
- **An app icon's widget pie** (its pie's More) opens in the mode of what opened the icon's pie: a finger's hold or a right-press.
- **The Screens pie** (Keep or Revert, after Mirror or Only this) opens in the finger's mode when a finger chose the layout; it always took the mouse's. It has no submenus, so it looks the same.
- **`ShowTablePieAt`** (the home pie's Context slice) does not say which input asked. Its pie opens as a node chain and turns to rings at the first touch, before a submenu opens; tick-tock-input does that once the handheld's rows are on by default.
- **On a desktop,** with the mouse on a handheld, and with an input module that has no rows for a handheld, everything is a node chain as before. With an older pie engine the rings open too, but may run off the screen.

**Merge order:** after tick-tock-pie-engine's change of the same day, before tick-tock-input's.

**Tests:** `e2e.rings-handheld` and `e2e.rings-desktop` (`tests/e2e/test-handheld.sh`) run the same session with each device's rows, 1280x800: the Table pie by taps and in one stroke, in the middle, at an edge and in a corner; three levels; the widget pie, by finger and then by the mouse; `ShowTablePieAt`; the Screens pie. The handheld's fails on the Table before this (the Screens pie's mode; the resting pointer aimed).

**Runs,** Plasma 6.8 in a container, each component at its branch for the rings: both tests 20 times calm and 20 times under CPU load (four tests and eight busy loops on four CPUs), all passed; the whole Table suite once, 24 of 24. With tick-tock-input and tick-tock-pie-engine from before the rings: both pass too; with an input module that has no `modeFor`, node chains. Plasma 6.6 not run: the local image cannot build the Table's host.

**Open points**

- Not tried on a real handheld.
- A finger held within about 10 px of a screen edge and lifted in place opens the submenu at that end of the pie: the pie moves in from the edge, and the finger is then outside its hub. That is so on a desktop too, and not changed here.
- In the nested KWin a fake pointer is a touchpad to Qt, which has rings on a handheld too. The mouse's node chain is tested where its press stays with the widget.
- `ShowTablePieAt` could name the input; nothing needs it now.

# A file pie in the Table card is for the file you clicked (2026-12-20, branch `fix/card-selection`)

With other files selected in the Table card, a right-click on a file that was not one of them opened a file pie for all of them. Trash, Copy or Open then took the selected files along. The hub said so ("3 files"), but a right-click anywhere else in Plasma is for the clicked file alone.

- **The cause:** `openFilePie()` in `main.qml` called Folder View's `setSelected()`, which adds to the selection, without clearing it first. `PlasmaDesktopPie.qml` already cleared it. The rename after New in the card had the same gap and is fixed too.
- **Found by** the nightly on Plasma's development version, where `e2e.card` has failed this way since at least 2026-12-16. There the files just made stay selected. On released Plasma that selection is gone by then, so the test passed, but the fault is there as soon as you select files yourself: reproduced on Plasma 6.6.
- **Unchanged:** a right-click on one of several selected files is for all of them.
- **Tests:** `e2e.card` selects two files with Ctrl, right-clicks one (the pie is for both), then right-clicks a third (the pie is for it alone). Without the fix it fails with all three files.
- **Also in the tests:** `Dismiss` was sent with `dbus-send` without `--print-reply`, which sends a signal, so it never closed the pie. Corrected in `e2e.card` and `e2e.plasma-desktop`.
- **Runs** (Ubuntu image, Plasma 6.6, the shell's combined build at pins round 39): all 18 of this project's tests pass, none skipped. Not run on the Dell, which was off, nor on Arch or neon.

Open points: the nightly will show whether this was all of `e2e.card`'s failure on Plasma's development version. Interface needs: none.

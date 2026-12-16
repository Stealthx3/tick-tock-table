## The end-to-end tests wait for the pie, not for a fixed time: in review (branch `dial-waits-for-pie`)

`e2e.dial` failed 9 of 9 times in the Ubuntu 26.04 image: it read the slice's angle 700 ms after the right-click, before the session's first pie was in the log. The angle was empty, the pointer went straight up and the test chose Widgets in place of Wallpaper. Tests only; the Table itself does not change.

- `tests/e2e/pie.sh` (new, sourced by the sessions that aim at slices) has `pie_slice`: it waits up to 15 s for a new "open at" line and prints the slice's centre and angle. With no new pie, or no such slice in it, the test fails and says which slice is missing. No angle is guessed any more.
- The same fixed wait was in `e2e.table`, `e2e.desktops` and `e2e.screens`; they use it too, as do `e2e.card`, `e2e.summon` and `pull.sh`, which waited already but guessed or went on with no angle. `e2e.dbus-pie` waits already and aims at nothing.
- In `e2e.table` and `e2e.card`, steps that only count or read a pie's line now wait for that line as well.
- Reproduced in the same image held to half a CPU: the old script reads an empty angle with no pie in the log yet, and fails; the new one passes.

Interface needs: none.

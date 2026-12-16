## The end-to-end pulls go past the 110 px notch: in review (branch `pull-past-notch`)

Pins round 31's trial failed in `e2e.table` and `e2e.card` on all three systems: the scripts pulled Remove 95 px past the rim, and tick-tock-controls#85 moved the notch from 72 to 110 px. Tests only; the Table itself does not change.

- `tests/e2e/pull.sh` (new, sourced by both sessions) holds the one copy of the notch, `PULL_NOTCH`, named after the controls' `PullSettings::notchDistance`. `pull_args` pulls to 1.2 times the notch; `pull_remove` opens a widget's pie and pulls Remove from where the log says it is.
- The pull bends to the nearest direction that stays on the screen the whole way, and says so when there is none. Before, it went straight out along the slice, wherever that ended.
- Open point: nothing in the running shell reports the notch, so a later change of it in tick-tock-controls has to be copied to `PULL_NOTCH`. Interface needs: none.

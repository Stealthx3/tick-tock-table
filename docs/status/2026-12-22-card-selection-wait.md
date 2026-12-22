# `e2e.card` waits for every file it clicks (2026-12-22, branch `fix/card-selection-wait`)

The selection step added in `fix/card-selection` failed in the shell's whole-shell build on Ubuntu (Plasma 6.6 and 6.7): `file_pie_selection=` was empty.

- **The cause, in the test:** it took the files' points from the last "card items:" line that named hello.txt. third.txt comes with the paste, and on a slow machine the card lays it out after the paste job has reported. The line it read then had no point for third.txt, and the step was skipped without a word: no click, no pie. With temporary logging, the failed runs showed no right-press at all before the one on hello.txt. The product was right.
- **Reproduced** in the Ubuntu image with the shell's whole-shell build at tick-tock-shell#140's pins, limited to two CPUs: 3 of 5 runs failed this way.
- **The fix:** the same 15 s wait now lasts until one line names hello.txt, second.txt and third.txt. If a point is still missing, the result says so (`file_pie_selection=(no point for …)`) instead of reading as an empty selection. The selection's line is read only from pies asked for after the step began.
- **Runs** (same image and limit): 6 of 6 pass, three at a time. With the product's `clearSelection()` removed, `e2e.card` fails with hello.txt, second.txt and third.txt, as before. Not run on the Dell, which was off.

Open points: none. Interface needs: none.

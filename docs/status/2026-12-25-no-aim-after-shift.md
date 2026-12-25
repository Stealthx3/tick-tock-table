# The file pie pushed off its icon aims nothing until the pointer moves (2026-12-25, branch `fix/no-aim-after-shift`)

#142 noted it in `e2e.plasma-desktop`: a right-click on a desktop icon by the screen's top corner opens context pies' file pie as a hollow ring around the icon, pushed down off it to fit on screen, and the pie at once aimed the slice under the resting pointer (the hub read `Open`). The maintainer decided: when a pie has to shift to fit on screen, nothing is aimed until the pointer moves. The fix is in the pie engine (tick-tock-pie-engine#139), shared by every pie.

- **Change (test only):** `e2e.plasma-desktop`, step 4, after the file pie opens with the session's held pointer on hello.txt's icon: the hub must still name the file (`rest=hello.txt`, nothing aimed). Then the pointer moves 4 px across the slice, around the ring's centre so it stays as far from it, and the hub must name one of the pie's slices. The result line `file_pie_aim=` gives the pie's centre, the icon, their distance and both hub names.
- **Needs the pin moved together:** with the pie engine before tick-tock-pie-engine#139 the new check fails (the hub names the slice at once). tick-tock-shell moves both pins in one round.
- **Runs:** the whole-shell build (tick-tock-shell main, each component at its main, with this branch, tick-tock-pie-engine#139 and the same day's themes branch), in the shell CI's Ubuntu 26.04 and 26.10 images (podman): `e2e.plasma-desktop` passes 5 of 5 runs per image, each with `rest=hello.txt moved=Open` (the ring's middle 122 px below the icon). With an engine that leaves rings as on main, it failed in both images with `rest=Open`. The full ctest once per image: every table test passes.
- **Users:** not affected by this PR; the pie engine's change is the one users see.

Open points: none. Interface needs: none.

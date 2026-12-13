## The Table's pie and overlay open on their own screen, at its scale: in review (branch `pie-on-its-screen`)

A release blocker from the maintainer's two-screen workstation (DP-3 at scale 1 at 0,72; DP-2 at 1.25 at 1920,0): "When I select the context menu slice from the home pie, the context menu appears on the wrong screen far away from the pointer." A plain right-click on the second screen did the same.

- **Cause.** Each Table's pie window (the Table pie and the widget pie) and its widget overlay were given their Table's screen, but not its geometry. On Wayland a new surface goes to the output under the window's geometry, which stayed at 0,0, on the first output. So the second screen's pie opened on the first, at the second's local point. ShowTablePieAt itself mapped the point correctly.
- **Fix** (`TableSurfaces`, in `org.ticktock.table.host`), as tick-tock-home-search#103 did. This runs before the pie or the overlay is shown:
  - The window moves to its Table's output, geometry included.
  - With LayerShellQt 6.6 or later, the layer surface is told the output too.
  - If the surface was made for another output, geometry or scale, it is dropped (`QWindow::destroy`, only while hidden). The next show then makes a new surface there, and the compositor sends it that output's fractional scale.
  - Each show and each scale change logs "<pie|widget overlay> surface on <output>, device pixel ratio <r>".
  - The Table's unused `qscreen()` is gone.
- **Test** (`e2e.dbus-pie`, extended). The outputs are laid out as on the workstation with kscreen-doctor: scale 1 at 0,72 and 1.25 at 1280,0. The checks:
  - ShowTablePieAt and a real right-click on the second output both open the Table pie at the same local point, on a Virtual-1 surface at 1.25.
  - The widget pie on the first output is on a Virtual-0 surface at 1.
  - The overlay summoned on the second output is on Virtual-1 at 1.25.
  - After the second output turns to 1.5, its next pie is at 1.5.
- **Dell** (dell-slot). With the fix, every check passes. With the `place` calls removed (the old behaviour), the test fails as on the workstation: the second output's pie, right-clicked or by D-Bus, and its overlay were all on Virtual-0 at 1.
- Open points: none. Interface needs: none.

## ShowTablePieAt: the home pie's Context slice over the Table: in review (branch `table-pie-dbus`)

A release 1 blocker from the maintainer's workstation test: the home pie's Context slice over the empty Table opened nothing. context-pies#117 opens the window pie over windows, but it had no way to reach the Table pie.

- **Interface** (new, for tick-tock-home-search): `org.kde.plasmashell /org/ticktock/Table org.ticktock.Table ShowTablePieAt(i x, i y) → b`, with x and y in global logical coordinates. It opens the pie a right-click at that point gives, on the Table of the output under it: the Table pie on bare wallpaper, or the widget's pie on a widget. The pie opens as clicked, in the mouse row's mode. It goes through the same function as a right-click, so it opens at the same place, on fractional scales too. It returns false, and opens nothing, when:
  - no Table of the current activity is at that point;
  - a window covers the Table there;
  - the widget overlay is up.
- How a window is detected: a TaskManager model of the current desktop's and activity's windows, without hidden or minimized ones, and a test of whether the point lies inside each window's geometry. Each Table answers only for its own output, so at most one pie opens.
- **Test:** `e2e.dbus-pie` runs two outputs at scale 1.25 (1280 × 800 pixels, 1024 × 640 logical each). `kscreen-doctor` sets the scale and reports it back; without `kscreen-doctor` the test is skipped. (`kwin_wayland --scale` only enlarges a virtual output; it stays at scale 1.) On the second output, ShowTablePieAt opens the Table pie in that Table's own coordinates, at the same place as a real right-click at that global point. It answers false off every output. On a widget it opens the widget's pie. Under a window (table-drag-source) it answers false and opens nothing, and once the window is gone it opens a pie again.
- Open point: over a widget, the call opens the widget's pie, as a right-click there does, not the Table pie. If the Context slice should always give the Table pie, that is the maintainer's call.
- Dell (nested, headless, dell-slot): `e2e.dbus-pie` passed (scales 1.25 1.25; the D-Bus pie and a right-click both opened at 300,250 on the second Table) and `e2e.table` passed.
- Interface needs: home-search calls ShowTablePieAt when context pies answers false.

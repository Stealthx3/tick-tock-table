# RemoveLauncher: an app's icon can go off the Table (2026-12-31, branch `feat/remove-launcher`)

The maintainer: "There doesn't seem to be a way to remove app icons placed on the table, only a way to uninstall the application itself. Please address this." An app icon on the Table is Plasma's launcher widget, and a right-click on it opens tick-tock-context-pies' app-icon pie. Taking the icon off was possible only by way of More ▸ Widget actions ▸ Remove, or the Table pie's Widgets ▸ Remove. The pie gets its own slice for it, Remove ▸ Remove from Table (tick-tock-context-pies, branch `feat/remove-from-table`); this is the Table's side.

- **Calls**, on plasmashell's connection, `/org/ticktock/Table`, `org.ticktock.Table` (`src/host/qml/tablelaunchers.h`):
  - `RemoveLauncher(s app) → b` takes the launcher that was right-clicked last off the Table it was clicked on. `app` is a desktop file id, `.desktop` optional. The app stays installed, and `AddLauncher` puts the icon back.
  - `CanRemoveLauncher(s app) → b` says whether that would remove one, so the pie can dim its slice.
  - Both are false when the launcher right-clicked last is not that app's, when it was removed already (a second call needs a new right-click), or with widgets locked.
- **Only the clicked one goes.** Two screens can each have a launcher of the same app, so the calls ask only the Table whose launcher was right-clicked last.
- **How it goes:** through the widget's own "remove" action, as the widget pie's Remove. Plasma's "Widget Removed" notification offers Undo.
- **Plasma's own desktop** (`PlasmaDesktopPie.qml`) has both calls too. It now logs "app pie opened by", as the Table does.
- **The gesture is the pie's:** Remove from Table is pulled past the rim (rule 2.14; the maintainer, 2026-12-31: "Remove from table should still be a destruct slice"). These calls run at once and ask nothing.
- **Merge order:** none. Without this, the pie leaves its slice out; without the slice, nothing calls this.
- **Tests:** `tests/e2e/launchers.sh` holds the shared steps.
  - `e2e.card`: two launchers. Refused for one that was not right-clicked, and with widgets locked. The right-clicked one goes alone, stays gone after plasmashell restarts, and AddLauncher puts it back. With a context pies that has the slice, it also goes through the pie: a click on it does nothing, the pull removes it.
  - `e2e.screens`: the same app on two screens; only the second screen's goes. Now gets context pies' host.
  - `e2e.plasma-desktop`: the launcher goes off Plasma's desktop.

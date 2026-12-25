# The Table pie's Settings opens System Settings (2026-12-25, branch `feat/settings-table-page`)

Settings fold, phase 5, the Table's part. A **visible** change.

- **Settings slice:** `table.settings` in the Table's main.qml no longer opens Plasma's containment dialog. It calls `TableSettings.openSystemSettings()`: `systemsettings kcm_ticktock_table` (started detached), else `kcmshell6 kcm_ticktock_table`; false and a warning when neither is installed.
- **Dropped:** `ConfigTable.qml` and its category in `contents/config/config.qml` (the page held only `[Table] WallpaperPerDesktop`, which the Table page in System Settings has). `config.qml` stays as an empty `ConfigModel`: the containment dialog (right-click, Configure) then shows Plasma's own pages only (Wallpaper, Mouse actions) and no "Table" page. The settings key itself is untouched and still read.
- **Left alone:** the wallpaper slice's "Choose" (`wallpaperAction("choose")`, main.qml) still opens the containment dialog, since the Wallpaper page lives there; widget "configure" and Plasma's own Desktop pie (`PlasmaDesktopPie.qml`) are unchanged.
- **No pictures:** the repo has no snapshot path for the Table pie or the config dialog, and Plasma's dialog is not rendered headlessly here. On screen: the Table pie's Settings slice opens the System Settings window on the Table page instead of the containment dialog; the containment dialog's page list loses its first entry "Table" (wallpaper-scope checkbox).
- **Tests:** no existing test referenced `ConfigTable` or the Settings slice's target. Not checked live: the e2e (nested KWin) tests; the `kcm_ticktock_table` module is another repository's.
- **Open:** the translation catalogue still holds the two strings of the dropped page until it is regenerated. The module must be installed for the slice to do anything; without it, System Settings opens with no such page.

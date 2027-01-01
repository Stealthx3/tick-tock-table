# Status

Per-PR entries are in docs/status/, newest first by file name.

## The Table's log stays text: done, merged (#118)

- shell#96 (run 48776782370, table de8bfc5 with #117) failed `e2e.desktops` on Arch and Ubuntu 26.10: the Desktops ring "never opened". It did open, but #117's new log line "ticktockrc notified: <group> <keys>" printed the key names as KConfig sent them, and there they end in a NUL byte (for plasmashell's own `WallpaperPerDesktop` save; 26.04's and the Dell's KConfig send none). grep then took `plasmashell.log` for binary ("binary file matches"), and every step that reads a line from it found nothing.
- Fix: the names are read up to a NUL before they are logged. `e2e.desktops` now checks that its log has no NUL byte (`log_nul=0`), so a recurrence names its cause.

## A TableCardShared change takes effect even with no notification: done, merged (#117)

- shell#96 (pins round 22; Ubuntu 26.04 and Arch) failed `e2e.summon` at C-01 after #116, and its kept logs gave the cause. The false write reached `ticktockrc`, but neither Table reread it, even late: KConfig's notification never came.
- Reproduced on the Dell by giving the nested session no system bus, as in CI's containers. `dbus-monitor` on the scratch bus saw the true write's `ConfigChanged` but not the false write's: the signal was lost on the sender's side. KConfig sends it with an asynchronous `QDBusConnection::send()` and `kwriteconfig6` exits at once, so a queued signal can be lost; without a system bus, here it always was. With a system bus it arrived and the test passed.
- A real Table bug, not only a test race: any writer that exits straight after writing (a script, `kwriteconfig6`) could leave the Table on the old value until plasmashell restarts. Fix: New and Paste read `TableCardShared` afresh when they decide (`TableSettings.tableCardSharedNow()`, which emits `changed` if the value moved), the same pattern as the speed factors. The Table also logs each notification it hears.
- Test: the off step writes with no `--notify` at all, so it checks the reread path deterministically. The checks are what New does (`card_per_screen=2`) and the reread reaching both Tables (`card_shared_reread=1 2`); the signals on the bus and those heard are evidence only.
- Interface note for the others: every host that relies on a `KConfigWatcher` for `ticktockrc` can miss a write made by `kwriteconfig6 --notify`. Reread at the point of use where it matters. A flush before `kwriteconfig6` exits would be an upstream KConfig merge request (not filed).

## e2e.summon's C-01 step writes false instead of deleting: done, merged (#116)

- shell#80's Ubuntu 26.10 leg failed `e2e.summon` again after #115: both Tables logged `TableCardShared` true (`card_shared_on=2`), but neither logged anything within 15 s of `kwriteconfig6 --delete --notify` (`card_shared_off=0`), so the next New ▸ Folder still went into the shared card.
- Not a missing notification on delete, as far as the code shows: KConfig 6.29 (26.10's version) marks a deleted key dirty and notifies it like a write, and the Table rereads `[Table]` on any notification for the group. The cause is not proven: the failure printed the first plasmashell's log, not that of the restarted plasmashell that runs these steps, and the scratch config was not kept as an artifact.
- Fix: the step writes false (the default) instead of deleting the key; both waits allow 30 s. The result also records, unchecked, the value on disk after each write and any notification that arrived late. On failure the test prints the last plasmashell's log and more of KWin's.
- Its evidence lines answered the open point on shell#96: the write landed, the notification did not (see above).

## e2e.summon's C-01 steps wait for the setting to arrive: done, merged (#115)

- shell#93 (pins round 20) failed `e2e.summon` on Ubuntu 26.10 only, at C-01: the third New ▸ Folder ran while the Table still read the just-deleted `[Table] TableCardShared` as true ("the shared Table card is on another screen"), so no card of its own was added. The test waited a fixed second after `kwriteconfig6 --notify`.
- Not the hold-drag filter or the lift cue (#111, #113): the "Wayland connection broke" lines are the normal end of the session, once the session script exits, and every other leg passed all the Table's e2e tests.
- Fix: each Table logs "Table card shared <value>" when it reads the setting anew; the test waits for that line from both Tables (up to 15 s) before the next step, and checks it came.

## Intended test crashes leave no core and no DrKonqi: done, merged (#114)

- `e2e.crash` used to leave a systemd-coredump entry for each run; every entry starts `drkonqi-coredump-processor`, and its "crashed" notification reaches the maintainer's real session, not the nested one. Now plasmashell runs under `ulimit -c 0`, with `KDE_DEBUG=1` and with `table-no-core` preloaded (`tests/e2e/no-core.c`): it sets RLIMIT_CORE to 0 and makes the process undumpable (`PR_SET_DUMPABLE` 0) before `main`.
- Why not `ulimit -c 0` alone: with a pipe `core_pattern`, the kernel ignores RLIMIT_CORE and runs systemd-coredump anyway, which still writes an entry when it stores no core. An undumpable process is never dumped. A wrapper that calls `prctl` and then `exec`s does not work: `execve` makes the process dumpable again, hence the preload. KCrash (KF6) under systemd-coredump only re-raises the signal; `KDE_DEBUG=1` stops it from starting DrKonqi itself when `core_pattern` is a file.
- The test checks that the preload took effect in the crashed process, that the files in its `/proc` entry (`/proc/PID/status`) are root's (as for any undumpable process, when the test is not run as root), and, where systemd-coredump runs, that `coredumpctl` has no entry for the crashed pid.
- The pattern, for any repository's crash test: build `no-core.c` as a `MODULE` library; start the process to crash with `ulimit -c 0` and `LD_PRELOAD=<lib>${LD_PRELOAD:+:$LD_PRELOAD} KDE_DEBUG=1`.

## Phase 7.1 screen readers: done, merged (#82)

- The summoned widget overlay is a described `Pane` "Widget overlay" on the AT-SPI tree (gone when closed, announced when it opens and closes); the desktop strip and the dim are ignored; the settings check box is described. `e2e.atspi` walks plasmashell's tree (skipped without at-spi2-core and python-gobject). Details: `docs/accessibility.md`.

## Phase 7.2 crash recovery: proved, done, merged (#81)

- `e2e.crash`: SIGSEGV on plasmashell in the nested session (two outputs, two widgets per Table), started again as the unit does (Restart=always; nested, the test restarts it). After the crash: back in 5 s, the Tables on the same screens (none at -1), every widget where it was, Meta+Space held by exactly one overlay, the overlay opens and closes by summon and by its global shortcut. Nothing needed fixing: the Table keeps its state in plasmashell's saved config, so a restart is a normal start.
- Not provable nested: DrKonqi's report, and the real unit. On the Dell the screen stayed -1 only while kactivitymanagerd had no current activity (shell#63).

## Widgets packed in the corner after a login: fixed, done, merged (#79)

- **Cause:** with no screen yet (-1) the Table's `screenGeometry` is 0x0, so its layout was saved under `ItemGeometries-0x0` (the Dell holds the real positions there). Once the screen was real the layout looked up `ItemGeometries-1366x768`, found nothing and packed the widgets into the top-left, saving that over the 1366x768 and Horizontal keys. The Table kept its old places until the overlay's lift made it lay out again, so the overlay showed the packed ones.
- **Fix:** the layout key uses the output's own size while `screenGeometry` is empty (nothing is saved under 0x0 any more), the layout waits while there is no size, and the fallback key is the 0x0 one, so layouts made before are found again. `e2e.summon` seeds a saved layout under 0x0 and checks the widgets come back in place after a restart, and in place after a screen was lost and given back, and in the overlay.
- **Dim:** checked: the overlay's dim is rgba(6,8,12,0.62) over the Table (pixel (16,32,44) becomes (8,18,27)); the Table behind is simply a dark dial.
- **One manual step on the Dell:** its saved 1366x768 and Horizontal lines are the packed ones and win over the fallback. Delete those two `ItemGeometries` lines in `plasma-org.ticktock.desktop-appletsrc` with plasmashell stopped; the 0x0 line gives the places back.

## Screen -1 after a login: the Table reacts, done, merged (#78; #77 was merged into another branch, and its one commit is on main through #78)

- `Plasmoid.screen` is -1 until plasmashell assigns the Table (on the Dell it stayed -1 though the Table was shown). The Table now has one `firstScreen` (screen <= 0) binding for its "first screen only" rules: Meta+Space and the theme's ambiance (silent on the Dell before). `onScreenChanged` runs the Meta+Space check again; the screen's name in the pie hub and the log is a binding that falls back to the output's index while there is no number.
- Other code reads the output (`Screen.name`) or `c->screen() >= 0` (TableScreens), so no other -1 reader was found. The dial wallpaper has none.
- `e2e.summon`: with the shortcut cleared, taking the first output away and back (-1, then a number again) leaves Meta+Space with exactly one holder each time.

## Meta+Space on the Dell after a login: fixed, done, merged (#76)

- **Cause:** on the Dell the Table's `Plasmoid.screen` is **-1** after a login (the journal says "Screen 0", which is screen -1 plus 1; the script API shows the Table with `screen=-1`), though the Table is shown. #68's `ensureOverlayShortcut` returned at once for any screen but 0, so it never ran there; the overlay kept no shortcut (read-only: its `globalShortcut` is empty, kglobalaccel has no Meta+Space). Nested the screen is 0, so the tests passed.
- **Fix:** only a Table on a screen above 0 leaves the shortcut to the first Table; a Table with no number counts as the first. `e2e.summon` also checks that a restart gives Meta+Space back to a saved overlay with none.
- **Open:** the theme's ambiance loader is `active: Plasmoid.screen === 0`, so on the Dell it is probably silent for the same reason; not changed here.

## The widget overlay and The Timepiece: done, merged (#70, #72, #73)

- **Purpose (maintainer, 2026-12-04):** the overlay only brings the Table's widgets to the front so they can be used. `e2e.summon` checks it has one surface while called and none when dismissed; `home.table` does not call it.
- **Decisions (maintainer, 2026-12-04):** the called widget overlay covers The Timepiece like any window, and widgets stay where they lie (no nudging). The script that raised The Timepiece above the overlay is removed; the overlay surface is mapped only while called.
- **The Timepiece vanishing on `home.table` is not the overlay** (never opened, per the journal). KWin's "show desktop" hides every surface that is not a dock or desktop, The Timepiece's included (reproduced nested).
- **Interface need (timepiece):** layer-shell scope `dock` for its surface, which KWin does not hide (or home-search stops using "show desktop"). The Table cannot fix it.

## The artbook walk (plan task 7.5): done, merged (#84)

- `docs/artbook-walk.md`: one row per Table plate, and the motions.
- Fixed: the clock-dial wallpaper is drawn as the plates draw it (tints, off-centre 60-tick dial, faint hand); slices name the artbook icons themes ships.
- **Interface need (themes):** the shell's themes pin must carry themes#73's glyphs.
- Plate dk-pie differs by rule 5.5, which wins.
- The desktop strip follows dk-desktops, with the dashed "New" tile.
- Not compared: wdg-add (Plasma's widget explorer), two screens by eye, a file drag.

## The Table and widget pies are editable: done, merged (#52, #65)

- **Decision (maintainer, 2026-12-04):** every static pie is edited in System Settings (tick-tock-themes `docs/pie-layouts.md`).
- The Table installs `share/tick-tock/pies/table.json` and `widget.json`, and applies `ticktockrc [Layouts] table` / `widget` at each summon; no key, no slice left, or a missing fixed slice gives the default.
- **Proposed fixed slices:** Table: Settings. Widget: none. **PLACEHOLDER:** a gap is a dimmed "(empty)" slice (the engine has no true gap).
- No submenu is editable yet; `table.screens`, `table.wallpaper`, `table.new` and `table.widgets` have fixed contents and could be added.

## The overlay's rise and fall, and the wallpaper cross-fade's speed: done, merged (#53)

- **Overlay** (rule 5.7): the dim and the widgets come in 280 ms and leave in 240 ms (the motion studies' 140 and 120 ms guesses, doubled). **PLACEHOLDERS:** the easing and the 24 px the widgets travel.
- **Wallpaper change:** Plasma's own cross-fade in the image and slideshow wallpapers, its duration scaled by the Table. **PLACEHOLDER:** no motion study, so standard is Plasma's duration. The clock dial and other plugins are not scaled.
- Both follow `[Table] WidgetOverlaySpeed` / `WallpaperChangeSpeed`, else `[Animation] AllEffects`.

## Settings keys for the overlay's summons and two speeds (check 6.4): done, merged (#50)

All in `[Table]` of `ticktockrc`, declared in `table.kcfg`:

- `OverlaySummonPieSlice`, `OverlaySummonKey`, `OverlaySummonGesture` (Bool, default true). Off: the Table pie's Widgets ▸ Manage widgets is dimmed; Meta+Space opens nothing (it stays registered); the router's `Summon` (tick-tock-input's pinch) opens nothing. A summon that is off still closes an open overlay.
- `WidgetOverlaySpeed`, `WallpaperChangeSpeed` (values as `[Animation] AllEffects`; absent follows it). **Declared only:** the Table animates neither effect yet (no document gives their motion), so there is nothing to scale.

## A launcher's right-click opens the app-icon pie: done, merged (#49)

- **Decision (maintainer, 2026-12-03), option (a):** a right-click on an app launcher on the Table opens context pies' app-icon pie, with a slice in its More that opens the launcher's widget pie (so rule 2.39 stays reachable).
- **Interface** (with tick-tock-context-pies): the Table calls `org.ticktock.ContextPies ShowLauncherActions(s app, i x, i y)`; its slice calls `org.kde.plasmashell /org/ticktock/Table org.ticktock.Table ShowWidgetPie(s app) → b`. Without that call the Table uses `ShowAppActions` (no slice); without context pies, or for a launcher that starts no app, the widget pie opens as before.
- **PLACEHOLDER:** the slice's label ("Widget actions") and the pie opening as clicked.
- **Test:** `e2e.card` right-clicks the launcher, clicks More, then the widget-pie slice, and gets the widget pie (passes with tick-tock-context-pies#57; with an older context pies that part is skipped).

## Check first: who else wants Meta+Space (answered 2026-11-29, one item left for the Linux machine)

**Result: on the workstation's real Plasma 6.6.7 session, nothing holds Meta+Space.** Checked read-only on the running desktop:

- **kglobalaccel, live:** `getGlobalShortcutsByKey` for Meta+Space returns nothing, and `isGlobalShortcutAvailable(Meta+Space)` is true. The same query finds KRunner on Alt+Space and KWin's Overview on Meta+W, so the query works. Meta+Shift+Space, Meta+Ctrl+Space and Meta+Alt+Space are free too. None of the 19 components in `kglobalshortcutsrc` binds Meta+Space: KDE's own (KWin, plasmashell, ksmserver, KMix, media keys, the keyboard layout switcher, Spectacle, activities, accessibility, power management) and third-party apps (browsers, music players, a pie launcher, a chat app).
- **Installed shortcut defaults** (`/usr/share/kglobalaccel`, `/usr/share/applications`, `X-KDE-Shortcuts`): only the emoji picker comes close, with Meta+Ctrl+Alt+Shift+Space (and Meta+.). No conflict.
- **Input methods, the one real risk:** IBus is installed and its default trigger (`org.freedesktop.ibus.general.hotkey triggers`) is `<Super>space`. It is not running here. Where IBus (or Fcitx 5) is picked as KWin's input method, its engine switch would compete with Meta+Space. GNOME's own `switch-input-source` is also `<Super>space`, but only GNOME Shell reads it.
- **XKB:** no `grp:win_space_toggle` (Meta+Space as the layout switch) in the keyboard options here; a system that sets it would conflict.
- **KWin and plasma-workspace** bind no default Meta+Space (case study p. 59, from the sources; confirmed by the live query).

Still to check on the Linux machine (checklist below): Meta+Space with IBus and with Fcitx 5 selected as the virtual keyboard in System Settings, and with `grp:win_space_toggle` set, to see whether KWin's global shortcut or the input method wins.

## Pin ▸ Add to Table: AddLauncher (exit check 5.5): done, merged (#46)

- **Call** (proposed to tick-tock-context-pies for the app-icon pie's Pin ▸ Add to Table): on plasmashell's connection, `org.kde.plasmashell /org/ticktock/Table org.ticktock.Table AddLauncher(s app) → b`; `app` is a desktop file id, `.desktop` optional (`src/host/qml/tablelaunchers.h`).
- It adds Plasma's own launcher widget (`org.kde.plasma.icon`, `[General] url` = the app's desktop file) to the Table on the screen in use (KWin's active output), where Plasma places a new widget (PLACEHOLDER: no document says where a pinned launcher lands).
- False when no such app is installed (KService), when that Table already has a launcher for the app (no duplicates), or when no Table is there.
- **Test:** `e2e.card` writes a test app's desktop file, then calls AddLauncher three times: the app (true), the app again as `<id>.desktop` (false, duplicate), and an app that is not installed (false). The Table then holds one launcher for the app, and shows it.

## Files in the Table card open the file pie (exit check 5.5): done, merged (#45); the ring: done, merged (#47)

- A right-press on a file or folder in the Table card opens tick-tock-context-pies' file pie (or folder pie), as in Dolphin: `org.ticktock.ContextPies ShowFileActions(as urls, i x, i y)`, called from C++ (`TableCard.showFileActions`). It is for the item under the pointer, or for the whole selection when that item is selected. The card's `desktop:/` URLs go as local file URLs.
- Blank space in the card keeps the card's widget pie, as does everything when context pies is not on the bus, or when it answers that it opened no pie.
- **The ring** (rule 2.32; branch `m5-card-file-ring`): the Table now calls `ShowFileActionsAround(as urls, i x, i y, i w, i h)` with the item's cell (tick-tock-context-pies#54): a hollow ring around an icon of at most 200 px each way. A context pies without that call answers UnknownMethod, and the Table then calls `ShowFileActions` at the cell's middle. Tested both ways: with the pinned context pies (`file_pie_how=at the middle`) and with #54 (`around`).
- **PLACEHOLDER:** it opens as clicked: a held right press cannot drive a pie in another process.
- The Table has no other file or folder icons: files live only in the card (rule 5.6).
- **Test:** `e2e.card` starts context pies' host in the integration build (an optional argument), right-clicks `hello.txt` in the card, and reads context pies' test properties: the pie is open with hub "hello.txt · Plain text document", and no widget pie opened. Without the host the step reports a skip. The Table logs the card's items with their places (`card items:`).

## The controls in the pie follow the animation speed (tick-tock-controls#24): done, merged (#43)

- `TablePieWindow.qml`'s `ControlLayer` binds `motionScale: AnimationSpeed.motionScale` (`org.ticktock.controls.desktop`, host layer): `[Controls] ControlsSpeed`, else `[Animation] AllEffects` in ticktockrc, Standard being today's feel. The pie's own effects follow the engine's reading of the same setting (tick-tock-pie-engine `docs/animation-speed.md`). The ambiance's audio fades (400 ms out, 1500 ms in) keep their fixed durations and do not follow `[Animation] AllEffects`: they are sound, not motion, and Off would bring back the abrupt cut decision 39 forbids (integration call, 2026-12-01; the maintainer can overrule it).

## The pie navigation rule in e2e.table (maintainer decision, 2026-12-01): done, merged (#42)

- **The rule** (Decisions-answered-2026-12-01, "Pie navigation rule"; tick-tock-pie-engine branch `movement-never-selects`): movement alone never selects or opens a slice; only the activate input (left click, tap, Enter) or the release of a held activate does, and the held summon button counts. Hover only aims.
- **The Table's code needs no change:** the widget catcher and the Table's input surface pass the press, moves and release to the controller, which applies the rule.
- **`e2e.table`'s two held-press steps** relied on a stroke opening a submenu at the commit distance. Now: the right button pressed on the widget (or on bare wallpaper), moved 100 px onto Widget actions (Widgets) to aim, released there to open the submenu as a new pie, then a click on Ping (Manage widgets). Passes in the lab against the engine branch (ddc50bc) and against the shell's current engine pin.

## The overlay's applet is never a card on the Table (Dell test, 2026-12-01): done, merged (#41)

- **Bug:** after a login the Dell's Table showed a dark grey 96 × 96 square at its top left; removed, it came back on the next start. It was the overlay containment's own applet (`org.ticktock.table.overlay`), not the folder card #40 dealt with.
- **Cause:** Plasma's `AppletsLayout` asks `acceptsAppletCallback` only for applets added while plasmashell runs. At start (`componentComplete`, plasma-workspace `appletslayout.cpp`, the same in 6.6 and 6.8) it makes a container for every applet the containment already has, without asking. On the first start the overlay was refused, which is all the end-to-end tests covered; from the second start on it got a container at 0,0 (six 16 px cells). Removed, the Table's `ensureOverlay` added the overlay back, as it must, and the next start drew it again.
- **Fix:** the container of the overlay's applet is never shown, takes no input and opens no widget pie; `widgetCount` leaves it out. Re-adding the overlay after a removal is invisible. The shell's `layout.js` needs no change: it runs only for a new layout, and its `addWidget` is refused by the callback.
- **Test:** `e2e.card`, after plasmashell starts again: the Table logs the containers it shows (`widgets shown`) and shows none; a right-click at 48,48 opens the Table pie, not a widget pie; the overlay's applet removed by script comes back, unseen, and the overlay is ready again.
- **Upstream (to report, KDE foundations p. 11):** `AppletsLayout::componentComplete` should apply `acceptsAppletCallback` as `appletAdded` does. The Table's workaround stays until a fixed release is the oldest supported.

## A removed Table card stays removed (Dell test, 2026-12-01): done, merged (#40)

- **Bug:** "The table keeps re-adding the desktop file card." A removal did persist: the card stayed gone after plasmashell started again (measured in the lab). But the next New, Paste or file dropped on bare wallpaper added the card back, as the Table card's INTERPRETATION said (#9: "if it is removed, the next file dropped on bare wallpaper adds it again"). Nothing re-adds it at start: not the Table, the shell's `layout.js`, the session script or the Ember global theme.
- **Fix:** the card is added once only, ever. The applet's config records it (`tableCardAdded`; a `tableCard` id from before counts too, so existing Tables, the Dell's included, do not add it again). After a removal, New, Paste and drops still land their files in ~/Desktop, and New leaves the placeholder name (no card to rename in). The card comes back only when the user adds a folder view widget (Add widget).
- **Other widgets the Table adds itself:** only the overlay containment's widget (`ensureOverlay`, and the shell's `layout.js`), which is the overlay itself, not a user widget. Kept as is.
- **Test:** `e2e.card` now removes the card through its widget pie (pulled past the rim), restarts plasmashell, and checks that the card stays gone, then that New ▸ Folder and a drop land in ~/Desktop without adding it.
- **Decided** (maintainer, 2026-12-01, "when a widget is removed, it stays removed"): a removed card comes back only through Add widget.

## The widget pie opens in the mouse row's mode (tick-tock-input#15): done, merged (#31)

Branch `m5-widget-pie-mode`. The widget pie's right-button catcher opens the pie outside the input surface. It used to pass NodeChain as a PLACEHOLDER. Now it asks the loaded input surface for the input matrix's mouse row, `modeFor("mouse")`. A Wayland client cannot tell a touchpad's pointer from a mouse's, and both rows are node chains. An input module from before #15, or no such row (-1), gives NodeChain as before. The log line "pie opened held mode M" shows it, and `e2e.table` checks the widget pie's mode is 0. Lab (Arch, tick-tock-shell main with tick-tock-input's `mode-for-qml`): the Table's tests pass. In one full run, the Widget actions step failed once on the first widget pie after start and passed when run again alone (flaky; watch it).

## Moving a widget in its Resize edit state: end-to-end test (open point 10): done, merged (#29)

Branch `m5-e2e-widget-move`. `e2e.table` now chooses Resize on the widget pie, with Lock in place turned off first. It then drags the widget by its body 160 × 96 px and back again: it moves within Plasma's 16 px grid and returns. A left click on bare wallpaper ends the edit state, and a right-click on the widget opens its pie again. Tests only; no change to the Table. Lab (Arch): `e2e.table` passes.

## The context-menu guard moves to the pie engine (tick-tock-pie-engine#15): done, merged (#28)

Branch `m5-drop-guard`. The engine now guards every Qt Quick window of a process against the crash below. It uses one application-wide event filter, installed when the `org.ticktock.pieengine` plugin loads. So the Table's own `ContextMenuGuard` is gone: its three uses, the renderer files and `renderer.context-menu-guard`. The engine's test covers the same cases, including `--unguarded`.
- The Table's and the overlay's `main.qml` now import `org.ticktock.pieengine` themselves. The pie window is loaded only on first use, so without the import the desktop window would have no guard until the first pie opens, and the crash came on exactly such a first press.
- `e2e.table`'s corner step stays.
- **Needs the shell's pin of tick-tock-pie-engine at c8e9211 or later.** tick-tock-shell#33 moves the pin to 5bc86a3. The Table's own guard test fails on Debian's Qt 6.8, which blocks #33; the engine's copy of that test was fixed in tick-tock-pie-engine#21. Dropping the Table's test unblocks it.

## Remembered zoom: the Table's keys (tick-tock-pie-engine#10): done, merged (#26)

Branch `m5-zoom-keys`. Each pie remembers its own zoom, an accessibility setting (maintainer decision; tick-tock-pie-engine `docs/zoom.md`). The Table pie uses the key `table` and every widget's pie `widget`, set as the controller's `zoomKey` before each summon. Engines from before #10 have no `zoomKey`, and the Table then summons as before. The log line "pie zoom Z key K" shows what opened. `e2e.table` stores `table=1.5` and `widget=0.8` in the test session's `ticktockrc` and checks that each pie opens at its own. Against an older engine, 1 with no key passes, until the shell's pins move. Lab (Arch): against pie-engine main (56d7c1e), the 11 Table tests pass; against the shell's current pin, they pass too.

## Resize dims at once when Lock in place flips on (open point 13, tick-tock-pie-engine#22): done, merged (#32)

Branch `m5-live-dim`. When Lock in place flips while the widget pie stays open, the Table works out Resize's state again from its own widget menu (`movable` and not locked). It passes that state to the engine's `setEnabled(["resize"], …)`, so the slice dims or lights at once. An engine from before #22 has no `setEnabled`; the slice then dims the next time the pie opens, as before. The log line is "widget pie resize dimmed|enabled true". `e2e.table` checks it in the Lock in place step. Lab (Arch, tick-tock-shell main with tick-tock-pie-engine main d761b41): `resize_dim=dimmed true`; `e2e.table` and the core tests pass.

## Do not disturb followed by its signal (tick-tock-notifications#13): done, merged (#38)

- The ambiance no longer polls `DoNotDisturb` every 5 s. It reads the property whenever `org.ticktock.Notifications` appears on the session bus (`DBusServiceWatcher`), then follows `DoNotDisturbChanged(bool)` (`SignalWatcher`, in plasma-workspace's `org.kde.plasma.workspace.dbus` on 6.6 and later). When the service goes away, it counts as not in Do not disturb.
- **Tests:** `e2e.table` still starts the ambiance with no notification server running. The lab has no tick-tock-notifications service, so the signal path is not tested end to end (open: an e2e check once the shell's test session starts tick-tock-notifications).

## Plasma's highlight colour for the current desktop and the dial (decisions 43 and 44, 2026-12-01): done, merged (#37)

- **Decision 43:** the current desktop's outline in the strip of previews is Plasma's highlight colour (`Kirigami.Theme.highlightColor`), not amber; the overlap with rule 1.17's aim accent is accepted. The aimed desktop stays white.
- **Decision 44:** the clock-dial wallpaper's hand is Plasma's highlight colour too. The core's amber stays only as a fallback value (`DialTint::hand`), unused by the wallpaper. The gradient, ring and marks keep the day and night tint (interpretation: the decision names the dial's accent; the tint is rule 5.4's).
- **Tests:** `e2e.dial` and `e2e.desktops` still pass; neither reads colours from the screen, so the colours were not checked by eye.

## The Table's settings in ticktockrc (decision 18, 2026-12-01): done, merged (#39)

- **Decision 18:** settings are KConfigXT-generated classes, all in one `~/.config/ticktockrc`, one group per component; each component ships its own `.kcfg` and the shell ships none (integration session, 2026-12-01). The Table's group is `[Table]`.
- **`src/host/settings/table.kcfg`** (installed to the kcfg folder): `WallpaperPerDesktop` (Bool, default false), the shell settings list's Wallpaper scope. The class `TableConfig` is generated in the host layer; the QML singleton `TableSettings` (`org.ticktock.table.host`) exposes it, saves at once with `KConfig::Notify`, and follows changes other processes write with notification (`KConfigWatcher`).
- **State stays in the applet's config:** the Table card, the dial set once, each desktop's image, the widgets' Lock in place and Overlay only. An old applet value of `wallpaperPerDesktop` is carried over to ticktockrc once, then cleared there.
- **The settings page** (applet's Table page) now saves the scope as soon as it is flipped, not on Apply (interpretation, until the shell's settings app takes the page).
- **Tests:** `e2e.desktops` now turns the scope on with `kwriteconfig6 --file ticktockrc --group Table --key WallpaperPerDesktop --notify true`, as a settings app would, while the Table runs.

## Esc could not close a widget pie opened by a held press (shell#33's CI): done, merged (#34, #35)

Branches `m5-pie-keyboard` (#34, merged: the retries) and `m5-pie-keyboard-focus` (the focus step). tick-tock-shell#33's Arch job failed `e2e.table` from the Overlay only step on, with the same results in two runs; the lab never reproduced it. The kept log (CI artifact) shows the cause: after a widget pie opened by a right press on the widget (the catcher, #24), Esc never reached the pie. The next right-click then landed on the pie, which was still open, and closed it as Back, so every later step was off by one. In the whole CI log, Esc arrived only once, after a Table pie. The fake device reports itself as a touchpad, in the lab too, so that was not the cause; tick-tock-input behaves as its matrix says.

- **Why:** a pie opened by a held press maps with no keyboard (`strokeHeld`, open point 1). When the stroke ends it switches to exclusive keyboard and asked KWin for activation once (`requestActivate`). On the CI runner that one request was lost, probably to KWin's activation of the desktop window the press landed on. A real user hit the same thing: Esc could not close such a pie.
- **Retries did not help on CI.** The pie window asks again every 100 ms until it is active (ten tries per opening), and again if activation is lost while the pie is open and not held; it logs "pie window active|inactive". On the CI runner, the widget pie's window still never became active.
- **Fix:** when KWin does not hand the pie window the keyboard, the keyboard stays with the Table's own window, where the press had focused the widget. The Table's input surface (a `PieInputArea` on the same controller) now takes the focus whenever a pie opens, so Esc and the pie's keys reach the pie from either window.
- **A/B in the lab:** a build whose pie window never takes the keyboard reproduces CI's failure exactly without this focus step (`widget_pie_esc=0 0`, then "Overlay only did not flip on"), and passes with it (`widget_pie_esc=1 1`, `overlay_only=1`).
- **Test:** `e2e.table`'s Lock in place step checks that Esc reaches the widget pie and closes it. It records whether the pie's window became active, but does not check it.
- **Upstream?** Not the Timepiece's KWin issue (tick-tock-timepiece `patches/kwin`): that one is a layer surface that gives up the keyboard and keeps it. Here the surface takes the keyboard (`keyboard_interactivity` none to exclusive while mapped), which KWin answers by activating it (`handleAcceptsFocusChanged`). The loss looks like an ordering race with the press's own activation. No KWin report until it is reproduced in a nested session with a `WAYLAND_DEBUG` trace (PLACEHOLDER: open question).

## The ambiance mutes under playing media, with fades (decisions 39 and 40, 2026-12-01): done, merged (#36)

- **Decision 39:** while other media plays, the ambient loop mutes completely, with a quick fade out, and fades back in when the media stops. No quarter-volume ducking, no abrupt stop or start. The core's rule (`ambiance.h`) now gives volume 0 with the reason "media playing"; the player (`AmbiancePlayer.qml`) fades to every new level instead of jumping, and pauses once it has faded to silence. The fades also apply to the other silences (fullscreen, Do not disturb, the switch), so every change is smooth (interpretation).
- **PLACEHOLDER durations:** 400 ms out, 1500 ms in (`AmbianceFadeOutMs`, `AmbianceFadeInMs`); no document gives them.
- **Decision 40:** one loop, on the first screen's Table only, and it keeps playing under windows. Already so; open point 26 is answered.
- **Tests:** `core.ambiance` and `renderer.qml` check the mute and that the fade out is the shorter. The fade itself is not tested end to end (the lab has no audio sink to measure).

## The theme's ambiance on the Table (rule 1.18): done, merged (#27)

Branch `m5-ambiance`. Themes' status lists this for the Table: play `Theme.ambiance` (Ember: `warm-room-tone.wav`, loudness -42 LUFS, volume 1).
- **Volume rule** (`src/core/ambiance.h`, tested by `core.ambiance`): the theme's volume times the Ambiance volume and the All sounds master. It is silent with the one sound switch off, behind a fullscreen app on this screen, in Do not disturb, and while other media plays (decision 39, below).
- **Host** (`TableAmbiance.qml`, loaded by path): the fullscreen check uses the task manager's IsFullScreen on this screen and desktop; Do not disturb is tick-tock-notifications' `DoNotDisturb` property, read every 5 s; playing media comes from MPRIS. `AmbiancePlayer.qml` loops the file with Qt Multimedia (since 2026-12-16 in the shell's own sound stream first, Qt Multimedia only where that cannot: `docs/status/2026-12-16-ambiance-stream.md`). Without Qt Multimedia, or any of those modules, the Table stays silent and works on.
- Only the first screen's Table plays it, so there is one bed, not one per screen (open point 26).
- The shell's sound settings don't exist yet, so the Table plays at full level with sound on (PLACEHOLDER).
- `e2e.table` checks that the ambiance starts playing Ember's room tone at its own volume. Lab (Arch, against tick-tock-shell main ac0145d's pins in a folder of its own: the guest's shared shell folder is older and has no `ActiveTheme`): the 13 Table tests pass.

## A right-press on the top-left pixel crashed plasmashell (Qt 6.11): done, merged (#25)

Branch `m5-corner-crash`. The Dell's live plasmashell crashed on 2026-11-30 at 17:14: SIGSEGV in `QQuickItem::mapToScene`, from `QQuickDeliveryAgentPrivate::contextMenuTargets`. It came in the same millisecond as a Table pie opened held at 0,0. In Qt 6.11 (`qquickdeliveryagent.cpp`, `contextMenuTargets`), a context-menu event whose position is null, as a mouse one at exactly (0, 0) is, counts as a keyboard one, so Qt maps the window's active focus item. The Table's desktop window has none: a null pointer. Qt's dev branch decides by the event's `reason()` instead and has no crash. Fix: `ContextMenuGuard` (renderer layer, Qt Quick only, `org.ticktock.table`) filters the desktop window, the pie window and the overlay window. It swallows only a context-menu event with a null position on a window with no active focus item; the Table opens its pies from the press, never from context-menu events. Tests: `renderer.context-menu-guard` sends the crashing event through a guarded window; with `--unguarded` it crashes (SIGSEGV) on Arch's Qt 6.12.1 too, so the bug is not only 6.11. In `e2e.table`, a right-press at (0, 0) opens the Table pie there with plasmashell still running; the test session's kwinrc turns off the top-left hot corner and the 1 px pushback. That step does not reproduce the crash by itself: the input surface accepts the press, so Qt sends no context-menu event (an A/B run with the guard off passes too). Which unaccepted press at (0, 0) the Dell got is not known from the core; the guard covers it either way.

**Where the guard should live for every host (interface need, routed by the integration session).** Every Tick-Tock Qt Quick window has the same bug: home, the Timepiece, notifications, the context pies' host, the windows QML. Any of them that takes a right-press, or the Menu key, with no active focus item crashes its process. The guard belongs in tick-tock-pie-engine's renderer (`org.ticktock.pieengine`), since every host imports it. There it is best not as a per-window element, as here, but as one application-wide event filter installed once per process: on `QCoreApplication`, matching `QEvent::ContextMenu` for any `QQuickWindow` with a null position and no active focus item. The engine's QML plugin can install it when it loads (or a `ContextMenuGuard.install()` singleton for hosts that want to opt in), so each host is covered without touching its windows. The Table would then drop its own copy. It can go once every supported Plasma's Qt has the upstream fix.

## The Widgets category (rule 5.5, maintainer decision 2026-11-30): done, merged (#23)

Branch `m5-widgets-category`. The Table pie's 12 o'clock slot is now **Widgets**, a category: Add widget… (the default, in line with the category at 0°, so a straight stroke through Widgets reaches it), Manage widgets (the overlay, 120°) and Remove ▸ (240°: every widget on this Table, each a pull slice, removed only when pulled past the rim, rule 2.14). Nothing sits in the slot facing back (180°). The layout is a PLACEHOLDER until the artbook draws it. Widgets dims as a whole when nothing in it can run; Remove stays in place, dimmed, with no widgets. The 1:30 slot the overlay had is freed: a dimmed "(open)" placeholder (open point 23). Meta+Space still toggles the overlay directly. `e2e.table`: one stroke through Widgets to Manage widgets, the same as clicks, and a widget removed from Widgets ▸ Remove by a pull; the Widgets category's slice angles are checked.

## Pies in the active theme (Ember): done, merged (#22)

Branch `m5-ember`. The Table's pie window draws its `PieView` with `look: ActiveTheme.look` from tick-tock-themes (`import org.ticktock.themes`, themes#7): Ember by default, so slice highlights are no longer the system's blue. The host QML module lists `org.ticktock.themes` in its DEPENDENCIES. The Table draws nothing with a `SystemPalette`, so there is no `ThemePalette` to swap in. The e2e tests need the themes module at run time; it is not a configure-time condition, since in the shell's pins it may come after this project (until tick-tock-shell#29).

## One stroke on a widget (rule 1.10, open point 1): done, merged (#24)

Branch `m5-widget-stroke`. The widget pie now opens held too: the right-button catcher over each widget opens it held and passes the button's moves and release to the pie (`pieStroke` in `main.qml`); a lost grab ends the stroke, and the pie stays open as clicked. `e2e.table` runs Ping in one stroke through Widget actions. Lab: Arch 71/71, Ubuntu 70/70, `e2e.table` 2 of 2 on each. A stroke by hand on the Dell waits for its rebuild.

## One stroke on the Table (rule 1.10, open point 1): done, merged (#21)

Branch `m5-one-stroke`. Press right on bare wallpaper, drag to a slice, let go: it chooses. The pie's surface takes the keyboard only once the stroke ends (open point 1 has the cause and the measurement). `e2e.table` chooses Widgets in one stroke. Lab: Arch 71/71, Ubuntu 70/70, `e2e.table` 2 of 2 on each; Dell (Plasma 6.7.5, nested): `e2e.table` 3 of 3. A stroke by hand on the installed session waits for the maintainer.

## The widget pie opens on every widget again (open point 15): done, merged (#20)

Branch `m5-widget-actions-fix`. On the Dell (Plasma 6.7.5) every right-click on a widget logged `the widget pie was refused: widget/widget-actions/action:action: no label`. A contextual action with no text (Plasma 6's separators are `isSeparator`, which the Table did not check; icon-only actions have no text either) became a slice with an empty label, and the engine refuses a whole menu for one bad item. Now:
- the Table and the core leave out separators and actions with no text; with none left, Widget actions stays in place, dimmed;
- every Table and widget pie menu goes through the core's `sanitizeMenu` before the engine sees it: an item with a blank label is dropped, a taken sibling id renamed (two actions "Ping" and "ping" both slugged to `action:ping`), a submenu left empty dimmed in place; each change is logged as `tick-tock-table: pie menu: …`;
- tests: `core.table-pie` (blank actions, sanitize, the engine's reader), and `e2e.table`'s test widget now has a separator and an action with no text before Ping (`refused=0`).

## Paste in e2e.card waits on the clipboard and the job, not on time: done, merged (#19)

Branch `m5-paste-wait`. The shell's integration CI (Arch, Plasma current) failed `e2e.card` at Paste; the drop had worked. The test now chooses Paste only once the clipboard, read as plasmashell reads it (KSystemClipboard over KWin's data control; `table-drag-source --has-clipboard`), holds the copied URL, and reads the folder only after the paste job's result (`card job finished` / `card job failed: …` in plasmashell's log, now logged for every card job), up to 15 s. The result file records `clipboard=` and `paste_job=`, so a failure says which step went wrong. In the lab one run in eight failed with the job's error empty; the copier then set the clipboard twice (on each focus gain), replacing the offer while the Table read it. It now sets it once, and the Table logs what it pastes and the job's KIO error code. Since then: Arch 5 of 5, Ubuntu 3 of 3.

## Artbook edition 5.13's answers (rules 5.5, 5.6, 5.8, 2.39, overlay look): done, merged (#18)

Branch `m5-ed513`. All values approved as final by the maintainer (tick-tock-shell `docs/design/ed5.12-for-code.md`, `ed5.13-for-code.md`):

- **The hub** (rule 5.5): "The Table", second line "Desktop 2 · Screen 1"; the desktop by its Plasma name, the screen by its number, each part only when there is more than one (`TableState::screenCount`). Core and QML tests.
- **New** (rule 5.5): Folder and File only; Note dropped.
- **The Table card** (rule 5.6): first appears at the top right, 620 × 420 px, 120 px from the right edge and 150 px from the top, whatever adds it (a drop, Paste, New); within Plasma's 16 px layout grid (open point 21). The card test checks the place.
- **The current desktop** (rule 5.8): an amber outline on its preview; no "Current" label in the ring.
- **The overlay**: the dim rgba(6,8,12,0.62); the blur stays KWin's (open point 9).
- **The hollow ring** (rule 2.39): the values recorded (open point 14); the engine change is the context pies thread's.

## Remove is pulled past the rim (rules 2.14, 2.39): done, merged (#17)

The widget pie's Remove is a `pull` slice (menu format 2, `"control":{"type":"pull"}`), and the Table's pie window now has tick-tock-controls' `ControlHost` between the input area and the pie (with its `ControlLayer`, the placeholder look of a slice pulled past the rim), as tick-tock-controls' README sets it up. A click on Remove, Enter or a stroke that ends on it only aims it; pressed on the slice and pulled straight out past the rim to the notch (pie radius plus 72 px at zoom 1) and let go there, it runs; let go early, it springs back. The Table's end-to-end test checks that a click leaves the widget and that the pull removes it, once. The Table's pie now also needs the `org.ticktock.controls` QML module. Passes in the lab on Plasma 6.8.3 and 6.6.7.

## The overlay's backdrop blur: done, merged (#16)

When the widget overlay opens, it asks KWin to blur the windows behind it (KWindowSystem's `KWindowEffects::enableBlurBehind`, case study p. 59: KWin's blur effect), under the placeholder dim. The strength is KWin's own; the dim and any tint are tick-tock-themes'. The Table's end-to-end test checks that the blur is asked for and logs whether KWin offers it; the nested lab KWin cannot composite, so how it looks is for the Linux machine checklist. Passes in the lab on Plasma 6.8.3 and 6.6.7.

Also there: every Table end-to-end test now keeps its logs when it fails, in the test's build folder, `failed-logs/<test>/` (the plasmashell and KWin logs, the result lines, the session script and the Table's config), so a flaky failure such as `e2e.card`'s one-off on Plasma 6.6.7 can be diagnosed next time.

## The pie wins on every widget; a widget's own actions keyed stably (open point 15): done, merged (#15)

As the maintainer decided (`docs/decisions.md`), with the placement settled by the integration session (option i):

- **A right-click on any widget opens its widget pie**, even on a widget that takes right-clicks itself. A right-button-only catcher sits on top of each widget's container; left clicks, the wheel, touch and pen still reach the widget. It is off while the widget's resize handles are up. PLACEHOLDER: it opens the pie in the mouse row's mode (node-chain) from the matrix, set in the Table, until the input layer reports it for this path.
- **The widget's own actions** (the applet's `contextualActions`, as Plasma's widget menu lists them) stay in the widget pie's Widget actions submenu (slot 7); the eight fixed slices keep their places (rules 2.28, 2.30). Their ids are now stable per applet: `action:<key>`, the key being the QAction's objectName, else its text without the accelerator marker, numbered when repeated (`ownActionKeys` in the core, `TablePieMenu.ownActionKeys` in QML). A chosen action is found by its key, not its place.
- **Tests**: the test widget now takes left and right presses itself and has one action of its own ("Ping"). The Table's end-to-end test checks that a left click reaches the widget, that a right-click never does but opens its widget pie, and that Widget actions lists `action:ping` and runs it. Core and QML tests cover the keys. Passes in the lab on Plasma 6.8.3 and 6.6.7.
- A pie built from any element's own context menu (DBusMenu, Qt menus) is tick-tock-context-pies' (Interface needs).

## New ▸ Folder and New ▸ File: create, then rename in place: done, merged (#14)
As the maintainer decided (open point 22, `docs/decisions.md`): New ▸ Folder and New ▸ File make "New Folder" / "New File.txt" in the Table card at once, then open the card's own inline rename on the new item, as a file manager does. The Table finds the item in the card's folder view (Plasma's folder widget: its FolderView's model and `rename()`, the ones its F2 uses) once the folder lists it. Typing replaces the name, not a file's extension, and Enter keeps it. The card end-to-end test names a new folder "ab" and a new file "cd" (kept as "cd.txt"). Passes in the lab on Plasma 6.8.3 and 6.6.7.

- Found on the way: keys typed on the bare Table go to plasmashell's type-to-search, which starts KRunner; in the nested session KWin then went down. The test only types once the rename has opened.
- Relies on the folder widget's internals: its root's `folderViewLayer`, the FolderView's `model`, `view` and `rename()`, and `FolderModel`'s `UrlRole` (Qt.UserRole + 6), the same in Plasma 6.6 and 6.8 (open point 11, Plasma internals).

## A held Meta+Space, tested as a real chord: done, merged (#13)
The summon end-to-end test now holds Meta+Space as a real chord through KWin: a tap opens the overlay on the screen in use, a second tap closes it, and held 900 ms it opens on both screens; a tap closes both. It also shows that KWin reports the shortcut's release to plasmashell (the router logs the first one). The chord needs key down and key up, which tick-tock-input's `ticktock-fake-input` lacks, so `tests/e2e/fakeinput.c` is a TEMPORARY copy of tick-tock-timepiece's (built as `table-fake-input`), to go when input's driver has them (tick-tock-shell docs/status.md, Follow-ups). Passes in the lab on Plasma 6.8.3 and 6.6.7 (full integration ctest 63/63 and 61/61).

## Summoning the overlay: tap on the screen in use, held on every screen (rules 5.2, 5.7, 5.9): done, merged (#12)
A tap of the summon opens the widget overlay on the screen in use and a second tap closes it; held, it opens on every screen at once.

- **One router** (`OverlayRouter` in `org.ticktock.table.host`, one object for the whole plasmashell process): every screen's overlay registers with it. The screen in use is KWin's active output (`activeOutputName` over D-Bus; it follows the pointer). A second summon closes every overlay that is up. A press that lasts 500 ms (the shared overlay hold, since 2026-12-31; 400 ms as a placeholder before) spreads the overlay to every screen.
- **Meta+Space** stays the overlay applet's global shortcut (`layout.js`). The router hears its press and release on kglobalaccel's D-Bus signals for plasmashell's component, and the applet's own activation as a fallback; the two are one press. A hold counts only once kglobalaccel has reported a release, so a press whose release never comes is a tap, never a hold. This answers open point 7's first half (it opened on the first screen only).
- **Other triggers** reach the router on plasmashell's D-Bus connection: `org.kde.plasmashell /org/ticktock/Table/Overlay org.ticktock.Table.Overlay`, `Summon(output)` for a tap and `Press(output)`/`Release()` for a press that may be held (empty output: the screen in use). For the four-finger pinch (below) and later a controller's View or a remote's Home.
- **The four-finger pinch out** belongs to tick-tock-input (integration session, 2026-11-30): its matrix v3 binds pinch-out-4 to a global `overlay` intent and its declarative KWin script (`PinchGestureHandler`, Plasma 6.4 on) calls `Summon("")`. The Table ships no KWin script for it.
- **End to end** (`tick-tock-table.e2e.summon`, two virtual outputs): a tap on a named screen opens that overlay and a second closes it; a tap opens on the screen under the pointer, left and right; a held press opens both and a tap closes both; the applet's global shortcut, invoked through kglobalaccel, opens on the screen in use and a second press closes it. Passes in the lab on Plasma 6.8.3 and 6.6.7 (full integration ctest 63/63 and 61/61).

## The clock-dial wallpaper (rule 5.4): done, merged (#11)
 The Table's default wallpaper keeps time: a quiet gradient with one oversized clock dial whose faint amber hand follows the hour; the tint warms by day and cools at night.

- **Core** (`src/core/clockdial.h`): the hour hand's angle on a twelve-hour dial and the day tint (coolest at 1:00, warmest at 13:00, along a smooth curve), unit tested (`tick-tock-table.core.clockdial`). Renderer: the QML singleton `ClockDial` (`handAngle`, `tint`), tested in `renderer.qml`.
- **The wallpaper** (`src/host/packages/org.ticktock.table.dial`, a Plasma wallpaper package): the gradient, a dial wider than the screen is tall with twelve marks, and the hand; it redraws on the minute, aligned to the wall clock. Any image, slideshow or other wallpaper plugin can replace it (rule 5.4).
- **The default** (shell settings list: Wallpaper, default Dial): Plasma starts every new desktop on its image wallpaper, so the Table switches itself to the dial once, the first time it starts there (`dialDefaulted`). A wallpaper chosen later is kept, a restart included. No shell change needed. The Wallpaper ring's Dial slice switches to the dial and is dimmed when the package is not installed.
- **End to end** (`tick-tock-table.e2e.dial`): the first start is on the dial, set once; the hand's angle matches the time it logs; after another wallpaper, Wallpaper ▸ Dial brings the dial back; a wallpaper chosen later stays after plasmashell starts again. Passes in the lab on Plasma 6.8.3 and 6.6.7 (full integration ctest 62/62 and 60/60).
- **PLACEHOLDER look**: sizes, ring, marks and colours wait for tick-tock-themes and a measured plate (p. 107). The look was not checked by eye in this session (the tests read the dial's own log, not the screen).
- **Found on the way** (per-desktop wallpaper, rule 5.8): after a wallpaper is set by script (as `plasma-apply-wallpaperimage` does), the image wallpaper's saved `Image` can lag behind what it shows, because its settings object holds a stale value and skips a write it thinks is unchanged. What it shows is right, and the Table puts each desktop's image back whenever the wallpaper loads, which should cover a restart (not tested end to end). The desktops test now checks the image the wallpaper shows.

## Paste, New folder and New file (rules 5.5, 5.6): done, merged (#10)

The Table pie's Paste and New's Folder and File land in the Table card's folder (~/Desktop), adding the card at the pie first if it is not there yet.

- **Paste** is offered when the system clipboard holds something KIO can paste (read through KGuiAddons' `KSystemClipboard`, which plasmashell can see without keyboard focus), and pastes as Plasma's folder view does: files are copied, or moved when they were cut; other data becomes a new file whose name KIO asks for. Dimmed otherwise, and on a locked Table.
- **New ▸ Folder** and **New ▸ File** make an empty "New Folder" or "New File.txt" (with a number when the name is taken), with no name dialog: the file is renamed in the card (interpretation; placeholder names, open point 22).
- **End to end** (`tick-tock-table.e2e.card` grows): New ▸ Folder and New ▸ File land in ~/Desktop; a file put on the clipboard by a test window is pasted from the Table pie into ~/Desktop. Passes in the lab on Plasma 6.8.3 and 6.6.7 (full integration ctest 60/60 and 58/58).
- Fixed on the way: pasting straight from the system clipboard's own data crashed plasmashell (the data can go away while KIO reads it); the Table now pastes a copy.

## The Table card (rule 5.6): done, merged (#9)
 Files live in a Table card, not on the wallpaper: Plasma's folder view widget on ~/Desktop (`desktop:/`), added the first time a file is dropped on bare wallpaper.

- **The drop**: local files dropped on bare wallpaper land in ~/Desktop through KIO's own drop job (`TableCard` in `org.ticktock.table.host`), the one the folder view uses, so KIO asks Move, Copy or Link (or follows the modifiers) as on Plasma's desktop. Widgets from the picker and URLs that are not local files keep Plasma's handling. Files already in ~/Desktop are not landed again.
- **The card**: added once, where the file was dropped (400 by 300, placeholder size), and remembered in the Table's settings (`tableCard`). It is a widget like any other: it moves, resizes, rides the overlay and has its widget pie. A file dropped on the card itself goes to its folder view. If the card is removed, the next file dropped on bare wallpaper adds it again (interpretation).
- **End to end** (`tick-tock-table.e2e.card`): a test window (`table-drag-source`) drags a file onto bare wallpaper; the card is added, KIO's menu asks, Copy Here copies the file into ~/Desktop and leaves the original. A second file dropped beside the card lands in the same card, and no second card appears. Passes in the lab on Plasma 6.8.3 and 6.6.7 (full integration ctest 60/60 and 58/58).
- **Test finding**: Qt offers a document-portal file transfer with every URL drag, and the receiver then reads the files only through the portal. Without fuse (the lab's containers) the receiver gets no URLs at all, with no fallback. The test's drag source offers `text/x-moz-url` instead, which Qt turns into `text/uri-list` without the portal. A real session has a working portal.

## The ring of desktops and a wallpaper per desktop (rule 5.8): done, merged (#8)

- **The ring**: the Table pie's Desktops slice already opened every virtual desktop plus New (rule 5.5); a desktop slice switches to it and New adds one through KWin's D-Bus interface, now covered end to end.
- **The strip of previews** (`DesktopPreviews.qml`): below the ring (above it when there is no room), one miniature per desktop in the ring's order, with that desktop's windows on this screen as outlines, the way Plasma's pager draws them (TaskManager's `TasksModel`). The desktop the pie aims at is outlined. PLACEHOLDER look, size and place: the atlas does not draw the strip.
- **A wallpaper per desktop**: the shell settings list's "Wallpaper scope" (per screen and per virtual desktop, default one wallpaper) is the Table setting `wallpaperPerDesktop`, on a new Table page in the Table's settings (PLACEHOLDER page). With it on, the image wallpaper follows the current desktop. The Table keeps each desktop's image (`desktopWallpapers`) and puts it back when that desktop comes up. An image chosen while a desktop is current is that desktop's from then on, and a new desktop keeps the image it found. Each screen's Table does this for its own screen (rule 5.9). Widgets stay shared by every desktop, as Plasma's containments are per activity, not per desktop.
- **End to end** (`tick-tock-table.e2e.desktops`): Desktops opens the ring of the one desktop plus New, with its strip; New adds a desktop; the strip then shows both, with a test window on the first desktop only; a desktop slice switches; with the scope on, each desktop's image is kept and comes back when the desktop does, and both are saved. Passes in the lab on Plasma 6.8.3 and 6.6.7; the test window needs Qt's `qml` tool, which the `ubuntu-plasma` image lacks, so on 6.6.7 the previews are checked without windows.

## Screens and Other screen (rule 5.9): done, merged (#5)

- **Core** (`src/core/screens.h`): Mirror, Extend and Only this as a new output layout planned from the current one, seen from the screen the pie opened on; which mode the layout is in; whether two or more outputs are connected. Unit tested (`tick-tock-table.core.screens`). The Table pie marks the current mode "Current" (placeholder wording, as for the current desktop). The widget pie's Other screen moves the widget to the one other screen, or opens the other screens by name when there are more (interpretation).
- **Host** (`src/host/qml`, QML module `org.ticktock.table.host`): `ScreenLayout` reads and applies layouts on libkscreen (KF6Screen, optional: without it the three slices stay dimmed). `TableScreens` finds the other screens' Tables and moves a widget there with libplasma's `Containment::addApplet`, which carries its settings over; built against both signatures (a raw pointer up to Plasma 6.6, `std::unique_ptr` from 6.7).
- **Each window on its Table's screen**: the pie and the overlay now open on the screen of the Table they belong to (open point 8).
- **End to end** (`tick-tock-table.e2e.screens`, nested KWin with two virtual outputs): a Table on each screen; Other screen moves the test widget to the second screen's Table; Screens applies Only this, Extend, Mirror and Extend again from the first screen. After each one the layout read back through libkscreen matches; kscreen-doctor also counts one enabled output after Only this and two after Extend. Passes in the lab on Plasma 6.8.3 and 6.6.7. Without libkscreen's backend plugins (`libkscreen-bin` on Debian and Ubuntu) the test reports a skip.
- A widget moved to another screen arrives unlocked and on the Table (it leaves the source Table's Lock in place and Overlay only lists; interpretation).

## Flip slices as switches: done, merged (#4)

The widget pie's Lock in place and Overlay only are flip slices in menu format 2 (`checked` and the `flip` control type, tick-tock-pie-engine#5) instead of "On"/"Off" in the hub. A click flips one and the pie stays open; a stroke that ends on it flips it and closes the pie (rule 2.26). The host saves the new state from the pie's `toggled` signal. The end-to-end test now also checks that the pie stays open after the click. Table tests pass in the lab on Plasma 6.8.3 (full integration ctest 56/56) and 6.6.7 (the Table's 4/4, in a build trimmed to the pie engine, input and the Table, because the `ubuntu-plasma` image has no KRunner for home-search).

## The widget pie (rule 2.39): done, merged (#3)

A right-click (or any input's context trigger) on a widget opens the widget pie there, on the Table and inside the overlay. Its eight slices, clockwise from the top, are Configure…, Resize, Lock in place, Other screen, Remove, Add widget, Widget actions and Overlay only, and the hub names the widget. It replaces Plasma's context menu and edit mode on widgets: a widget that takes a press itself keeps it, and any other input goes to its pie.

| Slice | Now |
|---|---|
| Configure… | The widget's own settings (dimmed when it has none). |
| Resize | Plasma's corner handles (`ResizeOverlay.qml`); a press elsewhere ends it. Dimmed while the widget is locked. |
| Lock in place | Switch: a locked widget cannot be resized or moved. Kept in the Table's settings (`lockedWidgets`). |
| Other screen | Moves the widget to the other screen's Table; with more than two screens, opens them by name. Dimmed with one screen. |
| Remove | Pulled past the rim to the notch, it removes the widget; a click only aims it (rule 2.14). |
| Add widget | The widget picker. |
| Widget actions | The widget's own actions (Plasma's contextual actions) as a submenu; dimmed when it has none. |
| Overlay only | Switch: the widget leaves the Table and shows only in the overlay (`overlayOnlyWidgets`). |

The end-to-end test now also checks the widget pie on the test widget (slice directions and hub), that Lock in place and Overlay only flip on and are saved, that the overlay-only widget leaves the Table, and that the widget pie opens inside the overlay. It passes in the lab on Plasma 6.8.3 and 6.6.7 (full integration ctest 25/25 and 24/24). Resize, Configure…, Remove and Widget actions are not in the end-to-end test.

## Milestone M4 (the Table's share): done, merged

Merged as Stealthx3/tick-tock-table#2 and Stealthx3/tick-tock-shell#4. Exit check, *in the nested session the Tick-Tock shell package loads with the empty Table, the Table pie opens on right-click, and a Plasma widget installed from the KDE Store runs on the Table; an end-to-end test covers the first two*: **passed in the lab** on Plasma 6.8.3 (Arch) and 6.6.7 (Ubuntu 26.04), as `tick-tock-table.e2e.table` inside tick-tock-shell's integration build, with one gap: the widget in the test is a third-party test widget installed with `kpackagetool6`, the same install path the KDE Store's KNewStuff uses, not a download from the store (checklist below).

What the end-to-end test checks, in a headless nested `kwin_wayland --virtual` with real plasmashell:

1. The shell package (tick-tock-shell's, with this project's `layout.js` and `defaults` over it) loads: no panels, the desktop is `org.ticktock.table`, and it holds exactly one widget, its overlay containment.
2. The test widget installs with `kpackagetool6`, is added as the widget picker adds one, and runs on the Table.
3. A right-click on the widget does not open the Table pie; a right-click on bare wallpaper opens it at the pointer with its eight slices at 12, 1:30, 3, ... 10:30 o'clock in rule 5.5's order (the directions come from the engine's own layout).
4. A flick toward Widgets and a click choose it: the overlay opens and lifts the widget into it. Esc puts everything back; a second time, a click on empty space does.

What this branch adds:

- **Core** (`src/core/tablepie.h`): the Table pie as a menu in the menu model (format 2), from what the host can do (`TableState`). Slices that cannot run stay in place, dimmed. Tested against rule 5.5 and, in the integration build, through the engine's `readMenu` and `layoutLevel` (Paste at 3 o'clock).
- **Renderer** (`org.ticktock.table`): `TablePieMenu.document(state)`, with a QML test.
- **Host** (`src/host/packages`): the Table containment `org.ticktock.table` (pure QML on Plasma's AppletsLayout, so widgets run unchanged; bare wallpaper is tick-tock-input's `PieInputArea`, so every input's context trigger opens the Table pie in that input's mode; the pie on a layer-shell overlay surface) and the overlay containment `org.ticktock.table.overlay` (a second containment held by each Table, a layer-shell surface on the top layer with a placeholder dim; Meta+Space through its applet global shortcut).
- **The shell package's share** (`src/host/shell/layout.js`, `defaults`): proposed to tick-tock-shell by pull request; `defaults` has to change too, because only it names the desktop containment (plasmashell's scripting API cannot change a desktop's plugin).

What each Table pie slice does now:

| Slice | Now |
|---|---|
| Add widget | Plasma's widget picker (the containment's "add widgets" action). |
| Widgets | Opens or closes the widget overlay. |
| Paste | Pastes the clipboard into the Table card's folder; dimmed when there is nothing to paste. |
| New | Folder and File make a new folder or empty file in the Table card's folder; Note adds Plasma's note widget when it is installed. |
| Screens | Mirror, Extend and Only this through libkscreen (#5); Arrange opens the display settings. |
| Desktops | Every virtual desktop (switches through KWin's D-Bus) plus New (creates one). |
| Settings | The containment's settings dialog. |
| Wallpaper | Next (slideshow only), Choose… (the settings dialog), Dial (the clock-dial wallpaper, rule 5.4), Slideshow. |

## Next

- Review and merge `m5-ed513`.
- Then a small one: tick-tock-input's `ticktock-fake-input` with keydown and keyup (input#7) in place of the TEMPORARY `tests/e2e/fakeinput.c`, once the shell's input pin has it.
- Everything else left in the Table's release 1 scope is blocked; see Blocked.

## Blocked (what is left, and on what)

| Item | Blocked on |
|---|---|
| The four-finger pinch out (rule 5.7) | tick-tock-input: matrix v3's `overlay` intent and its KWin script calling `Summon("")` |
| Removing the TEMPORARY `tests/e2e/fakeinput.c` | tick-tock-input: `keydown`/`keyup` in `ticktock-fake-input` |
| One-stroke choice from a right-drag (open point 1, rule 1.10) | tick-tock-pie-engine / tick-tock-input: a pie surface mapped before the press, or a KWin change |
| The widget pie's hollow ring for small widgets (open point 14; at most 2 × 2 cells, 200 px) | tick-tock-pie-engine: the ring form (the context pies thread, its task 3) |
| The look: the pie, the dial, previews' thumbnails, icons, the card's tiles (open points 5, 20, 21) | tick-tock-themes, and measured plates (pp. 107 to 119) |
| Designed names and wording: screen names in Other screen, New's item names (open points 17, 22) | The design documents (raised in open points) |
| A widget from the KDE Store; real screens, pen, touch, touchpad; Meta+Space with IBus and Fcitx | The Linux machine checklist (the store download needs the maintainer's OK) |

## Milestone M0 (Groundwork): done

Merged (#1): the CMake skeleton with the layer split, an exported, versioned CMake package (`find_package(TickTockTable 0.1 REQUIRED)`), CI (`plasma-free`, `with-plasma`, REUSE) and the workstation standards.

## Open points

Questions the design documents do not answer, and technical findings; each has a marked placeholder (`PLACEHOLDER` or `INTERPRETATION` in the code).

1. **One-stroke choice from a right-drag on the Table (technical): solved for the Table pie and the widget pie.** The cause was not KWin's pointer focus: the pie's surface took Exclusive keyboard focus and was activated while the button was still held, which deactivated the Table's window, and Qt Quick then cancels the press's grab there, so the release reached no one. Measured in the nested lab by an A/B run of `e2e.table`'s stroke: with the keyboard taken during the stroke it fails, without it the stroke chooses. Now a held summon opens the pie as held, with no keyboard (`KeyboardInteractivityNone`) and not activated; the Table's own surface, which the press grabbed, keeps driving it; once the stroke ends with the pie still open, the pie takes the keyboard and every input (rule 1.11). The widget pie's right-button catcher (a MouseArea over each widget) passes its stroke on the same way (moves and release to the pie's controller). Its mode is still NodeChain by placeholder, until the input layer reports the mouse row's mode for that path.
2. **The hub text** (answered, artbook ed. 5.12): "The Table", second line "Desktop 2 · Screen 1" (middle dot); the desktop by its Plasma name, the screen by its number, each part only when there is more than one.
3. **New's submenu** (answered, rule 5.5 ed. 5.12): Folder and File only; Note is dropped (not kept dimmed), as rule 5.5 names only the two.
4. **The current desktop** (answered, rule 5.8 ed. 5.12; decision 43, 2026-12-01): an outline in Plasma's highlight colour on its preview, no "Current" label. The dial's hand uses the same colour (decision 44).
5. **Icons** of the eight slices are Breeze names (placeholder until tick-tock-themes' icon set); submenu items use their labels.
6. **Which widgets the overlay shows.** Rule 5.2 lifts "the widgets"; the widget pie's Overlay only slice (rule 2.39) implies widgets that live only in the overlay. The overlay now lifts all of the Table's widgets; overlay-only widgets wait for the widget pie, and the overlay containment holds none yet.
7. **Meta+Space across screens** (answered, #12): the shortcut stays on the first screen's overlay applet, and the router opens the overlay on the screen in use; held, on every screen. A held real chord is not tested yet (see the summon section).
8. **Which output the pie and the overlay open on** (answered in code). Each opens on its Table's screen, so the pie opens on the screen that was right-clicked. The overlay from Meta+Space still rises on the first screen (open point 7).
9. **Look**: the overlay's dim is rgba(6,8,12,0.62) (artbook ed. 5.12, final) over KWin's blur. The book's 24 px blur cannot be asked per window: KWindowEffects turns KWin's blur on or off, and its strength is one KWin setting for all windows (Linux machine checklist). The pie is the engine's renderer.
10. **Plasma's edit mode** is off: a press and hold on bare wallpaper opens the Table pie (as case study p. 58 intends) and on a widget its widget pie. Widgets are resized and moved through the widget pie's Resize, which turns on Plasma's own edit state for that one widget (handles to resize; Plasma also lets a widget be dragged by its body in that state; `e2e.table` covers the move, its way back, and the end of the edit state on a click on bare wallpaper). No document says how a widget is moved under the pie; a Move slice does not exist (placeholder).
11. **Dependencies on Plasma internals** (API churn, plan section 9): the Table uses plasma-workspace's private `containmentlayoutmanager` QML module (as Plasma's own desktop does) and calls plasmashell's `evaluateScript` slot from QML to add widgets (Note, and the overlay on a screen added later). The shell package no longer needs the folder-view containment, but still needs plasma-desktop for the rest of its copied QML (tick-tock-shell open point 7).
12. **Keyboard focus in the overlay**: the overlay takes the keyboard exclusively so Esc works at once; a widget's own popup windows then cannot take keys while the overlay is up.
13. **Flip slices and the menu model** (answered). Menu format 2 (tick-tock-pie-engine#5) has `checked` and the `flip` control type. Lock in place and Overlay only are switches now: a click flips one and the pie stays open, a stroke that ends on it flips it and closes (rule 2.26). While the pie stays open, Resize does not dim after Lock in place flips on; it dims the next time the pie opens. Fixed on `m5-live-dim` with tick-tock-pie-engine's `setEnabled` (#22).
14. **The widget pie's hollow ring** (answered, rule 2.39 ed. 5.13, plate p. 123): a widget of at most 2 × 2 cells, 200 px each way, gets the hollow ring, and the hub's text goes on a plate below it. The engine has no hollow ring yet (the context pies thread owns that change, its task 3, rule 2.32); until then the widget pie is a full pie (Interface needs).
15. **A widget that takes right-clicks itself** (decided, `docs/decisions.md`; built in `m5-widget-rightclick`): the pie wins on the right button; the widget's own actions stay in Widget actions, keyed stably.
16. **The shell's `defaults` comment** (fixed): it now says the Table takes a right-click on a widget for the widget pie; the `RightButton` entry stays as Plasma's fallback. Sent to tick-tock-shell by pull request.
17. **The screen's name** in the Other screen submenu is the connector name (such as "DP-1"); the hub says "Screen N". Neither is a designed name (placeholder).
18. **Mirror** turns every connected output on, placed where the pie's screen is, showing that screen; KWin scales the picture to each output. Extend from a mirror puts the primary on the left and the rest to its right, in their last order; Only this leaves the other outputs off with their positions kept. Interpretations of rule 5.9's three words.
19. **A wallpaper per desktop covers the image wallpaper only.** A slideshow or another wallpaper plugin is the same on every desktop (placeholder). Switching swaps the image through the wallpaper's own settings, so the cross-fade is the image wallpaper's own.
20. **The strip of previews** draws windows as outlines, with no thumbnails (live thumbnails on Wayland need a screencast stream per window; placeholder). It shows the aimed desktop but takes no input itself; a desktop is chosen from the ring.
21. **The Table card's place and size** (answered, rule 5.6 ed. 5.12): it first appears at the top right, 620 × 420 px, 120 px from the right edge and 150 px from the top. The Table's layout snaps widgets to Plasma's 16 px grid, so it lands within one cell (16 px) of that (544,160 at 624 × 416 on 1280 × 800). Its tiles (88 px on a 146 × 160 grid, four across) are not set: the folder view offers icon sizes of 64 or 96 px, not 88, and keeps its own grid (open, for tick-tock-themes or a folder view setting). A removed card is not added again (Dell test, 2026-12-01).
22. **New ▸ Folder and New ▸ File** (decided, `docs/decisions.md`): created at once, then renamed in place in the card. The names "New Folder" and "New File.txt" stay placeholders.
23. **The freed 1:30 slot of the Table pie** (maintainer decision, 2026-11-30): Add widget and Widgets became the Widgets category at 12 o'clock, so 1:30 holds a dimmed placeholder labelled "(open)" (`tablepie.cpp`, PLACEHOLDER) until the maintainer or the artbook decides what goes there; the integration session has sent the question to the artbook. The Widgets category's inner layout (Add widget… 0°, Manage widgets 120°, Remove 240°) is a PLACEHOLDER for the artbook too.
24. **Remove pulled past the rim is hard to discover.** On the widget pie and in Widgets ▸ Remove, a click on Remove only aims it; nothing tells you to pull it out past the rim (rule 2.14). The maintainer found no way to remove a widget, though the cause on the Dell was the refused widget pie (#20). A hint is for the artbook.
25. **The ambiance under playing media** (answered, decision 39, 2026-12-01): it mutes completely, fading out quickly and back in when the media stops. The fade durations are placeholders (400 ms out, 1500 ms in).
26. **Which Table plays the ambiance with several screens** (answered, decision 40, 2026-12-01): one loop, from the first screen's Table (`Plasmoid.screen === 0`), and it keeps playing while windows cover the Table.
- Placeholder names chosen at M0 by the integration session, not by a design document: CMake package `TickTockTable`, targets `TickTock::TableCore`/`TickTock::TableHost`, QML URI `org.ticktock.table`, and now the plugin ids `org.ticktock.table` and `org.ticktock.table.overlay`. To confirm or rename before other projects depend on them.
- Toolchain minimums (CMake 3.24, Qt 6.8, KDE Frameworks 6.13) are the lowest that Debian 13 brings; whether release 1 needs lower or higher ones follows from the 6.6 LTS question (plan section 10).
- Upstream packaging bug: `PlasmaConfig.cmake` (libplasma, seen on Plasma 6.6.7 in Ubuntu 26.04) links `KF6::ConfigCore` without finding KF6Config, so `find_package(Plasma)` fails alone. Worked around in `CMakeLists.txt` by finding `KF6 Config` first. To report upstream (KDE foundations p. 11).

## Checklist for the Linux machine

- [ ] Meta+Space with IBus selected as the input method (System Settings, Keyboard, Virtual Keyboard): does the Tick-Tock shortcut still fire, or does IBus switch engines? The same with Fcitx 5, and with the XKB option `grp:win_space_toggle`.
- [ ] A widget from the KDE Store (Add widget, then "Get New Widgets…" in the picker, or `kpackagetool6 -i` on a downloaded `.plasmoid`) installs and runs on the Table and in the overlay. Needs the maintainer's OK to download from the store.
- [ ] Meta+Space in a full Tick-Tock login on real screens: a tap opens the overlay on the screen in use and closes it; held (500 ms), it opens on every screen; nothing else reacts (tested in the nested session; KWin reports the release there).
- [ ] The four-finger pinch out on a real touchpad opens the overlay on the screen in use, once tick-tock-input binds it (fake input has no touchpad gestures).
- [ ] The overlay's backdrop blur on real hardware with KWin's blur effect on: the windows behind blur, under the dim.
- [ ] Several real screens: the Table pie opens on the screen under the pointer, the overlay on that screen; each screen has its own Table and overlay; Mirror, Extend and Only this and Other screen on real outputs of different sizes and scales (the e2e test uses two equal virtual outputs) (open points 7, 8 and 18).
- [ ] The Table pie with a pen (barrel button), a touch screen (press and hold) and a touchpad (two-finger tap) on bare wallpaper.

## Interfaces (what other projects call)

- **Adding an app's launcher** (exit check 5.5), on plasmashell's D-Bus connection: `org.kde.plasmashell /org/ticktock/Table org.ticktock.Table AddLauncher(s app) → b` (see the section above). Caller: tick-tock-context-pies' app-icon pie, Pin ▸ Add to Table.
- **Taking an app's launcher off** (2026-12-31), on the same object: `RemoveLauncher(s app) → b` removes the launcher of `app` that was right-clicked last, on the Table (or Plasma's own desktop) it was clicked on; the app stays installed. False when the launcher right-clicked last is not that app's, when it was removed already, or with widgets locked. `CanRemoveLauncher(s app) → b` says whether it would remove one. Caller: tick-tock-context-pies' app-icon pie, Remove ▸ Remove from Table. See `docs/status/2026-12-31-remove-launcher.md`.
- **The widget overlay's summon**, on plasmashell's D-Bus connection: service `org.kde.plasmashell`, path `/org/ticktock/Table/Overlay`, interface `org.ticktock.Table.Overlay` (`src/host/qml/overlayrouter.h`). Agreed with the integration session, 2026-11-30.
  - `Summon(s output)`: a tap. Opens the overlay on `output` (a screen's connector name, such as `DP-1`), or on the screen in use (KWin's active output) when `output` is empty; when any overlay is up, closes them all instead.
  - `Press(s output)` then `Release()`: a press that may be held. Opens as `Summon` does. The trigger is already a hold, so the overlay spreads to every screen only 2 s later (rule 5.7; the shared overlay spread hold, `GestureValues.overlaySpreadHoldMs`).
  - Callers: tick-tock-input's four-finger pinch out (`Summon("")`); later a controller's View or a remote's Home (`Press`/`Release`). Meta+Space does not use it: the router hears the overlay applet's shortcut through kglobalaccel itself.
- **The Table's action types** (`table.*`, `widget.*`) in its pie menus are its own; nobody else calls them.

## Interface needs

- **tick-tock-themes** (decisions 13/14, 2026-12-01, answered by the themes thread): no change for the Table. `ActiveTheme.theme` is the resolved theme in both Tick-Tock and "plasma" mode, and `ambiance` keeps its shape (url, volume) wherever the loop lives (the Plasma style's `ticktock/` extras, else Ember's). Under the Ember global theme, Plasma's highlight is Ember's amber, so decisions 43/44 agree with it. Tokens the Table asked for, on themes' open points until the artbook draws them: the dial's day and night gradient, ring and marks (colour, opacity), the hand's opacity; the preview strip's fill and outlines; the ambiance fade durations (motion). Placeholders until then.
- **None of the shared formats changes.** The Table pie and the widget pie use the menu model as it is (format 2); their action types (`table.*`, `widget.*`) are this project's own.
- **tick-tock-shell** (pull request opened): the shell package's `layout.js` and `defaults` from `src/host/shell/`. The shell's build must have tick-tock-table's packages staged next to its own (they are, in `<build>/share`), and an installed shell needs tick-tock-table installed.
- **tick-tock-input** (on its list, tick-tock-shell docs/status.md, Follow-ups): `keydown K` / `keyup K` in `ticktock-fake-input`, after which the Table's TEMPORARY `tests/e2e/fakeinput.c` goes; and the four-finger pinch out in matrix v3, calling the Table's `Summon("")` (see Interfaces).
- **tick-tock-context-pies** (maintainer decision, `docs/decisions.md`): a dynamic pie built from any element's own context menu (an app's DBusMenu or Qt menu) where no case-specific pie exists. The Table builds only the applet part (a widget's `contextualActions` in its widget pie).
- **tick-tock-pie-engine (through the context pies thread, its task 3)**: the hollow ring around a small widget (rule 2.39, ed. 5.13: at most 2 × 2 cells, 200 px each way; the hub's text on a plate below the ring). The Table would then ask for it when the widget fits.
- **tick-tock-pie-engine (routed by the integration session)**: an application-wide guard against Qt 6.11's crash on a context-menu event at (0, 0) with no active focus item, for every host. Done in tick-tock-pie-engine#15; the Table's own copy is removed on `m5-drop-guard`, which needs the shell's engine pin at c8e9211 or later.
- **tick-tock-notifications**: the `DoNotDisturbChanged(bool)` signal on `org.ticktock.Notifications`: done in tick-tock-notifications#13; the Table follows it on `m5-dnd-signal` (no more 5 s poll).
- **tick-tock-context-pies**: the app-icon pie's Pin ▸ Add to Table calls `org.ticktock.Table AddLauncher(s app)` (proposed, on `m5-add-launcher`). The file pie as a ring around a card icon needs a `ShowFileActions` variant with the icon's rectangle (asked).
- **tick-tock-shell** (settings): the sound settings (shell settings list, "Sound": Ambiance volume, All sounds, the one switch) for the Table to read; on and at full level until they exist.
- **tick-tock-pie-engine**: `PieController.setEnabled(path, enabled)`: done in tick-tock-pie-engine#22; the Table uses it on `m5-live-dim`.
- **tick-tock-input**: the pie mode for an input in QML, `modeFor(input)`: tick-tock-input#15 (merged); the Table uses it on `m5-widget-pie-mode` (#31).
- **tick-tock-pie-engine / tick-tock-input** (no change requested yet): open point 1 (one-stroke choice when the pie's surface maps under a held button). The engine's `levels` slice maps carry no `id`; the Table maps slices to items by `index`, which is enough.

# tick-tock-table

The Table and widgets for Tick-Tock, the pie-driven shell for KDE Plasma. Release 1, component 9.

The empty Table, the clock-dial wallpaper, the Table pie, the Table card, virtual desktops and screens, Plasma widgets, the widget pie and the widget overlay.

| | |
|---|---|
| Depends on | tick-tock-pie-engine, tick-tock-context-pies. |
| Builds on | plasmashell containments and layout scripts, Plasma's folder view, a QML wallpaper plugin, layer-shell's overlay layer, KWin's blur effect. |
| First prototype | The shell package's `layout.js` creating an empty Table, with the Table pie on right-click and the overlay as a second containment. |
| Done when | Any widget from the KDE Store installs and runs unchanged on the Table and in the overlay. |
| Check first | Shortcuts other apps register against Meta+Space, on a real system. |
| Design sources | Artbook rules 5.1 to 5.9 (pp. 103 to 119); case study pp. 57 to 59. |

License: GPL-2.0-or-later.

Visibility: public on GitHub (decided 29 Nov 2026) until the project owner says otherwise.

## What is here (milestone M4 prototype)

| Layer | Where | What |
|---|---|---|
| Core | `src/core/clockdial.h` | The clock-dial wallpaper's hand angle and day tint (rule 5.4). |
| Core | `src/core/screens.h` | Mirror, Extend and Only this (rule 5.9) as output layouts planned from the current one. |
| Core | `src/core/tablepie.h` | The widget pie (rule 2.39), and the Table pie (rule 5.5) as a menu in tick-tock-pie-engine's menu model (format 2): eight slices, the Wallpaper, Screens, New and Desktops submenus, the hub naming the virtual desktop and the screen, and dimming that keeps every slot. |
| Renderer | `src/renderer` (QML `org.ticktock.table`) | `TablePieMenu.document(state)`: the menu document for `PieController.summonJson`. |
| Host | `src/host/packages/org.ticktock.table` | The Table: the desktop containment of every screen, pure QML on Plasma's AppletsLayout, so any Plasma widget runs unchanged. Bare wallpaper and widgets that do not take the input themselves are a `PieInputArea` (tick-tock-input), so each input's context trigger opens the Table pie, or the widget pie on a widget; the pie is drawn on a layer-shell overlay surface by the engine's `PieView`. |
| Host | `src/host/packages/org.ticktock.table/contents/ui/DesktopPreviews.qml` | The strip of previews under the ring of desktops (rule 5.8). The Table's own settings page (`config/config.qml`, `ConfigTable.qml`) holds the wallpaper scope: one wallpaper, or one per virtual desktop. |
| Host | `src/host/packages/org.ticktock.table.dial` | The clock-dial wallpaper (rule 5.4): a Plasma wallpaper package, the Table's default. |
| Host | `src/host/packages/org.ticktock.table.overlay` | The widget overlay: a second containment held by each Table, shown on a layer-shell surface over dimmed windows; it lifts the Table's widgets to the front. Summoned by the Widgets slice and Meta+Space. |
| Host | `src/host/qml` | The QML module `org.ticktock.table.host`: Mirror, Extend and Only this on libkscreen (`ScreenLayout`); Other screen, which moves a widget to another screen's Table through libplasma (`TableScreens`); the Table card's drops, Paste and New through KIO (`TableCard`); and `OverlayRouter`, which summons the widget overlay on the screen in use, or on every screen when held, from Meta+Space or over D-Bus. |
| Host | `src/host/shell/layout.js`, `defaults` | The Table's share of the shell package `org.ticktock.desktop`, which lives in tick-tock-shell; these two files go there by pull request and must stay identical. |

Run time needs the QML modules `org.ticktock.pieengine`, `org.ticktock.input` and `org.ticktock.table`, plus Plasma's `org.kde.plasma.private.containmentlayoutmanager`, `org.kde.taskmanager`, `org.kde.plasma.workspace.dbus`, `org.kde.kcmutils` and `org.kde.layershell` (all part of a Plasma desktop). Without the Tick-Tock modules the Table still loads, without its pie.

Tests: `tick-tock-table.core.table-pie` (rule 5.5, and the engine's reader and layout when the engine is in the build), `tick-tock-table.renderer.qml`, and the end-to-end `tick-tock-table.e2e.table` (in tick-tock-shell's integration build; see `tests/e2e/test-table.sh`).

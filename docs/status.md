# Status

## Check first: who else wants Meta+Space (answered 2026-11-29, one item left for the Linux machine)

**Result: on the workstation's real Plasma 6.6.7 session, nothing holds Meta+Space.** Checked read-only on the running desktop:

- **kglobalaccel, live:** `getGlobalShortcutsByKey` for Meta+Space returns nothing, and `isGlobalShortcutAvailable(Meta+Space)` is true. The same query finds KRunner on Alt+Space and KWin's Overview on Meta+W, so the query works. Meta+Shift+Space, Meta+Ctrl+Space and Meta+Alt+Space are free too. None of the 19 components in `kglobalshortcutsrc` binds Meta+Space: KDE's own (KWin, plasmashell, ksmserver, KMix, media keys, the keyboard layout switcher, Spectacle, activities, accessibility, power management) and third-party apps (browsers, music players, a pie launcher, a chat app).
- **Installed shortcut defaults** (`/usr/share/kglobalaccel`, `/usr/share/applications`, `X-KDE-Shortcuts`): only the emoji picker comes close, with Meta+Ctrl+Alt+Shift+Space (and Meta+.). No conflict.
- **Input methods, the one real risk:** IBus is installed and its default trigger (`org.freedesktop.ibus.general.hotkey triggers`) is `<Super>space`. It is not running here. Where IBus (or Fcitx 5) is picked as KWin's input method, its engine switch would compete with Meta+Space. GNOME's own `switch-input-source` is also `<Super>space`, but only GNOME Shell reads it.
- **XKB:** no `grp:win_space_toggle` (Meta+Space as the layout switch) in the keyboard options here; a system that sets it would conflict.
- **KWin and plasma-workspace** bind no default Meta+Space (case study p. 59, from the sources; confirmed by the live query).

Still to check on the Linux machine (checklist below): Meta+Space with IBus and with Fcitx 5 selected as the virtual keyboard in System Settings, and with `grp:win_space_toggle` set, to see whether KWin's global shortcut or the input method wins.

## Milestone M4 (the Table's share): in progress on branch `m4-table`

Plan, in the task's order: the empty Table in `layout.js`, the Table pie on right-click as a menu in the menu model, the widget overlay as a second containment.

## Milestone M0 (Groundwork): done

Merged (#1): the CMake skeleton with the layer split, an exported, versioned CMake package (`find_package(TickTockTable 0.1 REQUIRED)`), CI (`plasma-free`, `with-plasma`, REUSE) and the workstation standards.

## Open points

- See the release 1 plan, section 10, for design points this component touches.
- Placeholder names chosen at M0 by the integration session, not by a design document: CMake package `TickTockTable`, targets `TickTock::TableCore`/`TickTock::TableHost`, QML URI `org.ticktock.table`. To confirm or rename before other projects depend on them.
- Toolchain minimums (CMake 3.24, Qt 6.8, KDE Frameworks 6.13) are the lowest that Debian 13 brings; whether release 1 needs lower or higher ones follows from the 6.6 LTS question (plan section 10).
- Upstream packaging bug: `PlasmaConfig.cmake` (libplasma, seen on Plasma 6.6.7 in Ubuntu 26.04) links `KF6::ConfigCore` without finding KF6Config, so `find_package(Plasma)` fails alone. Worked around in `CMakeLists.txt` by finding `KF6 Config` first. To report upstream (KDE foundations p. 11).

## Checklist for the Linux machine

- [ ] Meta+Space with IBus selected as the input method (System Settings, Keyboard, Virtual Keyboard): does the Tick-Tock shortcut still fire, or does IBus switch engines? The same with Fcitx 5, and with the XKB option `grp:win_space_toggle`.

## Interface needs

- None recorded yet.

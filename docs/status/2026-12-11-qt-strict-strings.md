## Strict string casts, settings read at use, per-PR status files: in review (branch `qt-strict-strings`)

The integration session's three follow-ups for every component (after pins round 22).

- **Strict string casts.** The top-level `CMakeLists.txt` defines `QT_NO_CAST_FROM_ASCII`, `QT_NO_CAST_TO_ASCII` and `QT_NO_URL_CAST_FROM_STRING` for every target, tests included. ECM's `KDECompilerSettings` already set them (with more) at this project's ECM level, 6.13, in this project's own CI and in tick-tock-shell's build alike, so the build already obeyed them and nothing needed fixing. Now they hold whatever settings level ECM is used at.
- **Settings read at use** (as #117 did for `TableCardShared`). Of the other `[Table]` keys:
  - `OverlaySummonKey` and `OverlaySummonGesture` were already read afresh on each summon (`OverlayRouter`), and so were the speed keys and `[Layouts]`.
  - `OverlaySummonPieSlice` relied on the notification alone. It is now read afresh as the Table pie opens.
  - `WallpaperPerDesktop` relied on the notification alone. It is now read afresh as the Table pie opens (so before a Desktops ring switch) and when the wallpaper changes. A desktop switch made any other way (a KWin shortcut) uses the scope last read. Rereading it there would record the image of the desktop just left on every screen if the scope turned on in the middle of a switch.
  - `TableSettings` keeps the values it last announced, and one reread serves all three keys. It logs "<key> changed with no notification heard; now <value>" for each key that moved, then emits `changed`.
- Test: `e2e.desktops` writes `WallpaperPerDesktop` with no notification at all; it used to send one by hand. It checks that the reread came (`perdesktop_reread=1`) and that the first image was still recorded. `OverlaySummonPieSlice` has no e2e test that turns it off; its reread is the same code path.
- **Status files.** From this PR on, each PR adds its own entry file here, `docs/status/<YYYY-MM-DD>-<short-branch>.md`. `docs/status.md` keeps its header and the older entries, and gets no new ones.
- Open point: the project's `CLAUDE.md` still says to keep `docs/status.md` current. Changing that is for the maintainer or the integration session.

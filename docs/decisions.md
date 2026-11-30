# Decision log (tick-tock-table)

Maintainer decisions that settle this project's open points (`docs/status.md`), as passed on by the integration session (tick-tock-shell). Newest last. The design documents stay the source of truth; a decision here answers a question they leave open until the owning document records it.

| Date | Open point | Decision | Who | Where it is built |
|---|---|---|---|---|
| 2026-11-30 | 22, New ▸ Folder and New ▸ File | **Create, then rename.** Make "New Folder" / "New File.txt" in the Table card at once, then put that item's name into inline edit in the card, the way a file manager does. | Maintainer, via the integration session | `main.qml` `renameInCard`; test `e2e.card` |
| 2026-11-30 | 15, a widget that takes right-clicks itself | **The pie wins.** A right-click on any widget opens the widget pie. The widget's own actions (the applet's `contextualActions`, which Plasma's own widget menu shows) become slices of the widget pie, in a section after the Table's fixed slices, with ids stable per applet. A dynamic pie built from any element's own context menu (DBusMenu or a Qt menu), where no case-specific pie exists, belongs to tick-tock-context-pies. | Maintainer, via the integration session; placement (own actions stay in the Widget actions submenu, slot 7, ids stable per applet) by the integration session | The right-button catcher on each widget container in `main.qml`; `ownActionKeys` in the core; test `e2e.table` |
| 2026-11-30 | The four-finger pinch out (rule 5.7) | **tick-tock-input binds it**: matrix v3's global `overlay` intent, input's declarative KWin script calling the Table's `Summon("")`. The Table ships no KWin script for it. | Integration session | tick-tock-input |

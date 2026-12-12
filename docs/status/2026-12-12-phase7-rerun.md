## Phase 7, second pass after the audit: in review (branch `phase7-rerun`)

The maintainer's "When complete, begin phase 7" (2026-12-11). The work re-proves Phase 7 on main at 3e1fe24. The brief is `Phase-7-rerun-brief-2026-12-11.md`.

- **7.6, exit check:** 15 of 15 `tick-tock-table.*` tests pass on the Dell (5 core, 1 renderer, 1 host, 8 end-to-end, none skipped). Every row of `docs/exit-check.md` still passes. The audit's rows (5, 12, 14, 15, 16) are marked re-run, with new rows 20 to 27 for what came since 6 December. Hand checks 6 and 7 are new (widget lift, strip colours), and hand check 5 adds Keep or Revert on real screens.
- **7.1, screen readers:** a widget reached by Tab (#101) had a name but no role (AT-SPI "filler"), so a screen reader announced nothing. It is now `Accessible.Grouping` ("panel"), named for the widget. `e2e.atspi` checks that, and that holding a widget to move (#111, #113) keeps the same node and adds nothing. Keep or Revert (#103) is a pie-engine pie. The overlay's strings are translated (#108).
- **7.2, crash recovery:** `e2e.crash` brings the Table back in 4 s, with no core and no DrKonqi. A summon, a second summon and Meta+Space all work afterwards. The loop guard is plasmashell's own unit (`Restart=always`, `StartLimitBurst=3` in 60 s, read on the Dell): it gives up after three restarts in a minute.
- **7.5, artbook walk:** a second close-out covers widget move (decided, #111 and #113), the card per screen (decided, #105), the "(open)" slot (#104), the strip colours (#107), and Keep or Revert (#103).
- Open points: none new. The lift's values are still PLACEHOLDERs (no theme key). Audit T-02 (the ambiance on more than one Table) is not re-proved here.
- Interface needs: none.

## The widget overlay closes without a flash: in review (branch `overlay-blur-first`)

Motion study 2 of 2026-12-16, approved by the maintainer. On closing, the dim and the widgets faded but KWin's blur stayed to the end and then went in one step.

- **The blur goes first**, while the picture is still dark; the dim and the widgets then sink and fade as before (240 ms, scaled by `WidgetOverlaySpeed`, else `AllEffects`). With effects off everything still goes at once.
- Summoned again on its way down, the overlay gets its blur back as it rises.
- A program cannot fade KWin's blur: KWin follows only the window's opacity inside KWin, so the study's first way (the blur fades with the dim) is not possible.
- `e2e.summon` checks the order, and the summon on the way down.

Interface needs: none. Next: the animations thread measures it.

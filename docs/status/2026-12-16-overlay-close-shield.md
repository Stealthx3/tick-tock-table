## The widget overlay starts closing at once: in review (branch `overlay-close-shield`, on top of `overlay-blur-first`)

After the tap nothing moved for about 0.2 s: the overlay disabled its widgets while it closed, and KDE's theming gave every one of them its disabled colors first (the animations thread's finding and idea).

- **`OverlayShield`** (`org.ticktock.table.host`) stands over the widgets instead, up only while the overlay closes: it takes the hover and the keyboard focus, and stops presses, touches, the wheel, keys, shortcuts and drops at the window. A `MouseArea` alone let shortcuts, drops and Tab through.
- Summoned again on its way down, the overlay gives the keyboard back to the field that had it.
- **Where accessibility is in use** (a screen reader runs), the widgets are disabled as well, as before, so there the wait and the gray stay: a screen reader's press comes with no input event to stop, and Qt's buttons refuse it only when disabled. KDE's tool buttons took such a press even when disabled; the shield now stops that too.
- Unchanged: a press that began before the close and that a tap handler (not a button) holds still gets its release.
- Tests: `host.overlay-shield`; `e2e.summon` types and clicks during the fall; `e2e.atspi` presses a tool button during it. New fixture `tests/e2e/typing-widget`.

Interface needs: none.

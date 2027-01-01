# Press and hold on app icons, files and widgets (2026-12-31, branch `feat/touch-holds`)

A finger held on an app icon or a file on the Table now opens what a right-click there opens (rule 2.18). Before, the touch path knew only the Table pie and the widget pie, a file had no touch route at all, and lifting after a hold on an app icon started the app.

- **App icons and files:** held for the shared press and hold (500 ms, within 12 px), an app icon opens context pies' app pie and a file in the Table card its file pie. The finger is then no longer the icon's: the app does not start when it lifts. Held and lifted in place, the pie stays open for taps. Held, slid and lifted, the slice under the finger is chosen (rule 2.17). A second finger or a lost touch ends the stroke, chooses nothing and leaves the pie open.
- **Moved before the hold time**, everything is as before: the touch stays the widget's (an app icon ignores it, the card and lists scroll).
- **The stroke goes to context pies over D-Bus**, because the finger stays on the Table's window while the pie is another process's: `ExpectStroke`, `Stroke` and `CancelStroke` (Interface needs below). **With today's context pies the pie opens as clicked:** it stays open when the finger lifts, and a tap chooses; the one stroke works once it has `ExpectStroke`.
- **Widgets that take touch themselves:** a hold opens the widget pie on every kind of content that does nothing with a resting finger (buttons, lists and other scrolling areas, plain mouse areas, tap handlers). The button under it is not clicked. Hold, then drag still moves the widget; lifting in place leaves the pie open.
- **Left to the widget** (`WidgetHoldDrag::holdOwner()`, logged with its reason): text fields; sliders, dials, scroll bars and spin boxes; buttons that repeat while held; content with a press and hold of its own (calendars' and lists' menus, for example); a drag already going on; and anything that reads raw touch or that Qt Quick's own types do not describe (web pages, maps, terminals, drawing areas). Their widget pie opens by touch on a part of the widget that is none of these; where there is none, by mouse, pen or keyboard only.
- **Plasma's own desktop** (`PlasmaDesktopPie.qml`): the same hold on a file icon and on an app's launcher. Plasma's other widgets keep Plasma's own hold, which moves them.
- **Timings:** Meta+Space counts as held after the shared overlay hold (`GestureValues.overlayHoldMs`, 500 ms; 400 ms before), and a summon that is already a hold spreads after `overlaySpreadHoldMs` (2 s, as before). The widget hold falls back on `pressHoldMs` and `pressHoldDistance`. Without tick-tock-input the Table keeps the same numbers itself (CI builds the host without it).
- **Other inputs:** mouse, touchpad, pen and keyboard are unchanged, except that Meta+Space must be held 100 ms longer for every screen.
- **How a hold is judged:** by the touch events' own times, as the gesture vocabulary asks, so a busy computer neither turns a tap into a hold nor loses one.

Choices the documents left open:

- An app icon can no longer be moved by holding and dragging it with a finger: that stroke now chooses in its pie. By touch it moves through its pie's More ▸ Widget actions ▸ Resize, or Table pie ▸ Edit widgets; hold and drag with the mouse is unchanged. Other widgets, and the card by its blank space, still move by hold and drag.
- A finger that has slid away and come back onto the hub chooses nothing there, as with any stroke; only a finger that never left the 12 px leaves the pie open "in place".
- In the widget pie of a widget that may not move (widgets locked, or lifted into the overlay) hold, slide and lift chooses.

- **Runs:** see below.

Open points:

- [ ] On a real touch screen: hold an app icon, a file and a few everyday widgets; slide to a slice and lift.
- [ ] Widgets from the KDE Store that draw their own content: which of them keep the hold.

Interface needs:

- **tick-tock-context-pies**, on `org.ticktock.ContextPies /ContextPies`, all without an answer, in the whole desktop's logical coordinates:
  - `ExpectStroke(s path, i x, i y)`: the next pie this caller asks for (`ShowLauncherActions`, `ShowFileActionsAround`) is summoned by a press at (x, y) that is still down; `path` names the stroke.
  - `Stroke(s path, i x, i y, b moved, b released)`: exists already, for the Qt bridge; the Table sends the same.
  - `CancelStroke(s path, b close)`: the stroke ends and chooses nothing; the pie stays open, or goes with `close` (it was no hold after all).
  - The parts are there (`expectStroke`, `cancelStroke`, `openForStroke` for the window pie's hold). A trial patch of about 60 lines was used to test the whole stroke here; it is not part of this pull request.

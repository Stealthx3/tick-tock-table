# The Table follows Plasma's animation speed and Plasma's shortcut (2026-12-25, branch `feat/plasma-speed-and-shortcut`)

Settings fold, phase 3, the Table's part (spec sections 1 and 3). Plumbing only: no page, label or layout changed; the Table's settings page in Plasma's containment dialog stays as it is.

## Animation speed

- **All-effects factor** (`src/core/animationspeed.h`, `allEffectsFactor`): kdeglobals `[KDE] AnimationDurationFactor` when the key is present (negative reads as 0; 0 is instant); else ticktockrc `[Animation] AllEffects`, only while `[Animation] MovedToPlasma` is not `true` (same step mapping as before); else 1. Per-effect keys (`[Table] WidgetOverlaySpeed`, `WallpaperChangeSpeed`) still win, else this factor.
- **Reading** (`src/host/qml/plasmaspeed.{h,cpp}`): `KSharedConfig::openConfig("kdeglobals")`, the full cascade. `TableSettings.speedFactor(key)` and the new property `TableSettings.allEffects` use it.
- **Live:** `PlasmaSpeed` watches kdeglobals group `KDE` with `KConfigWatcher`; `TableSettings` already watches ticktockrc (`Animation` group, so `MovedToPlasma` arriving re-reads too). Both emit `changed`.
- **Reduced motion:** the widget lift in `org.ticktock.table` read the pie engine's `AnimationSpeed.allEffects` (ticktockrc only). It now reads `Host.TableSettings.allEffects`, so Plasma's speed 0 is reduced motion there. The `org.ticktock.pieengine` import stays (it installs the context-menu guard).
- **Never written:** the Table writes neither kdeglobals nor `MovedToPlasma`; tick-tock-themes' `ThemeSettings` does the one-time copy.

## Key summon

- **Rule** (`src/core/summonkey.h`, `keySummonOn`): `[Table] OverlaySummonKey` set in the user's file and not moved → that value decides (honoured for one release). Otherwise the shortcut's binding in Plasma decides: unbound → key off.
- **Detection of "unbound"** (`OverlayRouter::shortcutBound`): `KGlobalAccel::globalShortcut("plasmashell", "activate widget <applet id>")`, a read-only call to kglobalaccel (KWin) that returns the keys it holds now. No key (or only empty sequences) is unbound. **It is live**: asked at each press, so a change in System Settings > Shortcuts counts at once. A lookup that cannot be asked counts as bound. The Table never writes kglobalshortcutsrc. Asked only when the Table's own key does not decide (one synchronous D-Bus call per press).
- **One-time move** (the maintainer's follow-up): the Table writes `[Table] OverlaySummonKeyMovedToPlasma=true` (Notify) itself, as owner of `[Table]`. In `ensureOverlayShortcut` (first screen, not immutable), when `OverlaySummonKey` is in the user's file and not moved (`keyMove`, `summonkey.h`): `false` sets the Table's own overlay applets' `globalShortcut = ''` through `evaluateScript` (nothing else in kglobalshortcutsrc), `true` leaves the binding; then the marker is written. `OverlaySummonKey` is never deleted. After the marker only Plasma's binding decides. The decision is unit-tested; the unbinding (an applet property set from plasmashell's script) is not, as it needs plasmashell: first checked by the CI e2e or the Dell.
- **No rebind of a person's unbinding:** `ensureOverlayShortcut` sets Meta+Space only if no overlay holds one and kglobalshortcutsrc `[plasmashell]` has no `activate widget <id>` entry for any overlay (`TableSettings.overlayShortcutKnown`, read-only; an entry with `none` counts as known). Caveat: kglobalaccel saves that file with a delay, so the entry for an action unbound a moment ago may not be on disk yet; the move returns without rebinding in the same run.
- **Does kcm_keys empty the applet's `globalShortcut`?** Only headers are installed here (`Plasma::Applet::globalShortcut`, with `globalShortcutChanged`); no source. From memory of libplasma, the applet follows kglobalaccel's current key and stores it, so an unbinding likely empties the property; that is why the known-entry check exists. Unverified.
- **In practice** an unbound shortcut already sends no press from kglobalaccel, so the check mostly matters for an invoked shortcut (`invokeShortcut`) and as the stated rule; the real change is that the Table no longer treats the key as always on while its own default says true.
- **Not changed:** the pie slice and gesture summons; `layout.js` and `ensureOverlayShortcut` (they set Meta+Space on the applet only when the applet holds none; whether Plasma's KCM unbinding leaves the applet's own `globalShortcut` property non-empty, so that it is not set again, is unchecked here).
- New dependency of the host layer: `KF6::GlobalAccel` (part of Plasma's own stack).

## Tests

- `tick-tock-table.core.animationspeed` (new, `tests/animationspeed_test.cpp`): the factor rule (Plasma's key wins; AllEffects when absent and not moved; ignored after MovedToPlasma; negative; per-effect keys) and the summon rule.
- `tick-tock-table.host.plasmaspeed` (new, `tests/plasmaspeed_test.cpp`): the same through the real KConfig cascade in a private `XDG_CONFIG_HOME`, plus a live kdeglobals change (run in `dbus-run-session`; without a bus that step skips).
- Also in `host.plasmaspeed`: the move decision against real files (marker written, key kept) and the known-entry read.
- The e2e steps that write `[Animation] AllEffects` (`test-table.sh`, `test-summon.sh`) and `[Table] OverlaySummonKey false` still hold under the rule (not moved, Plasma's key absent in their private config). Not run here: they need the whole-shell build with a nested KWin.

## Next

- tick-tock-pie-engine (and controls, pie, others) read the same Plasma key in their own phase-3 PRs; the Table's `TablePieWindow` still gets `AnimationSpeed.motionScale` from tick-tock-controls.
- A later PR removes the speed controls from the Table's settings page.

## Open points

- The marker `[Table] OverlaySummonKeyMovedToPlasma` is written by the Table (see above); the unbinding and the saved-entry timing are unchecked on a live plasmashell.
- The nested-KWin e2e tests are untested on this branch; the first CI run is their check.

Interface needs: none.

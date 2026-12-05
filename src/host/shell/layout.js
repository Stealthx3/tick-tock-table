// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Default layout of the Tick-Tock shell package (org.ticktock.desktop), from
// tick-tock-table (src/host/shell/layout.js), milestone M4.
//
// The empty Table (artbook rules 5.3 and 7.1): no panels and no widgets, only
// the wallpaper. Each screen's desktop is the Table containment
// (org.ticktock.table, named in the shell package's `defaults`), and each
// Table holds the widget overlay (org.ticktock.table.overlay), a second
// containment that is never drawn on the Table itself (rule 5.2).
// Meta+Space summons the overlay (rule 5.7) through the overlay's global
// shortcut, set on the first screen's overlay: kglobalaccel lets one owner
// hold a key. The Table sets it again if no overlay holds one. PLACEHOLDER until the overlay opens on the screen in use from
// any screen (rule 5.9; docs/status.md in tick-tock-table).
var overlayPlugin = "org.ticktock.table.overlay";
var tables = desktopsForActivity(currentActivity());
for (var i = 0; i < tables.length; ++i) {
    var table = tables[i];
    if (table.type !== "org.ticktock.table") {
        print("tick-tock: desktop " + table.id + " is " + table.type + ", not the Table; check the shell package's defaults");
    }
    var overlays = table.widgets(overlayPlugin);
    var overlay = overlays.length > 0 ? overlays[0] : table.addWidget(overlayPlugin);
    if (i === 0 && overlay) {
        overlay.globalShortcut = "Meta+Space";
    }
}
print("tick-tock: empty Table on " + tables.length + " screen(s), no panels, overlay on each");

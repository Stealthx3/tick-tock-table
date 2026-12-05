// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// KWin script: The Timepiece stays above the Table. It is the way back, so
// neither the widget overlay nor the desktop that "show desktop" raises may
// cover it. All three sit in KWin's layer for layer-shell "top", where the
// one raised last wins; this raises The Timepiece again whenever a full-screen
// surface of plasmashell's ends up above it. Panels and popups are left alone.

const aboveLayer = 3;
const isTimepiece = w => String(w.resourceClass) === "tick-tock-timepiece";
const isTable = w => String(w.resourceClass) === "plasmashell" && w.layer === aboveLayer && !w.dock && !w.popupWindow
    && w.output && w.frameGeometry.width >= w.output.geometry.width && w.frameGeometry.height >= w.output.geometry.height;

function lift() {
    const order = workspace.stackingOrder;
    let top = -1;
    order.forEach((w, i) => {
        if (isTable(w)) {
            top = i;
        }
    });
    order.forEach((w, i) => {
        if (i < top && isTimepiece(w) && w.layer === aboveLayer) {
            workspace.raiseWindow(w);
        }
    });
}

const watch = w => w.stackingOrderChanged.connect(lift);
workspace.stackingOrder.forEach(watch);
workspace.windowAdded.connect(w => {
    watch(w);
    lift();
});
workspace.windowActivated.connect(lift);
lift();

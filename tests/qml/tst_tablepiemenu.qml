// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// org.ticktock.table's TablePieMenu turns the host's state into the Table
// pie's menu document (rule 5.5).

import QtQuick
import QtTest
import org.ticktock.table

TestCase {
    name: "TablePieMenu"

    function test_document() {
        const doc = JSON.parse(TablePieMenu.document({
            screenName: "Screen 2",
            screenCount: 2,
            desktops: [{ id: "a", name: "Work" }, { id: "b", name: "Play" }],
            currentDesktop: "b",
            overlayAvailable: true,
            canCreateDesktop: true,
            widgets: [{ id: "12", name: "Clock" }],
        }));
        compare(doc.format, "org.ticktock.menu");
        compare(doc.version, 2);
        compare(doc.menu.label, "The Table");
        compare(doc.menu.description, "Play · Screen 2");
        compare(doc.menu.items.map(i => i.id), ["widgets", "edit-widgets", "paste", "new", "screens", "desktops", "settings", "wallpaper"]);
        // Widgets: Add widget…, Manage widgets (the overlay), Remove ▸.
        const widgets = doc.menu.items[0].items;
        compare(widgets.map(i => i.id), ["add-widget", "manage", "remove"]);
        compare(widgets[1].action.type, "table.overlay.toggle");
        compare(widgets[1].enabled, undefined); // enabled by default
        compare(widgets[2].items.map(i => i.id), ["widget:12"]);
        compare(widgets[2].items[0].action.type, "table.widget.remove");
        compare(widgets[2].items[0].action.args.widget, "12");
        compare(widgets[2].items[0].control.type, "pull");
        compare(doc.menu.items[1].action.type, "table.widgets.edit"); // slot 2: Edit widgets
        compare(doc.menu.items[2].enabled, false); // nothing to paste: dimmed in place
        const desktops = doc.menu.items[5].items;
        compare(desktops.map(i => i.label), ["Work", "Play", "New"]);
        compare(desktops[1].action.args.desktop, "b");
    }

    function test_emptyState() {
        const doc = JSON.parse(TablePieMenu.document({}));
        compare(doc.menu.items.length, 8);
        compare(doc.menu.items[5].items.map(i => i.id), ["new-desktop"]);
        compare(doc.menu.items[0].items[1].enabled, false); // no overlay yet
    }

    function test_widgetDocument() {
        const doc = JSON.parse(TablePieMenu.widgetDocument({
            id: "7",
            name: "Notes",
            locked: true,
            actions: [{ label: "&Refresh", icon: "view-refresh" }, { label: "Save && close", enabled: false }],
        }));
        compare(doc.menu.label, "Notes");
        compare(doc.menu.items.map(i => i.id), ["configure", "resize", "lock", "other-screen", "remove", "add-widget", "widget-actions", "overlay-only"]);
        compare(doc.menu.items[1].enabled, false); // locked in place: no Resize
        compare(doc.menu.items[2].control.type, "flip"); // Lock in place is a switch, on
        compare(doc.menu.items[2].checked, true);
        compare(doc.menu.items[7].checked, false);
        compare(doc.menu.items[6].items.map(i => i.label), ["Refresh", "Save & close"]);
        compare(doc.menu.items[6].items[1].enabled, false);
        compare(doc.menu.items[4].action.args.widget, "7");
        // Own actions keyed by name or label, so their ids do not move.
        compare(doc.menu.items[6].items[0].id, "action:refresh");
        compare(doc.menu.items[6].items[0].action.args.action, "Refresh");
    }

    // On Plasma's own desktop (the screen's layout set to Plasma's Desktop or
    // Folder View): what only the Table has is dimmed and says why; Settings
    // holds the desktop's settings and Plasma's own menu.
    function test_plasmaDesktop() {
        const doc = JSON.parse(TablePieMenu.document({ plasmaDesktop: true, overlayAvailable: true, canCreateFiles: true }));
        compare(doc.menu.items.map(i => i.id), ["widgets", "edit-widgets", "paste", "new", "screens", "desktops", "settings", "wallpaper"]);
        compare(doc.menu.items[0].items[1].enabled, false);
        compare(doc.menu.items[0].items[1].description, "Only on the Table");
        compare(doc.menu.items[6].items.map(i => i.id), ["desktop-settings", "plasma-menu"]);
        compare(doc.menu.items[6].items[0].action.type, "table.settings");
        compare(doc.menu.items[6].items[1].action.type, "table.plasma-menu");
        const widget = JSON.parse(TablePieMenu.widgetDocument({ id: "3", name: "Notes", plasmaDesktop: true }));
        compare(widget.menu.items[2].enabled, false); // Lock in place: the Table's
        compare(widget.menu.items[2].description, "Only on the Table");
        compare(widget.menu.items[7].enabled, false); // Overlay only: the Table's
    }

    function test_ownActionKeys() {
        compare(TablePieMenu.ownActionKeys([{ label: "&Open", name: "open_calendar" }, { label: "Save" }, { label: "S&ave" }]),
                ["open_calendar", "Save", "Save#2"]);
    }
}

// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table's own page in Plasma's containment settings (the Table pie's
// Settings slice). PLACEHOLDER: the shell's settings live in tick-tock-shell's
// settings list; this page only exposes what the Table reads.

import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
        name: "Table"
        icon: "preferences-desktop-wallpaper"
        source: "ConfigTable.qml"
    }
}

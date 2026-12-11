// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table's settings page. PLACEHOLDER look and wording: "Wallpaper scope"
// from the shell settings list (rules 5.8, 5.9), one wallpaper by default.
// It is a user setting in ticktockrc's [Table] group (decision 18), saved
// as soon as it is flipped, not on Apply.

import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.ticktock.table.host as Host

KCM.SimpleKCM {
    // Kept by the Table itself (wallpaperPerDesktop only to carry it over); listed so the settings dialog has a place for them.
    property var cfg_lockedWidgets: []
    property var cfg_lockedWidgetsDefault: []
    property var cfg_overlayOnlyWidgets: []
    property var cfg_overlayOnlyWidgetsDefault: []
    property bool cfg_dialDefaulted: false
    property bool cfg_dialDefaultedDefault: false
    property int cfg_tableCard: -1
    property int cfg_tableCardDefault: -1
    property bool cfg_tableCardAdded: false
    property bool cfg_tableCardAddedDefault: false
    property var cfg_desktopWallpapers: []
    property var cfg_desktopWallpapersDefault: []
    property bool cfg_wallpaperPerDesktop: false
    property bool cfg_wallpaperPerDesktopDefault: false

    Kirigami.FormLayout {
        QQC2.CheckBox {
            id: perDesktop
            Kirigami.FormData.label: i18nd("tick-tock-table", "Wallpaper scope:")
            text: i18nd("tick-tock-table", "A wallpaper for each virtual desktop")
            checked: Host.TableSettings.wallpaperPerDesktop
            Accessible.description: i18nd("tick-tock-table", "Each virtual desktop keeps its own wallpaper, and gets it back when it comes up.")
            onToggled: Host.TableSettings.wallpaperPerDesktop = checked
        }
    }
}

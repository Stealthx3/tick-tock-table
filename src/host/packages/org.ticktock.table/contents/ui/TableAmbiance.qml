// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table's ambiance (artbook rule 1.18; shell settings list, "Sound"): the
// active theme's quiet bed (Theme.ambiance), looped on the Table, on by
// default. Silent behind a fullscreen app on this screen and in Do not
// disturb; muted while other media plays, fading out quickly and back in
// when it stops (decision 39, 2026-12-01). The volume rule is the core's
// (ambiance.h). Loaded by path from main.qml, so a missing module silences
// the ambiance and nothing else.
//
// The settings are tick-tock-themes' Look and Sound page's (ticktockrc
// [Sound]), read through its ThemeSettings: Theme sounds (off silences the
// ambiance too) and Ambiance volume (audit T-01, themes TH-03).
// PLACEHOLDER: the All sounds master stays at full level until the settings
// list says whether it is a setting of its own or Feedback volume (an open
// design question). Do not disturb is tick-tock-notifications'
// (org.ticktock.Notifications, DoNotDisturb): read when its service
// appears, then followed by its DoNotDisturbChanged signal.

import QtQml
import QtQuick
import org.kde.taskmanager as TaskManager
import org.kde.plasma.workspace.dbus as DBus
import org.kde.plasma.private.mpris as Mpris
import org.ticktock.themes
import org.ticktock.table as Table

Item {
    // Test and debugging output ("tick-tock-table: ..."), off unless
    // QT_LOGGING_RULES turns org.ticktock.table.info on (the e2e tests do).
    LoggingCategory {
        id: tableLog
        name: "org.ticktock.table"
        defaultLogLevel: LoggingCategory.Warning
    }

    id: ambiance

    /// This Table's screen, for the fullscreen check.
    property rect screenGeometry

    // ---- the settings (ticktockrc [Sound], through ThemeSettings) ----
    // A ThemeSettings from before ambianceVolume: full level.
    readonly property real ambianceVolume: ThemeSettings.ambianceVolume ?? 1
    property real allSounds: 1 // PLACEHOLDER, see above
    readonly property bool soundOn: ThemeSettings.themeSounds !== false

    readonly property var sound: ActiveTheme.theme.ambiance
    readonly property bool hasSound: !!sound && !!sound.url && String(sound.url) !== ""

    // ---- a fullscreen app in front on this screen ----
    property int fullscreenCount: 0
    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        filterByScreen: true
        screenGeometry: ambiance.screenGeometry
        filterByVirtualDesktop: true
        filterMinimized: true
        onCountChanged: ambiance.countFullscreen()
        onDataChanged: ambiance.countFullscreen()
    }
    function countFullscreen() {
        let n = 0;
        for (let i = 0; i < tasks.count; ++i) {
            if (tasks.data(tasks.index(i, 0), TaskManager.AbstractTasksModel.IsFullScreen) === true) {
                ++n;
            }
        }
        fullscreenCount = n;
    }

    // ---- Do not disturb, from tick-tock-notifications ----
    // Read once whenever the service appears (at start, or when it starts
    // later or again), then follow DoNotDisturbChanged(bool). Without the
    // service: not in Do not disturb.
    property bool doNotDisturb: false
    function readDoNotDisturb() {
        const reply = DBus.SessionBus.asyncCall({
            service: "org.ticktock.Notifications",
            path: "/Notifications",
            interface: "org.freedesktop.DBus.Properties",
            member: "Get",
            arguments: [new DBus.string("org.ticktock.Notifications"), new DBus.string("DoNotDisturb")],
            signature: "(ss)",
        });
        reply.finished.connect(() => {
            ambiance.doNotDisturb = reply.isValid && reply.value === true;
        });
    }
    DBus.DBusServiceWatcher {
        busType: DBus.BusType.Session
        watchedService: "org.ticktock.Notifications"
        onRegisteredChanged: {
            if (registered) {
                ambiance.readDoNotDisturb();
            } else {
                ambiance.doNotDisturb = false;
            }
        }
        Component.onCompleted: ambiance.readDoNotDisturb()
    }
    DBus.SignalWatcher {
        busType: DBus.BusType.Session
        service: "org.ticktock.Notifications"
        path: "/Notifications"
        iface: "org.ticktock.Notifications"
        // SignalWatcher calls dbus<SignalName> with the signal's arguments.
        function dbusDoNotDisturbChanged(on) {
            ambiance.doNotDisturb = on === true;
        }
    }

    // ---- playing media (MPRIS) ----
    Mpris.Mpris2Model {
        id: mpris
    }
    readonly property bool mediaPlaying: !!mpris.currentPlayer && mpris.currentPlayer.playbackStatus === Mpris.PlaybackStatus.Playing

    readonly property var level: Table.AmbianceLevel.level({
        hasSound: hasSound,
        themeVolume: hasSound ? Number(sound.volume) : 0,
        ambianceVolume: ambianceVolume,
        allSounds: allSounds,
        soundOn: soundOn,
        fullscreen: fullscreenCount > 0,
        doNotDisturb: doNotDisturb,
        mediaPlaying: mediaPlaying,
    })

    // Test and debugging aid: each change, as "ambiance <reason> <volume> <file>".
    property string logged: ""
    onLevelChanged: {
        const line = level.reason + " " + Math.round(level.volume * 1000) / 1000 + " " + (hasSound ? String(sound.url).replace(/.*\//, "") : "-");
        if (line !== logged) {
            logged = line;
            console.info(tableLog, "tick-tock-table: ambiance", line);
        }
    }

    Loader {
        id: playerLoader
        source: "AmbiancePlayer.qml"
        onStatusChanged: {
            if (status === Loader.Error) {
                console.warn("tick-tock-table: the ambiance needs QtMultimedia; the Table stays silent");
            }
        }
        onLoaded: {
            item.toAmplitude = v => Table.AmbianceLevel.amplitude(v);
            item.source = Qt.binding(() => ambiance.hasSound ? ambiance.sound.url : "");
            item.fadeOutMs = ambiance.level.fadeOutMs;
            item.fadeInMs = ambiance.level.fadeInMs;
            item.volume = Qt.binding(() => ambiance.level.volume);
        }
    }
}

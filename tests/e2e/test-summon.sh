#!/bin/sh
# SPDX-FileCopyrightText: Tick-Tock contributors
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Summoning the widget overlay (artbook rules 5.2, 5.7, 5.9) end to end, in a
# headless nested KWin with two virtual outputs:
#   1. a tap opens the overlay on the screen named, or on the screen in use
#      (KWin's active output, under the pointer); a second tap closes it;
#   2. held, it opens on every screen at once;
#   3. Meta+Space's own path (the overlay applet's global shortcut, invoked
#      through kglobalaccel) taps the same way.
#   4. Meta+Space as a real chord: a tap, a second tap, and held on every
#      screen (TEMPORARY local driver with keydown and keyup, fakeinput.c).
# The four-finger pinch has no fake input at all (Linux machine checklist);
# tick-tock-input binds it and calls Summon("").
#
# Usage: as test-table.sh.
set -u
QMLPATH="$1"; STAGE="$2"; SHELLPKG="$3"; SHELLFILES="$4"; WIDGET="$5"; FAKE="$6"; MATRIX="$7"
SHELL_ID=org.ticktock.desktop

if [ -n "${TICKTOCK_TEST_KEEP:-}" ]; then
    home="$TICKTOCK_TEST_KEEP"; rm -rf "$home"; mkdir -p "$home"
else
    home=$(mktemp -d)
    # On failure, the logs stay for diagnosis: copied into the test's build
    # folder (ctest's working directory), failed-logs/<test>/, which outlives
    # the container; the scratch home itself is removed either way.
    keep_logs() {
        if [ "${failed:-0}" = 1 ]; then
            kept="$PWD/failed-logs/$(basename "$0" .sh)"
            rm -rf "$kept"; mkdir -p "$kept"
            for f in "$home"/*.log "$home"/*.log.* "$home/result" "$home/session.sh"; do [ -f "$f" ] && cp "$f" "$kept/"; done
            [ -d "$home/config" ] && cp -r "$home/config" "$kept/config" 2>/dev/null
            echo "logs kept in $kept"
        fi
        rm -rf "$home"
    }
    trap keep_logs EXIT
fi
mkdir -p "$home/config" "$home/data" "$home/cache" "$home/state" "$home/runtime" "$home/share/plasma/shells"
chmod 700 "$home/runtime"

# The shell package under test: tick-tock-shell's, with this project's
# layout.js and defaults over it (identical once the shell's pull request is in).
pkg="$home/share/plasma/shells/$SHELL_ID"
if [ -f "$SHELLPKG/metadata.json" ]; then
    cp -r "$SHELLPKG" "$pkg"
    echo "shell package: $SHELLPKG, with the Table's layout.js and defaults"
else
    mkdir -p "$pkg/contents"
    cat >"$pkg/metadata.json" <<'JSON'
{
    "KPackageStructure": "Plasma/Shell",
    "KPlugin": { "Id": "org.ticktock.desktop", "Name": "Tick-Tock (test)", "License": "GPL-2.0+" },
    "X-Plasma-APIVersion": "2",
    "X-Plasma-FallbackPackage": "org.kde.plasma.desktop"
}
JSON
    echo "shell package: minimal stand-in falling back to org.kde.plasma.desktop"
fi
cp "$SHELLFILES/layout.js" "$SHELLFILES/defaults" "$pkg/contents/"

# ~/Desktop (the Table card's folder) in the scratch home, as in e2e.card.
mkdir -p "$home/Desktop"
printf 'XDG_DESKTOP_DIR="%s/Desktop"\n' "$home" >"$home/config/user-dirs.dirs"

cat >"$home/session.sh" <<'SESSION'
#!/bin/sh
export QT_QPA_PLATFORM=wayland
dbus-update-activation-environment WAYLAND_DISPLAY QT_QPA_PLATFORM XDG_RUNTIME_DIR XDG_CONFIG_HOME XDG_DATA_HOME XDG_DATA_DIRS \
    XDG_CACHE_HOME XDG_STATE_HOME LIBGL_ALWAYS_SOFTWARE 2>/dev/null
h="$TT_HOME"; r="$h/result"; log="$h/plasmashell.log"
. "$TT_E2E/pie.sh"
hold_pointer # one fake input device for the whole session (pie.sh)
script() {
    dbus-send --session --print-reply=literal --dest=org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "string:$1" 2>&1 | tr -s ' \n' ' '
}
waitlog() { # pattern seconds
    for i in $(seq 1 $(($2 * 5))); do grep -q "$1" "$log" 2>/dev/null && return 0; sleep 0.2; done; return 1
}


QML_IMPORT_PATH="$TT_QMLPATH" TICKTOCK_INPUT_MATRIX="$TT_MATRIX" QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="js.debug=true;org.ticktock.table.info=true;qml.debug=true;org.ticktock.input.debug=true" \
    plasmashell --no-respawn -p org.ticktock.desktop >"$log" 2>&1 &
pid=$!
answer=""
for i in $(seq 1 90); do
    answer=$(script 'print("panels=" + panels().length + " desktops=" + desktops().length)')
    case "$answer" in *desktops=[2-9]*) break ;; esac
    kill -0 $pid 2>/dev/null || break
    sleep 1
done
echo "layout=$answer" >>"$r"
waitlog "widget overlay ready" 20
waitlog "tick-tock-table: screens " 20
sleep 1
echo "tables=$(script 'print(desktops().map(function (d) { return d.type + "@" + d.screen; }).sort().join(","))')" >>"$r"
echo "screens_start=$(grep 'tick-tock-table: screens ' "$log" | head -n 1 | sed 's/.*screens //')" >>"$r"

overlay() { # METHOD [OUTPUT]: the Table's overlay entry on plasmashell's D-Bus
    if [ -n "${2+x}" ]; then
        dbus-send --session --print-reply --dest=org.kde.plasmashell /org/ticktock/Table/Overlay "org.ticktock.Table.Overlay.$1" "string:$2" >/dev/null 2>&1
    else
        dbus-send --session --print-reply --dest=org.kde.plasmashell /org/ticktock/Table/Overlay "org.ticktock.Table.Overlay.$1" >/dev/null 2>&1
    fi
    sleep 1
}
shown() { grep -c 'widget overlay shown' "$log"; }
hidden() { grep -c 'widget overlay hidden' "$log"; }
last() { grep 'overlay summoned on' "$log" | tail -n 1 | sed 's/.*summoned on //'; }

# A tap on a named screen opens that screen's overlay; a second tap closes it.
overlay Summon Virtual-1
echo "tap_named=$(last) shown=$(shown)" >>"$r"
overlay Summon ""
echo "second_tap=hidden=$(hidden)" >>"$r"

# The screen in use: KWin's active output, which follows the pointer.
"$TT_FAKE" move 1900 400 sleep 300
overlay Summon ""
echo "tap_in_use_right=$(last)" >>"$r"
overlay Summon ""
"$TT_FAKE" move 300 400 sleep 300
overlay Summon ""
echo "tap_in_use_left=$(last)" >>"$r"
overlay Summon ""

# Held: the overlay rises on every screen at once; a tap closes them all.
# Press comes from triggers that are already a hold (a pinch held), so it
# spreads only when held 2 s longer (rule 5.7): after 1 s, one screen.
before=$(shown)
dbus-send --session --print-reply --dest=org.kde.plasmashell /org/ticktock/Table/Overlay org.ticktock.Table.Overlay.Press string: >/dev/null 2>&1
sleep 1
held_1s=$(( $(shown) - before ))
sleep 1.6
dbus-send --session --print-reply --dest=org.kde.plasmashell /org/ticktock/Table/Overlay org.ticktock.Table.Overlay.Release >/dev/null 2>&1
sleep 0.5
echo "held=$held_1s,$(( $(shown) - before )) $(grep -c 'held: every screen' "$log")" >>"$r"
before=$(hidden)
overlay Summon ""
echo "held_closed=$(( $(hidden) - before ))" >>"$r"

# Meta+Space's own path: the applet's global shortcut, invoked through
# kglobalaccel as KWin does on the key (no release comes this way).
id=$(script 'print(desktops()[0].widgets("org.ticktock.table.overlay")[0].id)' | tr -d ' ')
invoke() {
    dbus-send --session --print-reply --dest=org.kde.kglobalaccel /component/plasmashell \
        org.kde.kglobalaccel.Component.invokeShortcut "string:activate widget $id" >/dev/null 2>&1
    sleep 1
}
"$TT_FAKE" move 1900 400 sleep 300
before=$(shown)
invoke
echo "shortcut_tap=$(last) opened=$(( $(shown) - before ))" >>"$r"
before=$(hidden)
invoke
echo "shortcut_second_tap=$(( $(hidden) - before ))" >>"$r"

# Meta+Space as a real chord, through KWin (TEMPORARY driver with keydown
# and keyup, see fakeinput.c): a tap on the screen in use, a second tap
# closes; once KWin has reported a release, a held chord opens every screen.
chord() { # HOLD_MS
    "$TT_FAKE" keydown 125 sleep 60 keydown 57 sleep "$1" keyup 57 sleep 40 keyup 125 sleep 1000
}
"$TT_FAKE" move 1900 400 sleep 300
before=$(shown)
chord 80
echo "chord_tap=$(last) opened=$(( $(shown) - before ))" >>"$r"
echo "release_seen=$(grep -c 'reports the summon.s release' "$log")" >>"$r"
before=$(hidden)
chord 80
echo "chord_second_tap=$(( $(hidden) - before ))" >>"$r"
before=$(shown)
chord 900
echo "chord_held=$(( $(shown) - before )) $(grep -c 'held: every screen' "$log")" >>"$r"
before=$(hidden)
chord 80
echo "chord_held_closed=$(( $(hidden) - before ))" >>"$r"

# Each summon can be turned off in [Table] of ticktockrc: the gesture's
# Summon and the shortcut then open nothing; on again, they do.
kwriteconfig6 --file ticktockrc --group Table --key OverlaySummonGesture false
kwriteconfig6 --file ticktockrc --group Table --key OverlaySummonKey false
before=$(shown)
overlay Summon ""
overlay Press ""
overlay Release
invoke
echo "off=$(( $(shown) - before )) $(grep -c 'summon ignored' "$log" | sed 's/^[1-9].*/ignored/')" >>"$r"
kwriteconfig6 --file ticktockrc --group Table --key OverlaySummonGesture true
before=$(shown)
overlay Summon ""
echo "on_again=$(( $(shown) - before ))" >>"$r"
overlay Summon ""

# The rise and fall follow the speed keys: standard 280 and 240 ms; off is
# instant, from [Animation] AllEffects when the overlay's own key is absent.
echo "motion=$(grep 'widget overlay rises in' "$log" | head -n 1 | sed 's/.*rises in //') $(grep 'widget overlay falls in' "$log" | head -n 1 | sed 's/.*falls in //')" >>"$r"
# The blur behind goes before the fall starts (KWin cannot fade it), and comes
# back when the overlay is summoned again on its way down. At half speed the
# fall takes 480 ms, long enough for the second summon to meet it.
summon() { dbus-send --session --print-reply --dest=org.kde.plasmashell /org/ticktock/Table/Overlay org.ticktock.Table.Overlay.Summon string:Virtual-1 >/dev/null 2>&1; }
kwriteconfig6 --file ticktockrc --group Table --key WidgetOverlaySpeed slower
lines=$(wc -l <"$log")
overlay Summon Virtual-1
summon; summon; sleep 1.5
overlay Summon Virtual-1
echo "blur_order=$(tail -n +$((lines + 1)) "$log" | sed -n 's/.*overlay blur behind requested.*/blur/p; s/.*overlay blur behind let go.*/noblur/p; s/.*widget overlay rises in.*/rise/p; s/.*widget overlay falls in.*/fall/p; s/.*widget overlay hidden.*/hidden/p' | tr '\n' ' ')" >>"$r"
kwriteconfig6 --file ticktockrc --group Table --key WidgetOverlaySpeed --delete
kwriteconfig6 --file ticktockrc --group Animation --key AllEffects off
overlay Summon Virtual-1
before=$(hidden)
overlay Summon ""
echo "motion_off=$(grep 'widget overlay falls in' "$log" | tail -n 1 | sed 's/.*falls in //') $(( $(hidden) - before ))" >>"$r"

# Another activity's Tables: plasmashell keeps them loaded once that activity
# was shown, with no screen number. After a round trip one ambiance player
# plays (rule 1.18), and a held summon opens this activity's overlays only,
# one per screen (rule 5.7). Skipped without an activity manager.
am() { # METHOD [STRING]
    if [ -n "${2+x}" ]; then
        dbus-send --session --print-reply=literal --dest=org.kde.ActivityManager /ActivityManager/Activities "org.kde.ActivityManager.Activities.$1" "string:$2" 2>/dev/null | tr -d ' \n'
    else
        dbus-send --session --print-reply=literal --dest=org.kde.ActivityManager /ActivityManager/Activities "org.kde.ActivityManager.Activities.$1" 2>/dev/null | tr -d ' \n'
    fi
}
tables() { script 'print(desktops().length)' | tr -d ' '; }
players() { echo $(( $(grep -c 'ambiance player created' "$log") - $(grep -c 'ambiance player destroyed' "$log") )); }
first=$(am CurrentActivity)
if [ -n "$first" ]; then
    second=$(am AddActivity Second)
    am SetCurrentActivity "$second" >/dev/null
    for i in $(seq 1 40); do [ "$(tables)" -ge 4 ] 2>/dev/null && break; sleep 0.5; done
    sleep 3
    am SetCurrentActivity "$first" >/dev/null
    sleep 4
    before=$(shown)
    dbus-send --session --print-reply --dest=org.kde.plasmashell /org/ticktock/Table/Overlay org.ticktock.Table.Overlay.Press string: >/dev/null 2>&1
    sleep 2.6 # held well past any hold time
    dbus-send --session --print-reply --dest=org.kde.plasmashell /org/ticktock/Table/Overlay org.ticktock.Table.Overlay.Release >/dev/null 2>&1
    sleep 0.5
    echo "activity=tables=$(tables) players=$(players) held=$(( $(shown) - before ))" >>"$r"
    overlay Summon ""
else
    echo "activity=skipped: no activity manager" >>"$r"
fi

# Removed overlays are added again by the Tables, and Meta+Space with them
# (layout.js runs only once).
script 'var ds = desktops(); for (var i = 0; i < ds.length; ++i) { var w = ds[i].widgets("org.ticktock.table.overlay"); for (var j = 0; j < w.length; ++j) { w[j].remove(); } }' >/dev/null
sleep 4
echo "shortcut_back=$(script 'var s = ""; var ds = desktops(); for (var i = 0; i < ds.length; ++i) { var w = ds[i].widgets("org.ticktock.table.overlay"); for (var j = 0; j < w.length; ++j) { if (w[j].globalShortcut != "") { s += String(w[j].globalShortcut); } } } print(s)' | tr -d ' ')" >>"$r"
# The real-login order: a Table has no screen number yet (-1) and gets one
# later. Taking an output away and putting it back gives that order, where
# KWin and Plasma do that (the Arch container's Plasma 6.8 keeps the Tables on
# their screens; there the step is skipped, not failed). Each state is waited
# for, not slept through.
# The overlays' shortcuts cleared, and kglobalaccel made to forget their
# actions ("activate widget <id>"), as for an overlay it never knew; $forgot
# counts the actions it let go. Forget only with plasmashell down: while it
# runs, it still holds the actions as registered, and a key it sets later
# never reaches kglobalaccel.
clear_shortcuts() {
    overlay_ids=$(script 'var s = ""; var ds = desktops(); for (var i = 0; i < ds.length; ++i) { var w = ds[i].widgets("org.ticktock.table.overlay"); for (var j = 0; j < w.length; ++j) { s += w[j].id + " "; w[j].globalShortcut = ""; } } print(s)')
}
forget_shortcuts() {
    forgot=0
    for id in $overlay_ids; do
        dbus-send --session --print-reply=literal --dest=org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel.unregister \
            string:plasmashell "string:activate widget $id" 2>/dev/null | grep -q true && forgot=$((forgot + 1))
    done
    sleep 1 # kglobalaccel writes kglobalshortcutsrc a moment later
}
sc() { script 'var s = ""; var ds = desktops(); for (var i = 0; i < ds.length; ++i) { var w = ds[i].widgets("org.ticktock.table.overlay"); s += ds[i].screen + ":"; for (var j = 0; j < w.length; ++j) { s += String(w[j].globalShortcut); } s += ","; } print(s)' | tr -d ' '; }
waitsc() { # grep -E pattern, seconds: 0 when the Tables' state matches in time
    for i in $(seq 1 $(($2 * 2))); do sc | grep -Eq "$1" && return 0; sleep 0.5; done; return 1
}
# An output turned back on goes back beside the other: KWin on Plasma 6.6
# puts it at 0,0 over the second one, and the steps after it click the second
# screen at x >= 1280.
sidebyside() { kscreen-doctor output.Virtual-0.position.0,0 output.Virtual-1.position.1280,0 >>"$h/kscreen.log" 2>&1; }
echo "late_0=$(sc)" >>"$r"
# Meta+Space stays where it is: it keeps one holder while a Table loses its
# screen number and gets it back. (Until tick-tock-table#143 the step cleared
# the shortcuts first, for the Table to set it again; an action kglobalaccel
# knows with no key is now a person's unbinding and stays unbound, and an
# overlay with none that kglobalaccel never knew is the restart check below.)
kscreen-doctor output.Virtual-0.disable >>"$h/kscreen.log" 2>&1
lost=0
if waitsc '(^|,)-1:' 10; then
    lost=1
    sleep 2
    echo "late_a=$(sc)" >>"$r"
else
    echo "late_a=skipped: no Table lost its screen number here ($(sc))" >>"$r"
fi
kscreen-doctor output.Virtual-0.enable >>"$h/kscreen.log" 2>&1
sidebyside
waitsc '^[0-9]+:[^,]*,[0-9]+:[^,]*,$' 10 || true
sleep 2
if [ "$lost" = 1 ]; then echo "late_b=$(sc)" >>"$r"; else echo "late_b=skipped" >>"$r"; fi
# Manage widgets after a restart (the maintainer's crash, 2026-12-04): the
# saved overlay then has a widget container of its own, and the lift must not
# take it along. With widgets on the Table, plasmashell stays up and quiet.
script 'var ds = desktops(); for (var i = 0; i < ds.length; ++i) { ds[i].addWidget("org.kde.plasma.calendar", 160, 224, 416, 288); ds[i].addWidget("org.kde.plasma.notes", 624, 224, 320, 320); }' >/dev/null
sleep 8
# The widgets keep their places through a Table that loses its screen and gets
# it back (the Dell after a login: the layout was saved under a 0x0 screen and
# packed into the corner once the screen was real), and through the overlay.
shownset() { grep 'widgets shown: org' "$log" | sed 's/.*widgets shown: //' | sort -u | wc -l | tr -d ' '; }
echo "places_before=$(shownset)" >>"$r"
kscreen-doctor output.Virtual-0.disable >>"$h/kscreen.log" 2>&1
sleep 3
kscreen-doctor output.Virtual-0.enable >>"$h/kscreen.log" 2>&1
sidebyside
sleep 4
overlay Summon Virtual-1
sleep 3
overlay Summon ""
sleep 3
echo "places_after=$(shownset)" >>"$r"
# A saved overlay with no shortcut (the Dell after a reboot, 2026-12-05): the
# restart below must give Meta+Space back. On the Dell the overlay had been
# added again, under an id kglobalaccel had never known. Clearing the shortcut
# here leaves its action known with no key, which is a person unbinding it in
# System Settings, Shortcuts (Plasma's binding decides since
# tick-tock-table#143, and that one stays unbound): with plasmashell down,
# kglobalaccel forgets the action too.
clear_shortcuts
sleep 1
kill $pid; wait $pid 2>/dev/null
forget_shortcuts
echo "forgot_shortcuts=$forgot" >>"$r"
# The layout as the Dell had it: saved under the 0x0 key (the Table had no
# screen when it was laid out), none for the real screen size.
cfg="$h/config/plasma-org.ticktock.desktop-appletsrc"
sed -i -e 's/^ItemGeometries-[1-9][0-9]*x[1-9][0-9]*=/ItemGeometries-0x0=/' -e '/^ItemGeometriesHorizontal=/d' "$cfg"
echo "seeded_0x0=$(grep -c '^ItemGeometries-0x0=' "$cfg")" >>"$r"
log="$h/plasmashell.restart.log"
QML_IMPORT_PATH="$TT_QMLPATH" TICKTOCK_INPUT_MATRIX="$TT_MATRIX" QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="js.debug=true;org.ticktock.table.info=true;qml.debug=true" \
    plasmashell --no-respawn -p org.ticktock.desktop >"$log" 2>&1 &
pid=$!
waitlog "widget overlay ready" 40
sleep 6
echo "restart_places=$(grep -c 'widgets shown: org.kde.plasma.calendar@160,224 416x288' "$log" | sed 's/^[1-9].*/1/')" >>"$r"
echo "restart_shortcut=$(script 'var s = ""; var ds = desktops(); for (var i = 0; i < ds.length; ++i) { var w = ds[i].widgets("org.ticktock.table.overlay"); for (var j = 0; j < w.length; ++j) { if (w[j].globalShortcut != "") { s += String(w[j].globalShortcut); } } } print(s)' | tr -d ' ')" >>"$r"
# The overlay's surfaces, as KWin has them: one while called, none (unmapped,
# covering nothing) when dismissed.
surfaces() {
    cat >"$h/surfaces.js" <<JS
print("TTSURF $1 " + workspace.stackingOrder.filter(w => String(w.resourceClass) === "plasmashell" && w.layer === 3 && !w.dock && !w.popupWindow && w.frameGeometry.width >= w.output.geometry.width && w.frameGeometry.height >= w.output.geometry.height).length);
JS
    dbus-send --session --print-reply --dest=org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript string:ttsurf >/dev/null 2>&1
    dbus-send --session --print-reply --dest=org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript string:"$h/surfaces.js" string:ttsurf >/dev/null 2>&1
    dbus-send --session --print-reply --dest=org.kde.KWin /Scripting org.kde.kwin.Scripting.start >/dev/null 2>&1
    sleep 1
    echo "surfaces_$1=$(grep -o "TTSURF $1 [0-9]*" "$h/kwin.log" | tail -n 1 | sed 's/.* //')" >>"$r"
}
overlay Summon ""
sleep 4
surfaces called
overlay Summon ""
sleep 2
surfaces dismissed
echo "restart_summon=$(kill -0 $pid 2>/dev/null && echo alive || echo dead) $(grep -c 'widget overlay shown' "$log" | sed 's/^[1-9].*/shown/') $(grep -c 'RangeError' "$log")" >>"$r"

# While it closes, the overlay's widgets get no input; summoned again on the
# way down, the keyboard is back where it was. In a widget with a text field
# over a button, "a" is typed at rest, "b" and Tab during the fall with a
# click on the button, and "c" after the second summon, so the field says
# "ac". At half speed the fall takes 480 ms. A machine too slow to meet it (the
# overlay was hidden meanwhile, or did not see all six presses and releases)
# tries again, from an empty field. One driver stays connected throughout: the
# nested KWin has no keyboard or pointer but the drivers', and a new one's
# first event can be gone before plasmashell listens to it.
kpackagetool6 -t Plasma/Applet -i "$TT_WIDGET/../typing-widget" >>"$h/kpackagetool.log" 2>&1
script 'desktops().forEach(function (d) { d.addWidget("org.ticktock.test.typing", 880, 576, 192, 96); })' >/dev/null
waitlog "tick-tock-typing-widget: running" 10
sleep 1
kwriteconfig6 --file ticktockrc --group Table --key WidgetOverlaySpeed slower
call() { dbus-send --session --print-reply --dest=org.kde.plasmashell /org/ticktock/Table/Overlay org.ticktock.Table.Overlay.Summon string:Virtual-0 >/dev/null 2>&1; }
pressed() { grep -c 'tick-tock-typing-widget: button pressed' "$log"; }
kept() { grep 'tick-tock-table: overlay kept' "$log" | tail -n 1 | sed 's/.*kept \([0-9]*\) .*/\1/'; }
"$TT_FAKE" sleep 60000 &
seat=$!
for try in 1 2 3 4 5; do
    call; sleep 2
    # Ctrl+A and Backspace empty the field, whatever an earlier try left.
    "$TT_FAKE" move 976 648 sleep 300 click left sleep 200 move 976 600 sleep 300 click left sleep 200 \
        keydown 29 key 30 keyup 29 sleep 50 key 14 sleep 50 key 30 sleep 300 move 976 648 sleep 300
    rest=$(pressed); gone=$(hidden)
    call
    "$TT_FAKE" key 48 key 15 click left sleep 100
    closing=$(( $(pressed) - rest ))
    call
    met=$(( $(hidden) - gone ))
    sleep 1.5
    kept=$(kept)
    "$TT_FAKE" key 46 sleep 500
    typed=$(grep 'tick-tock-typing-widget: text is' "$log" | tail -n 1 | sed 's/.*text is //')
    "$TT_FAKE" click left sleep 500
    again=$(( $(pressed) - rest - closing ))
    call; sleep 2
    [ "$met" = 0 ] && [ "${kept:-0}" -ge 6 ] && break
done
kill $seat 2>/dev/null
echo "closing_input=rest $rest closing $closing again $again typed $typed hidden $met kept ${kept:-0}" >>"$r"
echo "closing_tries=$try" >>"$r"
script 'desktops().forEach(function (d) { d.widgets("org.ticktock.test.typing").forEach(function (w) { w.remove(); }); })' >/dev/null
kwriteconfig6 --file ticktockrc --group Table --key WidgetOverlaySpeed --delete
sleep 1

# One shared Table card (maintainer decision, 2026-12-08; audit C-01): with
# [Table] TableCardShared, New ▸ Folder on each screen adds one card in all;
# with it off (the default), the second screen adds its own.
flick() {
    p=""
    for d in 30 70 120 180; do
        p="$p move $(awk -v x="$1" -v y="$2" -v a="$3" -v d="$d" 'BEGIN { r = a * 3.14159265 / 180; printf "%d %d", x + d * sin(r), y - d * cos(r) }') sleep 40"
    done
    echo "$p"
}
newfolder() { # X Y OX: Table pie ▸ New ▸ Folder at global (X, Y), on the screen starting at x = OX (the log draws in screen coordinates)
    n=$(grep -c 'Table pie open at' "$log")
    "$TT_FAKE" move "$1" "$2" sleep 300 click right sleep 300
    at=$(pie_slice 'Table pie open at' "$n" new) || return 1
    subs=$(grep -c 'submenu .* open at' "$log")
    pts=$(grep -c 'submenu .* points:' "$log")
    "$TT_FAKE" move "$1" "$2" sleep 100 $(flick "$1" "$2" "${at##* }") sleep 200 click left sleep 400
    at=$(pie_slice 'submenu .* open at' "$subs" folder) || return 1
    # The item's own point where the Table logs it (a child arc turns near
    # an edge), else a flick; both in the screen's coordinates.
    pt=$(grep 'submenu .* points:' "$log" | tail -n 1 | sed 's/.*points: //' | tr ';' '\n' | sed -n 's/^folder=//p')
    if [ -n "$pt" ] && [ "$(grep -c 'submenu .* points:' "$log")" -gt "$pts" ]; then
        "$TT_FAKE" move $(( ${pt%,*} + $3 )) "${pt#*,}" sleep 300 click left sleep 2000
    else
        at="$(( ${at%% *} + $3 )) ${at#* }"
        "$TT_FAKE" move ${at% *} sleep 200 $(flick $at) sleep 200 click left sleep 2000
    fi
    "$TT_FAKE" key 1 sleep 400
}
cards() { script 'var n = 0; var ds = desktops(); for (var i = 0; i < ds.length; ++i) { n += ds[i].widgets("org.kde.plasma.folder").length; } print(n)' | tr -d ' '; }
echo "screens_card=$(grep 'tick-tock-table: screens ' "$log" | tail -n 1 | sed 's/.*screens //')" >>"$r"
# kwriteconfig6 --notify can exit before its signal leaves for the bus
# (shell#80, shell#96: written to disk, never on the bus). The Table
# therefore reads the setting afresh where New decides, and these steps
# check what it does, not whether a signal came. Evidence only: the
# ticktockrc signals the bus carried, and those the Table heard.
dbus-monitor --session "type='signal',interface='org.kde.kconfig.notify'" >"$h/kconfig-notify.log" 2>&1 &
mon=$!
sleep 0.5
n=$(grep -c 'Table card shared true' "$log")
kwriteconfig6 --file ticktockrc --group Table --key TableCardShared true --notify
waitcount 'Table card shared true' $((n + 1)) 10; sleep 0.5
echo "card_shared_on=$(( $(grep -c 'Table card shared true' "$log") - n )) $(kreadconfig6 --file ticktockrc --group Table --key TableCardShared 2>/dev/null)" >>"$r"
# Bare spots (the calendar and the notes widget sit further up and left).
newfolder 1100 700 0
newfolder 2380 700 1280
echo "shared_card=$(cards) $(ls "$h/Desktop" | grep -c '^New Folder')" >>"$r"
# Back to a card per screen (false, the default), written with no
# notification at all: New on the second screen must still read it.
off=$(grep -c 'Table card shared false' "$log")
kwriteconfig6 --file ticktockrc --group Table --key TableCardShared false
sleep 1
echo "card_shared_off=$(( $(grep -c 'Table card shared false' "$log") - off )) $(kreadconfig6 --file ticktockrc --group Table --key TableCardShared 2>/dev/null)" >>"$r"
newfolder 2380 700 1280
echo "card_per_screen=$(cards)" >>"$r"
echo "card_shared_reread=$(grep -c 'TableCardShared changed with no notification heard; now false' "$log") $(( $(grep -c 'Table card shared false' "$log") - off ))" >>"$r"
echo "card_notify=bus $(grep -c 'path=/ticktockrc; interface=org.kde.kconfig.notify; member=ConfigChanged' "$h/kconfig-notify.log") heard $(grep -c 'ticktockrc notified: Table' "$log")" >>"$r"
kill $mon 2>/dev/null
kill $pid 2>/dev/null
wait $pid 2>/dev/null
exit 0
SESSION
chmod +x "$home/session.sh"

TT_HOME="$home" TT_E2E="$(cd "$(dirname "$0")" && pwd)" TT_QMLPATH="$QMLPATH" TT_MATRIX="$MATRIX" TT_FAKE="$FAKE" TT_WIDGET="$WIDGET" \
XDG_CONFIG_HOME="$home/config" XDG_DATA_HOME="$home/data" XDG_CACHE_HOME="$home/cache" XDG_STATE_HOME="$home/state" \
XDG_RUNTIME_DIR="$home/runtime" XDG_DATA_DIRS="$home/share:$STAGE:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" \
KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 LIBGL_ALWAYS_SOFTWARE=1 QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="js.debug=true;kwin_scripting.debug=true" \
    timeout 280 dbus-run-session -- kwin_wayland --virtual --output-count 2 --width 1280 --height 800 --no-lockscreen \
    --exit-with-session "$home/session.sh" >"$home/kwin.log" 2>&1

echo "--- result"; cat "$home/result" 2>/dev/null
ok=1
check() { grep -Eq "$1" "$home/result" 2>/dev/null || { echo "FAIL: $2"; ok=0; }; }
if grep -q '^no_slice=' "$home/result" 2>/dev/null; then sed -n 's/^no_slice=/FAIL: slice /p' "$home/result"; ok=0; fi
check '^tap_named=Virtual-1 \(tap\) shown=1$' "a tap on a named screen did not open that screen's overlay"
check '^second_tap=hidden=1$' "a second tap did not close the overlay"
check '^tap_in_use_right=Virtual-1 \(tap\)$' "a tap did not open the overlay on the screen under the pointer (right)"
check '^tap_in_use_left=Virtual-0 \(tap\)$' "a tap did not open the overlay on the screen under the pointer (left)"
check '^held=1,2 1$' "a held Press did not open one screen first and both screens 2 s later (rule 5.7)"
check '^held_closed=2$' "a tap did not close the overlay on every screen"
check '^shortcut_tap=Virtual-1 \(tap\) opened=1$' "the overlay's global shortcut did not open it on the screen in use"
check '^shortcut_second_tap=1$' "a second press of the shortcut did not close the overlay"
check '^chord_tap=Virtual-1 \(tap\) opened=1$' "a tap of Meta+Space did not open the overlay on the screen in use"
check '^release_seen=1$' "KWin did not report Meta+Space's release to plasmashell"
check '^chord_second_tap=1$' "a second tap of Meta+Space did not close the overlay"
check '^chord_held=2 2$' "a held Meta+Space did not open the overlay on both screens"
check '^chord_held_closed=2$' "a tap of Meta+Space did not close the overlay on every screen"
check '^off=0 ignored$' "a summon turned off in ticktockrc still opened the overlay"
check '^motion=280 ms 240 ms$' "the overlay did not rise and fall at the standard speed"
check '^blur_order=blur rise noblur fall blur rise noblur fall hidden $' "the blur did not go before the overlay's fall, or did not come back with a summon on the way down"
check '^motion_off=0 ms 1$' "with animations off the overlay did not close at once"
check '^activity=(skipped|tables=[4-9] players=1 held=2$)' "after another activity's Tables loaded: more than one ambiance player, or a held summon opened another activity's overlays"
check '^on_again=1$' "the summon turned on again did not open the overlay"
check '^surfaces_called=1$' "the called overlay is not one surface above the windows"
check '^surfaces_dismissed=0$' "the dismissed overlay still has a surface mapped"
check '^shortcut_back=Meta\+Space$' "an overlay added again did not get Meta+Space (on one screen only)"
check '^late_a=(skipped|([^M,]*:,)*[^M,]*:Meta\+Space,([^M,]*:,)*$)' "a Table losing its screen number left Meta+Space with no holder, or two"
check '^late_b=(skipped|([^M,]*:,)*[^M,]*:Meta\+Space,([^M,]*:,)*$)' "Meta+Space had no holder, or two, once the screen number came back"
check '^places_before=1$' "the widgets were not laid out the same on both Tables"
check '^places_after=1$' "the widgets moved when a Table lost its screen and got it back, or in the overlay"
check '^seeded_0x0=[1-9]' "the saved layout could not be set up for the restart check"
check '^forgot_shortcuts=[1-9]' "kglobalaccel did not forget the overlays' shortcuts before the restart check"
check '^restart_places=1$' "widgets saved under the 0x0 key were packed into the corner after a restart"
check '^restart_shortcut=Meta\+Space$' "a restart with a saved overlay and no shortcut did not give Meta+Space back"
check '^restart_summon=alive shown 0$' "after a restart, summoning the overlay crashed plasmashell or overflowed its stack"
check '^closing_input=.* hidden 0 kept ([6-9]|[1-9][0-9]+)$' "the fall was never met in time, so input while the overlay closes was not checked"
check '^closing_input=rest [1-9][0-9]* closing 0 ' "a click reached a widget while the overlay was closing, or none did at rest"
check '^closing_input=.* again 1 typed ac ' "a widget got keys while the overlay was closing, or no keyboard or click after a summon on its way down"
check '^screens_card=Virtual-0 on 0,0 1280x800( primary)?; Virtual-1 on 1280,0 1280x800( primary)?$' "the screens were not side by side again for the Table card steps"
check '^shared_card=1 2$' "with one shared Table card, New on the second screen added another card, or a folder was missing (C-01)"
check '^card_shared_on=[0-9]+ true$' "TableCardShared true was not written (C-01 setup)"
check '^card_shared_off=0 false$' "TableCardShared false was not written, or a Table heard a notification none was sent for (C-01 setup)"
check '^card_shared_reread=1 [2-9]$' "New did not read TableCardShared afresh, or a Table kept the old value (C-01)"
check '^card_per_screen=2$' "with a card per screen (the default), New on the second screen added no card of its own (C-01)"
if [ "$ok" = 1 ]; then
    echo "ok: a tap opens the overlay on the screen in use and a second closes it; held, it opens on every screen"
    exit 0
fi
# The plasmashell running last: after the restart it logs to its own file.
last="$home/plasmashell.restart.log"; [ -f "$last" ] || last="$home/plasmashell.log"
echo "--- plasmashell, $(basename "$last") (tick-tock lines and errors)"
grep -E "tick-tock|qml|QML|error|Error|warn" "$last" 2>/dev/null | grep -v "^$" | tail -n 40
echo "--- kwin"; grep -v -e '^dbus-daemon' -e 'locale' -e '^If this causes' -e '^for more information' "$home/kwin.log" | tail -n 20
failed=1
exit 1

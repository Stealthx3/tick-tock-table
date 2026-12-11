#!/bin/sh
# SPDX-FileCopyrightText: Tick-Tock contributors
# SPDX-License-Identifier: GPL-2.0-or-later
#
# The Table's share of milestone M4's exit check, end to end in a headless
# nested KWin (kwin_wayland --virtual):
#   1. plasmashell loads the Tick-Tock shell package with this project's
#      layout.js and defaults: no panels, each desktop is the Table, empty but
#      for its widget overlay containment (rules 5.3, 7.1);
#   2. a third-party widget installed with kpackagetool6, the way the KDE Store
#      installs one, runs on the Table (rule 5.1);
#   3. a right-click on the widget opens its widget pie (rule 2.39); Lock in
#      place and Overlay only flip on and are saved; an overlay-only widget
#      leaves the Table; a right-click on bare wallpaper opens the Table pie
#      there, with its eight slices in order (rule 5.5);
#   4. a flick and a click on Widgets opens the widget overlay and lifts the
#      widget into it, where it has its pie too; Esc puts it back; again, and a click on empty space puts
#      it back (rules 5.2, 5.7).
#
# Usage: test-table.sh <qml import path> <staged share dir> <shell package dir>
#                      <table shell files dir> <test widget package>
#                      <ticktock-fake-input> <input matrix>
# The shell package dir may be missing (the shell's staging has not run): a
# minimal package that falls back to org.kde.plasma.desktop stands in.
# TICKTOCK_TEST_KEEP=<dir> keeps the logs and the nested home there.
set -u
QMLPATH="$1"; STAGE="$2"; SHELLPKG="$3"; SHELLFILES="$4"; WIDGET="$5"; FAKE="$6"; MATRIX="$7"; HOLDER="${8:-}"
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
# The corner step below needs the pointer on the very top-left pixel, as a
# real mouse gets there: no hot corner there (KWin's default opens the
# Overview) and no 1 px pushback from it.
printf '[Windows]\nElectricBorderPushbackPixels=0\n\n[ElectricBorders]\nTopLeft=None\n\n[Effect-overview]\nBorderActivate=9\n' >"$home/config/kwinrc"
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

cat >"$home/session.sh" <<'SESSION'
#!/bin/sh
export QT_QPA_PLATFORM=wayland
dbus-update-activation-environment WAYLAND_DISPLAY QT_QPA_PLATFORM XDG_RUNTIME_DIR XDG_CONFIG_HOME XDG_DATA_HOME XDG_DATA_DIRS \
    XDG_CACHE_HOME XDG_STATE_HOME LIBGL_ALWAYS_SOFTWARE 2>/dev/null
h="$TT_HOME"; r="$h/result"; log="$h/plasmashell.log"
script() {
    dbus-send --session --print-reply=literal --dest=org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "string:$1" 2>&1 | tr -s ' \n' ' '
}
waitlog() { # pattern seconds
    for i in $(seq 1 $(($2 * 5))); do grep -q "$1" "$log" 2>/dev/null && return 0; sleep 0.2; done; return 1
}

# The widget, installed as the KDE Store's KNewStuff does: a kpackage into
# the user's data folder.
kpackagetool6 -t Plasma/Applet -i "$TT_WIDGET" >"$h/kpackagetool.log" 2>&1
echo "widget_installed=$?" >>"$r"

QML_IMPORT_PATH="$TT_QMLPATH" TICKTOCK_INPUT_MATRIX="$TT_MATRIX" QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="js.debug=true;org.ticktock.table.info=true;qml.debug=true;org.ticktock.input.debug=true" \
    plasmashell --no-respawn -p org.ticktock.desktop >"$log" 2>&1 &
pid=$!
answer=""
for i in $(seq 1 90); do
    answer=$(script 'print("panels=" + panels().length + " desktops=" + desktops().length)')
    case "$answer" in *desktops=[1-9]*) break ;; esac
    kill -0 $pid 2>/dev/null || break
    sleep 1
done
echo "layout=$answer" >>"$r"
waitlog "widget overlay ready" 20
echo "table=$(script 'var d = desktops()[0]; print("type=" + d.type + " widgets=" + d.widgets().length + " overlays=" + d.widgets("org.ticktock.table.overlay").length)')" >>"$r"

echo "shortcut=$(script 'print(desktops()[0].widgets("org.ticktock.table.overlay")[0].globalShortcut)')" >>"$r"

# The third-party widget on the Table, added as the widget picker's Add does.
script 'desktops()[0].addWidget("org.ticktock.test.storewidget")' >/dev/null
waitlog "tick-tock-test-widget: running" 15
echo "widget_running=$(grep -c 'tick-tock-test-widget: running in org.ticktock.table' "$log")" >>"$r"
geometry=$(script 'var w = desktops()[0].widgets("org.ticktock.test.storewidget")[0]; var g = w.geometry; print(Math.round(g.x + g.width / 2) + " " + Math.round(g.y + g.height / 2))')
echo "widget_center=$geometry" >>"$r"
sleep 1

set -- $geometry
wx=${1:-0}; wy=${2:-0}
# flick X Y ANGLE: pointer moves from (X, Y) out along ANGLE (clockwise from
# 12 o'clock), well past the drawn pie (rule 1.12).
flick() {
    p=""
    for d in 30 70 120 180 260; do
        p="$p move $(awk -v x="$1" -v y="$2" -v a="$3" -v d="$d" 'BEGIN { r = a * 3.14159265 / 180; printf "%d %d", x + d * sin(r), y - d * cos(r) }') sleep 40"
    done
    echo "$p"
}
# Most pies below open as by a click (one stroke is tested on the widget and
# on bare wallpaper); a flick and a click choose. One fake-input connection per
# gesture.

# A left click still reaches the widget, which takes it itself.
"$TT_FAKE" move "$wx" "$wy" sleep 300 click left sleep 500
echo "widget_took_left=$(grep -c 'took a left press' "$log")" >>"$r"

# The widget's own action, from the widget pie's Widget actions (9 o'clock):
# the submenu lists it by its stable key, and choosing it runs it.
"$TT_FAKE" move "$wx" "$wy" sleep 400 click right sleep 600 $(flick "$wx" "$wy" 270) sleep 200 click left sleep 900
sub=$(grep 'submenu Widget actions open at' "$log" | tail -n 1 | sed 's/.*open at //')
at=${sub%%:*}; sx=${at%,*}; sy=${at#*,}
echo "own_actions=${sub#*:}" | sed 's/@[0-9]*//g' >>"$r"
angle=$(echo "${sub#*:}" | tr ',' '\n' | sed -n 's/^action:ping@//p')
"$TT_FAKE" move "$sx" "$sy" sleep 200 $(flick "$sx" "$sy" "${angle:-0}") sleep 200 click left sleep 900
echo "pinged=$(grep -c 'tick-tock-test-widget: pinged' "$log")" >>"$r"
# The same with the right button held (the pie navigation rule, maintainer
# decision 2026-12-01: movement alone never selects; the release of a held
# summon does): pressed on the widget, the pie opens held; moved onto Widget
# actions (9 o'clock) it only aims; let go there, the submenu opens as a new
# pie, and a click on Ping runs it. The widget's right-button catcher passes
# the stroke on.
# aim X Y ANGLE: moves from (X, Y) 100 px out along ANGLE, in steps, aiming.
aim() {
    p=""
    for d in 30 60 100; do
        p="$p move $(awk -v x="$1" -v y="$2" -v a="$3" -v d="$d" 'BEGIN { r = a * 3.14159265 / 180; printf "%d %d", x + d * sin(r), y - d * cos(r) }') sleep 60"
    done
    echo "$p"
}
held_before=$(grep -c 'widget pie opened held' "$log")
subs_before=$(grep -c 'submenu Widget actions open at' "$log")
"$TT_FAKE" move "$wx" "$wy" sleep 400 down right sleep 600 $(aim "$wx" "$wy" 270) sleep 300 up right sleep 900
if [ "$(grep -c 'submenu Widget actions open at' "$log")" -gt "$subs_before" ]; then
    sub=$(grep 'submenu Widget actions open at' "$log" | tail -n 1 | sed 's/.*open at //')
    at=${sub%%:*}; sx=${at%,*}; sy=${at#*,}
    angle=$(echo "${sub#*:}" | tr ',' '\n' | sed -n 's/^action:ping@//p')
    # The widget's actions change while its pie is open: Ping moves one place
    # on. The pie still runs Ping, by its key, not the action now in its old
    # place (audit P-04).
    script 'var w = desktops()[0].widgets("org.ticktock.test.storewidget")[0]; w.currentConfigGroup = ["General"]; w.writeConfig("shifted", true); w.reloadConfig();' >/dev/null
    sleep 0.5
    "$TT_FAKE" move "$sx" "$sy" sleep 200 $(flick "$sx" "$sy" "${angle:-0}") sleep 200 click left sleep 900
fi
echo "widget_stroke=$(( $(grep -c 'widget pie opened held' "$log") - held_before )) $(grep -c 'tick-tock-test-widget: pinged' "$log")" >>"$r"
echo "shifted_action=$(grep -c 'actions shifted true' "$log") $(grep -c -E 'the shifted-in action ran|the action with no text ran' "$log")" >>"$r"
script 'var w = desktops()[0].widgets("org.ticktock.test.storewidget")[0]; w.currentConfigGroup = ["General"]; w.writeConfig("shifted", false); w.reloadConfig();' >/dev/null
# The widget pie opens in the input matrix's mouse row's mode (tick-tock-input's
# modeFor): a node chain (0), also with an input module that has no modeFor.
echo "widget_mode=$(grep 'widget pie opened held' "$log" | tail -n 1 | sed 's/.* mode //')" >>"$r"
echo "refused=$(grep -c 'pie was refused' "$log")" >>"$r"

# The widget pie (rule 2.39): a right-click on the widget opens it there,
# naming the widget; Lock in place (3 o'clock) is a switch: a click flips it
# on and the pie stays open (rule 2.26) until Esc.
closed_before=$(grep -c 'pie closed, reason' "$log")
active_before=$(grep -c 'pie window active' "$log")
"$TT_FAKE" move "$wx" "$wy" sleep 400 click right sleep 600 $(flick "$wx" "$wy" 90) sleep 200 click left sleep 900
echo "widget_pie=$(grep 'widget pie open at' "$log" | tail -n 1 | sed 's/.*open at //')" >>"$r"
echo "widget_took_right=$(grep -c 'took a right press' "$log")" >>"$r"
echo "locked=$(grep -c 'widget [0-9]* lockedWidgets true' "$log")" >>"$r"
echo "open_after_flip=$(( $(grep -c 'pie closed, reason' "$log") - closed_before ))" >>"$r"
# Locked with the pie still open, Resize dims at once (tick-tock-pie-engine's
# setEnabled; an engine without it logs nothing and dims on the next open).
echo "resize_dim=$(grep 'widget pie resize' "$log" | tail -n 1 | sed 's/.*widget pie resize //')" >>"$r"
# The widget pie, opened by the right press on the widget, takes every key
# once the stroke ends (rule 1.11), so Esc closes it (cancel, reason 1). On a
# CI runner KWin never activated the pie's window here, and Esc went to the
# widget the press had focused; the Table's input surface now takes the focus
# when a pie opens, so Esc reaches the pie either way. Whether the pie's
# window became active is recorded, not checked (KWin's choice).
echo "widget_pie_active=$(( $(grep -c 'pie window active' "$log") - active_before ))" >>"$r"
esc_before=$(grep -c 'keyboard key Esc' "$log"); cancel_before=$(grep -c 'pie closed, reason 1' "$log")
"$TT_FAKE" key 1 sleep 500
echo "widget_pie_esc=$(( $(grep -c 'keyboard key Esc' "$log") - esc_before )) $(( $(grep -c 'pie closed, reason 1' "$log") - cancel_before ))" >>"$r"
# Overlay only (10:30) flips on: the widget leaves the Table...
"$TT_FAKE" move "$wx" "$wy" sleep 400 click right sleep 600 $(flick "$wx" "$wy" 315) sleep 200 click left sleep 900 key 1 sleep 500
echo "overlay_only=$(grep -c 'widget [0-9]* overlayOnlyWidgets true' "$log")" >>"$r"
# ...so a right-click where it was opens the Table pie; Esc closes it.
"$TT_FAKE" move "$wx" "$wy" sleep 400 click right sleep 600 key 1 sleep 500
echo "pie_where_widget_was=$(grep 'pie open at' "$log" | tail -n 1 | sed 's/.*pie open at [0-9,]*:\([a-z-]*\)@.*/\1/')" >>"$r"

# The right button held on bare wallpaper (away from the widget, which
# Plasma places in the middle; rule 1.10 under the pie navigation rule): the
# press opens the Table pie at the pointer; moved onto Widgets (12 o'clock)
# it only aims; let go there, the Widgets category opens as a new pie, and a
# click on Manage widgets (120°) chooses it. Manage widgets opens the
# overlay, which lifts the widget (overlay-only ones too).
held_before=$(grep -c 'Table pie opened held' "$log")
subs_before=$(grep -c 'submenu Widgets open at' "$log")
"$TT_FAKE" move 320 600 sleep 400 down right sleep 600 $(aim 320 600 0) sleep 300 up right sleep 900
if [ "$(grep -c 'submenu Widgets open at' "$log")" -gt "$subs_before" ]; then
    sub=$(grep 'submenu Widgets open at' "$log" | tail -n 1 | sed 's/.*open at //')
    at=${sub%%:*}; sx=${at%,*}; sy=${at#*,}
    a2=$(echo "${sub#*:}" | tr ',' '\n' | sed -n 's/^manage@//p')
    "$TT_FAKE" move "$sx" "$sy" sleep 200 $(flick "$sx" "$sy" "${a2:-120}") sleep 200 click left sleep 1200
fi
echo "stroke=$(( $(grep -c 'Table pie opened held' "$log") - held_before )) $(grep -c 'chose widgets/manage table.overlay.toggle' "$log")" >>"$r"
echo "pie=$(grep 'Table pie open at' "$log" | tail -n 1 | sed 's/.*open at //')" >>"$r"
echo "category=$(grep 'submenu Widgets open at' "$log" | tail -n 1 | sed 's/.*open at //')" >>"$r"
echo "chosen=$(grep -c 'chose widgets/manage table.overlay.toggle' "$log")" >>"$r"
echo "overlay_shown=$(grep 'widget overlay shown' "$log" | tail -n 1 | sed 's/.*shown//')" >>"$r"
echo "blur=$(grep -c 'overlay blur behind requested' "$log") $(grep 'overlay blur behind requested' "$log" | tail -n 1 | sed 's/.*KWin blur //')" >>"$r"
# In the overlay the widget has its pie too; Esc closes the pie, then Esc
# puts everything back.
before=$(grep -c 'widget pie open at' "$log")
"$TT_FAKE" move "$wx" "$wy" sleep 400 click right sleep 700 key 1 sleep 600
echo "widget_pie_in_overlay=$(( $(grep -c 'widget pie open at' "$log") - before ))" >>"$r"
"$TT_FAKE" sleep 300 key 1 sleep 800
echo "overlay_hidden_esc=$(grep -c 'widget overlay hidden' "$log")" >>"$r"

# Again, as clicks (Widgets, then Manage widgets), and this time a click on
# empty space puts everything back (rule 5.2).
"$TT_FAKE" move 320 600 sleep 400 click right sleep 600 $(flick 320 600 0) sleep 200 click left sleep 900 \
    $(flick 320 340 120) sleep 200 click left sleep 1200
echo "overlay_shown_again=$(grep -c 'widget overlay shown' "$log")" >>"$r"
"$TT_FAKE" move 1100 120 sleep 300 click left sleep 800
echo "overlay_hidden_click=$(grep -c 'widget overlay hidden' "$log")" >>"$r"
echo "widget_after=$(script 'print(desktops()[0].widgets("org.ticktock.test.storewidget").length)')" >>"$r"

echo "config=$(script 'var d = desktops()[0]; d.currentConfigGroup = ["General"]; print("locked=" + d.readConfig("lockedWidgets") + " overlayOnly=" + d.readConfig("overlayOnlyWidgets"))')" >>"$r"

# The widget back on the Table: Overlay only off again (the Table's settings).
script 'var d = desktops()[0]; d.currentConfigGroup = ["General"]; d.writeConfig("overlayOnlyWidgets", []); d.reloadConfig()' >/dev/null
sleep 1
# Resize (1:30 on the widget pie) turns on Plasma's own edit state for the
# widget (open point 10). Lock in place is off again first (it dims Resize).
# Dragged by its body, the widget moves (Plasma snaps it to its 16 px grid);
# dragged back, it returns; a left click on bare wallpaper ends the edit
# state, and a right-click on the widget opens its pie again.
script 'var d = desktops()[0]; d.currentConfigGroup = ["General"]; d.writeConfig("lockedWidgets", []); d.reloadConfig()' >/dev/null
sleep 1
center() {
    script 'var g = desktops()[0].widgets("org.ticktock.test.storewidget")[0].geometry; print(Math.round(g.x + g.width / 2) + " " + Math.round(g.y + g.height / 2))'
}
drag() { # X Y DX DY: the left button pressed at (X, Y), moved by (DX, DY) in steps
    p="move $1 $2 sleep 300 down left sleep 300"
    for i in 1 2 3 4 5 6 7 8; do
        p="$p move $(( $1 + $3 * i / 8 )) $(( $2 + $4 * i / 8 )) sleep 50"
    done
    echo "$p sleep 300 up left sleep 800"
}
"$TT_FAKE" move "$wx" "$wy" sleep 400 click right sleep 600 $(flick "$wx" "$wy" 45) sleep 200 click left sleep 900
echo "resize_chosen=$(grep -c 'chose resize widget.resize' "$log")" >>"$r"
"$TT_FAKE" $(drag "$wx" "$wy" 160 96)
moved=$(center)
"$TT_FAKE" $(drag $((wx + 160)) $((wy + 96)) -160 -96)
back=$(center)
echo "widget_move=$(echo "$wx $wy $moved $back" | awk '{ dx = $3 - $1; dy = $4 - $2; bx = $5 - $1; by = $6 - $2
    printf "%s %s", (dx >= 136 && dx <= 184 && dy >= 72 && dy <= 120) ? "moved" : "stayed(" dx "," dy ")",
        (bx >= -16 && bx <= 16 && by >= -16 && by <= 16) ? "back" : "off(" bx "," by ")" }')" >>"$r"
"$TT_FAKE" move 320 600 sleep 300 click left sleep 600
before=$(grep -c 'widget pie open at' "$log")
"$TT_FAKE" move "$wx" "$wy" sleep 400 click right sleep 700 key 1 sleep 500
echo "widget_pie_after_resize=$(( $(grep -c 'widget pie open at' "$log") - before ))" >>"$r"

# The remembered zoom (tick-tock-pie-engine docs/zoom.md), an accessibility
# setting: each pie has its own key, "table" and "widget", and opens at the
# zoom stored under it. (Zooming and saving are the engine's, tested there.)
# An engine from before the remembered zoom (tick-tock-pie-engine#10) has no
# keys: every pie opens at 1 and the log says "key -"; that passes too, until
# the shell's pins move past it.
printf '[Pie][Zoom]\ntable=1.5\nwidget=0.8\n' >"$XDG_CONFIG_HOME/ticktockrc"
"$TT_FAKE" move 320 600 sleep 400 click right sleep 700 key 1 sleep 500
echo "zoom_table=$(grep 'Table pie zoom' "$log" | tail -n 1 | sed 's/.*pie zoom //')" >>"$r"
"$TT_FAKE" move "$wx" "$wy" sleep 400 click right sleep 700 key 1 sleep 500
echo "zoom_widget=$(grep 'widget pie zoom' "$log" | tail -n 1 | sed 's/.*pie zoom //')" >>"$r"
rm -f "$XDG_CONFIG_HOME/ticktockrc"

# A layout stored by System Settings ([Layouts]) applies to the next pie.
printf '[Layouts]\ntable=item:settings,item:wallpaper,empty,item:paste\n' >"$XDG_CONFIG_HOME/ticktockrc"
"$TT_FAKE" move 320 600 sleep 400 click right sleep 700 key 1 sleep 500
echo "layout_pie=$(grep 'Table pie open at' "$log" | tail -n 1 | sed 's/.*open at [0-9,]*://; s/@[0-9]*//g')" >>"$r"
rm -f "$XDG_CONFIG_HOME/ticktockrc"

# Remove is pulled past the rim (rule 2.14): a click on it only aims it and
# the widget stays; pressed on the slice and pulled straight out past the
# rim to the notch (pie radius 150 px plus 72 px), let go there, it runs.
"$TT_FAKE" move "$wx" "$wy" sleep 400 click right sleep 600 move "$wx" $((wy + 100)) sleep 200 click left sleep 700 key 1 sleep 600
echo "remove_click=$(script 'print(desktops()[0].widgets("org.ticktock.test.storewidget").length)') $(grep 'pie open at' "$log" | tail -n 1 | sed 's/.*tick-tock-table: \([a-zA-Z]*\) pie open.*/\1/')" >>"$r"
"$TT_FAKE" move "$wx" "$wy" sleep 400 click right sleep 600 move "$wx" $((wy + 100)) sleep 200 down left sleep 150 \
    move "$wx" $((wy + 140)) sleep 60 move "$wx" $((wy + 180)) sleep 60 move "$wx" $((wy + 220)) sleep 60 move "$wx" $((wy + 245)) sleep 400 \
    up left sleep 1500
echo "remove_pull=$(script 'print(desktops()[0].widgets("org.ticktock.test.storewidget").length)')" >>"$r"
echo "remove_chosen=$(grep -c 'chose remove widget.remove' "$log")" >>"$r"

# The Table pie's Widgets ▸ Remove ▸ lists the Table's widgets (maintainer
# decision, 2026-11-30); each is pulled past the rim, as on the widget pie.
# A widget added by script, then removed from the Table pie: Widgets (a
# click), Remove (a click), then its slice pulled out to the notch.
script 'desktops()[0].addWidget("org.ticktock.test.storewidget")' >/dev/null
sleep 2
echo "added=$(script 'print(desktops()[0].widgets("org.ticktock.test.storewidget").length)')" >>"$r"
along() { # X Y ANGLE DISTANCE: the point DISTANCE out from (X, Y) along ANGLE
    awk -v x="$1" -v y="$2" -v a="$3" -v d="$4" 'BEGIN { r = a * 3.14159265 / 180; printf "%d %d", x + d * sin(r), y - d * cos(r) }'
}
"$TT_FAKE" move 640 600 sleep 400 click right sleep 600 $(flick 640 600 0) sleep 200 click left sleep 900
sub=$(grep 'submenu Widgets open at' "$log" | tail -n 1 | sed 's/.*open at //')
at=${sub%%:*}; sx=${at%,*}; sy=${at#*,}
a=$(echo "${sub#*:}" | tr ',' '\n' | sed -n 's/^remove@//p')
"$TT_FAKE" move "$sx" "$sy" sleep 200 $(flick "$sx" "$sy" "${a:-240}") sleep 200 click left sleep 900
sub=$(grep 'submenu Remove open at' "$log" | tail -n 1 | sed 's/.*open at //')
echo "remove_menu=$(echo "${sub#*:}" | sed 's/@[0-9]*//g; s/widget:[0-9]*/widget/g')" >>"$r"
at=${sub%%:*}; sx=${at%,*}; sy=${at#*,}
a=$(echo "${sub#*:}" | tr ',' '\n' | head -n 1 | sed 's/.*@//')
"$TT_FAKE" move $(along "$sx" "$sy" "${a:-0}" 100) sleep 200 down left sleep 150 \
    move $(along "$sx" "$sy" "${a:-0}" 140) sleep 60 move $(along "$sx" "$sy" "${a:-0}" 180) sleep 60 \
    move $(along "$sx" "$sy" "${a:-0}" 220) sleep 60 move $(along "$sx" "$sy" "${a:-0}" 245) sleep 400 up left sleep 1500
echo "table_remove=$(script 'print(desktops()[0].widgets("org.ticktock.test.storewidget").length)') $(grep -c 'removing widget' "$log")" >>"$r"

# Two widgets removed in a row, each from its own widget pie (the maintainer
# on the Dell, 2026-12-10: after one removal, Remove on the next widget did
# nothing). The second sits against the bottom edge, as the maintainer's
# sticky note did on a 768 px screen: its pie's Remove points down, with less
# room below than the pull past the rim needs. Each Remove pulled past the
# rim along the slice's logged angle.
pullremove() { # X Y: the widget pie on the widget at (X, Y), Remove pulled out
    n=$(grep -c 'widget pie open at' "$log")
    "$TT_FAKE" move "$1" "$2" sleep 400 click right sleep 300
    for i in $(seq 1 25); do [ "$(grep -c 'widget pie open at' "$log")" -gt "$n" ] && break; sleep 0.2; done
    sleep 0.5
    line=$(grep 'widget pie open at' "$log" | tail -n 1 | sed 's/.*open at //; s/ hub .*//')
    at=${line%%:*}; px=${at%,*}; py=${at#*,}
    a=$(echo "${line#*:}" | tr ',' '\n' | sed -n 's/^remove@//p')
    "$TT_FAKE" move $(along "$px" "$py" "${a:-180}" 100) sleep 200 down left sleep 150 \
        move $(along "$px" "$py" "${a:-180}" 140) sleep 60 move $(along "$px" "$py" "${a:-180}" 180) sleep 60 \
        move $(along "$px" "$py" "${a:-180}" 220) sleep 60 move $(along "$px" "$py" "${a:-180}" 245) sleep 400 up left sleep 1500
}
script 'var d = desktops()[0]; d.addWidget("org.ticktock.test.storewidget", 160, 160, 192, 192); d.addWidget("org.ticktock.test.storewidget", 880, 608, 192, 192)' >/dev/null
sleep 2
two=$(script 'var ws = desktops()[0].widgets("org.ticktock.test.storewidget"); var s = ""; for (var i = 0; i < ws.length; ++i) { var g = ws[i].geometry; s += Math.round(g.x + g.width / 2) + "," + Math.round(g.y + g.height / 2) + " "; } print(s)')
echo "two_added=$two" >>"$r"
chosen=$(grep -c 'chose remove widget.remove' "$log")
for at in $two; do
    pullremove "${at%,*}" "${at#*,}"
done
echo "two_removed=$(script 'print(desktops()[0].widgets("org.ticktock.test.storewidget").length)') $(( $(grep -c 'chose remove widget.remove' "$log") - chosen ))" >>"$r"

# The screen's top-left pixel: Qt takes a context-menu event at (0, 0) for a
# keyboard one and crashed plasmashell there (2026-11-30; tick-tock-pie-engine's
# ContextMenuGuard, installed when the Table imports the engine).
# Pressed there, the Table pie opens in its corner and plasmashell lives on;
# Esc closes it. This press is accepted by the input surface, so Qt sends no
# context-menu event and this step does not reproduce the crash by itself
# (checked by an A/B run); the engine's context-menu-guard test does.
"$TT_FAKE" move 0 0 sleep 400 click right sleep 700 key 1 sleep 500
echo "corner=$(kill -0 $pid 2>/dev/null && echo alive || echo dead) $(grep 'Table pie open at' "$log" | tail -n 1 | sed 's/.*open at \([0-9]*,[0-9]*\):.*/\1/')" >>"$r"

# Menu on the focused Table (rules 1.8, 2.18): a key brings no position, so
# the pie opens at the centre of the Table's free area, not at 0,0. First
# no pie may be open (the corner step's can still be): Esc until closed.
for i in 1 2 3; do
    o=$(grep -n 'pie open at' "$log" | tail -n 1 | cut -d: -f1); c=$(grep -n 'pie closed, reason' "$log" | tail -n 1 | cut -d: -f1)
    [ "${c:-0}" -gt "${o:-0}" ] && break
    "$TT_FAKE" key 1 sleep 600
done
"$TT_FAKE" move 1180 700 sleep 300 click left sleep 400 key 127 sleep 900
echo "menu_key=$(grep 'Table pie open at' "$log" | tail -n 1 | sed 's/.*open at \([0-9]*,[0-9]*\):.*/\1/')" >>"$r"
"$TT_FAKE" key 1 sleep 500

# Tab from the focused Table reaches the widget, and Menu opens its widget
# pie at its centre (audit P-06). A widget of its own (the earlier ones are
# removed by now), and only the lines this step logs.
script 'desktops()[0].addWidget("org.ticktock.test.storewidget", 880, 160, 192, 96)' >/dev/null
sleep 2
nf=$(grep -c 'keyboard focus on widget' "$log"); np=$(grep -c 'widget pie open at' "$log")
"$TT_FAKE" move 1180 700 sleep 300 click left sleep 400 key 15 sleep 400 key 127 sleep 900
focused=$(grep 'keyboard focus on widget' "$log" | tail -n +$((nf + 1)) | tail -n 1 | sed 's/.* at //')
opened=$(grep 'widget pie open at' "$log" | tail -n +$((np + 1)) | tail -n 1 | sed 's/.*open at \([0-9]*,[0-9]*\).*/\1/')
echo "tab_widget=${focused:-none} ${opened:-none}" >>"$r"
"$TT_FAKE" key 1 sleep 600
script 'var ws = desktops()[0].widgets("org.ticktock.test.storewidget"); for (var i = 0; i < ws.length; ++i) { ws[i].remove(); }' >/dev/null
sleep 1
"$TT_FAKE" key 1 sleep 500

# Another process's pie is open (it owns org.ticktock.ActivePie, as the
# engine does): a right press that falls through to the Table closes that
# pie and opens no Table pie (live walk LW-13). The next one opens it.
if [ -n "$TT_HOLDER" ]; then
    # Its stdout only: Qt's warnings (a non-UTF-8 locale on Ubuntu CI) go
    # to stderr, apart from the lines the check reads.
    "$TT_HOLDER" org.ticktock.ActivePie >"$h/holder.log" 2>"$h/holder.err" &
    hp=$!
    for i in $(seq 1 25); do grep -q owned "$h/holder.log" && break; sleep 0.2; done
    sleep 0.5
    n=$(grep -c 'Table pie open at' "$log")
    "$TT_FAKE" move 1180 700 sleep 300 click right sleep 1000
    echo "fallthrough=opened=$(( $(grep -c 'Table pie open at' "$log") - n )) $(tr '\n' ' ' <"$h/holder.log")" >>"$r"
    kill $hp 2>/dev/null; wait $hp 2>/dev/null
    n=$(grep -c 'Table pie open at' "$log")
    "$TT_FAKE" move 1180 700 sleep 300 click right sleep 900
    echo "after_fallthrough=$(( $(grep -c 'Table pie open at' "$log") - n ))" >>"$r"
    "$TT_FAKE" key 1 sleep 500
else
    echo "fallthrough=skipped" >>"$r"
fi

# Touch (the input matrix's touch-screen row): a press and hold on bare
# wallpaper opens the Table pie (audit I-02: the layout took every touch).
# First no pie may be open (the corner step's can still be): Esc until closed.
for i in 1 2 3; do
    o=$(grep -n 'pie open at' "$log" | tail -n 1 | cut -d: -f1); c=$(grep -n 'pie closed, reason' "$log" | tail -n 1 | cut -d: -f1)
    [ "${c:-0}" -gt "${o:-0}" ] && break
    "$TT_FAKE" key 1 sleep 600
done
n=$(grep -c 'Table pie open at' "$log")
"$TT_FAKE" sleep 150 touch-down 0 320 600 touch-frame sleep 900 touch-up 0 touch-frame sleep 900
echo "touch_hold=$(( $(grep -c 'Table pie open at' "$log") - n ))" >>"$r"
"$TT_FAKE" key 1 sleep 500

# Edit widgets, slot 2 (maintainer decision, 2026-12-08): Plasma's edit
# mode, where widgets are moved and changed. Turned off again after.
for i in 1 2 3; do
    o=$(grep -n 'pie open at' "$log" | tail -n 1 | cut -d: -f1); c=$(grep -n 'pie closed, reason' "$log" | tail -n 1 | cut -d: -f1)
    [ "${c:-0}" -gt "${o:-0}" ] && break
    "$TT_FAKE" key 1 sleep 600
done
"$TT_FAKE" move 320 600 sleep 300 click right sleep 900
line=$(grep 'Table pie open at' "$log" | tail -n 1 | sed 's/.*open at //; s/ hub .*//')
a=$(echo "${line#*:}" | tr ',' '\n' | sed -n 's/^edit-widgets@//p')
"$TT_FAKE" move 320 600 sleep 100 $(flick 320 600 "${a:-45}") sleep 200 click left sleep 1500
em() { dbus-send --session --print-reply=literal --dest=org.kde.plasmashell /PlasmaShell org.freedesktop.DBus.Properties.Get string:org.kde.PlasmaShell string:editMode 2>/dev/null | awk '{print $NF}'; }
echo "edit_widgets=$(grep -c "Plasma's edit mode on" "$log") $(em)" >>"$r"
dbus-send --session --print-reply --dest=org.kde.plasmashell /PlasmaShell org.freedesktop.DBus.Properties.Set string:org.kde.PlasmaShell string:editMode variant:boolean:false >/dev/null 2>&1
sleep 1

# The theme's ambiance (rule 1.18): on by default, Ember's room tone at its
# own volume (1: Ember sets its loudness in the file, -42 LUFS), played by one Table. (Nothing here is
# fullscreen, in Do not disturb or playing; the core test covers those.)
# The level lines only, then the players themselves: exactly one in the
# session, and none that cannot play.
lv='tick-tock-table: ambiance (playing|no sound|sound off|fullscreen|do not disturb|volume 0|media playing) '
echo "ambiance=$(grep -E "$lv" "$log" | tail -n 1 | sed 's/.*ambiance //')" >>"$r"
echo "ambiance_log=$(grep -E "$lv" "$log" | sed 's/.*ambiance //' | tr '\n' '|')" >>"$r"
echo "ambiance_players=$(( $(grep -c 'ambiance player created' "$log") - $(grep -c 'ambiance player destroyed' "$log") )) $(grep -c 'ambiance cannot play' "$log")" >>"$r"

# A theme change (Petal, whose ambiance is the breeze): the old sound fades
# out before the new one starts, so the new one starts from silence
# (decision 39, audit T-04). Skipped where Petal is not installed.
kwriteconfig6 --file ticktockrc --group Theme --key Name petal --notify
for i in $(seq 1 40); do grep -q 'ambiance player source breeze' "$log" && break; sleep 0.2; done
if grep -q 'ambiance player source breeze' "$log"; then
    echo "theme_change=$(grep 'ambiance player source breeze' "$log" | tail -n 1 | sed 's/.*source //')" >>"$r"
else
    echo "theme_change=skipped: Petal is not installed" >>"$r"
fi
kwriteconfig6 --file ticktockrc --group Theme --key Name --delete --notify

# The Look and Sound page's settings reach the ambiance (audit T-01, themes
# TH-03): Theme sounds off silences it; Ambiance volume scales it (Ember's
# level is 1, so half is 0.5).
lvl() { grep -E 'tick-tock-table: ambiance (playing|no sound|sound off|fullscreen|do not disturb|volume 0|media playing) ' "$log" | tail -n 1 | sed 's/.*ambiance //; s/ [^ ]*$//'; }
kwriteconfig6 --file ticktockrc --group Sound --key ThemeSounds none --notify
for i in $(seq 1 25); do [ "$(lvl)" = "sound off 0" ] && break; sleep 0.2; done
echo "sound_off=$(lvl)" >>"$r"
kwriteconfig6 --file ticktockrc --group Sound --key ThemeSounds --delete --notify
for i in $(seq 1 25); do [ "$(lvl)" = "playing 1" ] && break; sleep 0.2; done
sleep 1
kwriteconfig6 --file ticktockrc --group Sound --key AmbianceVolume 0.5 --notify
for i in $(seq 1 25); do [ "$(lvl)" = "playing 0.5" ] && break; sleep 0.2; done
# One Dell run in two lost this change notification inside plasmashell
# (ThemeSettings follows it alone); written once more, and the miss noted.
renotified=""
if [ "$(lvl)" != "playing 0.5" ]; then
    renotified=" (renotified)"
    kwriteconfig6 --file ticktockrc --group Sound --key AmbianceVolume 0.5 --notify
    for i in $(seq 1 25); do [ "$(lvl)" = "playing 0.5" ] && break; sleep 0.2; done
fi
echo "ambiance_half=$(lvl)$renotified" >>"$r"
kwriteconfig6 --file ticktockrc --group Sound --key AmbianceVolume --delete --notify
# The All sounds master scales it too (maintainer decision, 2026-12-08):
# Ember at 1 times 0.5 is 0.5. First the full level again.
for i in $(seq 1 50); do [ "$(lvl)" = "playing 1" ] && break; sleep 0.2; done
sleep 1
kwriteconfig6 --file ticktockrc --group Sound --key AllSounds 0.5 --notify
for i in $(seq 1 50); do [ "$(lvl)" = "playing 0.5" ] && break; sleep 0.2; done
echo "all_sounds_half=$(lvl)" >>"$r"
kwriteconfig6 --file ticktockrc --group Sound --key AllSounds --delete --notify
# The Pies theme source to Plasma's and back (live walk LW-58: the room tone
# then stayed silent until Do not disturb was toggled): it plays again.
kwriteconfig6 --file ticktockrc --group Theme --key Source plasma --notify
sleep 3
kwriteconfig6 --file ticktockrc --group Theme --key Source --delete --notify
sleep 4
echo "source_round_trip=$(grep 'ambiance player state' "$log" | tail -n 1 | sed 's/.*state //')" >>"$r"

# Moving a widget (maintainer decision, 2026-12-10): press and hold on it,
# then drag; letting go drops it, and the place is saved. A short click still
# reaches the widget, and a drag with no hold first is the widget's own (it
# stays put). The hold is the input matrix's touch-screen one (500 ms).
for i in 1 2 3; do
    o=$(grep -n 'pie open at' "$log" | tail -n 1 | cut -d: -f1); c=$(grep -n 'pie closed, reason' "$log" | tail -n 1 | cut -d: -f1)
    [ "${c:-0}" -gt "${o:-0}" ] && break
    "$TT_FAKE" key 1 sleep 600
done
script 'desktops()[0].addWidget("org.ticktock.test.storewidget", 320, 320, 192, 96)' >/dev/null
sleep 2
mid=$(script 'var ws = desktops()[0].widgets("org.ticktock.test.storewidget"); print(ws.length ? ws[ws.length - 1].id : -1)' | tr -d ' ')
geo() { # the moved widget's top-left, as "x y"
    script "var ws = desktops()[0].widgets(); for (var i = 0; i < ws.length; ++i) { if (ws[i].id == $mid) { var g = ws[i].geometry; print(Math.round(g.x) + ' ' + Math.round(g.y)); } }" | sed 's/^ *//; s/ *$//'
}
mid_center() { # its centre, as "x y"
    script "var ws = desktops()[0].widgets(); for (var i = 0; i < ws.length; ++i) { if (ws[i].id == $mid) { var g = ws[i].geometry; print(Math.round(g.x + g.width / 2) + ' ' + Math.round(g.y + g.height / 2)); } }" | sed 's/^ *//; s/ *$//'
}
steps() { # X Y DX DY: eight pointer moves from (X, Y) by (DX, DY)
    p=""
    for i in 1 2 3 4 5 6 7 8; do p="$p move $(( $1 + $3 * i / 8 )) $(( $2 + $4 * i / 8 )) sleep 50"; done
    echo "$p"
}
tsteps() { # X Y DX DY: eight moves of touch point 0
    p=""
    for i in 1 2 3 4 5 6 7 8; do p="$p touch-move 0 $(( $1 + $3 * i / 8 )) $(( $2 + $4 * i / 8 )) touch-frame sleep 50"; done
    echo "$p"
}
moved_by() { # "X0 Y0" "X1 Y1" DX DY: "moved" when the widget moved by about (DX, DY) (the layout snaps to 16 px), else "stayed" or where
    echo "$1 $2 $3 $4" | awk '{ dx = $3 - $1; dy = $4 - $2; if (dx == 0 && dy == 0) { print "stayed"; exit }
        print (dx >= $5 - 24 && dx <= $5 + 24 && dy >= $6 - 24 && dy <= $6 + 24) ? "moved" : "off(" dx "," dy ")" }'
}
g0=$(geo); set -- $(mid_center); cx=$1; cy=$2
clicks=$(grep -c 'tick-tock-test-widget: clicked' "$log")
"$TT_FAKE" move "$cx" "$cy" sleep 300 click left sleep 800
echo "move_click=$(( $(grep -c 'tick-tock-test-widget: clicked' "$log") - clicks )) $(moved_by "$g0" "$(geo)" 0 0)" >>"$r"
"$TT_FAKE" move "$cx" "$cy" sleep 300 down left sleep 100 $(steps "$cx" "$cy" 240 160) sleep 300 up left sleep 1200
echo "move_no_hold=$(moved_by "$g0" "$(geo)" 240 160)" >>"$r"
"$TT_FAKE" move "$cx" "$cy" sleep 300 down left sleep 900 $(steps "$cx" "$cy" 240 160) sleep 300 up left sleep 1500
g1=$(geo)
echo "move_hold=$(moved_by "$g0" "$g1" 240 160) $(grep -c 'tick-tock-table: widget [0-9]* placed at' "$log")" >>"$r"
# The lift: shown once the hold is reached (not before), and gone after the
# drop, in this order: held, lifted, placed, set down.
lift_order() { # the lines of the last hold, as "held lifted placed set-down", with the hold's time
    grep -E "tick-tock-table: widget $mid (held after|lifted|placed at|set down)" "$log" | tail -n 4 \
        | sed -E 's/.*widget [0-9]+ held after ([0-9]+) ms.*/held(\1)/; s/.*lifted, scale ([0-9.]+) shadow true.*/lifted(\1)/;
                  s/.*placed at.*/placed/; s/.*set down, scale.*/set-down/' | tr '\n' ' ' | sed 's/ $//'
}
echo "lift_mouse=$(lift_order)" >>"$r"
set -- $(mid_center); cx=$1; cy=$2
# With reduced motion ([Animation] AllEffects off), the lift is the shadow
# alone: no scale. The pie engine's AnimationSpeed follows the change
# notification alone, and kwriteconfig6 --notify can lose it (Dell, PR #119),
# so it is sent by hand, and the step waits until the Table has heard it.
alleffects() { # [value]: written, or deleted with none
    n=$(grep -c 'ticktockrc notified: Animation AllEffects' "$log")
    if [ -n "$1" ]; then
        kwriteconfig6 --file ticktockrc --group Animation --key AllEffects "$1"
    else
        kwriteconfig6 --file ticktockrc --group Animation --key AllEffects --delete
    fi
    gdbus emit --session --object-path /ticktockrc --signal org.kde.kconfig.notify.ConfigChanged "{'Animation': [b'AllEffects']}" >/dev/null
    for i in $(seq 1 50); do [ "$(grep -c 'ticktockrc notified: Animation AllEffects' "$log")" -gt "$n" ] && break; sleep 0.2; done
    sleep 0.5
}
alleffects off
"$TT_FAKE" sleep 150 touch-down 0 "$cx" "$cy" touch-frame sleep 900 $(tsteps "$cx" "$cy" -160 96) sleep 300 touch-up 0 touch-frame sleep 1500
g2=$(geo)
echo "move_touch=$(moved_by "$g1" "$g2" -160 96)" >>"$r"
echo "lift_reduced=$(lift_order)" >>"$r"
alleffects
# The place is kept: plasmashell started again puts the widget there.
sleep 2
kill $pid 2>/dev/null
wait $pid 2>/dev/null
log="$h/plasmashell.restart.log"
QML_IMPORT_PATH="$TT_QMLPATH" TICKTOCK_INPUT_MATRIX="$TT_MATRIX" QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="js.debug=true;org.ticktock.table.info=true;qml.debug=true" \
    plasmashell --no-respawn -p org.ticktock.desktop >"$log" 2>&1 &
pid=$!
waitlog "widget overlay ready" 40
sleep 4
echo "move_restart=$(moved_by "$g2" "$(geo)" 0 0)" >>"$r"

kill $pid 2>/dev/null
wait $pid 2>/dev/null
exit 0
SESSION
chmod +x "$home/session.sh"

TT_HOME="$home" TT_QMLPATH="$QMLPATH" TT_MATRIX="$MATRIX" TT_FAKE="$FAKE" TT_WIDGET="$WIDGET" TT_HOLDER="$HOLDER" \
XDG_CONFIG_HOME="$home/config" XDG_DATA_HOME="$home/data" XDG_CACHE_HOME="$home/cache" XDG_STATE_HOME="$home/state" \
XDG_RUNTIME_DIR="$home/runtime" XDG_DATA_DIRS="$home/share:$STAGE:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" \
KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 LIBGL_ALWAYS_SOFTWARE=1 \
    timeout 200 dbus-run-session -- kwin_wayland --virtual --width 1280 --height 800 --no-lockscreen \
    --exit-with-session "$home/session.sh" >"$home/kwin.log" 2>&1

echo "--- result"; cat "$home/result" 2>/dev/null
ok=1
check() { grep -Eq "$1" "$home/result" 2>/dev/null || { echo "FAIL: $2"; ok=0; }; }
check '^widget_installed=0$' "kpackagetool6 could not install the test widget"
check '^layout=.*panels=0 desktops=[1-9]' "the shell package did not load with no panels"
check '^table=.*type=org.ticktock.table widgets=1 overlays=1' "the desktop is not an empty Table holding its overlay"
check '^shortcut= ?Meta\+Space' "layout.js did not give the overlay Meta+Space"
check '^widget_running=[1-9]' "the third-party widget did not run on the Table"
check '^widget_took_left=1$' "a left click did not reach the widget"
check '^own_actions=action:ping$' "the widget pie's Widget actions did not list the widget's own action by its key"
check '^pinged=1$' "choosing the widget's own action did not run it"
check '^widget_stroke=1 2$' "the held right press on the widget (aim Widget actions, release, click Ping) did not run Ping"
check '^shifted_action=1 0$' "with the widget's actions changed while its pie was open, the pie ran the action now in Ping's old place (P-04)"
check '^refused=0$' "a pie was refused (the widget's separator or action with no text must be left out)"
check '^widget_took_right=0$' "the widget kept a right-click for itself (the pie must win)"
check '^widget_pie=[0-9]+,[0-9]+:configure@(0|360),resize@45,lock@90,other-screen@135,remove@180,add-widget@225,widget-actions@270,overlay-only@315 hub Tick-Tock Test Widget$' "a right-click on the widget did not open its widget pie"
check '^locked=1$' "Lock in place did not flip on"
check '^open_after_flip=0$' "the widget pie closed when Lock in place was clicked"
check '^overlay_only=1$' "Overlay only did not flip on"
check '^pie_where_widget_was=widgets$' "an overlay-only widget stayed on the Table"
check '^widget_pie_in_overlay=1$' "the widget pie did not open in the overlay"
check '^config=.*locked= ?[0-9]+.*overlayOnly= ?[0-9]+' "the flips were not saved in the Table's settings"
check '^pie=320,600:widgets@(0|360),edit-widgets@45,paste@90,new@135,screens@180,desktops@225,settings@270,wallpaper@315 hub The Table$' "the Table pie did not open at the pointer with its eight slices in order"
check '^stroke=1 1$' "the held right press on the Table (aim Widgets, release, click Manage widgets) did not choose Manage widgets"
check '^category=[0-9]+,[0-9]+:add-widget@(0|360),manage@120,remove@240$' "the Widgets category did not open with Add widget… in line, Manage widgets and Remove (nothing facing back)"
check '^chosen=1$' "the stroke to Manage widgets did not choose it"
check '^overlay_shown=.*lifting 1 widget' "the overlay did not open with the widget lifted into it"
check '^blur=[1-9][0-9]* (available|not available)$' "the overlay did not ask KWin to blur the windows behind it"
check '^overlay_hidden_esc=1$' "Esc did not close the overlay"
check '^overlay_shown_again=2$' "the overlay did not open a second time"
check '^overlay_hidden_click=2$' "a click on empty space did not close the overlay"
check '^widget_after= ?1' "the widget did not survive the overlay"
check '^widget_mode=0$' "the widget pie did not open in the mouse row's mode (a node chain)"
check '^resize_chosen=1$' "Resize on the widget pie was not chosen"
check '^widget_move=moved back$' "the widget in its Resize edit state did not move with a drag of its body, or did not move back"
check '^widget_pie_after_resize=1$' "a click on bare wallpaper did not end the widget's edit state (no widget pie on a right-click after it)"
check '^resize_dim=(dimmed true)?$' "Lock in place flipped on did not dim Resize in the open widget pie"
check '^widget_pie_esc=1 1$' "Esc did not reach the widget pie, or did not close it"
check '^remove_click= ?1 widget$' "a click on Remove removed the widget, or no widget pie opened (it must be pulled past the rim)"
check '^remove_pull= ?0' "pulling Remove past the rim did not remove the widget"
check '^remove_chosen=1$' "Remove did not run exactly once"
check '^added= ?1$' "the second test widget was not added"
check '^remove_menu=widget$' "Widgets ▸ Remove did not list the Table's one widget"
check '^table_remove= ?0 1$' "Widgets ▸ Remove did not remove the widget pulled past the rim"
check '^layout_pie=settings,wallpaper,gap-1,paste( hub|$)' "a stored [Layouts] table did not arrange the Table pie"
check '^zoom_table=(1.5 key table|1 key -)$' "the Table pie did not open at the zoom stored under its key, table"
check '^zoom_widget=(0.8 key widget|1 key -)$' "the widget pie did not open at the zoom stored under its key, widget"
check '^sound_off=sound off 0$' "Theme sounds off in the Look and Sound settings did not silence the ambiance (T-01)"
check '^all_sounds_half=playing 0.5$' "the All sounds master at 0.5 did not halve the ambiance (needs ThemeSettings.allSounds, themes#116)"
check '^ambiance_half=playing 0.5( \(renotified\))?$' "Ambiance volume at 0.5 did not halve the ambiance (T-01; needs ThemeSettings.ambianceVolume)"
check '^menu_key=640,400$' "Menu on the Table did not open the pie at the centre of the Table (rule 2.18)"
check '^tab_widget=([0-9]+,[0-9]+) \1$' "Tab did not reach a widget, or Menu did not open its pie at its centre (P-06)"
check '^(fallthrough=skipped|fallthrough=opened=0 owned lost $)' "a press while another process's pie was open opened a Table pie, or did not close that pie"
check '^(after_fallthrough=1|fallthrough=skipped)' "after another pie closed, a right press did not open the Table pie"
check '^source_round_trip=1$' "the ambiance was not playing after the theme source went to Plasma's and back (LW-58)"
check '^touch_hold=1$' "a touch press and hold on bare wallpaper did not open the Table pie (I-02)"
check '^theme_change=(skipped.*|breeze-through-leaves.wav from heard 0)$' "a theme change did not fade the old ambiance out before starting the new one (T-04)"
check '^two_removed= ?0 2$' "after one widget was removed from its widget pie, Remove on the next widget's pie did not remove it"
check '^move_click=1 stayed$' "a short left click on a widget did not reach it, or moved it"
check '^move_no_hold=stayed$' "a drag with no press and hold first moved the widget (it is the widget's own)"
check '^move_hold=moved [1-9]' "a press and hold, then a drag, did not move the widget"
check '^move_touch=moved$' "a touch press and hold, then a drag, did not move the widget"
check '^lift_mouse=held\((4[5-9][0-9]|[5-9][0-9][0-9])\) lifted\(1.04\) placed set-down$' "the widget was not lifted (scaled, with a shadow) at the hold time, or not set down after the drop"
check '^lift_reduced=held\([0-9]+\) lifted\(1\) placed set-down$' "with reduced motion the lift was not the shadow alone (no scale), or it stayed after the drop"
check '^move_restart=stayed$' "the moved widget was not where it was dropped after plasmashell started again"
check '^edit_widgets=1 true$' "Edit widgets did not turn Plasma's edit mode on"
check '^ambiance=playing (1|0?\.[0-9]+) warm-room-tone.wav$' "the Table did not start the theme's ambiance (Ember's room tone, at its own volume)"
check '^ambiance_players=1 0$' "not exactly one ambiance player across both screens, or it cannot play"
check '^corner=alive 0,0$' "a right-press on the top-left pixel did not open the Table pie there, or plasmashell died (ContextMenuGuard)"
if [ "$ok" = 1 ]; then
    echo "ok: the empty Table loaded, the Table pie opened on right-click and chose Widgets, the overlay lifted a third-party widget"
    exit 0
fi
echo "--- plasmashell (tick-tock lines and errors)"
# Every Table line and every warning, in order, so a CI failure shows the
# steps before it (the input layer's hover and move debug lines left out).
grep -E "tick-tock|PieInputArea|qml|QML|error|Error|warn" "$home/plasmashell.log" 2>/dev/null \
    | grep -v -E "^$|org.ticktock.input: (event QEvent::Hover|mouse move)" | tail -n 400
echo "--- kwin"; grep -v '^dbus-daemon' "$home/kwin.log" | tail -n 10
failed=1
exit 1

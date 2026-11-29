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
#   3. a right-click on bare wallpaper opens the Table pie there, with its
#      eight slices in order (rule 5.5), and a right-click on the widget does
#      not (the widget keeps its own input);
#   4. a flick and a click on Widgets opens the widget overlay and lifts the
#      widget into it; Esc puts it back; again, and a click on empty space puts
#      it back (rules 5.2, 5.7).
#
# Usage: test-table.sh <qml import path> <staged share dir> <shell package dir>
#                      <table shell files dir> <test widget package>
#                      <ticktock-fake-input> <input matrix>
# The shell package dir may be missing (the shell's staging has not run): a
# minimal package that falls back to org.kde.plasma.desktop stands in.
# TICKTOCK_TEST_KEEP=<dir> keeps the logs and the nested home there.
set -u
QMLPATH="$1"; STAGE="$2"; SHELLPKG="$3"; SHELLFILES="$4"; WIDGET="$5"; FAKE="$6"; MATRIX="$7"
SHELL_ID=org.ticktock.desktop

if [ -n "${TICKTOCK_TEST_KEEP:-}" ]; then
    home="$TICKTOCK_TEST_KEEP"; rm -rf "$home"; mkdir -p "$home"
else
    home=$(mktemp -d); trap 'rm -rf "$home"' EXIT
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

QML_IMPORT_PATH="$TT_QMLPATH" TICKTOCK_INPUT_MATRIX="$TT_MATRIX" QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="js.debug=true;qml.debug=true;org.ticktock.input.debug=true" \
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

# A right-click on the widget is the widget's: no Table pie (Plasma's context
# menu opens; Esc closes it).
set -- $geometry
if [ -n "${1:-}" ] && [ -n "${2:-}" ]; then
    "$TT_FAKE" move "$1" "$2" sleep 300 click right sleep 800 key 1 sleep 400
fi
echo "pie_on_widget=$(grep -c 'Table pie open' "$log")" >>"$r"

# A right-click on bare wallpaper (away from the widget, which Plasma places
# in the middle) opens the Table pie at the pointer; a flick toward Widgets
# (1:30, 45 degrees) and a click choose it. (A held right-drag cannot choose in
# one stroke yet: see the Table's main.qml and docs/status.md.) One fake-input
# connection for the whole gesture.
path=""
for d in 30 70 120 180 260; do
    path="$path move $(awk -v d="$d" 'BEGIN { r = 45 * 3.14159265 / 180; printf "%d %d", 320 + d * sin(r), 600 - d * cos(r) }') sleep 40"
done
"$TT_FAKE" move 320 600 sleep 400 click right sleep 600 $path sleep 200 click left sleep 1200
echo "pie=$(grep 'Table pie open at' "$log" | tail -n 1 | sed 's/.*open at //')" >>"$r"
echo "chosen=$(grep -c 'chose widgets table.overlay.toggle' "$log")" >>"$r"
echo "overlay_shown=$(grep 'widget overlay shown' "$log" | tail -n 1 | sed 's/.*shown//')" >>"$r"

# Esc puts everything back.
"$TT_FAKE" sleep 300 key 1 sleep 800
echo "overlay_hidden_esc=$(grep -c 'widget overlay hidden' "$log")" >>"$r"

# Again, and this time a click on empty space puts everything back (rule 5.2).
"$TT_FAKE" move 320 600 sleep 400 click right sleep 600 $path sleep 200 click left sleep 1200
echo "overlay_shown_again=$(grep -c 'widget overlay shown' "$log")" >>"$r"
"$TT_FAKE" move 1100 120 sleep 300 click left sleep 800
echo "overlay_hidden_click=$(grep -c 'widget overlay hidden' "$log")" >>"$r"
echo "widget_after=$(script 'print(desktops()[0].widgets("org.ticktock.test.storewidget").length)')" >>"$r"

kill $pid 2>/dev/null
wait $pid 2>/dev/null
exit 0
SESSION
chmod +x "$home/session.sh"

TT_HOME="$home" TT_QMLPATH="$QMLPATH" TT_MATRIX="$MATRIX" TT_FAKE="$FAKE" TT_WIDGET="$WIDGET" \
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
check '^pie_on_widget=0$' "a right-click on the widget opened the Table pie"
check '^pie=320,600:add-widget@(0|360),widgets@45,paste@90,new@135,screens@180,desktops@225,settings@270,wallpaper@315$' "the Table pie did not open at the pointer with its eight slices in order"
check '^chosen=1$' "the flick and click on Widgets did not choose it"
check '^overlay_shown=.*lifting 1 widget' "the overlay did not open with the widget lifted into it"
check '^overlay_hidden_esc=1$' "Esc did not close the overlay"
check '^overlay_shown_again=2$' "the overlay did not open a second time"
check '^overlay_hidden_click=2$' "a click on empty space did not close the overlay"
check '^widget_after= ?1' "the widget did not survive the overlay"
if [ "$ok" = 1 ]; then
    echo "ok: the empty Table loaded, the Table pie opened on right-click and chose Widgets, the overlay lifted a third-party widget"
    exit 0
fi
echo "--- plasmashell (tick-tock lines and errors)"
grep -E "tick-tock|PieInputArea|qml|QML|error|Error|warn" "$home/plasmashell.log" 2>/dev/null | grep -v "^$" | tail -n 40
echo "--- kwin"; grep -v '^dbus-daemon' "$home/kwin.log" | tail -n 10
exit 1

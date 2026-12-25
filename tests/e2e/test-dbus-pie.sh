#!/bin/sh
# SPDX-FileCopyrightText: Tick-Tock contributors
# SPDX-License-Identifier: GPL-2.0-or-later
#
# ShowTablePieAt (org.ticktock.Table): the home pie's Context slice over the
# Table, where context pies found no window, asks the Table for the pie a
# right-click at that global point gives. In a headless nested KWin with two
# outputs laid out as on the maintainer's workstation (scale 1 at 0,72, scale
# 1.25 beside it at 1280,0), this expects:
#   1. on the second output's bare wallpaper: true, and the Table pie opens at
#      the same place as a real right-click at that global point, on a surface
#      on that output at device pixel ratio 1.25 (a surface left at the window's
#      0,0 went to the first output: the wrong screen, far from the point);
#   2. off every output: false;
#   3. on a widget: true, and the widget's pie;
#   4. where a window covers the Table: false, and no pie;
#   5. once the window is gone: true again;
#   6. the widget overlay summoned on the second output: its surface there, at
#      1.25;
#   7. the second output turned to 1.5: the next pie there on a new surface,
#      at 1.5.
#
# Usage: test-dbus-pie.sh <QML import path> <stage dir> <shell package dir>
#                         <table shell files dir> <test widget> <fake input>
#                         <input matrix> <table-drag-source>
set -u
# Needs kscreen-doctor (libkscreen) to set the outputs' scale: skipped without.
if ! command -v kscreen-doctor >/dev/null 2>&1; then
    echo "skipped: kscreen-doctor is not installed"
    exit 77
fi
QMLPATH="$1"; STAGE="$2"; SHELLPKG="$3"; SHELLFILES="$4"; WIDGET="$5"; FAKE="$6"; MATRIX="$7"; WINDOW="$8"
SHELL_ID=org.ticktock.desktop

if [ -n "${TICKTOCK_TEST_KEEP:-}" ]; then
    home="$TICKTOCK_TEST_KEEP"; rm -rf "$home"; mkdir -p "$home"
else
    home=$(mktemp -d)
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

pkg="$home/share/plasma/shells/$SHELL_ID"
if [ -f "$SHELLPKG/metadata.json" ]; then
    cp -r "$SHELLPKG" "$pkg"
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
fi
cp "$SHELLFILES/layout.js" "$SHELLFILES/defaults" "$pkg/contents/"
# As e2e.table: no top-left hot corner, no edge pushback.
printf '[Effect-overview]\nBorderActivate=9\n[ElectricBorders]\nTopLeft=None\n[EdgeBarrier]\nEdgeBarrier=0\nCornerBarrier=false\n' >"$home/config/kwinrc"

cat >"$home/session.sh" <<'SESSION'
#!/bin/sh
export QT_QPA_PLATFORM=wayland
dbus-update-activation-environment WAYLAND_DISPLAY QT_QPA_PLATFORM XDG_RUNTIME_DIR XDG_CONFIG_HOME XDG_DATA_HOME XDG_DATA_DIRS \
    XDG_CACHE_HOME XDG_STATE_HOME LIBGL_ALWAYS_SOFTWARE 2>/dev/null
h="$TT_HOME"; r="$h/result"; log="$h/plasmashell.log"
. "$TT_E2E/pie.sh"
hold_pointer # one fake input device for the whole session (pie.sh)
script() {
    dbus-send --session --print-reply=literal --dest=org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "string:$1" 2>&1 | tr -s ' \n' ' ' | sed 's/^ //; s/ $//'
}
waitlog() { # pattern seconds
    for i in $(seq 1 $(($2 * 5))); do grep -q "$1" "$log" 2>/dev/null && return 0; sleep 0.2; done; return 1
}
waitcount() { # PATTERN COUNT: until the log has more than COUNT matching lines
    for i in $(seq 1 50); do [ "$(grep -c "$1" "$log")" -gt "$2" ] && return 0; sleep 0.2; done
    return 1
}
at() { # PATTERN: the place of the last such line, "x,y"
    grep "$1" "$log" | tail -n 1 | sed 's/.*open at \([0-9]*,[0-9]*\).*/\1/'
}
surf() { # LABEL: where that surface last was, "<output>, device pixel ratio <r>"
    grep "tick-tock-table: $1 surface on" "$log" | tail -n 1 | sed 's/.*surface on //'
}
pieat() { # X Y: ShowTablePieAt's answer, "true" or "false"
    dbus-send --session --print-reply=literal --dest=org.kde.plasmashell /org/ticktock/Table org.ticktock.Table.ShowTablePieAt "int32:$1" "int32:$2" 2>&1 \
        | tr -s ' \n' ' ' | sed 's/^ *//; s/ *$//; s/^boolean //'
}

kpackagetool6 -t Plasma/Applet -i "$TT_WIDGET" >"$h/kpackagetool.log" 2>&1
# As the workstation: the first at scale 1 at 0,72 (1280 × 800), the second at
# 1.25 at 1280,0 (1280 × 800 pixels, 1024 × 640 logical).
kscreen-doctor output.Virtual-0.scale.1 output.Virtual-0.position.0,72 output.Virtual-1.scale.1.25 output.Virtual-1.position.1280,0 >"$h/kscreen-doctor.log" 2>&1
sleep 1
QML_IMPORT_PATH="$TT_QMLPATH" TICKTOCK_INPUT_MATRIX="$TT_MATRIX" QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="js.debug=true;org.ticktock.table.info=true;qml.debug=true" \
    plasmashell --no-respawn -p org.ticktock.desktop >"$log" 2>&1 &
pid=$!
for i in $(seq 1 90); do
    case "$(script 'print("desktops=" + desktops().length)')" in *desktops=[2-9]*) break ;; esac
    kill -0 $pid 2>/dev/null || break
    sleep 1
done
waitlog "widget overlay ready" 20
sleep 3
# Each screen's place in global logical coordinates.
geo() { script "var g = screenGeometry($1); print(g.x + ' ' + g.y + ' ' + g.width + ' ' + g.height)"; }
g0=$(geo 0); g1=$(geo 1)
echo "screens=$g0; $g1" >>"$r"
echo "scales=$(kscreen-doctor -j 2>/dev/null | python3 -c 'import json, sys; print(" ".join(str(o.get("scale")) for o in sorted(json.load(sys.stdin).get("outputs", []), key=lambda o: o.get("name", "")) if o.get("enabled")))' 2>&1)" >>"$r"
set -- $g1; x1=$(($1 + 300)); y1=$(($2 + 250))
set -- $g0; x0=$1; y0=$2; w0=$3; h0=$4

# 1. Bare wallpaper on the second output, then a real right-click there.
n=$(grep -c 'Table pie open at' "$log")
answer=$(pieat "$x1" "$y1")
waitcount 'Table pie open at' "$n"; sleep 1
echo "dbus_pie=$answer $(at 'Table pie open at') $(grep 'ShowTablePieAt' "$log" | tail -n 1 | sed 's/.*ShowTablePieAt //')" >>"$r"
echo "dbus_surface=$(surf pie)" >>"$r"
"$TT_FAKE" key 1 sleep 600
n=$(grep -c 'Table pie open at' "$log")
"$TT_FAKE" move "$x1" "$y1" sleep 300 click right sleep 300
waitcount 'Table pie open at' "$n"; sleep 1
echo "click_pie=$(at 'Table pie open at')" >>"$r"
echo "click_surface=$(surf pie)" >>"$r"
"$TT_FAKE" key 1 sleep 600

# 2. Off every output.
echo "off=$(pieat -200 -200)" >>"$r"

# 3. On a widget on the first output.
script 'desktops().filter(function (d) { return d.screen === 0; })[0].addWidget("org.ticktock.test.storewidget", 160, 160, 192, 96)' >/dev/null
sleep 2
c=$(grep 'widgets shown' "$log" | tail -n 1 | sed -n 's/.*org\.ticktock\.test\.storewidget@\([0-9]*\),\([0-9]*\) \([0-9]*\)x\([0-9]*\).*/\1 \2 \3 \4/p')
if [ -n "$c" ]; then
    set -- $c; wx=$((x0 + $1 + $3 / 2)); wy=$((y0 + $2 + $4 / 2))
    n=$(grep -c 'widget pie open at' "$log")
    answer=$(pieat "$wx" "$wy")
    waitcount 'widget pie open at' "$n"; sleep 1
    echo "widget_dbus=$answer $(( $(grep -c 'widget pie open at' "$log") - n ))" >>"$r"
    echo "widget_surface=$(surf pie)" >>"$r"
    "$TT_FAKE" key 1 sleep 600
else
    echo "widget_dbus=no widget shown" >>"$r"
fi

# 4. A window over the first output's Table (the pointer there, so it opens
# there), then 5. the same point once it is gone.
"$TT_FAKE" move $((x0 + w0 / 2)) $((y0 + h0 - 20)) sleep 300
"$TT_WINDOW" file:///dev/null >"$h/window.log" 2>&1 &
win=$!
sleep 3
cx=$((x0 + w0 / 2)); cy=$((y0 + h0 / 3))
n=$(grep -c 'pie open at' "$log")
answer=$(pieat "$cx" "$cy")
sleep 1
echo "window_dbus=$answer $(( $(grep -c 'pie open at' "$log") - n )) $(grep -c 'a window covers the Table there' "$log")" >>"$r"
kill $win 2>/dev/null; wait $win 2>/dev/null
sleep 2
n=$(grep -c 'pie open at' "$log")
answer=$(pieat "$cx" "$cy")
waitcount 'pie open at' "$n"
echo "after_window=$answer $(( $(grep -c 'pie open at' "$log") - n ))" >>"$r"
"$TT_FAKE" key 1 sleep 400

# 6. The widget overlay on the second output.
overlay() { dbus-send --session --print-reply --dest=org.kde.plasmashell /org/ticktock/Table/Overlay org.ticktock.Table.Overlay.Summon "string:$1" >/dev/null 2>&1; }
overlay Virtual-1; sleep 2
echo "overlay_surface=$(surf 'widget overlay')" >>"$r"
overlay Virtual-1; sleep 1

# 7. The second output at 1.5: a new surface for the next pie there.
kscreen-doctor output.Virtual-1.scale.1.5 >>"$h/kscreen-doctor.log" 2>&1
sleep 3
g1=$(geo 1); set -- $g1
n=$(grep -c 'Table pie open at' "$log")
answer=$(pieat $(($1 + 200)) $(($2 + 200)))
waitcount 'Table pie open at' "$n"; sleep 1
echo "rescaled=$answer $(surf pie)" >>"$r"
"$TT_FAKE" key 1 sleep 400

kill $pid 2>/dev/null
wait $pid 2>/dev/null
exit 0
SESSION
chmod +x "$home/session.sh"

TT_HOME="$home" TT_E2E="$(cd "$(dirname "$0")" && pwd)" TT_QMLPATH="$QMLPATH" TT_MATRIX="$MATRIX" TT_FAKE="$FAKE" TT_WIDGET="$WIDGET" TT_WINDOW="$WINDOW" \
XDG_CONFIG_HOME="$home/config" XDG_DATA_HOME="$home/data" XDG_CACHE_HOME="$home/cache" XDG_STATE_HOME="$home/state" \
XDG_RUNTIME_DIR="$home/runtime" XDG_DATA_DIRS="$home/share:$STAGE:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" \
KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 LIBGL_ALWAYS_SOFTWARE=1 QT_FORCE_STDERR_LOGGING=1 \
    timeout 200 dbus-run-session -- kwin_wayland --virtual --output-count 2 --width 1280 --height 800 --no-lockscreen \
    --exit-with-session "$home/session.sh" >"$home/kwin.log" 2>&1

echo "--- result"; cat "$home/result" 2>/dev/null
ok=1
check() { grep -Eq "$1" "$home/result" 2>/dev/null || { echo "FAIL: $2"; ok=0; }; }
check '^screens=0 72 1280 800; 1280 0 1024 640$' "the outputs are not laid out as the workstation (scale 1 at 0,72; 1.25 at 1280,0)"
check '^scales=1 1\.25$' "kscreen-doctor does not report the scales 1 and 1.25"
check '^dbus_pie=true 300,250 1580,250 on .+ at 300,250: Table pie$' "ShowTablePieAt on the second output's wallpaper did not open the Table pie there, in that Table's own coordinates"
check '^dbus_surface=Virtual-1, device pixel ratio 1\.25$' "the pie ShowTablePieAt opened on the second output was not on that output's surface at 1.25 (the wrong screen)"
check '^click_surface=Virtual-1, device pixel ratio 1\.25$' "the pie a right-click opened on the second output was not on that output's surface at 1.25 (the wrong screen)"
check '^widget_surface=Virtual-0, device pixel ratio 1$' "the widget pie on the first output was not on that output's surface at 1"
check '^overlay_surface=Virtual-1, device pixel ratio 1\.25$' "the widget overlay summoned on the second output was not on that output's surface at 1.25"
check '^rescaled=true Virtual-1, device pixel ratio 1\.5$' "after the second output went to 1.5, its next pie was not on a surface at 1.5"
dbus=$(sed -n 's/^dbus_pie=true \([0-9]*,[0-9]*\) .*/\1/p' "$home/result")
check "^click_pie=${dbus:-none}$" "a right-click at the same global point did not open the Table pie where ShowTablePieAt opened it"
check '^off=false$' "ShowTablePieAt off every output did not answer false"
check '^widget_dbus=true 1$' "ShowTablePieAt on a widget did not open its widget pie"
check '^window_dbus=false 0 [1-9]' "ShowTablePieAt where a window covers the Table did not answer false, or opened a pie"
check '^after_window=true 1$' "ShowTablePieAt at the same point, once the window was gone, did not open a pie"
if [ "$ok" = 1 ]; then
    echo "ok: ShowTablePieAt opens the right-click's pie at the right place on a 1.25 output, and answers false off the Table and under a window"
    exit 0
fi
echo "--- plasmashell (tick-tock lines and errors)"
grep -E "tick-tock|qml|QML|error|Error" "$home/plasmashell.log" 2>/dev/null | tail -n 30
failed=1
exit 1

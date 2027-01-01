#!/bin/sh
# SPDX-FileCopyrightText: Tick-Tock contributors
# SPDX-License-Identifier: GPL-2.0-or-later
#
# The Table's own pies by finger with a PC handheld's rows of the input matrix
# (tick-tock-input, matrix format 16), in a headless nested KWin of 1280 by 800
# with two outputs (Screens changes nothing with one): every submenu is a child
# ring, round the pie's own middle, and stays on the screen. "desktop" instead
# of "handheld" runs the same with the desktop's rows: each submenu is a pie of
# its own, a node chain.
#   1. the Table pie: tapped, in one stroke, and at the edges and in a corner;
#   2. the widget pie: tapped; and by the mouse's one stroke right after it, a
#      node chain on a handheld too;
#   3. ShowTablePieAt, which does not say which input asked: the finger that
#      goes on with that pie has its rings (only with a tick-tock-input that
#      has the handheld's rows on by default);
#   4. the Screens pie that follows Only this.
# A pointer that nobody moves rests under the pies all the while.
#
# Usage: test-handheld.sh <handheld|desktop> and test-table.sh's arguments.
set -u
rows="$1"; shift
QMLPATH="$1"; STAGE="$2"; SHELLPKG="$3"; SHELLFILES="$4"; WIDGET="$5"; FAKE="$6"; MATRIX="$7"
SHELL_ID=org.ticktock.desktop
if ! grep -q '"pc-handheld"' "$MATRIX"; then
    echo "SKIP: this tick-tock-input has no rows for a handheld"
    exit 77
fi

if [ -n "${TICKTOCK_TEST_KEEP:-}" ]; then
    home="$TICKTOCK_TEST_KEEP"; rm -rf "$home"; mkdir -p "$home"
else
    home=$(mktemp -d)
    # On failure, the logs stay for diagnosis (test-touch.sh).
    keep_logs() {
        if [ "${failed:-0}" = 1 ]; then
            kept="$PWD/failed-logs/$(basename "$0" .sh)-$rows"
            rm -rf "$kept"; mkdir -p "$kept"
            for f in "$home"/*.log "$home/result" "$home/session.sh"; do [ -f "$f" ] && cp "$f" "$kept/"; done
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
kpackagetool6 -t Plasma/Applet -i "$TT_WIDGET" >"$h/kpackagetool.log" 2>&1
QML_IMPORT_PATH="$TT_QMLPATH" TICKTOCK_INPUT_MATRIX="$TT_MATRIX" QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="js.debug=true;org.ticktock.table.info=true;qml.debug=true;org.ticktock.input.debug=true" \
    plasmashell --no-respawn -p org.ticktock.desktop >"$log" 2>&1 &
pid=$!
for i in $(seq 1 90); do
    case "$(script 'print("desktops=" + desktops().length)')" in *desktops=[2-9]*) break ;; esac
    kill -0 $pid 2>/dev/null || break
    sleep 1
done
waitcount "widget overlay ready" 0 30
waitcount "tick-tock-table: screens " 0 20
script 'desktopForScreen(0).addWidget("org.ticktock.test.storewidget", 320, 240, 160, 80)' >/dev/null
waitcount "tick-tock-test-widget: running" 0
waitcount "widgets shown:.*storewidget@" 0
set -- $(grep 'widgets shown:.*storewidget@' "$log" | tail -n 1 | sed -n 's/.*storewidget@\([0-9]*\),\([0-9]*\) \([0-9]*\)x\([0-9]*\).*/\1 \2 \3 \4/p')
wx=$(( ${1:-0} + ${3:-0} / 2 )); wy=$(( ${2:-0} + ${4:-0} / 2 ))

# off X Y ANGLE: a point of the pie at (X, Y) in that slice, as "X Y".
off() { awk -v x="$1" -v y="$2" -v a="$3" 'BEGIN { a *= 3.14159265 / 180; printf "%d %d", x + 90 * sin(a), y - 90 * cos(a) }'; }
tap() { "$TT_FAKE" sleep 100 touch-down 0 "$1" "$2" touch-frame sleep 60 touch-up 0 touch-frame sleep 200; }
hold() { "$TT_FAKE" sleep 100 touch-down 0 "$1" "$2" touch-frame sleep 900 touch-up 0 touch-frame sleep 200; }
stroke() { # X Y X2 Y2
    "$TT_FAKE" sleep 100 touch-down 0 "$1" "$2" touch-frame sleep 900 touch-move 0 $(( ($1 + $3) / 2 )) $(( ($2 + $4) / 2 )) touch-frame sleep 60 \
        touch-move 0 "$3" "$4" touch-frame sleep 200 touch-up 0 touch-frame sleep 200
}
# point LABEL SLICE: where the submenu LABEL draws SLICE, as "X Y".
point() { sleep 0.5; grep "submenu $1 points:" "$log" | tail -n 1 | sed 's/.*points: //' | tr ';' '\n' | sed -n "s/^$2=//p" | tr ',' ' '; }
closeall() {
    for i in 1 2 3 4 5; do
        o=$(grep -n ' pie open at' "$log" | tail -n 1 | cut -d: -f1); c=$(grep -n 'pie closed, reason' "$log" | tail -n 1 | cut -d: -f1)
        [ "${c:-0}" -ge "${o:-0}" ] && break
        "$TT_FAKE" key 1 sleep 600
    done
    # Until its surface is gone: while it folds away it still takes the touch.
    for i in $(seq 1 50); do
        o=$(grep -n ' pie open at' "$log" | tail -n 1 | cut -d: -f1); c=$(grep -n 'pie window hidden' "$log" | tail -n 1 | cut -d: -f1)
        [ "${c:-0}" -ge "${o:-0}" ] && break
        sleep 0.2
    done
}
# shape NAME LABEL COUNT X Y: the submenu LABEL, past the first COUNT: "ring"
# when it is round the pie's own middle, (X, Y), and outside the pie, else
# "chain" (in a corner its middle is the corner too); then whether every slice
# is on the screen, with 30 px for the half of its band and the rim past it.
shape() {
    if ! waitcount "submenu $2 points:" "$3"; then echo "$1=none" >>"$r"; return; fi
    at=$(grep "submenu $2 open at" "$log" | tail -n 1 | sed 's/.*open at \([-0-9]*\),\([-0-9]*\):.*/\1 \2/')
    points=$(grep "submenu $2 points:" "$log" | tail -n 1 | sed 's/.*points: //')
    echo "$1=$(echo "$points" | tr ';' '\n' | awk -F '[=,]' -v at="$at $4 $5" '
        BEGIN { split(at, c, " "); ring = (c[1] - c[3]) ^ 2 + (c[2] - c[4]) ^ 2 <= 16 }
        { n++; if (($2 - c[3]) ^ 2 + ($3 - c[4]) ^ 2 < 180 ^ 2) ring = 0
          if ($2 < 30 || $3 < 30 || $2 > 1250 || $3 > 770) out++ }
        END { print (ring ? "ring" : "chain"), (n && !out ? "on" : "off") }') $at $points" >>"$r"
}
# What the resting pointer has said in the pie opened last. (Between two pies it
# is on the Table again, and may report there.)
rested() { sed -n "$(grep -n ' pie opened ' "$log" | tail -n 1 | cut -d: -f1),\$p" "$log" | grep -cE 'org.ticktock.input: (mouse|touchpad) move .*-> [1-9]'; }

# 1. The Table pie. The pointer rests where its slice at 3 o'clock will be.
"$TT_FAKE" move 730 400 sleep 600
for n in 1 2; do # the second time the finger has been used in a pie already
    o=$(logged 'Table pie open at'); s=$(logged 'submenu Wallpaper points:')
    hold 640 400
    at=$(pie_slice 'Table pie open at' "$o" wallpaper)
    echo "table_rest$n=$(rested)" >>"$r"
    tap $(off $at)
    shape "table_tap$n" Wallpaper "$s" 640 400
    closeall
done
# One stroke. At the left edge the pie's middle goes 62 px in, and in the corner
# it is the corner.
for where in "middle 640 400 640 400 180" "edge 4 400 62 400 169" "corner 4 4 0 0 141"; do
    set -- $where
    [ "$1" = edge ] && label=Wallpaper || label=Screens
    s=$(logged "submenu $label points:")
    stroke "$2" "$3" $(off "$4" "$5" "$6")
    shape "table_stroke_$1" "$label" "$s" "$4" "$5"
    closeall
done
# Three levels: Widgets, then Remove in it.
o=$(logged 'Table pie open at'); s=$(logged 'submenu Widgets points:'); t=$(logged 'submenu Remove points:')
hold 640 400
tap $(off $(pie_slice 'Table pie open at' "$o" widgets))
shape table_widgets Widgets "$s" 640 400
tap $(point Widgets remove)
shape table_remove Remove "$t" 640 400
closeall

# 2. The widget pie. The finger stays with the widget, so that the pie's input
# layer does not see it. The pointer rests where the slice to the right will be.
"$TT_FAKE" move $(( wx + 90 )) "$wy" sleep 600
o=$(logged 'widget pie open at'); s=$(logged 'submenu Widget actions points:')
hold "$wx" "$wy"
at=$(pie_slice 'widget pie open at' "$o" widget-actions)
echo "widget_rest=$(rested)" >>"$r"
tap $(off $at)
shape widget_tap 'Widget actions' "$s" "$wx" "$wy"
closeall
# The mouse's one stroke next: the press stays with the widget too.
s=$(logged 'submenu Widget actions points:')
set -- $(off "$wx" "$wy" 270)
"$TT_FAKE" move "$wx" "$wy" sleep 400 down right sleep 700 move $(( (wx + $1) / 2 )) "$wy" sleep 60 move "$1" "$2" sleep 200 up right sleep 200
shape widget_mouse 'Widget actions' "$s" "$wx" "$wy"
closeall

# 3. ShowTablePieAt: no input is named, and a finger goes on with the pie.
if grep -q 'On by default on a PC handheld' "$TT_MATRIX"; then
    o=$(logged 'Table pie open at'); s=$(logged 'submenu Wallpaper points:')
    dbus-send --session --print-reply --dest=org.kde.plasmashell /org/ticktock/Table org.ticktock.Table.ShowTablePieAt int32:640 int32:400 >/dev/null 2>&1
    tap $(off $(pie_slice 'Table pie open at' "$o" wallpaper))
    shape dbus_tap Wallpaper "$s" 640 400
    closeall
else
    echo "dbus_tap=skipped" >>"$r"
fi

# 4. The Screens pie, last: the second screen goes off. Keep is its first slice.
o=$(logged 'Table pie open at'); s=$(logged 'submenu Screens points:'); q=$(logged 'Screens pie open at')
hold 640 400
tap $(off $(pie_slice 'Table pie open at' "$o" screens))
shape screens_sub Screens "$s" 640 400
"$TT_FAKE" move 640 310 sleep 300 # rests where Keep will be
tap $(point Screens only-this)
at=$(pie_slice 'Screens pie open at' "$q" keep)
echo "screens_pie=$(grep 'Screens pie opened' "$log" | tail -n 1 | sed 's/.*pie opened //') rest=$(rested)" >>"$r"
tap $(off $at)
waitcount 'screens kept' 0
echo "screens_kept=$(logged 'screens kept')" >>"$r"

kill $pid 2>/dev/null
wait $pid 2>/dev/null
echo "ended=1" >>"$r"
exit 0
SESSION
chmod +x "$home/session.sh"

[ "$rows" = handheld ] && device=pc-handheld || device=desktop
TT_HOME="$home" TT_E2E="$(cd "$(dirname "$0")" && pwd)" TT_QMLPATH="$QMLPATH" TT_MATRIX="$MATRIX" TT_FAKE="$FAKE" TT_WIDGET="$WIDGET" \
TICKTOCK_INPUT_DEVICE=$device \
XDG_CONFIG_HOME="$home/config" XDG_DATA_HOME="$home/data" XDG_CACHE_HOME="$home/cache" XDG_STATE_HOME="$home/state" \
XDG_RUNTIME_DIR="$home/runtime" XDG_DATA_DIRS="$home/share:$STAGE:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" \
KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 LIBGL_ALWAYS_SOFTWARE=1 \
    timeout 250 dbus-run-session -- kwin_wayland --virtual --output-count 2 --width 1280 --height 800 --no-lockscreen \
    --exit-with-session "$home/session.sh" >"$home/kwin.log" 2>&1

echo "--- result"; cat "$home/result" 2>/dev/null

# libkscreen without its backend plugins: Screens cannot work (test-screens.sh).
if grep -q 'libkscreen could not read the screens' "$home/plasmashell.log" 2>/dev/null; then
    echo "SKIP: libkscreen has no backend in this environment"
    exit 77
fi
ok=1
check() { grep -Eq "$1" "$home/result" 2>/dev/null || { echo "FAIL: $2"; ok=0; }; }
if grep -q '^no_slice=' "$home/result" 2>/dev/null; then sed -n 's/^no_slice=/FAIL: slice /p' "$home/result"; ok=0; fi
[ "$rows" = handheld ] && { form="ring on"; mode=1; what="ring on the screen"; } || { form="chain (on|off)"; mode=0; what="node chain"; }
for n in 1 2; do check "^table_tap$n=$form " "a finger's submenu of the Table pie is no $what (time $n)"; done
for w in middle edge corner; do check "^table_stroke_$w=$form " "one stroke's submenu of the Table pie is no $what ($w)"; done
check "^table_widgets=$form " "a finger's Widgets is no $what"
check "^table_remove=$form " "a finger's Remove, the third level, is no $what"
check "^widget_tap=$form " "a finger's submenu of the widget pie is no $what"
check '^widget_mouse=chain ' "the mouse's submenu of the widget pie is no node chain"
check "^dbus_tap=(skipped|$form )" "a finger's submenu of ShowTablePieAt's pie is no $what"
check "^screens_sub=$form " "a finger's Screens is no $what"
check "^screens_pie=as clicked mode $mode " "the Screens pie did not open in the finger's mode"
check '^screens_kept=1$' "a tap on Keep did not keep the screens"
if [ "$rows" = handheld ]; then
    for w in table_rest1 table_rest2 widget_rest; do check "^$w=0$" "a pointer at rest aimed in the finger's pie ($w)"; done
    check '^screens_pie=.* rest=0$' "a pointer at rest aimed in the Screens pie"
fi
check '^ended=1$' "the session did not come to its end"
if [ "$ok" = 1 ]; then
    echo "ok: with the $rows's rows, a finger's submenu of each of the Table's pies is a $what"
    exit 0
fi
echo "--- plasmashell (tick-tock lines and errors)"
grep -E "tick-tock|qml|QML|error|Error|warn" "$home/plasmashell.log" 2>/dev/null | tail -n 60
echo "--- kwin"; grep -v '^dbus-daemon' "$home/kwin.log" | tail -n 10
failed=1
exit 1

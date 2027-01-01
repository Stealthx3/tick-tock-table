#!/bin/sh
# SPDX-FileCopyrightText: Tick-Tock contributors
# SPDX-License-Identifier: GPL-2.0-or-later
#
# A finger held on what is on the Table (artbook rules 2.17 and 2.18) end to
# end, with simulated touch in a headless nested KWin with two outputs (the
# overlay on "every screen" needs a second one):
#   1. an app icon: held and lifted, its pie opens and the app does not start;
#      held, slid and lifted, the whole stroke goes to context pies (and
#      chooses there, with one that has ExpectStroke); a tap still starts the
#      app; a drag without a hold does nothing, as before; a second finger
#      chooses nothing;
#   2. a file in the Table card: the same with its file pie;
#   3. a widget that takes touch itself: its widget pie, where the widget's
#      content does not need the hold; its button, list, slider and text field
#      go on working, and a hold that is the content's own stays its own;
#   4. the overlay: an icon's hold there opens the same pie; and how long
#      Meta+Space counts as held comes from the input matrix's shared timings.
#
# Usage: test-touch.sh <qml import path> <staged share dir> <shell package dir>
#                      <table shell files dir> <touch test widget>
#                      <ticktock-fake-input> <input matrix>
#                      <table-fake-input> [<tick-tock-context-pies>]
# Without the last, only 3 and 4's timing are checked.
set -u
QMLPATH="$1"; STAGE="$2"; SHELLPKG="$3"; SHELLFILES="$4"; WIDGET="$5"; FAKE="$6"; MATRIX="$7"; KEYS="$8"
CONTEXTPIES="${9:-}"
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

# ~/Desktop of the nested session, inside the test's home, with one file.
printf 'XDG_DESKTOP_DIR="%s/Desktop"\n' "$home" >"$home/config/user-dirs.dirs"
mkdir -p "$home/Desktop"
echo hello >"$home/Desktop/hello.txt"
# An app that leaves a line each time it starts, found by KService.
mkdir -p "$home/data/applications" "$home/config/menus"
# KService indexes apps only through an applications menu, and a container may
# have none (CI's Ubuntu): the test brings its own, under either name.
for menu in applications.menu "${XDG_MENU_PREFIX:-plasma-}applications.menu"; do
    cat >"$home/config/menus/$menu" <<'MENU'
<!DOCTYPE Menu PUBLIC "-//freedesktop//DTD Menu 1.0//EN" "http://www.freedesktop.org/standards/menu-spec/1.0/menu.dtd">
<Menu><Name>Applications</Name><DefaultAppDirs/><Include><All/></Include></Menu>
MENU
done
printf '#!/bin/sh\necho started >>"%s/launched"\n' "$home" >"$home/app.sh"
chmod +x "$home/app.sh"; : >"$home/launched"
printf '[Desktop Entry]\nType=Application\nName=TT Test App\nExec="%s/app.sh"\nIcon=utilities-terminal\n' "$home" >"$home/data/applications/tt-test-app.desktop"
# The shared overlay hold, three times as long as it ships: what the Table
# does must follow the matrix.
sed '/"overlay-hold": *{/ s/"ms": *500/"ms": 1500/' "$MATRIX" >"$home/matrix.json"
if ! grep -q '"ms": 1500' "$home/matrix.json"; then
    echo "FAIL: no 500 ms overlay hold in $MATRIX"; exit 1
fi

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
QML_IMPORT_PATH="$TT_QMLPATH" TICKTOCK_INPUT_MATRIX="$h/matrix.json" QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="js.debug=true;org.ticktock.table.info=true;qml.debug=true;org.ticktock.input.debug=true" \
    plasmashell --no-respawn -p org.ticktock.desktop >"$log" 2>&1 &
pid=$!
for i in $(seq 1 90); do
    case "$(script 'print("desktops=" + desktops().length)')" in *desktops=[1-9]*) break ;; esac
    kill -0 $pid 2>/dev/null || break
    sleep 1
done
waitcount "widget overlay ready" 0 30
"$TT_FAKE" move 640 760 sleep 500 # the first screen is the one in use
echo "overlay_hold=$(grep 'tick-tock-table: overlay hold' "$log" | tail -n 1 | sed 's/.*overlay hold //')" >>"$r"

# The launcher, the card and the touch widget, each away from the others.
dbus-send --session --print-reply=literal --dest=org.kde.plasmashell /org/ticktock/Table org.ticktock.Table.AddLauncher string:tt-test-app >/dev/null 2>&1
sleep 1
script 'var d = desktopForScreen(0); var w = d.addWidget("org.kde.plasma.folder", 640, 64, 480, 240); w.currentConfigGroup = ["General"]; w.writeConfig("url", "desktop:/"); d.currentConfigGroup = ["General"]; d.writeConfig("tableCard", w.id); d.writeConfig("tableCardAdded", true); d.reloadConfig(); d.addWidget("org.ticktock.test.touch", 320, 480, 480, 160)' >/dev/null
waitcount "tick-tock-touch-widget: running" 0
sleep 3
place() { # PLUGIN: where it is shown, as "X Y W H"
    grep "widgets shown:.*$1@" "$log" | tail -n 1 | sed -n "s/.*$(echo "$1" | sed 's/\./\\./g')@\([0-9]*\),\([0-9]*\) \([0-9]*\)x\([0-9]*\).*/\1 \2 \3 \4/p"
}
echo "places=$(grep 'widgets shown:.*@' "$log" | tail -n 1 | sed 's/.*widgets shown: //')" >>"$r"
# Any pie of plasmashell's closed, and context pies' too.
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
    [ -n "${cp_pid:-}" ] || return 0
    dbus-send --session --print-reply --dest=org.ticktock.ContextPies /ContextPies org.ticktock.ContextPies.Dismiss >/dev/null 2>&1
    for i in $(seq 1 25); do [ "$(cprop PieOpen)" = false ] && break; sleep 0.2; done
    sleep 0.5
}
# slide X0 Y0 X1 Y1: eight moves of touch point 0, the last one rested on.
slide() {
    p=""
    for i in 1 2 3 4 5 6 7 8; do p="$p touch-move 0 $(( $1 + ($3 - $1) * i / 8 )) $(( $2 + ($4 - $2) * i / 8 )) touch-frame sleep 40"; done
    echo "$p sleep 200"
}
launched() { wc -l <"$h/launched" | tr -d ' '; }
waitlaunch() { for i in $(seq 1 75); do [ "$(launched)" -gt "$1" ] && return 0; sleep 0.2; done; return 1; }
cprop() { dbus-send --session --print-reply=literal --dest=org.ticktock.ContextPies /ContextPies org.freedesktop.DBus.Properties.Get string:org.ticktock.ContextPies "string:$1" 2>&1 | tr -s ' \n' ' ' | sed 's/^ *variant *//; s/^[a-z]* //; s/ *$//'; }
waitpie() { for i in $(seq 1 75); do [ "$(cprop PieOpen)" = true ] && return 0; sleep 0.2; done; return 1; }
slice() { dbus-send --session --print-reply=literal --dest=org.ticktock.ContextPies /ContextPies org.ticktock.ContextPies.SlicePoint "string:$1" 2>/dev/null | tr -d ' \n'; }
# The calls the Table makes of context pies, in order, one line each.
calls() { # FIRST_LINE
    tail -n "+$1" "$h/calls.log" | awk '
        /^method call/ { if (line != "") print line; line = ""; if (match($0, /member=[A-Za-z]+/)) line = substr($0, RSTART + 7, RLENGTH - 7) }
        /^ +(string|int32|boolean)/ { v = $2; gsub(/"/, "", v); if (line != "") line = line " " v }
        END { if (line != "") print line }' | grep -E '^(ExpectStroke|Stroke|CancelStroke|ShowLauncherActions|ShowFileActions(Around)?)( |$)'
}
callsat() { echo $(( $(wc -l <"$h/calls.log") + 1 )); }
# What a stroke's calls were, in short: each kind once.
kinds() { calls "$1" | awk '{ k = $1; if (k == "Stroke") k = k ":" $(NF - 1) ":" $NF; if (k == "CancelStroke") k = k ":" $NF; if (k != last) printf "%s%s", (last == "" ? "" : " "), k; last = k }'; }

if [ -n "$TT_CONTEXTPIES" ] && [ -x "$TT_CONTEXTPIES" ]; then
    TICKTOCK_INPUT_MATRIX="$h/matrix.json" QML_IMPORT_PATH="$TT_QMLPATH" "$TT_CONTEXTPIES" >"$h/contextpies.log" 2>&1 &
    cp_pid=$!
    for i in $(seq 1 75); do
        dbus-send --session --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.NameHasOwner string:org.ticktock.ContextPies 2>/dev/null | grep -q true && break
        sleep 0.2
    done
    dbus-monitor --session "type='method_call',path='/ContextPies',interface='org.ticktock.ContextPies'" >"$h/calls.log" 2>/dev/null &
    mon=$!
    one_stroke=$(dbus-send --session --print-reply --dest=org.ticktock.ContextPies /ContextPies org.freedesktop.DBus.Introspectable.Introspect | grep -c 'ExpectStroke')
    echo "one_stroke=$one_stroke" >>"$r"

    # Its first pie is the slow one, past the Table's 5 s wait for an answer on
    # a busy computer (which opens the widget pie instead): one before the test.
    dbus-send --session --print-reply --reply-timeout=60000 --dest=org.ticktock.ContextPies /ContextPies org.ticktock.ContextPies.ShowLauncherActions string:tt-test-app int32:300 int32:300 >/dev/null 2>&1
    waitpie; sleep 1
    closeall

    # 1. The app icon.
    set -- $(place org.kde.plasma.icon)
    x=$(( $1 + $3 / 2 )); y=$(( $2 + $4 / 2 ))
    n=$(launched)
    "$TT_FAKE" sleep 150 touch-down 0 $x $y touch-frame sleep 80 touch-up 0 touch-frame sleep 300
    waitlaunch "$n"
    sleep 1
    echo "icon_tap=$(( $(launched) - n )) $(cprop PieOpen)" >>"$r"
    n=$(launched); c=$(callsat); wp=$(logged 'widget pie open at')
    "$TT_FAKE" sleep 150 touch-down 0 $x $y touch-frame sleep 900 touch-up 0 touch-frame sleep 300
    waitpie
    sleep 2 # an app that started would have left its line by now
    echo "icon_hold=$(cprop PieOpen) $(cprop Hub | sed 's/ ·.*//') launched=$(( $(launched) - n )) widget=$(( $(logged 'widget pie open at') - wp ))" >>"$r"
    echo "icon_hold_calls=$(kinds "$c")" >>"$r"
    # Open is a category: let go on it, its own slices are in the pie's place.
    open=$(slice id:open)
    root=$(cprop SliceIds)
    echo "open_slice=$open ids=$root" >>"$r"
    closeall
    ox=${open%,*}; oy=${open#*,}
    level() { [ "$(cprop SliceIds)" = "$root" ] && echo root || echo chosen; } # of the open pie
    n=$(launched); c=$(callsat)
    "$TT_FAKE" sleep 150 touch-down 0 $x $y touch-frame sleep 1500 $(slide $x $y "$ox" "$oy") touch-up 0 touch-frame sleep 300
    sleep 1.5
    echo "icon_stroke=launched=$(( $(launched) - n )) $(level) $(cprop SliceIds)" >>"$r"
    echo "icon_stroke_calls=$(kinds "$c")" >>"$r"
    echo "icon_stroke_end=$(calls "$c" | grep '^Stroke' | tail -n 1 | cut -d' ' -f3-4 | tr ' ' ',') at=$open" >>"$r"
    closeall
    # Moved away before the hold time, and held there: nothing, as before.
    n=$(launched); c=$(callsat); before=$(place org.kde.plasma.icon); pies=$(logged ' pie open at')
    "$TT_FAKE" sleep 150 touch-down 0 $x $y touch-frame sleep 60 touch-move 0 $(( x + 30 )) $(( y + 30 )) touch-frame sleep 40 \
        touch-move 0 $(( x + 90 )) $(( y + 90 )) touch-frame sleep 900 touch-up 0 touch-frame sleep 1500
    echo "icon_drag=launched=$(( $(launched) - n )) open=$(cprop PieOpen) calls=$(kinds "$c") pies=$(( $(logged ' pie open at') - pies )) $([ "$before" = "$(place org.kde.plasma.icon)" ] && echo stayed || echo moved)" >>"$r"
    # A second finger once the pie is open: nothing is chosen, it stays open.
    # It lands on the pie, context pies' own surface, so context pies ends the
    # stroke: the Table does not hear of it.
    n=$(launched); c=$(callsat)
    "$TT_FAKE" sleep 150 touch-down 0 $x $y touch-frame sleep 1500 $(slide $x $y "$ox" "$oy") \
        touch-down 1 1100 700 touch-frame sleep 200 touch-up 0 touch-frame sleep 100 touch-up 1 touch-frame sleep 1500
    echo "icon_two=launched=$(( $(launched) - n )) open=$(cprop PieOpen) $(level)" >>"$r"
    closeall

    # 2. The file in the card.
    for i in $(seq 1 75); do
        file=$(grep 'card items:' "$log" | tail -n 1 | sed 's/.*card items: //' | tr ';' '\n' | sed -n 's/^ *hello.txt@//p' | head -n 1)
        [ -n "$file" ] && break
        sleep 0.2
    done
    echo "file=$file" >>"$r"
    x=${file%,*}; y=${file#*,}
    c=$(callsat); asked=$(logged 'file pie asked for'); wp=$(logged 'widget pie open at')
    "$TT_FAKE" sleep 150 touch-down 0 "$x" "$y" touch-frame sleep 1200 touch-up 0 touch-frame sleep 300
    waitpie
    sleep 1
    echo "file_hold=$(cprop PieOpen) asked=$(( $(logged 'file pie asked for') - asked )) for=$(grep 'file pie asked for' "$log" | tail -n 1 | sed 's/.*: //') widget=$(( $(logged 'widget pie open at') - wp ))" >>"$r"
    echo "file_hold_calls=$(kinds "$c")" >>"$r"
    root=$(cprop SliceIds)
    fopen=$(slice id:open)
    echo "file_slice=$fopen ids=$root" >>"$r"
    closeall
    c=$(callsat)
    "$TT_FAKE" sleep 150 touch-down 0 "$x" "$y" touch-frame sleep 1500 $(slide "$x" "$y" "${fopen%,*}" "${fopen#*,}") touch-up 0 touch-frame sleep 1200
    echo "file_stroke_calls=$(kinds "$c")" >>"$r"
    echo "file_stroke_end=$(calls "$c" | grep '^Stroke' | tail -n 1 | cut -d' ' -f3-4 | tr ' ' ',') at=$fopen open=$(cprop PieOpen) $(level) $(cprop SliceIds)" >>"$r"
    closeall
    "$TT_FAKE" key 1 sleep 500
    c=$(callsat); asked=$(logged 'file pie asked for')
    "$TT_FAKE" sleep 150 touch-down 0 "$x" "$y" touch-frame sleep 60 touch-move 0 $(( x + 30 )) "$y" touch-frame sleep 40 \
        touch-move 0 $(( x + 120 )) "$y" touch-frame sleep 900 touch-up 0 touch-frame sleep 800
    echo "file_drag=asked=$(( $(logged 'file pie asked for') - asked )) calls=$(kinds "$c")" >>"$r"
    closeall
else
    echo "context=skipped (no context pies host)" >>"$r"
fi

# 3. The widget that takes touch itself.
said() { logged "tick-tock-touch-widget: $1"; }
set -- $(place org.ticktock.test.touch)
wx=$1; wy=$2; col=$(( $3 / 5 )); mid=$(( $2 + $4 / 2 ))
at() { echo $(( wx + col * $1 + col / 2 )); } # the middle of column N, from 0
hold_on() { # NAME COLUMN SAID: held and lifted there: widget pies opened, and how often the widget said SAID
    wp=$(logged 'widget pie open at'); s=$(said "$3")
    "$TT_FAKE" sleep 150 touch-down 0 "$(at "$2")" "$mid" touch-frame sleep 1100 touch-up 0 touch-frame sleep 800
    [ "$4" = 0 ] || waitcount 'widget pie open at' "$wp"
    echo "hold_$1=$(( $(logged 'widget pie open at') - wp )) $(( $(said "$3") - s ))" >>"$r"
    closeall
}
s=$(said 'button clicked')
"$TT_FAKE" sleep 150 touch-down 0 "$(at 0)" "$mid" touch-frame sleep 80 touch-up 0 touch-frame sleep 600
echo "tap_button=$(( $(said 'button clicked') - s ))" >>"$r"
hold_on button 0 'button clicked' 1
hold_on list 1 'list clicked' 1
s=$(said 'list scrolled on'); wp=$(logged 'widget pie open at')
"$TT_FAKE" sleep 150 touch-down 0 "$(at 1)" $(( mid + 60 )) touch-frame sleep 40 $(slide "$(at 1)" $(( mid + 60 )) "$(at 1)" $(( mid - 60 ))) sleep 500 touch-up 0 touch-frame sleep 1200
echo "flick_list=$(( $(logged 'widget pie open at') - wp )) $(( $(said 'list scrolled on') - s ))" >>"$r"
hold_on slider 2 'nothing' 0
s=$(said 'slider moved'); before=$(place org.ticktock.test.touch)
"$TT_FAKE" sleep 150 touch-down 0 "$(at 2)" $(( mid + 50 )) touch-frame sleep 40 $(slide "$(at 2)" $(( mid + 50 )) "$(at 2)" $(( mid - 50 ))) touch-up 0 touch-frame sleep 800
echo "slide_slider=$([ "$(said 'slider moved')" -gt "$s" ] && echo slid) $([ "$before" = "$(place org.ticktock.test.touch)" ] && echo stayed)" >>"$r"
hold_on text 3 'nothing' 0
hold_on own 4 'own hold' 0
echo "kept=$(grep 'the widget keeps the hold:' "$log" | sed 's/.*the hold: //' | tr '\n' ' ')" >>"$r"
# A second finger, on a slice of the widget pie the first one opened: neither
# chooses, and the pie stays open.
wp=$(logged 'widget pie open at'); shut=$(logged 'pie closed, reason'); s=$(logged ' chose ')
"$TT_FAKE" sleep 150 touch-down 0 "$(at 0)" "$mid" touch-frame sleep 1500 touch-down 1 "$(at 0)" $(( mid - 70 )) touch-frame sleep 120 \
    touch-up 1 touch-frame sleep 200 touch-up 0 touch-frame sleep 800
echo "two_widget=$(( $(logged 'widget pie open at') - wp )) chose=$(( $(logged ' chose ') - s )) closed=$(( $(logged 'pie closed, reason') - shut ))" >>"$r"
closeall
# Held, then dragged: it moves the widget, as before.
"$TT_FAKE" sleep 150 touch-down 0 "$(at 0)" "$mid" touch-frame sleep 900 $(slide "$(at 0)" "$mid" $(( $(at 0) + 160 )) "$mid") touch-up 0 touch-frame sleep 1500
placed=$(grep 'widget [0-9]* dropped at' "$log" | tail -n 1 | sed 's/.*dropped at \([0-9]*\),.*/\1/')
echo "hold_drag=$(( ${placed:-0} - wx )) chose=$(grep -c ' chose ' "$log")" >>"$r"
closeall
wx=${placed:-$wx}

# 4. The overlay. An icon's hold there first, then how long a hold is.
overlay() { dbus-send --session --print-reply --dest=org.kde.plasmashell /org/ticktock/Table/Overlay "org.ticktock.Table.Overlay.Summon" string: >/dev/null 2>&1; sleep 2; }
if [ -n "${cp_pid:-}" ]; then
    set -- $(place org.kde.plasma.icon)
    x=$(( $1 + $3 / 2 )); y=$(( $2 + $4 / 2 ))
    overlay
    n=$(launched); hid=$(logged 'widget overlay hidden')
    "$TT_FAKE" sleep 150 touch-down 0 $x $y touch-frame sleep 1000 touch-up 0 touch-frame sleep 300
    waitpie
    sleep 1
    echo "overlay_icon_hold=$(cprop PieOpen) launched=$(( $(launched) - n )) hidden=$(( $(logged 'widget overlay hidden') - hid ))" >>"$r"
    closeall
    [ "$(logged 'widget overlay hidden')" -gt "$hid" ] || overlay
fi
# A widget there cannot be moved, so the stroke goes on through its pie.
overlay
s=$(logged 'lockedWidgets true'); hid=$(logged 'widget overlay hidden'); before=$(place org.ticktock.test.touch)
"$TT_FAKE" sleep 150 touch-down 0 "$(at 0)" "$mid" touch-frame sleep 1500 $(slide "$(at 0)" "$mid" $(( $(at 0) + 70 )) "$mid") touch-up 0 touch-frame sleep 1500
echo "overlay_widget_stroke=$(( $(logged 'lockedWidgets true') - s )) hidden=$(( $(logged 'widget overlay hidden') - hid )) $([ "$before" = "$(place org.ticktock.test.touch)" ] && echo stayed)" >>"$r"
closeall
[ "$(logged 'widget overlay hidden')" -gt "$hid" ] || overlay
[ -z "${cp_pid:-}" ] || kill $mon $cp_pid 2>/dev/null
chord() { # HOLD_MS
    "$TT_KEYS" keydown 125 sleep 60 keydown 57 sleep "$1" keyup 57 sleep 40 keyup 125 sleep 1500
}
# The first chord's release tells the Table that KWin reports releases.
chord 80; chord 80
chord 900
echo "chord_900=$(logged 'held: every screen')" >>"$r"
chord 80
chord 2200
echo "chord_2200=$(logged 'held: every screen')" >>"$r"

echo "alive=$(kill -0 $pid 2>/dev/null && echo yes || echo no)" >>"$r"
kill $pid 2>/dev/null
wait $pid 2>/dev/null
exit 0
SESSION
chmod +x "$home/session.sh"

TT_HOME="$home" TT_E2E="$(cd "$(dirname "$0")" && pwd)" TT_QMLPATH="$QMLPATH" TT_FAKE="$FAKE" TT_KEYS="$KEYS" TT_WIDGET="$WIDGET" TT_CONTEXTPIES="$CONTEXTPIES" \
XDG_CONFIG_HOME="$home/config" XDG_DATA_HOME="$home/data" XDG_CACHE_HOME="$home/cache" XDG_STATE_HOME="$home/state" \
XDG_RUNTIME_DIR="$home/runtime" XDG_DATA_DIRS="$home/share:$STAGE:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" \
KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 LIBGL_ALWAYS_SOFTWARE=1 \
    timeout 300 dbus-run-session -- kwin_wayland --virtual --output-count 2 --width 1280 --height 800 --no-lockscreen \
    --exit-with-session "$home/session.sh" >"$home/kwin.log" 2>&1

echo "--- result"; cat "$home/result" 2>/dev/null
ok=1
check() { grep -Eq "$1" "$home/result" 2>/dev/null || { echo "FAIL: $2"; ok=0; }; }
check '^overlay_hold=1500 ms, spread hold 2000 ms$' "the overlay's holds are not the input matrix's shared timings"
if ! grep -q '^context=skipped' "$home/result" 2>/dev/null; then
    check '^icon_tap=1 false$' "a tap on an app icon did not start the app, or opened a pie"
    check '^icon_hold=true TT Test App launched=0 widget=0$' "a finger held on an app icon did not open the app's pie alone, or started the app"
    check '^icon_hold_calls=ExpectStroke ShowLauncherActions Stroke:false:true$' "an app icon held and lifted in place was not passed on as that"
    check '^icon_stroke_calls=ExpectStroke ShowLauncherActions Stroke:true:false Stroke:true:true$' "an app icon held, slid and lifted was not passed on as one stroke"
    check '^icon_stroke_end=([0-9]+,[0-9]+) at=\1$' "the stroke on an app icon did not end where the finger lifted"
    check '^icon_drag=launched=0 open=false calls= pies=0 stayed$' "a finger that moved off an app icon before the hold opened, started or moved something"
    check '^file_hold=true asked=1 for=hello\.txt widget=0$' "a finger held on a file did not open its file pie alone"
    check '^file_hold_calls=ExpectStroke ShowFileActionsAround Stroke:false:true$' "a file held and lifted in place was not passed on as that"
    check '^file_stroke_calls=ExpectStroke ShowFileActionsAround Stroke:true:false Stroke:true:true$' "a file held, slid and lifted was not passed on as one stroke"
    check '^file_stroke_end=([0-9]+,[0-9]+) at=\1 ' "the stroke on a file did not end where the finger lifted"
    check '^file_drag=asked=0 calls=$' "a finger that moved off a file before the hold opened its pie"
    check '^overlay_icon_hold=true launched=0 hidden=0$' "in the overlay, a finger held on an app icon did not open the app's pie, or closed the overlay"
    if grep -q '^one_stroke=0$' "$home/result"; then
        echo "note: this context pies has no ExpectStroke: its pies open as clicked, and the choice by one stroke is not checked"
    else
        check '^icon_stroke=launched=0 chosen ' "an app icon held, slid to its pie's Open and lifted did not choose it"
        check '^icon_two=launched=0 open=true root$' "a second finger did not end the stroke with nothing chosen and the pie open"
        check '^file_stroke_end=[^ ]* at=[^ ]* open=true chosen ' "a file held, slid to a slice and lifted did not choose it"
    fi
fi
check '^tap_button=1$' "a tap did not click the widget's button"
check '^hold_button=1 0$' "a finger held on a widget's button did not open the widget pie, or clicked the button"
check '^hold_list=1 0$' "a finger held on a widget's list did not open the widget pie, or clicked its item"
check '^flick_list=0 1$' "a widget's list did not scroll under a finger"
check '^hold_slider=0 0$' "a finger held on a slider opened the widget pie"
check '^slide_slider=slid stayed$' "a widget's slider did not slide under a finger"
check '^hold_text=0 0$' "a finger held in a text field opened the widget pie"
check '^hold_own=0 1$' "a widget's own press and hold did not stay its own"
check '^kept=slider text press-and-hold $' "the holds left to the widget were not the slider's, the text field's and its own"
check '^two_widget=1 chose=0 closed=0$' "a second finger on the widget pie chose, or closed it"
check '^hold_drag=1[4-7][0-9] chose=0$' "a widget held and then dragged did not move, or its pie chose"
check '^overlay_widget_stroke=1 hidden=0 stayed$' "in the overlay, a widget held, slid to a slice of its pie and lifted did not choose it"
check '^chord_900=0$' "Meta+Space held for less than the matrix's overlay hold opened every screen"
check '^chord_2200=1$' "Meta+Space held for longer than the matrix's overlay hold did not open every screen"
check '^alive=yes$' "plasmashell did not live through the test"
if [ "$ok" = 1 ]; then
    echo "ok: a finger held on an app icon, a file and a widget opens its pie, and the widgets' own touch works"
    exit 0
fi
echo "--- plasmashell (tick-tock lines and errors)"
grep -E "tick-tock|qml|QML|error|Error|warn" "$home/plasmashell.log" 2>/dev/null | grep -v "^$" | tail -n 60
echo "--- kwin"; grep -v '^dbus-daemon' "$home/kwin.log" | tail -n 10
failed=1
exit 1

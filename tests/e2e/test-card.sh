#!/bin/sh
# SPDX-FileCopyrightText: Tick-Tock contributors
# SPDX-License-Identifier: GPL-2.0-or-later
#
# The Table card (artbook rule 5.6) end to end, in a headless nested KWin:
#   1. the Table starts with no card (rule 5.3);
#   2. a file dragged from another window onto bare wallpaper adds the card,
#      Plasma's folder view on ~/Desktop, and lands in ~/Desktop through KIO
#      (here copied, chosen from KIO's menu);
#   3. a second file lands in the same card; no second card appears;
#   4. of two app launchers, RemoveLauncher takes off the one right-clicked
#      last, it stays off after a restart, and AddLauncher puts it back.
#
# Usage: test-card.sh <qml import path> <staged share dir> <shell package dir>
#                     <table shell files dir> <table-drag-source>
#                     <ticktock-fake-input> <input matrix> [<tick-tock-context-pies>]
# The last, optional: context pies' host, in the integration build; with it,
# a right-click on a file in the card opens its file pie.
set -u
QMLPATH="$1"; STAGE="$2"; SHELLPKG="$3"; SHELLFILES="$4"; WIDGET="$5"; FAKE="$6"; MATRIX="$7" # WIDGET: here the drag source
CONTEXTPIES="${8:-}"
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

# ~/Desktop of the nested session, inside the test's home.
printf 'XDG_DESKTOP_DIR="%s/Desktop"\n' "$home" >"$home/config/user-dirs.dirs"
mkdir -p "$home/files"
echo hello >"$home/files/hello.txt"
echo second >"$home/files/second.txt"
echo third >"$home/files/third.txt"
echo fourth >"$home/files/fourth.txt"
# An app for AddLauncher, found by KService (its cache is built at the first
# start, in this home).
mkdir -p "$home/data/applications" "$home/config/menus"
# KService indexes apps only through an applications menu, and a container may
# have none (CI's Ubuntu): the test brings its own, under either name.
for menu in applications.menu "${XDG_MENU_PREFIX:-plasma-}applications.menu"; do
    cat >"$home/config/menus/$menu" <<'MENU'
<!DOCTYPE Menu PUBLIC "-//freedesktop//DTD Menu 1.0//EN" "http://www.freedesktop.org/standards/menu-spec/1.0/menu.dtd">
<Menu><Name>Applications</Name><DefaultAppDirs/><Include><All/></Include></Menu>
MENU
done
printf '[Desktop Entry]\nType=Application\nName=TT Test App\nExec=true\nIcon=utilities-terminal\n' >"$home/data/applications/tt-test-app.desktop"
printf '[Desktop Entry]\nType=Application\nName=TT Other App\nExec=true\nIcon=utilities-terminal\n' >"$home/data/applications/tt-other-app.desktop"

cat >"$home/session.sh" <<'SESSION'
#!/bin/sh
export QT_QPA_PLATFORM=wayland
dbus-update-activation-environment WAYLAND_DISPLAY QT_QPA_PLATFORM XDG_RUNTIME_DIR XDG_CONFIG_HOME XDG_DATA_HOME XDG_DATA_DIRS \
    XDG_CACHE_HOME XDG_STATE_HOME LIBGL_ALWAYS_SOFTWARE 2>/dev/null
h="$TT_HOME"; r="$h/result"; log="$h/plasmashell.log"
. "$TT_E2E/pie.sh"
. "$TT_E2E/pull.sh"
. "$TT_E2E/launchers.sh"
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
    case "$answer" in *desktops=[1-9]*) break ;; esac
    kill -0 $pid 2>/dev/null || break
    sleep 1
done
echo "layout=$answer" >>"$r"
waitlog "widget overlay ready" 20
sleep 1
echo "cards_start=$(script 'print(desktops()[0].widgets("org.kde.plasma.folder").length)')" >>"$r"

# drop FILE X: a window offers FILE for dragging (copy only, as from a
# read-only place); a left-button drag takes it onto bare wallpaper at (X, 740)
# near the bottom of the screen. The window is 1280x560, so wherever KWin
# places it, (640, 300) is on it and y 740 is not. KIO asks Copy, Link or
# Cancel: Down and Enter choose Copy Here.
drop() {
    "$TT_WIDGET" "file://$h/files/$1" >"$h/drag-$1.log" 2>&1 &
    src=$!
    sleep 2
    "$TT_FAKE" move 640 300 sleep 300 down left sleep 200 move 640 330 sleep 80 move 640 400 sleep 80 move 640 500 sleep 80 \
        move "$2" 600 sleep 80 move "$2" 700 sleep 80 move "$2" 740 sleep 600 up left sleep 1200
    echo "menu_$1=$(grep -c 'landing' "$log")" >>"$r"
    n=$(grep -c 'KIO asks' "$log")
    for i in $(seq 1 50); do [ "$(grep -c 'KIO asks' "$log")" -gt "$n" ] && break; sleep 0.2; done
    sleep 2 # a slow machine: the menu takes keys a while after KIO asks
    "$TT_FAKE" key 108 sleep 300 key 28 sleep 1500
    kill $src 2>/dev/null
}

drop hello.txt 640
echo "card_added=$(grep -c 'Table card added' "$log")" >>"$r"
# It appears at the top right, 620 × 420, 120 px from the right edge and
# 150 px from the top (rule 5.6, artbook ed. 5.12): on 1280 × 800, x 540.
echo "card_geometry=$(grep 'Table card at' "$log" | tail -n 1 | sed 's/.*Table card at //')" >>"$r"
echo "landed_one=$(ls "$h/Desktop" 2>/dev/null | tr '\n' ' ')" >>"$r"
echo "source_kept=$(ls "$h/files" | tr '\n' ' ')" >>"$r"
# Bare wallpaper away from the card (top right) takes the second file into
# the same card.
drop second.txt 150
echo "landed_two=$(ls "$h/Desktop" 2>/dev/null | tr '\n' ' ')" >>"$r"

flick() {
    p=""
    for d in 30 70 120 180 260; do
        p="$p move $(awk -v x="$1" -v y="$2" -v a="$3" -v d="$d" 'BEGIN { r = a * 3.14159265 / 180; printf "%d %d", x + d * sin(r), y - d * cos(r) }') sleep 40"
    done
    echo "$p"
}
# choose X Y SLICE [ITEM]: the Table pie at (X, Y), a flick and a click on
# SLICE and, in its submenu, on ITEM; directions as the Table logs them.
# Each step waits for the log line that says the pie, or its submenu, is open
# (up to 15 s), not for a fixed time: a slow runner (Plasma 6.6 in CI) opens
# them late.
choose() {
    opened=$(grep -c 'Table pie open at' "$log")
    "$TT_FAKE" move "$1" "$2" sleep 300 click right sleep 300
    at=$(pie_slice 'Table pie open at' "$opened" "$3") || return 1
    subs=$(grep -c 'submenu .* open at' "$log")
    "$TT_FAKE" move "$1" "$2" sleep 100 $(flick "$1" "$2" "${at##* }") sleep 200 click left sleep 400
    if [ -n "${4:-}" ]; then
        waitcount 'submenu .* open at' "$subs"
        sleep 0.8
        # The item's own point (a child arc turns near an edge, so a
        # direction from the level's point can miss it); else a flick.
        pt=$(grep 'submenu .* points:' "$log" | tail -n 1 | sed 's/.*points: //' | tr ';' '\n' | sed -n "s/^$4=//p")
        if [ -n "$pt" ]; then
            "$TT_FAKE" move "${pt%,*}" "${pt#*,}" sleep 300 click left sleep 1500
        else
            at=$(pie_slice 'submenu .* open at' "$subs" "$4") || return 1
            "$TT_FAKE" move ${at% *} sleep 200 $(flick $at) sleep 200 click left sleep 1500
        fi
    else
        sleep 0.6
    fi
}

# New: Folder and File land in the card's folder (rule 5.6), created at once
# and then named in place: typing replaces the name (not a file's extension)
# and Enter keeps it.
choose 300 450 new folder
sleep 1
type_name() { # only into the rename editor (waited for, up to 15 s): keys on the bare Table start KRunner
    if waitcount 'renaming in the Table card' "$1"; then sleep 0.5; "$TT_FAKE" $2; fi
}
type_name 0 "key 30 sleep 80 key 48 sleep 300 key 28 sleep 1200"
choose 300 450 new file
sleep 1
type_name 1 "key 46 sleep 80 key 32 sleep 300 key 28 sleep 1200"
echo "renaming=$(grep -c 'renaming in the Table card' "$log")" >>"$r"
echo "created=$(ls "$h/Desktop" | tr '\n' ' ')" >>"$r"

# Paste: a file on the clipboard lands in the card's folder. No fixed waits:
# Paste is chosen only once the clipboard, read as plasmashell reads it,
# holds the URL, and the result is read once the paste job has finished.
"$TT_WIDGET" --copy "file://$h/files/third.txt" >"$h/copy.log" 2>&1 &
copier=$!
for i in $(seq 1 50); do grep -q 'on the clipboard' "$h/copy.log" && break; sleep 0.2; done
if timeout 20 "$TT_WIDGET" --has-clipboard "file://$h/files/third.txt" >>"$h/copy.log" 2>&1; then
    echo "clipboard=1" >>"$r"
else
    echo "clipboard=0" >>"$r"
fi
jobs_before=$(grep -c 'card job f' "$log")
choose 300 450 paste
for i in $(seq 1 75); do # up to 15 s for the job's result
    [ "$(grep -c 'card job f' "$log")" -gt "$jobs_before" ] && break
    grep -q 'nothing to paste' "$log" && break
    sleep 0.2
done
echo "paste_job=$(grep 'card job f' "$log" | tail -n +$((jobs_before + 1)) | head -n 1 | sed 's/.*tick-tock-table: //')" >>"$r"
echo "pasted=$(ls "$h/Desktop" | tr '\n' ' ')" >>"$r"
kill $copier 2>/dev/null

echo "cards=$(script 'print(desktops()[0].widgets("org.kde.plasma.folder").length)')" >>"$r"
echo "card_url=$(script 'var w = desktops()[0].widgets("org.kde.plasma.folder")[0]; w.currentConfigGroup = ["General"]; print(w.readConfig("url"))')" >>"$r"
echo "card_id=$(script 'var d = desktops()[0]; var w = d.widgets("org.kde.plasma.folder")[0]; d.currentConfigGroup = ["General"]; print(d.readConfig("tableCard") == w.id)')" >>"$r"

# A right-click on a file in the card opens context pies' file pie for it
# (exit check 5.5), not the card's widget pie; on blank space in the card the
# widget pie stays (the removal below). Needs context pies' host.
if [ -n "$TT_CONTEXTPIES" ] && [ -x "$TT_CONTEXTPIES" ]; then
    TICKTOCK_INPUT_MATRIX="$TT_MATRIX" QML_IMPORT_PATH="$TT_QMLPATH" "$TT_CONTEXTPIES" >"$h/contextpies.log" 2>&1 &
    cp_pid=$!
    # Up to 15 s for context pies to own its bus name (a slow runner starts it late).
    for i in $(seq 1 75); do
        dbus-send --session --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.NameHasOwner string:org.ticktock.ContextPies 2>/dev/null | grep -q true && break
        sleep 0.2
    done
    cprop() { dbus-send --session --print-reply=literal --dest=org.ticktock.ContextPies /ContextPies org.freedesktop.DBus.Properties.Get string:org.ticktock.ContextPies "string:$1" 2>&1 | tr -s ' \n' ' ' | sed 's/^ *variant *//; s/^[a-z]* //; s/ *$//'; }
    # The card's file item has a point once the card has laid its items out:
    # wait (up to 15 s) for a "card items:" line that names hello.txt, and
    # second.txt and third.txt for the selection below. third.txt came with
    # the paste: on a slow machine the card lays it out after the paste job
    # has reported, so an earlier line has no point for it.
    item_at() { echo "$items" | tr ';' '\n' | sed -n "s/^ *$1@//p" | head -n 1; }
    at=""; one=""; two=""
    for i in $(seq 1 75); do
        items=$(grep 'card items:' "$log" | tail -n 1 | sed 's/.*card items: //')
        at=$(item_at hello.txt); one=$(item_at second.txt); two=$(item_at third.txt)
        [ -n "$at" ] && [ -n "$one" ] && [ -n "$two" ] && break
        sleep 0.2
    done
    # Two other files selected with Ctrl: a right-click on one of them is for
    # both. Then the right-click on hello.txt, which is not selected, is for
    # it alone (Trash would take the others along).
    fp_before=$(grep -c 'file pie opened' "$log")
    asked_before=$(grep -c 'file pie asked for' "$log")
    if [ -z "$one" ] || [ -z "$two" ]; then
        missing="no point for second.txt or third.txt in: $items"
    else
        missing=""
        "$TT_FAKE" move "${one%,*}" "${one#*,}" sleep 400 click left sleep 400 \
            keydown 29 sleep 100 move "${two%,*}" "${two#*,}" sleep 400 click left sleep 200 keyup 29 sleep 400 click right
        waitcount 'file pie opened' "$fp_before" || true
        sleep 1
    fi
    if [ -n "$missing" ]; then
        echo "file_pie_selection=($missing)" >>"$r"
    else
        echo "file_pie_selection=$(grep 'file pie asked for' "$log" | tail -n "+$((asked_before + 1))" | tail -n 1 | sed 's/.*: //')" >>"$r"
    fi
    dbus-send --session --print-reply --dest=org.ticktock.ContextPies /ContextPies org.ticktock.ContextPies.Dismiss >/dev/null 2>&1
    for i in $(seq 1 25); do [ "$(cprop PieOpen)" = false ] && break; sleep 0.2; done
    sleep 0.5
    widget_before=$(grep -c 'widget pie open at' "$log")
    fp_before=$(grep -c 'file pie opened' "$log")
    if [ -n "$at" ]; then
        "$TT_FAKE" move "${at%,*}" "${at#*,}" sleep 400 click right
        # On the pie being open (up to 15 s), not a fixed time.
        waitcount 'file pie opened' "$fp_before" || true
        sleep 1
    fi
    echo "file_pie=$(( $(grep -c 'file pie opened' "$log") - fp_before )) $(cprop PieOpen) $(cprop Hub) widget=$(( $(grep -c 'widget pie open at' "$log") - widget_before ))" >>"$r"
    # Idle, the hub shows the pie's title (the file). Only once the pointer has
    # left the hub and come back is it aimed, and reads "Home".
    echo "file_pie_for=$(grep 'file pie asked for' "$log" | tail -n 1 | sed 's/.*: //')" >>"$r"
    # Far past the rim, then back onto the home dot: a hollow ring reads
    # "Home" only within a few pixels of the pie's own centre (rule 2.32),
    # which need not be the icon's logged position.
    center=$(cprop PieCenter)
    echo "file_pie_center=$center icon=$at" >>"$r"
    if [ -n "$center" ]; then
        x=${center%,*}; y=${center#*,}
        "$TT_FAKE" move $(( x - 300 )) "$y" sleep 600
        # Not checked: it tells a lost pointer from a missed dot in a CI log
        # (outside, the hub reads the aimed slice's name).
        echo "file_pie_hub_out=$(cprop Hub)" >>"$r"
        # Back by way of the opening, and every move held for a while: one
        # sent just before the fake pointer disconnects may never arrive.
        "$TT_FAKE" move $(( x - 40 )) "$y" sleep 200 move "$x" "$y" sleep 600
        for i in $(seq 1 25); do
            case "$(cprop Hub)" in Home*) break ;; esac
            sleep 0.4
            # Nudged within the dot, in case the move was lost.
            "$TT_FAKE" move $(( x + i % 2 )) "$y" sleep 300
        done
    fi
    echo "file_pie_hub_back=$(cprop Hub)" >>"$r"
    # How: as a ring around the icon (context pies' ShowFileActionsAround),
    # or at its middle with a context pies from before it.
    echo "file_pie_how=$(grep 'file pie opened' "$log" | tail -n 1 | sed 's/.*file pie opened *//')" >>"$r"
    dbus-send --session --print-reply --dest=org.ticktock.ContextPies /ContextPies org.ticktock.ContextPies.Dismiss >/dev/null 2>&1
    sleep 0.5
    kill $cp_pid 2>/dev/null
else
    echo "file_pie=skipped (no context pies host)" >>"$r"
fi

# A removed card stays removed (Dell test, 2026-12-01): Remove on its widget
# pie, pulled past the rim (rule 2.14), as in e2e.table; then plasmashell
# starts again. New and Paste are dimmed, since nothing would show what they
# make (live walk LW-68); a drop still lands in ~/Desktop, without adding
# the card back.
g=$(grep 'Table card at' "$log" | tail -n 1 | sed 's/.*Table card at //')
gx=${g%%,*}; rest=${g#*,}; gy=${rest%% *}; size=${rest#* }; gw=${size%x*}; gh=${size#*x}
cx=$((gx + gw / 2)); cy=$((gy + gh / 2))
pull_remove "$cx" "$cy"
echo "card_removed=$(grep -c 'chose remove widget.remove' "$log") $(script 'print(desktops()[0].widgets("org.kde.plasma.folder").length)')" >>"$r"
sleep 1
kill $pid 2>/dev/null
wait $pid 2>/dev/null
mv "$log" "$log.first"
QML_IMPORT_PATH="$TT_QMLPATH" TICKTOCK_INPUT_MATRIX="$TT_MATRIX" QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="js.debug=true;org.ticktock.table.info=true;qml.debug=true;org.ticktock.input.debug=true" \
    plasmashell --no-respawn -p org.ticktock.desktop >"$log" 2>&1 &
pid=$!
for i in $(seq 1 90); do
    case "$(script 'print("desktops=" + desktops().length)')" in *desktops=[1-9]*) break ;; esac
    kill -0 $pid 2>/dev/null || break
    sleep 1
done
waitlog "the Table is ready" 20
sleep 1
echo "cards_after_restart=$(script 'print(desktops()[0].widgets("org.kde.plasma.folder").length)')" >>"$r"
# The overlay's own applet is never a card on the Table (Dell test,
# 2026-12-01): after a restart the layout restores a container for every
# applet the Table has, the overlay's included, at 0,0. Nothing is shown
# (the card was removed above), a right-click at 48,48 opens the Table pie,
# not a widget pie, and an overlay applet removed by script comes back,
# unseen, with the overlay working.
waitlog "widgets shown" 10
echo "shown_after_restart=$(grep 'widgets shown' "$log" | tail -n 1 | sed 's/.*widgets shown: //')" >>"$r"
tp=$(grep -c 'Table pie open at' "$log"); wp=$(grep -c 'widget pie open at' "$log")
n=$(logged ' pie open at')
"$TT_FAKE" move 48 48 sleep 400 click right sleep 800 key 1 sleep 500
waitcount ' pie open at' "$n"
echo "corner_pie=$(( $(grep -c 'Table pie open at' "$log") - tp )) $(( $(grep -c 'widget pie open at' "$log") - wp ))" >>"$r"
ready=$(grep -c 'widget overlay ready' "$log")
script 'desktops()[0].widgets("org.ticktock.table.overlay")[0].remove()' >/dev/null
for i in $(seq 1 25); do [ "$(grep -c 'widget overlay ready' "$log")" -gt "$ready" ] && break; sleep 0.2; done
sleep 1.5
echo "overlay_readded=$(script 'print(desktops()[0].widgets("org.ticktock.table.overlay").length)') $(( $(grep -c 'widget overlay ready' "$log") - ready ))" >>"$r"
echo "shown_after_readd=$(grep 'widgets shown' "$log" | tail -n 1 | sed 's/.*widgets shown: //')" >>"$r"
opened=$(grep -c 'Table pie open at' "$log")
"$TT_FAKE" move 300 450 sleep 300 click right sleep 300
waitcount 'Table pie open at' "$opened"
sleep 0.5
echo "dimmed_no_card=$(grep 'Table pie dimmed:' "$log" | tail -n 1 | sed 's/.*dimmed: //')" >>"$r"
"$TT_FAKE" key 1 sleep 400
drop fourth.txt 150
echo "cards_after_drop=$(script 'print(desktops()[0].widgets("org.kde.plasma.folder").length)') $(ls "$h/Desktop" | grep -c '^fourth.txt$')" >>"$r"

# Pin ▸ Add to Table (exit check 5.5): context pies' app-icon pie calls
# org.ticktock.Table AddLauncher(app) on plasmashell's connection. The first
# call adds Plasma's launcher widget for the app; the same app again, and an
# app that is not installed, add nothing.
addl() { dbus-send --session --print-reply=literal --dest=org.kde.plasmashell /org/ticktock/Table org.ticktock.Table.AddLauncher "string:$1" 2>&1 | tr -s ' \n' ' ' | sed 's/^ *//; s/ *$//'; }
echo "launcher_add=$(addl tt-test-app) $(addl tt-test-app.desktop) $(addl no-such-app)" >>"$r"
sleep 2
echo "launchers=$(script 'var ws = desktops()[0].widgets("org.kde.plasma.icon"); var u = ""; for (var i = 0; i < ws.length; ++i) { ws[i].currentConfigGroup = ["General"]; u += " " + ws[i].readConfig("url"); } print(ws.length + u)')" >>"$r"
echo "launcher_shown=$(grep 'widgets shown' "$log" | tail -n 1 | grep -c 'org.kde.plasma.icon@')" >>"$r"

# A right-click on that launcher opens context pies' app-icon pie, not its
# widget pie; More's slice there opens the widget pie (maintainer decision,
# 2026-12-03). Needs context pies' ShowLauncherActions.
at=$(grep 'widgets shown' "$log" | tail -n 1 | sed -n 's/.*org\.kde\.plasma\.icon@\([0-9]*,[0-9]*\) \([0-9]*x[0-9]*\).*/\1 \2/p')
if [ -n "$TT_CONTEXTPIES" ] && [ -x "$TT_CONTEXTPIES" ] && [ -n "$at" ]; then
    TICKTOCK_INPUT_MATRIX="$TT_MATRIX" QML_IMPORT_PATH="$TT_QMLPATH" "$TT_CONTEXTPIES" >"$h/contextpies2.log" 2>&1 &
    cp_pid=$!
    for i in $(seq 1 50); do
        dbus-send --session --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.NameHasOwner string:org.ticktock.ContextPies 2>/dev/null | grep -q true && break
        sleep 0.2
    done
    slice() { dbus-send --session --print-reply=literal --dest=org.ticktock.ContextPies /ContextPies org.ticktock.ContextPies.SlicePoint "string:$1" 2>/dev/null | tr -d ' \n'; }
    pos=${at% *}; size=${at#* }
    wp=$(grep -c 'widget pie open at' "$log")
    asked=$(grep -c 'app pie \(opened by\|not opened\)' "$log")
    "$TT_FAKE" move $(( ${pos%,*} + ${size%x*} / 2 )) $(( ${pos#*,} + ${size#*x} / 2 )) sleep 400 click right
    # The Table logs how the pie opened when context pies answers, which a
    # context pies just started can take longer than 1.5 s to do (Ubuntu
    # 26.04 CI, pins round 24): wait for that line, bounded.
    waitcount 'app pie \(opened by\|not opened\)' "$asked"
    sleep 0.5
    how=$(grep 'app pie opened by' "$log" | tail -n 1 | sed 's/.*app pie opened by *//')
    echo "app_pie=$how $(( $(grep -c 'widget pie open at' "$log") - wp ))" >>"$r"
    # More, then its widget-pie slice (each a click on the slice, once
    # context pies shows it).
    for label in More 'Widget actions'; do
        p=
        for i in $(seq 1 25); do p=$(slice "$label"); [ -n "$p" ] && break; sleep 0.2; done
        [ -n "$p" ] && "$TT_FAKE" move "${p%,*}" "${p#*,}" sleep 300 click left sleep 1000
    done
    waitcount 'widget pie open at' "$wp"
    echo "app_pie_widget=$(( $(grep -c 'widget pie open at' "$log") - wp ))" >>"$r"
    "$TT_FAKE" key 1 sleep 300
    kill $cp_pid 2>/dev/null
    wait $cp_pid 2>/dev/null

    # RemoveLauncher(app), the app-icon pie's way to take a launcher off the
    # Table (the maintainer, 2026-12-31). A second app's launcher joins the
    # first; the last right-click was on the first.
    start_contextpies
    table_call AddLauncher tt-other-app >/dev/null
    sleep 2
    echo "remove_from=$(launchers_on)" >>"$r"
    echo "remove_not_clicked=$(table_call CanRemoveLauncher tt-other-app) $(table_call RemoveLauncher tt-other-app) $(launchers_on)" >>"$r"
    echo "remove_click=$(click_launcher tt-other-app)" >>"$r"
    dismiss_pie
    # With widgets locked nothing goes; unlocked, that launcher does, once.
    script 'desktops()[0].locked = true' >/dev/null
    echo "remove_locked=$(table_call CanRemoveLauncher tt-other-app) $(table_call RemoveLauncher tt-other-app) $(launchers_on)" >>"$r"
    script 'desktops()[0].locked = false' >/dev/null
    echo "remove_first_app=$(table_call RemoveLauncher tt-test-app) $(launchers_on)" >>"$r"
    echo "remove_done=$(table_call CanRemoveLauncher tt-other-app) $(table_call RemoveLauncher tt-other-app.desktop) $(launchers_on)" >>"$r"
    echo "remove_again=$(table_call RemoveLauncher tt-other-app) $(launchers_on)" >>"$r"
    stop_contextpies
    # Still gone when plasmashell starts again; Add to Table puts it back.
    sleep 1
    kill $pid 2>/dev/null
    wait $pid 2>/dev/null
    mv "$log" "$log.second"
    QML_IMPORT_PATH="$TT_QMLPATH" TICKTOCK_INPUT_MATRIX="$TT_MATRIX" QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="js.debug=true;org.ticktock.table.info=true;qml.debug=true;org.ticktock.input.debug=true" \
        plasmashell --no-respawn -p org.ticktock.desktop >"$log" 2>&1 &
    pid=$!
    waitlog "the Table is ready" 90
    waitlog "widgets shown" 10
    echo "remove_restart=$(launchers_on)" >>"$r"
    echo "remove_put_back=$(table_call AddLauncher tt-other-app) $(launchers_on)" >>"$r"
    # The same through the pie, once context pies has the slice: Remove (a
    # click), then Remove from Table, pulled past the rim (rule 2.14).
    sleep 2
    start_contextpies
    click_launcher tt-other-app >/dev/null
    at=$(slice_point id:remove) && "$TT_FAKE" move $at sleep 300 click left sleep 800
    if at=$(slice_point id:remove-from-table); then
        # shellcheck disable=SC2086 # numbers
        "$TT_FAKE" move $at sleep 300 click left sleep 600
        echo "remove_pie_click=$(launchers_on)" >>"$r"
        center=$(dbus-send --session --print-reply=literal --dest=org.ticktock.ContextPies /ContextPies org.freedesktop.DBus.Properties.Get string:org.ticktock.ContextPies string:LevelCenter 2>&1 | tr -d ' \n' | sed 's/^variant//')
        # shellcheck disable=SC2046 # its arguments
        "$TT_FAKE" $(pull_args "${center%,*}" "${center#*,}" 180)
        for i in $(seq 1 25); do [ "$(launchers_on)" = tt-test-app ] && break; sleep 0.2; done
        echo "remove_pie_pull=$(launchers_on)" >>"$r"
    else
        echo "remove_pie_pull=skipped (this context pies has no Remove from Table)" >>"$r"
    fi
    stop_contextpies
else
    echo "app_pie=skipped (no context pies host)" >>"$r"
fi

kill $pid 2>/dev/null
wait $pid 2>/dev/null
exit 0
SESSION
chmod +x "$home/session.sh"

TT_HOME="$home" TT_E2E="$(cd "$(dirname "$0")" && pwd)" TT_QMLPATH="$QMLPATH" TT_MATRIX="$MATRIX" TT_FAKE="$FAKE" TT_WIDGET="$WIDGET" TT_CONTEXTPIES="$CONTEXTPIES" \
XDG_CONFIG_HOME="$home/config" XDG_DATA_HOME="$home/data" XDG_CACHE_HOME="$home/cache" XDG_STATE_HOME="$home/state" \
XDG_RUNTIME_DIR="$home/runtime" XDG_DATA_DIRS="$home/share:$STAGE:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" \
KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 LIBGL_ALWAYS_SOFTWARE=1 \
    timeout 390 dbus-run-session -- kwin_wayland --virtual --width 1280 --height 800 --no-lockscreen \
    --exit-with-session "$home/session.sh" >"$home/kwin.log" 2>&1

echo "--- result"; cat "$home/result" 2>/dev/null
ok=1
check() { grep -Eq "$1" "$home/result" 2>/dev/null || { echo "FAIL: $2"; ok=0; }; }
if grep -q '^no_slice=' "$home/result" 2>/dev/null; then sed -n 's/^no_slice=/FAIL: slice /p' "$home/result"; ok=0; fi
check '^cards_start= ?0$' "the Table did not start without a card"
check '^menu_hello.txt=1$' "the drop on bare wallpaper did not reach the Table card"
check '^card_added=1$' "the first drop did not add the Table card"
# Within one cell of the drawn place and size: the Table's layout snaps
# widgets to its 16 px grid (Plasma's, as on its own desktop).
if ! grep '^card_geometry=' "$home/result" | sed 's/[^0-9]/ /g' | awk '{ exit !(NF == 4 && ($1-540)^2 <= 256 && ($2-150)^2 <= 256 && ($3-620)^2 <= 256 && ($4-420)^2 <= 256) }'; then
    echo "FAIL: the Table card did not appear at the top right at 620 × 420 (120 px from the right, 150 px from the top)"; ok=0
fi
check '^landed_one=hello.txt $' "the first file did not land in ~/Desktop"
check '^source_kept=fourth.txt hello.txt second.txt third.txt $' "Copy Here did not leave the source file in place"
check '^landed_two=hello.txt second.txt $' "the second file did not land in ~/Desktop"
check '^renaming=2$' "New folder and New file did not open the card's inline rename"
check '^created=ab cd.txt hello.txt second.txt $' "New folder and New file were not created and named in place in ~/Desktop"
check '^clipboard=1$' "the clipboard did not offer the copied file to plasmashell"
check '^paste_job=card job finished$' "the paste job did not finish without error"
check '^pasted=ab cd.txt hello.txt second.txt third.txt $' "Paste did not land the copied file in ~/Desktop"
check '^cards= ?1$' "there is not exactly one Table card"
check '^card_url= ?desktop:/' "the card does not show the desktop folder"
check '^card_id= ?true' "the Table does not know its card"
check '^file_pie=(skipped|1 true hello\.txt( .*)? widget=0)' "a right-click on a file in the Table card did not open its file pie (context pies)"
check '^(file_pie=skipped|file_pie_selection=second\.txt, third\.txt$)' "a right-click on one of two selected files did not open the file pie for both"
check '^(file_pie=skipped|file_pie_for=hello\.txt$)' "the file pie was not asked for hello.txt alone"
check '^(file_pie=skipped|file_pie_hub_back=Home( .*)?)$' "the file pie's hub did not read Home after the pointer left it and came back"
check '^card_removed=1 +0$' "Remove on the card's widget pie did not remove the card"
check '^cards_after_restart= ?0$' "the removed Table card came back when plasmashell started again"
check '^shown_after_restart=none$' "after a restart the Table shows a widget it should not (the overlay's applet as a card?)"
check '^corner_pie=1 0$' "a right-click at 48,48 after a restart did not open the Table pie (a hidden widget there?)"
check '^overlay_readded= ?1 1$' "the overlay's applet, removed, did not come back"
check '^shown_after_readd=none$' "the overlay's applet came back as a visible card"
check '^launcher_add=boolean true boolean false boolean false$' "AddLauncher did not add the app's launcher once, or added a duplicate or an app that is not installed"
check '^launchers= ?1 file://.*/tt-test-app\.desktop' "the Table does not hold exactly one launcher for the app"
check '^launcher_shown=1$' "the launcher is not shown on the Table"
if grep -q '^app_pie=ShowAppActions ' "$home/result"; then
    echo "note: this context pies has no ShowLauncherActions: the widget-pie slice is not checked"
else
    check '^app_pie=(skipped|ShowLauncherActions 0$)' "a right-click on a launcher did not open the app-icon pie alone"
    if ! grep -q '^app_pie=skipped' "$home/result"; then
        check '^app_pie_widget=1$' "More's slice did not open the launcher's widget pie"
        check '^remove_from=tt-other-app,tt-test-app$' "the Table does not hold the two test launchers"
        check '^remove_not_clicked=boolean false boolean false tt-other-app,tt-test-app$' "RemoveLauncher took off a launcher that was not the last right-clicked"
        check '^remove_click=yes$' "a right-click on the second launcher did not open its app-icon pie"
        check '^remove_locked=boolean false boolean false tt-other-app,tt-test-app$' "RemoveLauncher took off a launcher with widgets locked"
        check '^remove_first_app=boolean false tt-other-app,tt-test-app$' "RemoveLauncher for the app not right-clicked took a launcher off"
        check '^remove_done=boolean true boolean true tt-test-app$' "RemoveLauncher did not take off the right-clicked launcher alone"
        check '^remove_again=boolean false tt-test-app$' "a second RemoveLauncher did not say there is nothing to remove"
        check '^remove_restart=tt-test-app$' "the removed launcher came back when plasmashell started again"
        if ! grep -q '^remove_pie_pull=skipped' "$home/result"; then
            check '^remove_pie_click=tt-other-app,tt-test-app$' "a click on the app-icon pie's Remove from Table took the launcher off (it must be pulled)"
            check '^remove_pie_pull=tt-test-app$' "the app-icon pie's Remove from Table, pulled past the rim, did not take the right-clicked launcher off"
        fi
        check '^remove_put_back=boolean true tt-other-app,tt-test-app$' "AddLauncher did not put the removed launcher back"
    fi
fi
check '^cards_after_drop= ?0 1$' "a drop added the removed Table card back, or did not land in ~/Desktop"
check '^dimmed_no_card=(.*,)?paste,new(,.*)?$' "with the Table card removed, Paste and New were not dimmed (LW-68)"
if [ "$ok" = 1 ]; then
    echo "ok: the first dropped file added the Table card and landed in ~/Desktop; the second landed in the same card"
    exit 0
fi
echo "--- plasmashell (tick-tock lines and errors)"
grep -E "tick-tock|qml|QML|error|Error|warn|kf.kio" "$home/plasmashell.log" 2>/dev/null | grep -v "^$" | tail -n 40
echo "--- drag source"; cat "$home"/drag-*.log 2>/dev/null | tail -n 10
echo "--- kwin"; grep -v '^dbus-daemon' "$home/kwin.log" | tail -n 10
failed=1
exit 1

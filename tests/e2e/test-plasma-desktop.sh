#!/bin/sh
# SPDX-FileCopyrightText: Tick-Tock contributors
# SPDX-License-Identifier: GPL-2.0-or-later
#
# The Table pie on Plasma's own desktop (the maintainer, 2026-12-17), end to
# end in a headless nested KWin:
#   1. plasmashell starts the Tick-Tock shell package: the Table;
#   2. the screen's layout becomes Plasma's own "Desktop"
#      (org.kde.desktopcontainment), as the Layout choice in the Table's
#      settings leaves it saved, and plasmashell starts again;
#   3. the Table's containment action puts the Table pie over it: a
#      right-click on bare desktop opens the Table pie, with Settings
#      holding Plasma's own menu; the Menu key and a touch press and hold
#      open it too; New ▸ Folder lands on the desktop, named in place;
#   4. a right-click on a file icon opens context pies' file pie for it, not
#      the Table pie (with context pies' host in the build); pushed off the
#      icon to fit on screen, it aims nothing until the pointer moves;
#   5. RemoveLauncher takes a right-clicked app launcher off it.
#
# Usage: test-plasma-desktop.sh <qml import and plugin path> <staged share dir>
#                               <shell package dir> <table shell files dir>
#                               <ticktock-fake-input> <input matrix>
#                               [<tick-tock-context-pies>]
set -u
QMLPATH="$1"; STAGE="$2"; SHELLPKG="$3"; SHELLFILES="$4"; FAKE="$5"; MATRIX="$6"
CONTEXTPIES="${7:-}"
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

# An app for the touch hold on a launcher, which leaves a line each time it
# starts; KService finds apps only through an applications menu.
mkdir -p "$home/data/applications" "$home/config/menus"
for menu in applications.menu "${XDG_MENU_PREFIX:-plasma-}applications.menu"; do
    echo '<!DOCTYPE Menu PUBLIC "-//freedesktop//DTD Menu 1.0//EN" "http://www.freedesktop.org/standards/menu-spec/1.0/menu.dtd"><Menu><Name>Applications</Name><DefaultAppDirs/><Include><All/></Include></Menu>' \
        >"$home/config/menus/$menu"
done
printf '#!/bin/sh\necho started >>"%s/launched"\n' "$home" >"$home/app.sh"
chmod +x "$home/app.sh"; : >"$home/launched"
printf '[Desktop Entry]\nType=Application\nName=TT Touch App\nExec="%s/app.sh"\nIcon=utilities-terminal\n' "$home" >"$home/data/applications/tt-touch-app.desktop"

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
# This project's layout.js and defaults over the shell's: the defaults set
# the desktops' right-button action to the Table pie (org.ticktock.tablepie).
cp "$SHELLFILES/layout.js" "$SHELLFILES/defaults" "$pkg/contents/"

# ~/Desktop of the nested session, with one file for Plasma's folder view.
printf 'XDG_DESKTOP_DIR="%s/Desktop"\n' "$home" >"$home/config/user-dirs.dirs"
mkdir -p "$home/Desktop"
echo hello >"$home/Desktop/hello.txt"
# An app for AddLauncher (as in test-card.sh).
mkdir -p "$home/data/applications" "$home/config/menus"
for menu in applications.menu "${XDG_MENU_PREFIX:-plasma-}applications.menu"; do
    cat >"$home/config/menus/$menu" <<'MENU'
<!DOCTYPE Menu PUBLIC "-//freedesktop//DTD Menu 1.0//EN" "http://www.freedesktop.org/standards/menu-spec/1.0/menu.dtd">
<Menu><Name>Applications</Name><DefaultAppDirs/><Include><All/></Include></Menu>
MENU
done
printf '[Desktop Entry]\nType=Application\nName=TT Test App\nExec=true\nIcon=utilities-terminal\n' >"$home/data/applications/tt-test-app.desktop"

cat >"$home/session.sh" <<'SESSION'
#!/bin/sh
export QT_QPA_PLATFORM=wayland
dbus-update-activation-environment WAYLAND_DISPLAY QT_QPA_PLATFORM XDG_RUNTIME_DIR XDG_CONFIG_HOME XDG_DATA_HOME XDG_DATA_DIRS \
    XDG_CACHE_HOME XDG_STATE_HOME LIBGL_ALWAYS_SOFTWARE 2>/dev/null
h="$TT_HOME"; r="$h/result"; log="$h/plasmashell.log"
. "$TT_E2E/pie.sh"
. "$TT_E2E/launchers.sh"
hold_pointer # one fake input device for the whole session (pie.sh)
script() {
    dbus-send --session --print-reply=literal --dest=org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "string:$1" 2>&1 | tr -s ' \n' ' '
}
waitlog() { # pattern seconds
    for i in $(seq 1 $(($2 * 5))); do grep -q "$1" "$log" 2>/dev/null && return 0; sleep 0.2; done; return 1
}
start_shell() {
    # The build's bin folder holds the QML modules and, under
    # plasma/containmentactions, the Table pie's containment action.
    QT_PLUGIN_PATH="$TT_QMLPATH${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}" QML_IMPORT_PATH="$TT_QMLPATH" TICKTOCK_INPUT_MATRIX="$TT_MATRIX" QT_FORCE_STDERR_LOGGING=1 \
        QT_LOGGING_RULES="js.debug=true;org.ticktock.table.info=true;qml.debug=true;org.ticktock.input.debug=true" \
        plasmashell --no-respawn -p org.ticktock.desktop >"$log" 2>&1 &
    pid=$!
    for i in $(seq 1 90); do
        case "$(script 'print("desktops=" + desktops().length)')" in *desktops=[1-9]*) break ;; esac
        kill -0 $pid 2>/dev/null || break
        sleep 1
    done
}

# 1. The Table, as the shell package lays it out.
start_shell
waitlog "the Table is ready" 30
sleep 1
echo "first=$(script 'print(desktops()[0].type)')" >>"$r"
kill $pid 2>/dev/null
wait $pid 2>/dev/null
mv "$log" "$log.table"

# 2. The screen's layout becomes one of Plasma's own. Plasma's Layout choice
# (ShellCorona::setContainmentTypeForScreen) makes a containment of that
# plugin with the Table's settings and moves the Table's applets to it (its
# overlay applet included); saved, it is this.
cfg="$XDG_CONFIG_HOME/plasma-org.ticktock.desktop-appletsrc"
switch_to() { # PLUGIN NAME
    sed -i "s/^plugin=\(org\.ticktock\.table\|org\.kde\.desktopcontainment\|org\.kde\.plasma\.folder\)$/plugin=$1/" "$cfg"
    echo "switched_$2=$(grep -c "^plugin=$1\$" "$cfg")" >>"$r"
    start_shell
    waitlog "the Table pie is ready on Plasma's desktop" 30
    echo "layout_$2=$(script 'print(desktops()[0].type)')" >>"$r"
    echo "ready_$2=$(grep -c "the Table pie is ready on Plasma's desktop" "$log")" >>"$r"
    waitlog "the Table's overlay applet is hidden" 10
    echo "overlay_hidden_$2=$(grep -c "the Table's overlay applet is hidden" "$log")" >>"$r"
}
stop_shell() { # NAME
    kill $pid 2>/dev/null
    wait $pid 2>/dev/null
    mv "$log" "$log.$1"
}

flick() {
    p=""
    for d in 30 70 120 180 260; do
        p="$p move $(awk -v x="$1" -v y="$2" -v a="$3" -v d="$d" 'BEGIN { r = a * 3.14159265 / 180; printf "%d %d", x + d * sin(r), y - d * cos(r) }') sleep 40"
    done
    echo "$p"
}
# Esc until no pie of plasmashell's is open.
closeall() {
    for i in 1 2 3 4 5; do
        o=$(grep -n 'pie open at' "$log" | tail -n 1 | cut -d: -f1); c=$(grep -n 'pie closed, reason' "$log" | tail -n 1 | cut -d: -f1)
        [ "${c:-0}" -ge "${o:-0}" ] && break
        "$TT_FAKE" key 1 sleep 600
    done
}
# bare NAME X Y: a right-click on bare desktop at (X, Y): the Table pie there.
bare() {
    n=$(logged 'Table pie open at')
    "$TT_FAKE" sleep 150 move "$2" "$3" sleep 300 click right sleep 300
    waitcount 'Table pie open at' "$n"
    echo "bare_$1=$(grep 'Table pie open at' "$log" | tail -n +$((n + 1)) | head -n 1 | sed 's/.*open at \([0-9]*,[0-9]*\):\(.*\) hub \(.*\)/\1 \2 \3/' | sed 's/@[0-9]*//g')" >>"$r"
    echo "bare_dimmed_$1=$(grep 'Table pie dimmed:' "$log" | tail -n 1 | sed 's/.*dimmed: //')" >>"$r"
}
# open_sub X Y SLICE: in the Table pie just opened at (X, Y), a flick and a
# click on SLICE; waits for its submenu.
open_sub() {
    at=$(pie_slice 'Table pie open at' "$n" "$3")
    subs=$(logged 'submenu .* open at')
    if [ -n "$at" ]; then
        "$TT_FAKE" move "$1" "$2" sleep 100 $(flick $at) sleep 200 click left sleep 400
        waitcount 'submenu .* open at' "$subs"
        sleep 0.8
    fi
}
# sub_click ITEM: a click on ITEM of the submenu just opened.
sub_click() {
    pt=$(grep 'submenu .* points:' "$log" | tail -n 1 | sed 's/.*points: //' | tr ';' '\n' | sed -n "s/^$1=//p")
    [ -n "$pt" ] && "$TT_FAKE" move "${pt%,*}" "${pt#*,}" sleep 300 click left sleep 1500
}

# 2a. Plasma's "Desktop" layout: no icons, no folder.
switch_to org.kde.desktopcontainment desktop
bare desktop 900 520
# Settings is a category here: Desktop settings… and Plasma's menu.
open_sub 900 520 settings
echo "settings=$(grep 'submenu .* open at' "$log" | tail -n +$((subs + 1)) | head -n 1 | sed 's/.*open at [0-9]*,[0-9]*://' | sed 's/@[0-9]*//g')" >>"$r"
pm=$(logged "Plasma's menu opened")
sub_click plasma-menu
waitcount "Plasma's menu opened" "$pm"
# Still up a second later (a popup KWin refused would close at once), then Esc.
sleep 1
echo "plasma_menu=$(grep "Plasma's menu opened" "$log" | tail -n +$((pm + 1)) | head -n 1 | sed 's/.*with \([0-9]*\) entries.*/\1/') closed=$(grep -c "Plasma's menu closed" "$log")" >>"$r"
"$TT_FAKE" key 1 sleep 600
echo "plasma_menu_esc=$(grep -c "Plasma's menu closed" "$log")" >>"$r"
closeall
# The Menu key, nothing selected: Plasma passes it to the containment
# action (or, when the input area still holds the focus a pie gave it, the
# input area takes it); the Table pie opens at the middle of the desktop
# (rule 2.18).
n=$(logged 'Table pie open at')
"$TT_FAKE" move 1100 700 sleep 300 click left sleep 400 key 127 sleep 900
waitcount 'Table pie open at' "$n"
echo "menu_key=$(grep 'Table pie open at' "$log" | tail -n +$((n + 1)) | head -n 1 | sed 's/.*open at \([0-9]*,[0-9]*\):.*/\1/') $(grep -c 'containment action at .*(keyboard)' "$log")" >>"$r"
closeall
stop_shell desktop

# 2b. Plasma's "Folder View" layout, its default: ~/Desktop's icons.
switch_to org.kde.plasma.folder folder
# The folder view lists hello.txt: wait (up to 20 s) for its place.
icon=""
for i in $(seq 1 100); do
    icon=$(grep "on Plasma's desktop: icons:" "$log" | tail -n 1 | sed 's/.*icons: //' | tr ';' '\n' | sed -n 's/^ *hello.txt@//p' | head -n 1)
    [ -n "$icon" ] && break
    sleep 0.2
done
echo "icon=$icon" >>"$r"
bare folder 900 520
closeall

# A touch press and hold on bare desktop: the Table pie (the touch screen's
# context summon), not Plasma's edit mode.
n=$(logged 'Table pie open at')
"$TT_FAKE" sleep 150 touch-down 0 800 300 touch-frame sleep 1200 touch-up 0 touch-frame sleep 900
waitcount 'Table pie open at' "$n"
echo "touch_hold=$(( $(logged 'Table pie open at') - n )) $(grep 'Table pie open at' "$log" | tail -n 1 | sed 's/.*open at \([0-9]*,[0-9]*\):.*/\1/')" >>"$r"
closeall

# The home pie's Context slice where no window is (ShowTablePieAt): the
# Table pie at that point here too.
n=$(logged 'Table pie open at')
dbus-send --session --print-reply --dest=org.kde.plasmashell /org/ticktock/Table org.ticktock.Table.ShowTablePieAt int32:700 int32:600 >/dev/null 2>&1
waitcount 'Table pie open at' "$n"
echo "context_slice=$(grep 'Table pie open at' "$log" | tail -n +$((n + 1)) | head -n 1 | sed 's/.*open at \([0-9]*,[0-9]*\):.*/\1/')" >>"$r"
closeall

# A widget on Plasma's desktop: its widget pie, with what only the Table
# keeps (Lock in place, Overlay only) dimmed.
script 'desktops()[0].addWidget("org.kde.plasma.digitalclock", 760, 120, 300, 160)' >/dev/null
sleep 3
wp=$(logged 'widget pie open at')
"$TT_FAKE" move 900 200 sleep 300 click right sleep 300
waitcount 'widget pie open at' "$wp"
echo "widget_pie=$(( $(logged 'widget pie open at') - wp )) $(grep 'widget pie dimmed:' "$log" | tail -n 1 | sed 's/.*dimmed: //')" >>"$r"
closeall

# Meta+Space's own path (the overlay applet's global shortcut, which came
# along): the overlay is the Table's, so nothing opens, and nothing breaks.
oid=$(script 'print(desktops()[0].widgets("org.ticktock.table.overlay")[0].id)' | tr -d ' ')
shown=$(logged 'widget overlay shown')
dbus-send --session --print-reply --dest=org.kde.kglobalaccel /component/plasmashell \
    org.kde.kglobalaccel.Component.invokeShortcut "string:activate widget $oid" >/dev/null 2>&1
sleep 1.5
echo "overlay_key=${oid:-none} $(( $(logged 'widget overlay shown') - shown ))" >>"$r"

# New ▸ Folder: made in ~/Desktop at once and named in place in Plasma's
# folder view, as in the Table card.
n=$(logged 'Table pie open at')
"$TT_FAKE" move 900 520 sleep 300 click right sleep 300
open_sub 900 520 new
sub_click folder
if waitcount "on Plasma's desktop: renaming" 0; then
    sleep 0.5
    "$TT_FAKE" key 30 sleep 80 key 48 sleep 300 key 28 sleep 1500
fi
echo "renamed=$(grep -c "on Plasma's desktop: renaming" "$log")" >>"$r"
echo "created=$(ls "$h/Desktop" | tr '\n' ' ')" >>"$r"
closeall

# 4. A right-click on a file icon: context pies' file pie for it, not the
# Table pie.
if [ -n "$TT_CONTEXTPIES" ] && [ -x "$TT_CONTEXTPIES" ] && [ -n "$icon" ]; then
    TICKTOCK_INPUT_MATRIX="$TT_MATRIX" QML_IMPORT_PATH="$TT_QMLPATH" "$TT_CONTEXTPIES" >"$h/contextpies.log" 2>&1 &
    cp_pid=$!
    for i in $(seq 1 75); do
        dbus-send --session --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.NameHasOwner string:org.ticktock.ContextPies 2>/dev/null | grep -q true && break
        sleep 0.2
    done
    cprop() { dbus-send --session --print-reply=literal --dest=org.ticktock.ContextPies /ContextPies org.freedesktop.DBus.Properties.Get string:org.ticktock.ContextPies "string:$1" 2>&1 | tr -s ' \n' ' ' | sed 's/^ *variant *//; s/^[a-z]* //; s/ *$//'; }
    # Where hello.txt is now: New ▸ Folder put its folder first.
    icon=$(grep "on Plasma's desktop: icons:" "$log" | tail -n 1 | sed 's/.*icons: //' | tr ';' '\n' | sed -n 's/^ *hello.txt@//p' | head -n 1)
    tp=$(logged 'Table pie open at')
    fp=$(logged "on Plasma's desktop: file pie opened")
    "$TT_FAKE" move "${icon%,*}" "${icon#*,}" sleep 400 click right
    waitcount "on Plasma's desktop: file pie opened" "$fp" || true
    sleep 1
    # Whose pie it is: its root's label.
    echo "file_pie=$(( $(logged "on Plasma's desktop: file pie opened") - fp )) $(cprop PieOpen) $(cprop MenuDocument | sed 's/.*"menu":{"id":"[^"]*","label":"\([^"]*\)".*/\1/') table=$(( $(logged 'Table pie open at') - tp ))" >>"$r"
    echo "file_pie_for=$(grep "on Plasma's desktop: file pie asked for" "$log" | tail -n 1 | sed 's/.*: //')" >>"$r"
    # The pie fits on the screen: the ring around the icon in the top corner
    # is pushed down off it, and the session's held pointer, on the icon,
    # rests on one of its slices. Moved to fit, the pie aims nothing until the
    # pointer moves (the maintainer, 2026-12-25): the hub names the file.
    # Then 4 px across the slice (around the pie's centre, so the pointer
    # stays as far from it): that slice is aimed, and the hub names it.
    center=$(cprop PieCenter)
    rest=$(cprop Hub | sed 's/ ·.*//')
    ix=${icon%,*}; iy=${icon#*,}
    to=$(awk -v x="$ix" -v y="$iy" -v c="$center" 'BEGIN {
        split(c, a, ","); dx = x - a[1]; dy = y - a[2]; d = sqrt(dx * dx + dy * dy); if (d < 1) d = 1
        tx = -4 * dy / d; ty = 4 * dx / d
        if (x + tx < 0 || y + ty < 0) { tx = -tx; ty = -ty }
        printf "%d %d %d", x + tx + (tx < 0 ? -0.5 : 0.5), y + ty + (ty < 0 ? -0.5 : 0.5), d + 0.5 }')
    "$TT_FAKE" move ${to% *} sleep 500
    moved=$(cprop Hub | sed 's/ ·.*//')
    echo "file_pie_aim=$center from=$icon distance=${to##* } rest=$rest moved=$moved slices=$(cprop Slices)" >>"$r"

    # A finger held on the same icon: its file pie too, and not Plasma's own
    # menu, which its folder view opens a little later. Then an app's launcher:
    # the app's pie, and the app does not start.
    gone() {
        dbus-send --session --print-reply --dest=org.ticktock.ContextPies /ContextPies org.ticktock.ContextPies.Dismiss >/dev/null 2>&1
        for i in $(seq 1 25); do [ "$(cprop PieOpen)" = false ] && break; sleep 0.2; done
        sleep 0.5
    }
    hold_at() { # X Y, until a pie of context pies' is open (up to 15 s)
        "$TT_FAKE" sleep 150 touch-down 0 "$1" "$2" touch-frame sleep 1200 touch-up 0 touch-frame sleep 300
        for i in $(seq 1 75); do [ "$(cprop PieOpen)" = true ] && break; sleep 0.2; done
        sleep 1
    }
    gone
    asked=$(logged "on Plasma's desktop: file pie asked for"); tp=$(logged ' pie open at')
    hold_at "${icon%,*}" "${icon#*,}"
    echo "file_touch=$(( $(logged "on Plasma's desktop: file pie asked for") - asked )) $(cprop PieOpen) here=$(( $(logged ' pie open at') - tp )) menu=$(grep "Plasma's menu opened" "$log" | wc -l)" >>"$r"
    gone
    dbus-send --session --print-reply --dest=org.kde.plasmashell /org/ticktock/Table org.ticktock.Table.AddLauncher string:tt-touch-app >/dev/null 2>&1
    sleep 3
    hold_at $(script 'var g = desktops()[0].widgets("org.kde.plasma.icon")[0].geometry; print(Math.round(g.x + g.width / 2) + " " + Math.round(g.y + g.height / 2))')
    sleep 1
    echo "launcher_touch=$(cprop PieOpen) $(cprop Hub | sed 's/ ·.*//') launched=$(wc -l <"$h/launched" | tr -d ' ') here=$(( $(logged ' pie open at') - tp ))" >>"$r"
    script 'desktops()[0].widgets("org.kde.plasma.icon")[0].remove()' >/dev/null
    dbus-send --session --print-reply --dest=org.ticktock.ContextPies /ContextPies org.ticktock.ContextPies.Dismiss >/dev/null 2>&1
    sleep 0.5
    kill $cp_pid 2>/dev/null
    wait $cp_pid 2>/dev/null

    # 5. An app's launcher here: right-clicked, RemoveLauncher takes it off.
    start_contextpies
    table_call AddLauncher tt-test-app >/dev/null
    sleep 2
    echo "remove_from=$(launchers_on)" >>"$r"
    echo "remove_not_clicked=$(table_call RemoveLauncher tt-test-app)" >>"$r"
    echo "remove_click=$(click_launcher tt-test-app)" >>"$r"
    dismiss_pie
    echo "remove_done=$(table_call RemoveLauncher tt-test-app) $(launchers_on)" >>"$r"
    stop_contextpies
else
    echo "file_pie=skipped (no context pies host, or no icon)" >>"$r"
fi

echo "alive=$(kill -0 $pid 2>/dev/null && echo yes || echo no)" >>"$r"
kill $pid 2>/dev/null
wait $pid 2>/dev/null
exit 0
SESSION
chmod +x "$home/session.sh"

TT_HOME="$home" TT_E2E="$(cd "$(dirname "$0")" && pwd)" TT_QMLPATH="$QMLPATH" TT_MATRIX="$MATRIX" TT_FAKE="$FAKE" TT_CONTEXTPIES="$CONTEXTPIES" \
XDG_CONFIG_HOME="$home/config" XDG_DATA_HOME="$home/data" XDG_CACHE_HOME="$home/cache" XDG_STATE_HOME="$home/state" \
XDG_RUNTIME_DIR="$home/runtime" XDG_DATA_DIRS="$home/share:$STAGE:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" \
KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 LIBGL_ALWAYS_SOFTWARE=1 \
    timeout 300 dbus-run-session -- kwin_wayland --virtual --width 1280 --height 800 --no-lockscreen \
    --exit-with-session "$home/session.sh" >"$home/kwin.log" 2>&1

echo "--- result"; cat "$home/result" 2>/dev/null
ok=1
check() { grep -Eq "$1" "$home/result" 2>/dev/null || { echo "FAIL: $2"; ok=0; }; }
if grep -q '^no_slice=' "$home/result" 2>/dev/null; then sed -n 's/^no_slice=/FAIL: slice /p' "$home/result"; ok=0; fi
check '^first= ?org\.ticktock\.table$' "plasmashell did not start with the Table"
for l in desktop:org.kde.desktopcontainment folder:org.kde.plasma.folder; do
    name=${l%%:*}; plugin=${l#*:}
    check "^switched_$name=1$" "the saved layout did not switch to $plugin"
    check "^layout_$name= ?$(echo "$plugin" | sed 's/\./\\./g')$" "plasmashell did not start with Plasma's $plugin layout"
    check "^ready_$name=1$" "the Table pie did not come over Plasma's $plugin (the containment action)"
    check "^overlay_hidden_$name=1$" "on $plugin, the Table's overlay applet that came along was not hidden"
done
check '^bare_desktop=900,520 widgets,edit-widgets,paste,new,screens,desktops,settings,wallpaper The Table$' "a right-click on Plasma's Desktop layout did not open the Table pie at the pointer"
check '^bare_dimmed_desktop=paste,new$' "on Plasma's Desktop layout (no folder shown), Paste and New were not dimmed"
check '^settings=desktop-settings,plasma-menu$' "Settings on Plasma's desktop did not hold Desktop settings… and Plasma's menu"
check '^plasma_menu=[1-9][0-9]* closed=0$' "Plasma's menu did not open from the Table pie, or closed at once"
check '^plasma_menu_esc=1$' "Plasma's menu did not close on Esc"
check '^menu_key=640,400 [0-9]+$' "the Menu key did not open the Table pie at the middle of Plasma's desktop"
check '^icon=[0-9]+,[0-9]+$' "Plasma's folder view did not list hello.txt"
check '^bare_folder=900,520 widgets,edit-widgets,paste,new,screens,desktops,settings,wallpaper The Table$' "a right-click on bare Folder View did not open the Table pie at the pointer"
# The clipboard is empty: only Paste is dimmed.
check '^bare_dimmed_folder=paste$' "the Table pie on Plasma's Folder View dimmed more than Paste (empty clipboard)"
check '^touch_hold=1 800,300$' "a touch press and hold on bare desktop did not open the Table pie there"
check '^context_slice=700,600$' "ShowTablePieAt (the home pie's Context slice) did not open the Table pie on Plasma's desktop"
check '^widget_pie=1 (.*,)?lock,(.*,)?overlay-only(,.*)?$' "a right-click on a widget on Plasma's desktop did not open its widget pie with Lock in place and Overlay only dimmed"
check '^overlay_key=[0-9]+ 0$' "the overlay's shortcut opened something on Plasma's desktop"
check '^renamed=1$' "New ▸ Folder was not named in place in Plasma's folder view"
check '^created=ab hello\.txt $' "New ▸ Folder did not land in ~/Desktop under the typed name"
check '^file_pie=(skipped|1 true hello\.txt( .*)? table=0)' "a right-click on a file icon did not open its file pie (context pies), or opened the Table pie"
check '^(file_pie=skipped|file_pie_for=hello\.txt$)' "the file pie was not asked for hello.txt"
check '^(file_pie=skipped|file_touch=1 true here=0 menu=0$)' "a finger held on a file icon did not open its file pie alone"
check '^(file_pie=skipped|launcher_touch=true TT Touch App launched=0 here=0$)' "a finger held on an app's launcher did not open the app's pie alone, or started the app"
if grep -q '^file_pie=1 ' "$home/result" 2>/dev/null; then
    check '^file_pie_aim=[0-9]+,[0-9]+ from=[0-9]+,[0-9]+ distance=[0-9]+ rest=hello\.txt moved=' "the file pie, moved to fit on screen, aimed the slice under the resting pointer before it moved"
    aim=$(sed -n 's/^file_pie_aim=.* moved=\(.*\) slices=\(.*\)$/\1|\2/p' "$home/result")
    case "|${aim#*|}|" in
        *"|${aim%%|*}|"*) [ -n "${aim%%|*}" ] && [ "${aim%%|*}" != hello.txt ] || { echo "FAIL: moving the pointer on the file pie did not aim a slice"; ok=0; } ;;
        *) echo "FAIL: moving the pointer on the file pie did not aim a slice"; ok=0 ;;
    esac
fi
if ! grep -q '^file_pie=skipped' "$home/result" 2>/dev/null; then
    check '^remove_from=tt-test-app$' "AddLauncher did not put the launcher on Plasma's desktop"
    check '^remove_not_clicked=boolean false$' "RemoveLauncher took off a launcher that was not right-clicked"
    check '^remove_click=yes$' "a right-click on the launcher on Plasma's desktop did not open its app-icon pie"
    check '^remove_done=boolean true none$' "RemoveLauncher did not take the right-clicked launcher off Plasma's desktop"
fi
check '^alive=yes$' "plasmashell did not live through the test"
if [ "$ok" = 1 ]; then
    echo "ok: on Plasma's own desktop, the Table pie opens on bare desktop (right-click, Menu, touch hold) and a file icon keeps its file pie"
    exit 0
fi
echo "--- plasmashell (tick-tock lines and errors)"
grep -E "tick-tock|qml|QML|error|Error|warn" "$home/plasmashell.log" 2>/dev/null | grep -v "^$" | tail -n 50
echo "--- kwin"; grep -v '^dbus-daemon' "$home/kwin.log" | tail -n 10
failed=1
exit 1

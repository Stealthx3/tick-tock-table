#!/bin/sh
# SPDX-FileCopyrightText: Tick-Tock contributors
# SPDX-License-Identifier: GPL-2.0-or-later
#
# The Table card (artbook rule 5.6) end to end, in a headless nested KWin:
#   1. the Table starts with no card (rule 5.3);
#   2. a file dragged from another window onto bare wallpaper adds the card,
#      Plasma's folder view on ~/Desktop, and lands in ~/Desktop through KIO
#      (here copied, chosen from KIO's menu);
#   3. a second file lands in the same card; no second card appears.
#
# Usage: test-card.sh <qml import path> <staged share dir> <shell package dir>
#                     <table shell files dir> <table-drag-source>
#                     <ticktock-fake-input> <input matrix>
set -u
QMLPATH="$1"; STAGE="$2"; SHELLPKG="$3"; SHELLFILES="$4"; WIDGET="$5"; FAKE="$6"; MATRIX="$7" # WIDGET: here the drag source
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

# ~/Desktop of the nested session, inside the test's home.
printf 'XDG_DESKTOP_DIR="%s/Desktop"\n' "$home" >"$home/config/user-dirs.dirs"
mkdir -p "$home/files"
echo hello >"$home/files/hello.txt"
echo second >"$home/files/second.txt"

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
    for i in $(seq 1 25); do [ "$(grep -c 'KIO asks' "$log")" -gt "$n" ] && break; sleep 0.2; done
    sleep 0.8
    "$TT_FAKE" key 108 sleep 300 key 28 sleep 1500
    kill $src 2>/dev/null
}

drop hello.txt 640
echo "card_added=$(grep -c 'Table card added' "$log")" >>"$r"
echo "landed_one=$(ls "$h/Desktop" 2>/dev/null | tr '\n' ' ')" >>"$r"
echo "source_kept=$(ls "$h/files" | tr '\n' ' ')" >>"$r"
# The card now sits around (640, 740); bare wallpaper to its left takes the
# second file into the same card.
drop second.txt 150
echo "landed_two=$(ls "$h/Desktop" 2>/dev/null | tr '\n' ' ')" >>"$r"
echo "cards=$(script 'print(desktops()[0].widgets("org.kde.plasma.folder").length)')" >>"$r"
echo "card_url=$(script 'var w = desktops()[0].widgets("org.kde.plasma.folder")[0]; w.currentConfigGroup = ["General"]; print(w.readConfig("url"))')" >>"$r"
echo "card_id=$(script 'var d = desktops()[0]; var w = d.widgets("org.kde.plasma.folder")[0]; d.currentConfigGroup = ["General"]; print(d.readConfig("tableCard") == w.id)')" >>"$r"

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
check '^cards_start= ?0$' "the Table did not start without a card"
check '^menu_hello.txt=1$' "the drop on bare wallpaper did not reach the Table card"
check '^card_added=1$' "the first drop did not add the Table card"
check '^landed_one=hello.txt $' "the first file did not land in ~/Desktop"
check '^source_kept=hello.txt second.txt $' "Copy Here did not leave the source file in place"
check '^landed_two=hello.txt second.txt $' "the second file did not land in ~/Desktop"
check '^cards= ?1$' "there is not exactly one Table card"
check '^card_url= ?desktop:/' "the card does not show the desktop folder"
check '^card_id= ?true' "the Table does not know its card"
if [ "$ok" = 1 ]; then
    echo "ok: the first dropped file added the Table card and landed in ~/Desktop; the second landed in the same card"
    exit 0
fi
echo "--- plasmashell (tick-tock lines and errors)"
grep -E "tick-tock|qml|QML|error|Error|warn|kf.kio" "$home/plasmashell.log" 2>/dev/null | grep -v "^$" | tail -n 40
echo "--- drag source"; cat "$home"/drag-*.log 2>/dev/null | tail -n 10
echo "--- kwin"; grep -v '^dbus-daemon' "$home/kwin.log" | tail -n 10
exit 1

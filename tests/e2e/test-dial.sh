#!/bin/sh
# SPDX-FileCopyrightText: Tick-Tock contributors
# SPDX-License-Identifier: GPL-2.0-or-later
#
# The clock-dial wallpaper (artbook rule 5.4) end to end, in a headless
# nested KWin:
#   1. on its first start the Table makes the dial its wallpaper, and the
#      dial's hand stands at the hour;
#   2. Wallpaper ▸ Dial in the Table pie brings the dial back after another
#      wallpaper was chosen;
#   3. a wallpaper chosen later stays when plasmashell starts again.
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

cat >"$home/session.sh" <<'SESSION'
#!/bin/sh
export QT_QPA_PLATFORM=wayland
dbus-update-activation-environment WAYLAND_DISPLAY QT_QPA_PLATFORM XDG_RUNTIME_DIR XDG_CONFIG_HOME XDG_DATA_HOME XDG_DATA_DIRS \
    XDG_CACHE_HOME XDG_STATE_HOME LIBGL_ALWAYS_SOFTWARE 2>/dev/null
h="$TT_HOME"; r="$h/result"; log="$h/plasmashell.log"
. "$TT_E2E/pie.sh"
script() {
    dbus-send --session --print-reply=literal --dest=org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "string:$1" 2>&1 | tr -s ' \n' ' '
}
waitlog() { # pattern seconds
    for i in $(seq 1 $(($2 * 5))); do grep -q "$1" "$log" 2>/dev/null && return 0; sleep 0.2; done; return 1
}


start_shell() {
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
}
hold_pointer
start_shell
echo "layout=$answer" >>"$r"
waitlog "widget overlay ready" 20
sleep 1

flick() {
    p=""
    for d in 30 70 120 180 260; do
        p="$p move $(awk -v x="$1" -v y="$2" -v a="$3" -v d="$d" 'BEGIN { r = a * 3.14159265 / 180; printf "%d %d", x + d * sin(r), y - d * cos(r) }') sleep 40"
    done
    echo "$p"
}
# choose X Y SLICE [ITEM]: the Table pie at (X, Y), a flick and a click on
# SLICE and, in its submenu, on ITEM; directions as the Table logs them.
choose() {
    n=$(logged 'Table pie open at')
    "$TT_FAKE" move "$1" "$2" sleep 300 click right sleep 100
    at=$(pie_slice 'Table pie open at' "$n" "$3") || return 1
    n=$(logged 'submenu .* open at')
    "$TT_FAKE" move ${at% *} sleep 100 $(flick $at) sleep 200 click left sleep 100
    if [ -n "${4:-}" ]; then
        at=$(pie_slice 'submenu .* open at' "$n" "$4") || return 1
        "$TT_FAKE" move ${at% *} sleep 200 $(flick $at) sleep 200 click left sleep 1500
    fi
}

plugin() { script 'print(desktops()[0].wallpaperPlugin)'; }

# The first start: the Table makes the dial its wallpaper (rule 5.4).
waitlog "dial wallpaper at" 10
echo "plugin_start=$(plugin)" >>"$r"
echo "defaulted=$(grep -c 'clock-dial wallpaper is the default' "$log")" >>"$r"
# The hand follows the hour: the angle logged with its time.
line=$(grep 'dial wallpaper at' "$log" | tail -n 1 | sed 's/.*at //')
hh=$(echo "$line" | cut -c1-2); mm=$(echo "$line" | cut -c4-5); got=${line##* }
want=$(awk -v h="$hh" -v m="$mm" 'BEGIN { printf "%d", (((h % 12) * 60 + m) / 720 * 360) + 0.5 }')
echo "hand=$got want=$want" >>"$r"

# Another wallpaper, then Wallpaper ▸ Dial in the Table pie brings the dial back.
script 'desktops()[0].wallpaperPlugin = "org.kde.image"' >/dev/null
sleep 1.5
echo "plugin_image=$(plugin)" >>"$r"
before=$(grep -c 'dial wallpaper at' "$log")
choose 320 600 wallpaper dial
echo "plugin_dial=$(plugin)" >>"$r"
echo "dial_drawn_again=$(( $(grep -c 'dial wallpaper at' "$log") - before ))" >>"$r"

# A wallpaper chosen later is kept: the Table does not switch back to the
# dial when plasmashell starts again.
script 'desktops()[0].wallpaperPlugin = "org.kde.image"' >/dev/null
sleep 1.5
kill $pid 2>/dev/null
wait $pid 2>/dev/null
mv "$log" "$log.first"
start_shell
waitlog "the Table is ready" 20
sleep 1
echo "plugin_after_restart=$(plugin)" >>"$r"

kill $pid 2>/dev/null
wait $pid 2>/dev/null
release_pointer
exit 0
SESSION
chmod +x "$home/session.sh"

TT_HOME="$home" TT_E2E="$(cd "$(dirname "$0")" && pwd)" TT_QMLPATH="$QMLPATH" TT_MATRIX="$MATRIX" TT_FAKE="$FAKE" TT_WIDGET="$WIDGET" \
XDG_CONFIG_HOME="$home/config" XDG_DATA_HOME="$home/data" XDG_CACHE_HOME="$home/cache" XDG_STATE_HOME="$home/state" \
XDG_RUNTIME_DIR="$home/runtime" XDG_DATA_DIRS="$home/share:$STAGE:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" \
KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 LIBGL_ALWAYS_SOFTWARE=1 \
    timeout 200 dbus-run-session -- kwin_wayland --virtual --width 1280 --height 800 --no-lockscreen \
    --exit-with-session "$home/session.sh" >"$home/kwin.log" 2>&1

echo "--- result"; cat "$home/result" 2>/dev/null
ok=1
check() { grep -Eq "$1" "$home/result" 2>/dev/null || { echo "FAIL: $2"; ok=0; }; }
if grep -q '^no_slice=' "$home/result" 2>/dev/null; then sed -n 's/^no_slice=/FAIL: slice /p' "$home/result"; ok=0; fi
check '^plugin_start= ?org.ticktock.table.dial' "the Table did not start on the clock-dial wallpaper"
check '^defaulted=1$' "the Table did not make the dial its default once"
if ! grep -Eq '^hand=([0-9]+) want=\1$' "$home/result"; then echo "FAIL: the dial's hand does not stand at the hour"; ok=0; fi
check '^plugin_image= ?org.kde.image' "the test could not choose another wallpaper"
check '^plugin_dial= ?org.ticktock.table.dial' "Wallpaper ▸ Dial did not bring the dial back"
check '^dial_drawn_again=[1-9]' "the dial was not drawn again"
check '^plugin_after_restart= ?org.kde.image' "the Table switched a chosen wallpaper back to the dial"
if [ "$ok" = 1 ]; then
    echo "ok: the dial is the first wallpaper, keeps the hour, comes back from the Wallpaper ring and yields to a chosen wallpaper"
    exit 0
fi
echo "--- plasmashell (tick-tock lines, presses and releases, errors)"
grep -E "tick-tock|ticktock.input: [a-z-]+ (press|release) |qml|QML|error|Error|warn" "$home/plasmashell.log" "$home/plasmashell.log.first" 2>/dev/null | grep -v "^$" | tail -n 50
echo "--- kwin"; grep -v '^dbus-daemon' "$home/kwin.log" | tail -n 10
failed=1
exit 1

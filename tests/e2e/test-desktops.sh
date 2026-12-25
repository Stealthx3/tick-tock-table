#!/bin/sh
# SPDX-FileCopyrightText: Tick-Tock contributors
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Virtual desktops (artbook rule 5.8) end to end, in a headless nested KWin:
#   1. the Table pie's Desktops slice opens a ring of every desktop plus New,
#      with a strip of previews; New adds a desktop;
#   2. a desktop slice switches to that desktop;
#   3. with the wallpaper scope "per virtual desktop" (shell settings list),
#      each desktop keeps its own image and gets it back when it comes up.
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
hold_pointer # one fake input device for the whole session (pie.sh)
script() {
    dbus-send --session --print-reply=literal --dest=org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "string:$1" 2>&1 | tr -s ' \n' ' '
}
waitlog() { # pattern seconds
    for i in $(seq 1 $(($2 * 5))); do grep -q "$1" "$log" 2>/dev/null && return 0; sleep 0.2; done; return 1
}

# The widget, installed as the KDE Store's KNewStuff does: a kpackage into
# the user's data folder.
# Two one-pixel images for the wallpaper.
for n in a b; do
    echo 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==' | base64 -d >"$h/$n.png"
done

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

flick() {
    p=""
    for d in 30 70 120 180 260; do
        p="$p move $(awk -v x="$1" -v y="$2" -v a="$3" -v d="$d" 'BEGIN { r = a * 3.14159265 / 180; printf "%d %d", x + d * sin(r), y - d * cos(r) }') sleep 40"
    done
    echo "$p"
}
kwin_count() {
    dbus-send --session --print-reply=literal --dest=org.kde.KWin /VirtualDesktopManager org.freedesktop.DBus.Properties.Get \
        string:org.kde.KWin.VirtualDesktopManager string:count 2>/dev/null | awk '{ print $NF }'
}
shows() { # the image the wallpaper shows, as the Table logs it on a desktop switch
    grep 'wallpaper for desktop .* shows' "$log" | tail -n 1 | sed 's/.*\///'
}
set_image() { # as plasma-apply-wallpaperimage sets one
    script "var d = desktops()[0]; d.wallpaperPlugin = 'org.kde.image'; d.currentConfigGroup = ['Wallpaper', 'org.kde.image', 'General']; d.writeConfig('Image', '$1')" >/dev/null
    sleep 1.5
}
# ring N: the Table pie, Desktops (7:30), then the ring's Nth slice (1 is
# the first desktop; the last is New), aimed where the log draws it.
ring() {
    n=$(logged 'submenu Desktops open at')
    "$TT_FAKE" move 320 600 sleep 400 click right sleep 600 $(flick 320 600 225) sleep 200 click left sleep 100
    at=$(pie_slice 'submenu Desktops open at' "$n" "#$1") || return 1
    "$TT_FAKE" move ${at% *} sleep 200 $(flick $at) sleep 200 click left sleep 1500
}

a="file://$h/a.png"; b="file://$h/b.png"
# Wallpaper scope "per virtual desktop" on: ticktockrc's [Table] group
# (decision 18), written with no change notification at all, as when
# kwriteconfig6 --notify loses its signal: the Table reads the scope afresh
# when the wallpaper changes, so the first image is recorded all the same.
kwriteconfig6 --file ticktockrc --group Table --key WallpaperPerDesktop true
sleep 1
set_image "$a"
echo "perdesktop_reread=$(grep -c 'WallpaperPerDesktop changed with no notification heard; now true' "$log")" >>"$r"
echo "desktops_start=$(kwin_count)" >>"$r"

# One window on the first desktop, so its preview has something to draw (Qt's
# qml tool, where installed).
qmltool=""
for t in /usr/lib/qt6/bin/qml /usr/lib/x86_64-linux-gnu/qt6/bin/qml; do [ -x "$t" ] && qmltool="$t" && break; done
if [ -n "$qmltool" ]; then
    printf 'import QtQuick\nWindow { width: 300; height: 200; visible: true; title: "tick-tock test window" }\n' >"$h/window.qml"
    QT_QPA_PLATFORM=wayland "$qmltool" "$h/window.qml" >"$h/window.log" 2>&1 &
    sleep 2
    echo "test_window=1" >>"$r"
else
    echo "test_window=0" >>"$r"
fi

# The ring of desktops: every desktop plus New, with the strip of previews;
# New (its last slice) adds a desktop.
ring 2
echo "ring=$(grep 'submenu Desktops open at' "$log" | tail -n 1 | sed 's/.*open at [0-9,-]*://; s/desktop:[^@]*@[0-9]*/desktop/g')" >>"$r"
echo "previews_one=$(grep 'desktop previews:' "$log" | tail -n 1 | sed 's/.*previews: //')" >>"$r"
echo "backdrop=$(grep 'desktops strip backdrop' "$log" | tail -n 1 | sed 's/.*backdrop //')" >>"$r"
echo "desktops_after_new=$(kwin_count)" >>"$r"

# The second desktop from the ring: it keeps the image it found; then it
# gets its own.
ring 2
echo "previews_two=$(grep 'desktop previews:' "$log" | tail -n 1 | sed 's/.*previews: //')" >>"$r"
echo "chose_desktop=$(grep -c 'chose desktops/desktop:.* table.desktop.activate' "$log")" >>"$r"
set_image "$b"
# The image wallpaper's cross-fade is Plasma's, scaled by the speed keys.
echo "fade=$(grep -c 'wallpaper cross-fade [1-9][0-9]* ms' "$log" | sed 's/^[1-9][0-9]*/scaled/')" >>"$r"
echo "recorded=$(grep 'wallpaper of desktop' "$log" | sed 's/.*is .*\///' | tr '\n' ' ')" >>"$r"

# Back to the first desktop: its image comes back; then the second's.
ring 1
echo "image_desktop1=$(shows)" >>"$r"
ring 2
echo "image_desktop2=$(shows)" >>"$r"
echo "config=$(script 'var d = desktops()[0]; d.currentConfigGroup = ["General"]; print(d.readConfig("desktopWallpapers"))' | tr -c 'a-z0-9 ' ' ' | grep -o 'png' | wc -l)" >>"$r"
# The steps above read the log with grep, which stops at a NUL byte: the
# Table's log must stay text (shell#96: a notification's key names ended
# in one on Arch and Ubuntu 26.10).
echo "log_nul=$(tr -cd '\000' <"$log" | wc -c)" >>"$r"

kill $pid 2>/dev/null
wait $pid 2>/dev/null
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
check '^fade=scaled$' "the image wallpaper's cross-fade was not found to scale"
check '^desktops_start= ?1$' "the nested session did not start with one virtual desktop"
check '^ring=desktop,new-desktop@[0-9]+$' "Desktops did not open a ring of the desktop plus New"
check '^previews_one=Desktop 1 \([0-9]+ windows\)$' "the ring had no strip of previews"
check '^backdrop=taken$' "the strip's tiles got no picture of the wallpaper (LW-48)"
if grep -q '^test_window=1' "$home/result"; then
    check '^previews_one=Desktop 1 \(1 windows\)$' "the first desktop's preview did not show its window"
    check '^previews_two=Desktop 1 \(1 windows\), Desktop 2 \(0 windows\)$' "the previews did not keep each window on its own desktop"
fi
check '^desktops_after_new= ?2$' "New in the ring did not add a desktop"
check '^previews_two=Desktop 1 \([0-9]+ windows\), Desktop 2 \([0-9]+ windows\)$' "the strip did not show both desktops"
check '^chose_desktop=1$' "a desktop slice did not switch desktops"
check '^perdesktop_reread=1$' "the Table did not read WallpaperPerDesktop afresh when the wallpaper changed, with no notification"
check '^recorded=a.png a.png b.png $' "the Table did not keep each desktop's image (first desktop a, the new one found a, then b)"
check '^image_desktop1=a.png' "the first desktop's image did not come back"
check '^image_desktop2=b.png' "the second desktop's image did not come back"
check '^config=2$' "the images were not saved in the Table's settings"
check '^log_nul=0$' "plasmashell's log has NUL bytes, so grep reads it as binary and every step above finds nothing"
if [ "$ok" = 1 ]; then
    echo "ok: the ring of desktops with previews, New, switching, and a wallpaper per desktop"
    exit 0
fi
echo "--- plasmashell (tick-tock lines and errors)"
grep -E "tick-tock|qml|QML|error|Error|warn" "$home/plasmashell.log" 2>/dev/null | grep -v "^$" | tail -n 50
echo "--- kwin"; grep -v '^dbus-daemon' "$home/kwin.log" | tail -n 10
failed=1
exit 1

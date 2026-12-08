#!/bin/sh
# SPDX-FileCopyrightText: Tick-Tock contributors
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Screen readers on the Table's own surfaces (plan task 7.1): in a headless
# nested KWin with its own accessibility bus, the widget overlay, once summoned,
# is a named pane with a description on the AT-SPI tree of plasmashell, and
# says so when it opens. The Table pie is covered by tick-tock-pie-engine's
# survey; the lifted widgets are Plasma's own.
#
# Usage: as test-table.sh.
set -u
# Needs at-spi2-core and python-gobject (not in every container): skipped without.
have_bus=0
for l in /usr/lib/at-spi-bus-launcher /usr/libexec/at-spi-bus-launcher; do [ -x "$l" ] && have_bus=1; done
if [ "$have_bus" = 0 ] || ! python3 -c 'import gi; gi.require_version("Atspi", "2.0")' 2>/dev/null; then
    echo "skipped: at-spi2-core or python-gobject is not installed"
    exit 77
fi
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
script() {
    dbus-send --session --print-reply=literal --dest=org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "string:$1" 2>&1 | tr -s ' \n' ' '
}
waitlog() { # pattern seconds
    for i in $(seq 1 $(($2 * 5))); do grep -q "$1" "$log" 2>/dev/null && return 0; sleep 0.2; done; return 1
}




cat >"$h/walk.py" <<'PY'
import gi
gi.require_version("Atspi", "2.0")
from gi.repository import Atspi, GLib

def walk(node, depth, out):
    try:
        out.append((depth, node.get_role_name(), node.get_name() or "", node.get_description() or ""))
        for i in range(node.get_child_count()):
            walk(node.get_child_at_index(i), depth + 1, out)
    except GLib.Error:
        pass

out = []
desktop = Atspi.get_desktop(0)
for i in range(desktop.get_child_count()):
    app = desktop.get_child_at_index(i)
    if app and "plasmashell" in (app.get_name() or "").lower():
        walk(app, 0, out)
for d, role, name, desc in out:
    print("NODE %d %s | %s | %s" % (d, role, name, desc))
PY
walk() { python3 "$h/walk.py" 2>&1; }
overlay() {
    dbus-send --session --print-reply --dest=org.kde.plasmashell /org/ticktock/Table/Overlay org.ticktock.Table.Overlay.Summon string: >/dev/null 2>&1
    sleep 2
}
for l in /usr/lib/at-spi-bus-launcher /usr/libexec/at-spi-bus-launcher; do [ -x "$l" ] && { "$l" --launch-immediately >"$h/atspi.log" 2>&1 & break; }; done
sleep 2
export QT_LINUX_ACCESSIBILITY_ALWAYS_ON=1
QML_IMPORT_PATH="$TT_QMLPATH" TICKTOCK_INPUT_MATRIX="$TT_MATRIX" QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="js.debug=true;org.ticktock.table.info=true;qml.debug=true" \
    plasmashell --no-respawn -p org.ticktock.desktop >"$log" 2>&1 &
pid=$!
answer=""
for i in $(seq 1 90); do
    answer=$(script 'print("panels=" + panels().length + " desktops=" + desktops().length)')
    case "$answer" in *desktops=[2-9]*) break ;; esac
    kill -0 $pid 2>/dev/null || break
    sleep 1
done
waitlog "widget overlay ready" 20
sleep 3
overlay
walk >"$h/tree-open.txt"
echo "open_nodes=$(grep -c '^NODE' "$h/tree-open.txt")" >>"$r"
echo "open_pane=$(grep -c '^NODE [0-9]* [a-z ]* | Widget overlay | Your widgets, brought to the front' "$h/tree-open.txt")" >>"$r"
overlay
walk >"$h/tree-closed.txt"
echo "closed_pane=$(grep -c '| Widget overlay |' "$h/tree-closed.txt")" >>"$r"
kill $pid 2>/dev/null
wait $pid 2>/dev/null
exit 0
SESSION
chmod +x "$home/session.sh"

TT_HOME="$home" TT_QMLPATH="$QMLPATH" TT_MATRIX="$MATRIX" TT_FAKE="$FAKE" TT_WIDGET="$WIDGET" \
XDG_CONFIG_HOME="$home/config" XDG_DATA_HOME="$home/data" XDG_CACHE_HOME="$home/cache" XDG_STATE_HOME="$home/state" \
XDG_RUNTIME_DIR="$home/runtime" XDG_DATA_DIRS="$home/share:$STAGE:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" \
KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 LIBGL_ALWAYS_SOFTWARE=1 QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="js.debug=true;kwin_scripting.debug=true" \
    timeout 200 dbus-run-session -- kwin_wayland --virtual --output-count 2 --width 1280 --height 800 --no-lockscreen \
    --exit-with-session "$home/session.sh" >"$home/kwin.log" 2>&1



echo "--- result"; cat "$home/result" 2>/dev/null
ok=1
check() { grep -Eq "$1" "$home/result" 2>/dev/null || { echo "FAIL: $2"; ok=0; }; }
check '^open_nodes=[1-9]' "plasmashell is not on the accessibility bus"
check '^open_pane=1$' "the summoned overlay is not one named pane with its description"
check '^closed_pane=0$' "the dismissed overlay is still on the accessibility tree"
if [ "$ok" = 1 ]; then
    echo "ok: the summoned widget overlay is a named, described pane on the accessibility tree, and gone when dismissed"
    exit 0
fi
echo "--- tree when open"; head -n 60 "$home/tree-open.txt" 2>/dev/null
echo "--- plasmashell (tick-tock lines and errors)"
grep -E "tick-tock|qml|QML|error|Error|warn" "$home/plasmashell.log" 2>/dev/null | grep -v "^$" | tail -n 20
failed=1
exit 1

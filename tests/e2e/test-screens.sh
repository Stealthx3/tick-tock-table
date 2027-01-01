#!/bin/sh
# SPDX-FileCopyrightText: Tick-Tock contributors
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Screens (artbook rule 5.9) end to end, in a headless nested KWin with two
# virtual outputs side by side:
#   1. plasmashell puts a Table on each screen;
#   2. the widget pie's Other screen moves a widget to the other screen's
#      Table (rule 2.39); with context pies' host, an app has a launcher on
#      each screen, and RemoveLauncher takes off only the right-clicked one;
#   3. the Table pie's Screens slice applies Only this, Extend, Mirror and
#      Extend again through libkscreen, and the compositor takes each layout.
#
# Usage: as test-table.sh, and last, optional, <tick-tock-context-pies>.
set -u
QMLPATH="$1"; STAGE="$2"; SHELLPKG="$3"; SHELLFILES="$4"; WIDGET="$5"; FAKE="$6"; MATRIX="$7"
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

# An app for the launchers (as in test-card.sh).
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

# The widget, installed as the KDE Store's KNewStuff does: a kpackage into
# the user's data folder.
kpackagetool6 -t Plasma/Applet -i "$TT_WIDGET" >"$h/kpackagetool.log" 2>&1
echo "widget_installed=$?" >>"$r"

QML_IMPORT_PATH="$TT_QMLPATH" TICKTOCK_INPUT_MATRIX="$TT_MATRIX" QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="js.debug=true;org.ticktock.table.info=true;qml.debug=true;org.ticktock.input.debug=true" \
    plasmashell --no-respawn -p org.ticktock.desktop >"$log" 2>&1 &
pid=$!
answer=""
for i in $(seq 1 90); do
    answer=$(script 'print("panels=" + panels().length + " desktops=" + desktops().length)')
    case "$answer" in *desktops=[2-9]*) break ;; esac
    kill -0 $pid 2>/dev/null || break
    sleep 1
done
echo "layout=$answer" >>"$r"
waitlog "widget overlay ready" 20
waitlog "tick-tock-table: screens " 20
sleep 1
echo "tables=$(script 'print(desktops().map(function (d) { return d.type + "@" + d.screen; }).sort().join(","))')" >>"$r"
echo "screens_start=$(grep 'tick-tock-table: screens ' "$log" | head -n 1 | sed 's/.*screens //')" >>"$r"

# The test widget on the first screen's Table.
script 'desktopForScreen(0).addWidget("org.ticktock.test.storewidget")' >/dev/null
waitlog "tick-tock-test-widget: running" 15
geometry=$(script 'var w = desktopForScreen(0).widgets("org.ticktock.test.storewidget")[0]; var g = w.geometry; print(Math.round(g.x + g.width / 2) + " " + Math.round(g.y + g.height / 2))')
sleep 1
set -- $geometry
wx=${1:-0}; wy=${2:-0}
flick() {
    p=""
    for d in 30 70 120 180 260; do
        p="$p move $(awk -v x="$1" -v y="$2" -v a="$3" -v d="$d" 'BEGIN { r = a * 3.14159265 / 180; printf "%d %d", x + d * sin(r), y - d * cos(r) }') sleep 40"
    done
    echo "$p"
}

# Other screen (4:30 in the widget pie, rule 2.39): with two screens it moves
# the widget to the other screen's Table, which keeps it (rule 5.9).
"$TT_FAKE" move "$wx" "$wy" sleep 400 click right sleep 600 $(flick "$wx" "$wy" 135) sleep 200 click left sleep 1500
echo "moved=$(grep 'tick-tock-table: widget .* to screen' "$log" | tail -n 1 | sed 's/.* to screen //')" >>"$r"
echo "widgets_after_move=$(script 'print(desktopForScreen(0).widgets("org.ticktock.test.storewidget").length + "," + desktopForScreen(1).widgets("org.ticktock.test.storewidget").length)')" >>"$r"

# The same app's launcher on each screen: RemoveLauncher takes off the one
# right-clicked last, on the second screen, not the first screen's.
if [ -n "$TT_CONTEXTPIES" ] && [ -x "$TT_CONTEXTPIES" ]; then
    start_contextpies
    for s in 0 1; do
        script 'var w = desktopForScreen('$s').addWidget("org.kde.plasma.icon"); w.currentConfigGroup = ["General"]; w.writeConfig("url", "file://'"$XDG_DATA_HOME"'/applications/tt-test-app.desktop"); w.reloadConfig();' >/dev/null
    done
    sleep 2
    echo "launchers_before=$(launchers_on 0) $(launchers_on 1)" >>"$r"
    first=$(click_launcher tt-test-app 0)
    dismiss_pie
    echo "launchers_clicked=$first $(click_launcher tt-test-app 1)" >>"$r"
    dismiss_pie
    echo "launchers_after=$(table_call RemoveLauncher tt-test-app) $(launchers_on 0) $(launchers_on 1)" >>"$r"
    # The first screen's was right-clicked too, but not last.
    echo "launchers_again=$(table_call RemoveLauncher tt-test-app) $(launchers_on 0) $(launchers_on 1)" >>"$r"
    stop_contextpies
else
    echo "launchers_before=skipped (no context pies host)" >>"$r"
fi

# screens MODE: the Table pie on the first screen, a flick and a click on
# Screens (6 o'clock), then on MODE in the submenu, as the log draws it.
screens() {
    n=$(grep -c 'tick-tock-table: screens now\|tick-tock-table: screens refused' "$log")
    subs=$(logged 'submenu Screens open at')
    logged 'Screens pie open at' >"$h/answers" # for answer(): this runs in a subshell
    "$TT_FAKE" move 320 600 sleep 400 click right sleep 600 $(flick 320 600 180) sleep 200 click left sleep 100
    at=$(pie_slice 'submenu Screens open at' "$subs" "$1") || return 1
    "$TT_FAKE" move ${at% *} sleep 200 $(flick $at) sleep 200 click left sleep 400
    for i in $(seq 1 40); do
        [ "$(grep -c 'tick-tock-table: screens now\|tick-tock-table: screens refused' "$log")" -gt "$n" ] && break
        sleep 0.25
    done
    sleep 1.5
    grep 'tick-tock-table: screens now\|tick-tock-table: screens refused' "$log" | tail -n 1 | sed 's/.*tick-tock-table: screens //'
}
# answer keep|revert: the Keep or Revert pie that follows Mirror and Only
# this (maintainer decision, 2026-12-08; audit M-01), as the log draws it.
answer() {
    at=$(pie_slice 'Screens pie open at' "$(cat "$h/answers")" "$1") || return 1
    "$TT_FAKE" move ${at% *} sleep 200 $(flick $at) sleep 200 click left sleep 1200
}
doctor() { command -v kscreen-doctor >/dev/null && kscreen-doctor -o 2>/dev/null | grep -c -i 'enabled' || echo none; }

echo "only_this=$(screens only-this)" >>"$r"
echo "screens_submenu=$(grep 'submenu Screens open at' "$log" | tail -n 1 | sed 's/.*open at [0-9,-]*://')" >>"$r"
answer keep
echo "kept=$(grep -c 'tick-tock-table: screens kept' "$log")" >>"$r"
echo "doctor_only_this=$(doctor)" >>"$r"
echo "extend=$(screens extend)" >>"$r"
echo "doctor_extend=$(doctor)" >>"$r"
echo "mirror=$(screens mirror)" >>"$r"
answer keep
echo "extend_again=$(screens extend)" >>"$r"
# No answer: after 15 s the layout from before Only this comes back.
screens only-this >/dev/null
sleep 17
echo "unanswered=$(grep 'tick-tock-table: screens reverted' "$log" | tail -n 1 | sed 's/.*screens reverted //')" >>"$r"
echo "tables_after=$(script 'print(desktops().filter(function (d) { return d.screen >= 0; }).length)')" >>"$r"
echo "widget_kept=$(script 'var d = desktopForScreen(1); print(d ? d.widgets("org.ticktock.test.storewidget").length : -1)')" >>"$r"

kill $pid 2>/dev/null
wait $pid 2>/dev/null
exit 0
SESSION
chmod +x "$home/session.sh"

TT_HOME="$home" TT_E2E="$(cd "$(dirname "$0")" && pwd)" TT_QMLPATH="$QMLPATH" TT_MATRIX="$MATRIX" TT_FAKE="$FAKE" TT_WIDGET="$WIDGET" TT_CONTEXTPIES="$CONTEXTPIES" \
XDG_CONFIG_HOME="$home/config" XDG_DATA_HOME="$home/data" XDG_CACHE_HOME="$home/cache" XDG_STATE_HOME="$home/state" \
XDG_RUNTIME_DIR="$home/runtime" XDG_DATA_DIRS="$home/share:$STAGE:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" \
KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 LIBGL_ALWAYS_SOFTWARE=1 \
    timeout 230 dbus-run-session -- kwin_wayland --virtual --output-count 2 --width 1280 --height 800 --no-lockscreen \
    --exit-with-session "$home/session.sh" >"$home/kwin.log" 2>&1

echo "--- result"; cat "$home/result" 2>/dev/null
# libkscreen without its backend plugins (Debian and Ubuntu ship them in
# libkscreen-bin, which kscreen pulls in on a real system): Screens cannot
# work here, and the slices are dimmed. Skipped, not failed (ctest code 77).
if grep -q 'libkscreen could not read the screens' "$home/plasmashell.log" 2>/dev/null; then
    grep 'libkscreen could not read the screens' "$home/plasmashell.log" | head -n 1
    echo "SKIP: libkscreen has no backend in this environment"
    exit 77
fi
ok=1
check() { grep -Eq "$1" "$home/result" 2>/dev/null || { echo "FAIL: $2"; ok=0; }; }
if grep -q '^no_slice=' "$home/result" 2>/dev/null; then sed -n 's/^no_slice=/FAIL: slice /p' "$home/result"; ok=0; fi
check '^tables= ?org.ticktock.table@0,org.ticktock.table@1$' "plasmashell did not put a Table on each of the two screens"
check '^screens_start=[^ ]+ on 0,0 1280x800( primary)?; [^ ]+ on 1280,0 1280x800( primary)?$' "the Table did not read the two screens side by side"
check '^moved=[^ ]+ moved$' "Other screen did not move the widget"
check '^widgets_after_move= ?0,1$' "the widget is not on the other screen's Table"
if ! grep -q '^launchers_before=skipped' "$home/result" 2>/dev/null; then
    check '^launchers_before=tt-test-app tt-test-app$' "the test app does not have a launcher on each screen"
    check '^launchers_clicked=yes yes$' "a right-click on a launcher did not open its app-icon pie"
    check '^launchers_after=boolean true tt-test-app none$' "RemoveLauncher did not take off the second screen's launcher alone"
    check '^launchers_again=boolean false tt-test-app none$' "a second RemoveLauncher took the first screen's launcher off"
fi
check '^screens_submenu=mirror@[0-9]+,extend@[0-9]+,arrange@[0-9]+,only-this@[0-9]+$' "Screens did not open Mirror, Extend, Arrange and Only this"
check '^only_this=now [^ ]+ on 0,0 1280x800 primary; [^ ]+ off$|^only_this=now [^ ]+ off; [^ ]+ on 0,0 1280x800 primary$' "Only this did not leave only the first screen on"
check '^doctor_only_this=(1|none)$' "kscreen-doctor does not see one output enabled after Only this"
check '^extend=now [^ ]+ on 0,0 1280x800 primary; [^ ]+ on 1280,0 1280x800$' "Extend did not put the screens side by side again"
check '^doctor_extend=(2|none)$' "kscreen-doctor does not see two outputs enabled after Extend"
check '^mirror=now [^ ]+ on 0,0 1280x800 primary; [^ ]+ mirrors [^ ]+$' "Mirror did not make the second screen mirror the first"
check '^extend_again=now [^ ]+ on 0,0 1280x800 primary; [^ ]+ on 1280,0 1280x800$' "Extend did not undo Mirror"
check '^kept=1$' "choosing Keep after Only this did not keep the layout (M-01)"
check '^unanswered=to [^ ]+ on 0,0 1280x800( primary)?; [^ ]+ on 1280,0 1280x800( primary)?$' "with no answer, Only this was not reverted after 15 s (M-01)"
check '^tables_after= ?2$' "there is not a Table on each screen at the end"
check '^widget_kept= ?1$' "the second screen's Table lost the widget"
if [ "$ok" = 1 ]; then
    echo "ok: a Table on each screen, Other screen moved a widget, Only this, Extend and Mirror applied"
    exit 0
fi
echo "--- plasmashell (tick-tock lines and errors)"
grep -E "tick-tock|qml|QML|error|Error|warn|kscreen" "$home/plasmashell.log" 2>/dev/null | grep -v "^$" | tail -n 50
echo "--- kwin"; grep -v '^dbus-daemon' "$home/kwin.log" | tail -n 10
failed=1
exit 1

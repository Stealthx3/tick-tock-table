#!/bin/sh
# SPDX-FileCopyrightText: Tick-Tock contributors
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Crash recovery of the Table (plan task 7.2): plasmashell holds the Table, and
# its systemd unit restarts it (Restart=always). In a headless nested KWin,
# with two virtual outputs, this sends it SIGSEGV, starts it again as the unit
# does, and expects:
#   1. the Tables back with a screen number (not -1) and in time;
#   2. every widget where it was;
#   3. Meta+Space registered again, held by exactly one overlay;
#   4. the overlay working: a summon opens it and a second closes it, and the
#      overlay's own global shortcut, through kglobalaccel, opens it too;
#   5. no core dump and no DrKonqi for this intended crash. plasmashell runs
#      under `ulimit -c 0`, with KDE_DEBUG=1 (KCrash starts no DrKonqi itself)
#      and with table-no-core preloaded, which makes it undumpable: under
#      systemd-coredump the kernel ignores RLIMIT_CORE, and every dump it
#      pipes there starts DrKonqi's notification in the real session.
#
# Usage: as test-table.sh, then the table-no-core library.
set -u
QMLPATH="$1"; STAGE="$2"; SHELLPKG="$3"; SHELLFILES="$4"; WIDGET="$5"; FAKE="$6"; MATRIX="$7"; NOCORE="$8"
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



# Start plasmashell the way the unit does: no respawn of its own. The crash is
# intended: no core, no DrKonqi (see the top of test-crash.sh).
ulimit -c 0
start() { # LOGFILE
    LD_PRELOAD="$TT_NOCORE${LD_PRELOAD:+:$LD_PRELOAD}" TICKTOCK_NO_CORE_LOG=1 KDE_DEBUG=1 \
    QML_IMPORT_PATH="$TT_QMLPATH" TICKTOCK_INPUT_MATRIX="$TT_MATRIX" QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="js.debug=true;org.ticktock.table.info=true;qml.debug=true" \
        plasmashell --no-respawn -p org.ticktock.desktop >"$1" 2>&1 &
    pid=$!
}
state() { # screens, shortcut holders and widgets of every Table, as one line
    script 'var s = ""; var ds = desktops(); for (var i = 0; i < ds.length; ++i) { var w = ds[i].widgets("org.ticktock.table.overlay"); s += ds[i].screen + ":"; for (var j = 0; j < w.length; ++j) { s += String(w[j].globalShortcut); } s += ","; } print(s)' | tr -d ' '
}
placed() { grep 'widgets shown: org' "$1" | sed 's/.*widgets shown: //' | tail -n 1 | sed 's/$/|/'; }
shown() { grep -c 'widget overlay shown' "$log"; }
hidden() { grep -c 'widget overlay hidden' "$log"; }
overlay() {
    dbus-send --session --print-reply --dest=org.kde.plasmashell /org/ticktock/Table/Overlay "org.ticktock.Table.Overlay.Summon" string: >/dev/null 2>&1
    sleep 1.5
}

start "$log"
answer=""
for i in $(seq 1 90); do
    answer=$(script 'print("panels=" + panels().length + " desktops=" + desktops().length)')
    case "$answer" in *desktops=[2-9]*) break ;; esac
    kill -0 $pid 2>/dev/null || break
    sleep 1
done
echo "layout=$answer" >>"$r"
waitlog "widget overlay ready" 20
sleep 2
script 'var ds = desktops(); for (var i = 0; i < ds.length; ++i) { ds[i].addWidget("org.kde.plasma.calendar", 160, 224, 416, 288); ds[i].addWidget("org.kde.plasma.analogclock", 624, 224, 320, 320); }' >/dev/null
# Wait for both widgets to be laid out (up to 30 s), not a fixed time.
for i in $(seq 1 60); do [ "$(placed "$log" | tr '|' '\n' | grep -c 'analogclock')" -ge 1 ] && break; sleep 0.5; done
sleep 2
echo "before_state=$(state)" >>"$r"
echo "before_places=$(placed "$log")" >>"$r"

# The crash: SIGSEGV, as the integration session sent it on the Dell. First,
# that it will leave no core: the preload ran in this very process, and the
# kernel made the files in its /proc entry root's, as it does for an undumpable
# process (the folder itself keeps its owner).
echo "no_core=$(grep -c "tick-tock-no-core: pid $pid core limit 0, undumpable" "$log")" >>"$r"
echo "proc_owner=$(stat -c %u /proc/$pid/status) me=$(id -u)" >>"$r"
echo "crashed=$pid at $(date +%s)" >>"$r"
kill -SEGV $pid
for i in $(seq 1 50); do kill -0 $pid 2>/dev/null || break; sleep 0.2; done
kill -0 $pid 2>/dev/null && { kill -KILL $pid; echo "crash_exit=survived" >>"$r"; } || echo "crash_exit=gone" >>"$r"
wait $pid 2>/dev/null
sleep 2

# The unit starts it again (if KCrash already did, in this nested bus, take
# that one: its pid is the bus name's owner; never look for plasmashell by name,
# a real session may be running).
log="$h/plasmashell.after.log"
t0=$(date +%s)
owner=$(dbus-send --session --print-reply=literal --dest=org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.GetNameOwner string:org.kde.plasmashell 2>/dev/null | tr -d ' ')
if [ -n "$owner" ]; then
    pid=$(dbus-send --session --print-reply=literal --dest=org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.GetConnectionUnixProcessID "string:$owner" | tr -s ' ' | sed 's/.* //')
    echo "restarted_by=kcrash" >>"$r"
    log="$h/plasmashell.log"
else
    start "$log"
    echo "restarted_by=unit" >>"$r"
fi
waitlog "widget overlay ready" 40
t1=$(date +%s)
echo "back_in=$((t1 - t0))" >>"$r"
# Back when the same widgets are laid out again (up to 30 s).
for i in $(seq 1 60); do [ "$(placed "$log")" = "$(placed "$h/plasmashell.log")" ] && break; sleep 0.5; done
sleep 3
echo "after_state=$(state)" >>"$r"
echo "after_places=$(placed "$log")" >>"$r"
before=$(shown)
overlay
echo "summon_opened=$(( $(shown) - before ))" >>"$r"
overlay
echo "summon_closed=$(hidden)" >>"$r"
# Meta+Space's own path, through kglobalaccel.
id=$(script 'print(desktops()[0].widgets("org.ticktock.table.overlay")[0].id)' | tr -d ' ')
before=$(shown)
dbus-send --session --print-reply --dest=org.kde.kglobalaccel /component/plasmashell \
    org.kde.kglobalaccel.Component.invokeShortcut "string:activate widget $id" >/dev/null 2>&1
sleep 1.5
echo "shortcut_opened=$(( $(shown) - before ))" >>"$r"
echo "alive=$(kill -0 $pid 2>/dev/null && echo yes || echo no)" >>"$r"
kill $pid 2>/dev/null
wait $pid 2>/dev/null
exit 0
SESSION
chmod +x "$home/session.sh"

TT_HOME="$home" TT_NOCORE="$NOCORE" TT_QMLPATH="$QMLPATH" TT_MATRIX="$MATRIX" TT_FAKE="$FAKE" TT_WIDGET="$WIDGET" \
XDG_CONFIG_HOME="$home/config" XDG_DATA_HOME="$home/data" XDG_CACHE_HOME="$home/cache" XDG_STATE_HOME="$home/state" \
XDG_RUNTIME_DIR="$home/runtime" XDG_DATA_DIRS="$home/share:$STAGE:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" \
KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 LIBGL_ALWAYS_SOFTWARE=1 QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="js.debug=true;kwin_scripting.debug=true" \
    timeout 200 dbus-run-session -- kwin_wayland --virtual --output-count 2 --width 1280 --height 800 --no-lockscreen \
    --exit-with-session "$home/session.sh" >"$home/kwin.log" 2>&1


# Where systemd-coredump runs, it has no entry for the crash (an entry, even
# one with no core stored, is what starts DrKonqi in the real session).
# Elsewhere (CI containers) there is nothing to ask.
crashed=$(sed -n 's/^crashed=\([0-9]*\) at .*/\1/p' "$home/result"); at=$(sed -n 's/^crashed=.* at //p' "$home/result")
if [ -n "$crashed" ] && command -v coredumpctl >/dev/null 2>&1 && [ -d /run/systemd/system ] && grep -q systemd-coredump /proc/sys/kernel/core_pattern; then
    sleep 3
    echo "core_entries=$(coredumpctl --no-pager list --no-legend --since="@$((at - 1))" "$crashed" 2>/dev/null | grep -c .)" >>"$home/result"
else
    echo "core_entries=n/a" >>"$home/result"
fi

echo "--- result"; cat "$home/result" 2>/dev/null
ok=1
check() { grep -Eq "$1" "$home/result" 2>/dev/null || { echo "FAIL: $2"; ok=0; }; }
check '^before_state=[0-9]+:Meta\+Space,[0-9]+:,$|^before_state=[0-9]+:,[0-9]+:Meta\+Space,$' "Meta+Space was not held by exactly one overlay before the crash"
check '^crash_exit=gone$' "plasmashell did not die of SIGSEGV"
check '^back_in=([0-9]|1[0-9])$' "the Table did not come back within 19 s"
check '^after_state=[0-9]+:.*,[0-9]+:.*,$' "the Tables came back without a screen number (-1) or fewer than two"
check '^summon_opened=1$' "after the crash, a summon did not open the overlay"
check '^summon_closed=1$' "after the crash, a second summon did not close the overlay"
check '^shortcut_opened=1$' "after the crash, Meta+Space (the overlay's global shortcut) did not open the overlay"
check '^alive=yes$' "plasmashell died after the crash"
check '^no_core=1$' "the crashed plasmashell did not load table-no-core (core limit 0, undumpable)"
# Root owns every /proc entry anyway (a container run as root): then only the preload's own word counts.
check '^proc_owner=0 me=[0-9]+$' "the crashed plasmashell was still dumpable (its /proc/PID/status not root's)"
check '^core_entries=(0|n/a)$' "the intended crash left a systemd-coredump entry (and with it a DrKonqi notification)"
# Same screens, same shortcut holder, same places as before.
b=$(sed -n 's/^before_state=//p' "$home/result"); a=$(sed -n 's/^after_state=//p' "$home/result")
[ -n "$b" ] && [ "$b" = "$a" ] || { echo "FAIL: the Tables' screens or Meta+Space's holder changed over the crash ($b, then $a)"; ok=0; }
bp=$(sed -n 's/^before_places=//p' "$home/result"); ap=$(sed -n 's/^after_places=//p' "$home/result")
[ -n "$bp" ] && [ "$bp" = "$ap" ] || { echo "FAIL: widgets moved over the crash ($bp, then $ap)"; ok=0; }
case "$a" in *-1:*) echo "FAIL: a Table has no screen number after the crash ($a)"; ok=0 ;; esac
if [ "$ok" = 1 ]; then
    echo "ok: after SIGSEGV the Table comes back with its screens, widgets and Meta+Space, and the overlay works"
    exit 0
fi
echo "--- plasmashell (tick-tock lines and errors)"
grep -E "tick-tock|qml|QML|error|Error|warn" "$home/plasmashell.after.log" 2>/dev/null | grep -v "^$" | tail -n 40
echo "--- kwin"; grep -v '^dbus-daemon' "$home/kwin.log" | tail -n 10
failed=1
exit 1

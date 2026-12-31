# SPDX-FileCopyrightText: Tick-Tock contributors
# SPDX-License-Identifier: GPL-2.0-or-later
#
# App launchers on the Table, for the end-to-end sessions: a session script
# sources this file after pie.sh. It uses the session's script(), $log, $h and
# $TT_FAKE, and, for the right-clicks, context pies' host ($TT_CONTEXTPIES).

# table_call METHOD APP: org.ticktock.Table's answer, as "boolean true".
table_call() {
    dbus-send --session --print-reply=literal --dest=org.kde.plasmashell /org/ticktock/Table "org.ticktock.Table.$1" "string:$2" 2>&1 | tr -s ' \n' ' ' | sed 's/^ *//; s/ *$//'
}

# launchers_on [SCREEN, 0 by default]: the desktop file ids of the launchers
# on that screen's desktop, sorted, with commas; "none" without any.
launchers_on() {
    ids=$(script 'var ws = desktopForScreen('"${1:-0}"').widgets("org.kde.plasma.icon"); var u = []; for (var i = 0; i < ws.length; ++i) { ws[i].currentConfigGroup = ["General"]; u.push(String(ws[i].readConfig("url")).replace(/.*\//, "").replace(/\.desktop$/, "")); } print(u.sort().join(","))' | tr -d ' ')
    echo "${ids:-none}"
}

# start_contextpies / stop_contextpies: context pies' host on the session bus.
start_contextpies() {
    TICKTOCK_INPUT_MATRIX="$TT_MATRIX" QML_IMPORT_PATH="$TT_QMLPATH" "$TT_CONTEXTPIES" >"$h/contextpies-launchers.log" 2>&1 &
    launchers_cp=$!
    for i in $(seq 1 75); do
        dbus-send --session --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.NameHasOwner string:org.ticktock.ContextPies 2>/dev/null | grep -q true && return 0
        sleep 0.2
    done
    return 1
}
stop_contextpies() { kill "$launchers_cp" 2>/dev/null; wait "$launchers_cp" 2>/dev/null; }

# click_launcher APP [SCREEN]: a right-click on the middle of APP's launcher
# on that screen's desktop; waits for the Table's right-press to reach context
# pies (its app-icon pie opened). Prints yes when it opened (every Table that
# asked for a pie before logs the answer, so the lines are not counted). The pie stays open:
# dismiss_pie closes it. Screens are side by side, 1280 wide, as these sessions
# make them.
click_launcher() {
    at=$(script 'var ws = desktopForScreen('"${2:-0}"').widgets("org.kde.plasma.icon"); for (var i = 0; i < ws.length; ++i) { ws[i].currentConfigGroup = ["General"]; if (String(ws[i].readConfig("url")).indexOf("/'"$1"'.desktop") >= 0) { var g = ws[i].geometry; print(Math.round(g.x + g.width / 2) + " " + Math.round(g.y + g.height / 2)); break; } }')
    # shellcheck disable=SC2086 # two words
    set -- "$1" "${2:-0}" $at
    [ -n "${4:-}" ] || { echo "no $1 on screen $2"; return 1; }
    opened=$(logged "$app_pie_opened")
    "$TT_FAKE" move $(($3 + $2 * 1280)) "$4" sleep 400 click right sleep 200
    waitcount "$app_pie_opened" "$opened"
    sleep 0.5
    [ "$(logged "$app_pie_opened")" -gt "$opened" ] && echo yes || echo no
}
dismiss_pie() {
    dbus-send --session --print-reply --dest=org.ticktock.ContextPies /ContextPies org.ticktock.ContextPies.Dismiss >/dev/null 2>&1
    sleep 0.6
}
app_pie_opened='app pie opened by'

# slice_point SLICE: where context pies draws a slice of the open pie ("id:<id>"
# or a label), as "X Y", waited for (5 s); nothing without one.
slice_point() {
    for i in $(seq 1 25); do
        point=$(dbus-send --session --print-reply=literal --dest=org.ticktock.ContextPies /ContextPies org.ticktock.ContextPies.SlicePoint "string:$1" 2>/dev/null | tr -d ' \n')
        [ -n "$point" ] && { echo "${point%,*} ${point#*,}"; return 0; }
        sleep 0.2
    done
    return 1
}

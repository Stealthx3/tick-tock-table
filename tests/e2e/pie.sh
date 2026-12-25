# SPDX-FileCopyrightText: Tick-Tock contributors
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Waiting for a pie and finding its slices, for the end-to-end sessions: a
# session script sources this file. It uses the session's $log (plasmashell's)
# and $r (the result file).
#
# A pie opens when plasmashell gets to it: the first one of a session can take
# more than a second on a slow machine. So count the log's lines before the
# gesture, then wait for one more; never read the log after a fixed time.
# (Moves and clicks sent meanwhile are not lost: plasmashell takes them in
# order once the pie is there.)

# logged PATTERN: how many lines of the log match.
logged() { grep -c "$1" "$log"; }

# waitcount PATTERN COUNT [SECONDS, 15 by default]: until the log has more
# than COUNT matching lines.
waitcount() {
    for i in $(seq 1 $((${3:-15} * 5))); do [ "$(logged "$1")" -gt "$2" ] && return 0; sleep 0.2; done
    return 1
}

# pie_slice PATTERN COUNT SLICE: waits for a pie's "... open at" line past the
# first COUNT, lets the pie settle, and prints where that line draws SLICE as
# "X Y ANGLE" (the pie's centre, degrees clockwise from 12): flick's arguments.
# SLICE is an id, or #N for the Nth. With no new pie, or no such slice in it,
# it prints nothing, returns 1 and leaves a no_slice= line in the result, which
# fails the test by name.
pie_slice() {
    if ! waitcount "$1" "$2"; then
        echo "no_slice=$3: no new \"$1\" in the log after 15 s" >>"$r"
        return 1
    fi
    sleep 0.8
    pie_line=$(grep "$1" "$log" | tail -n 1 | sed 's/.*open at //; s/ hub .*//')
    pie_at=${pie_line%%:*}
    case "$3" in
    '#'*) pie_angle=$(echo "${pie_line#*:}" | tr ',' '\n' | sed -n "${3#?}s/.*@//p") ;;
    *) pie_angle=$(echo "${pie_line#*:}" | tr ',' '\n' | sed -n "s/^$3@//p") ;;
    esac
    if [ -z "$pie_angle" ]; then
        echo "no_slice=$3: not in \"$1 $pie_line\"" >>"$r"
        return 1
    fi
    echo "${pie_at%,*} ${pie_at#*,} $pie_angle"
}

# hold_pointer: keeps one fake input device connected until release_pointer,
# as a computer keeps its mouse. The nested KWin has no input device of its
# own, and each $TT_FAKE call adds one and takes it away again, so without a
# holder the seat gains and loses its pointer (and keyboard) with every call,
# and plasmashell's Qt drops its wl_pointer each time, with any event it has
# not handed on yet. When plasmashell's GUI thread is held up across a click
# (a busy CI runner), the press and the release arrive in one batch, Qt keeps
# the release back for the next turn of its event loop (pointer frame
# compression), and the seat's loss of the pointer, in the same batch, throws
# it away: the pie then waits for a release that never comes
# (tick-tock-shell#157, Ubuntu 26.10). With the holder, the calls only move
# and click. Every session that sends input calls it once, before plasmashell
# starts, so plasmashell binds its pointer once; the holder goes when the
# session script exits, however it exits.
hold_pointer() {
    [ -n "${pointer_holder:-}" ] && return 0
    "$TT_FAKE" sleep 600000 &
    pointer_holder=$!
    trap release_pointer EXIT
}
release_pointer() {
    [ -n "${pointer_holder:-}" ] && kill "$pointer_holder" 2>/dev/null
    pointer_holder=""
}

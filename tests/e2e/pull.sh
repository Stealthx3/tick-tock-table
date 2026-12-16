# SPDX-FileCopyrightText: Tick-Tock contributors
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Pulling a slice past the rim (rule 2.14), for the end-to-end sessions: a
# session script sources this file. It uses the session's $log (plasmashell's)
# and $TT_FAKE (ticktock-fake-input).

# tick-tock-controls' notch, PullSettings::notchDistance (src/core/pull.h):
# how far past the rim a pull must go to run its action, at zoom 1. The only
# copy here; nothing in the running shell reports it.
PULL_NOTCH=110
# The pie's rim at zoom 1 (tick-tock-pie-engine, Metrics::radius), and the
# sessions' one virtual output.
PULL_RIM=150
PULL_SCREEN="1280 800"

# pull_args X Y ANGLE: the fake-input arguments that press the slice at ANGLE
# (degrees clockwise from 12) of the pie centred on (X, Y), pull it to 1.2
# times the notch, and let go there. The pull counts in any direction from the
# centre and the pie turns with it, so once out of the pie it bends from the
# slice's own direction to the nearest one that stays on the screen the whole
# way. Prints nothing (and says so on stderr) when no direction has the room.
pull_args() {
    awk -v x="$1" -v y="$2" -v a="$3" -v notch="$PULL_NOTCH" -v rim="$PULL_RIM" -v screen="$PULL_SCREEN" '
    function at(deg, dist) {
        px = sprintf("%.0f", x + dist * sin(deg * rad)) + 0
        py = sprintf("%.0f", y - dist * cos(deg * rad)) + 0
        return px >= 1 && px <= size[1] - 2 && py >= 1 && py <= size[2] - 2
    }
    function path(turn,    i, n, out) { # "" when a step leaves the screen
        n = 6 + int((turn < 0 ? -turn : turn) / 10)
        if (!at(a, from)) {
            return ""
        }
        out = " move " px " " py " sleep 60"
        for (i = 1; i <= n; ++i) {
            if (!at(a + turn * i / n, from + (end - from) * i / n)) {
                return ""
            }
            out = out " move " px " " py " sleep 60"
        }
        return out
    }
    BEGIN {
        rad = atan2(0, -1) / 180
        split(screen, size, " ")
        from = rim + 6 # just out of the pie, where no other slice is aimed
        end = rim + notch * 1.2
        if (at(a, rim * 2 / 3)) {
            start = "move " px " " py " sleep 200 down left sleep 150"
            for (t = 0; t <= 180 && route == ""; t += 5) {
                route = path(t)
                if (route == "") {
                    route = path(-t)
                }
            }
        }
        if (route == "") {
            print "pull.sh: no room on the screen for a pull from " x "," y " at " a > "/dev/stderr"
            exit 1
        }
        print start route " sleep 400 up left sleep 1500"
    }'
}

# pull_remove X Y: a right-click on the widget at (X, Y), then Remove on the
# widget pie it opens, pulled out from where the log says the slice is.
pull_remove() {
    n=$(grep -c 'widget pie open at' "$log")
    "$TT_FAKE" move "$1" "$2" sleep 400 click right sleep 300
    for i in $(seq 1 25); do [ "$(grep -c 'widget pie open at' "$log")" -gt "$n" ] && break; sleep 0.2; done
    sleep 0.5
    line=$(grep 'widget pie open at' "$log" | tail -n 1 | sed 's/.*open at //; s/ hub .*//')
    at=${line%%:*}
    a=$(echo "${line#*:}" | tr ',' '\n' | sed -n 's/^remove@//p')
    # shellcheck disable=SC2046
    "$TT_FAKE" $(pull_args "${at%,*}" "${at#*,}" "${a:-180}")
}

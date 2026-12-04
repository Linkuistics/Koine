#!/bin/bash
# Runs in the guest of scripts/vm-verify-held-interactions.sh, never on the host.
# It runs one action of a hold while the hold witness watches the keyboard
# states and the front app, all in one guest command. So the watch starts
# before the action and stops after it, with no guest round trip between them.
# After the watch, it reads the keyboard states and the front app once more.
#
# usage: vm-held-interactions-guest.sh <label> <settle seconds> <action...>
#
#   call <credential file> <client case> [argument...]
#       One call of the app input client.
#   start <credential file> <target> process|session
#       Start on the target. When the outcome is STARTED, a renewer starts in
#       the background. It renews the hold every two seconds, as a client whose
#       user reads the list, until the hold ends or the idle action stops it.
#       So the host can read the screen between the calls of a hold without
#       passing the inactivity bound.
#   idle <seconds>
#       Stops the renewer, waits until it exits, and then waits the seconds.
#   front <app path>
#       Opens the app, which brings it to the front.
#   quit
#       Asks Koine to quit with the quit Apple event, and waits until its
#       process exits. Koine does not come to the front.
#
# The action writes one JSON line to $HOME/runs/<label>.json. The guest records
# the start and the end of the action in $HOME/runs/<label>.time, as two
# instants in seconds since the epoch. The witness writes
# $HOME/runs/<label>.w/witness.json, and the read after the watch goes to
# $HOME/runs/<label>.state.json. The TestAnyware agent can report a complete
# command as timed out, and the host then repeats it. So the first run takes a
# guard directory, and a repeat does nothing. A call therefore never runs twice.
set -u

label="$1"
settle="$2"
action="$3"
shift 3
runs="${HOME}/runs"
client="${HOME}/vm-verify-app-input-client.py"
operations="${HOME}/input-operations.graphql"
mkdir -p "${runs}"
now() { python3 -c 'import time; print("%.3f" % time.time())'; }
mkdir "${runs}/${label}.started" 2>/dev/null || exit 0
"${HOME}/HoldWitness" watch "${runs}/${label}.w" 60 >/dev/null 2>&1 &
for _ in $(seq 1 100); do
    [ -e "${runs}/${label}.w/ready.json" ] && break
    sleep 0.1
done
began="$(now)"
case "${action}" in
call)
    credential="$1"
    shift
    python3 "${client}" "${credential}" "${operations}" "$@" >"${runs}/${label}.tmp" 2>"${runs}/${label}.err"
    ;;
start)
    python3 "${client}" "$1" "${operations}" start "$2" "$3" >"${runs}/${label}.tmp" 2>"${runs}/${label}.err"
    hold="$(python3 -c 'import json, sys
answer = json.load(open(sys.argv[1]))["response"]["data"]["inputStartHold"]
print(answer["hold"] if answer["outcome"] == "STARTED" else "")' "${runs}/${label}.tmp" 2>/dev/null)"
    if [ -n "${hold}" ]; then
        rm -f "${runs}/renew.stop"
        nohup python3 "${client}" "$1" "${operations}" renew-loop "${hold}" "${runs}/renew.stop" \
            "${runs}/${label}.renew.jsonl" >/dev/null 2>&1 &
        echo "$!" >"${runs}/renew.pid"
    fi
    ;;
idle)
    touch "${runs}/renew.stop"
    pid="$(cat "${runs}/renew.pid" 2>/dev/null || true)"
    for _ in $(seq 1 30); do
        if [ -z "${pid}" ] || ! kill -0 "${pid}" 2>/dev/null; then break; fi
        sleep 0.2
    done
    stopped=true
    if [ -n "${pid}" ] && kill -0 "${pid}" 2>/dev/null; then stopped=false; fi
    sleep "$1"
    echo "{\"idle\": $1, \"renewerStopped\": ${stopped}}" >"${runs}/${label}.tmp"
    ;;
front)
    open "$1"
    echo "{\"opened\": \"$1\"}" >"${runs}/${label}.tmp"
    ;;
quit)
    osascript -e 'tell application id "dev.antony.Koine" to quit' >"${runs}/${label}.err" 2>&1
    exited=false
    for _ in $(seq 1 100); do
        if ! pgrep -f /Applications/Koine.app >/dev/null; then
            exited=true
            break
        fi
        sleep 0.2
    done
    echo "{\"quit\": true, \"exited\": ${exited}}" >"${runs}/${label}.tmp"
    ;;
*)
    echo "{\"error\": \"unknown action ${action}\"}" >"${runs}/${label}.tmp"
    ;;
esac
ended="$(now)"
echo "${began} ${ended}" >"${runs}/${label}.time"
mv "${runs}/${label}.tmp" "${runs}/${label}.json"
# The settle time lets Koine and the app react after the action.
sleep "${settle}"
touch "${runs}/${label}.w/stop"
for _ in $(seq 1 50); do
    [ -e "${runs}/${label}.w/witness.json" ] && break
    sleep 0.1
done
"${HOME}/HoldWitness" state >"${runs}/${label}.state.json" 2>/dev/null

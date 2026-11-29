#!/bin/bash
# Runs in the guest of scripts/vm-verify-app-menus.sh, never on the host. It runs
# one call of the menus client while the menu witness watches one app, all in one
# guest command. So the witness starts before the call and stops after it, with
# no guest round trip between them.
#
# usage: vm-app-menus-accept-guest.sh <label> <pid> <settle seconds> <command...>
#
# The command writes its answer to $HOME/runs/<label>.json. The guest records the
# start and the end of the command in $HOME/runs/<label>.time, as two instants in
# seconds since the epoch. The witness writes $HOME/runs/<label>.w/witness.json.
# The TestAnyware agent can report a complete command as timed out, and the host
# then repeats it. So the first run takes a guard directory, and a repeat does
# nothing. A press therefore never runs twice.
set -u

label="$1"
pid="$2"
settle="$3"
shift 3
runs="${HOME}/runs"
now() { python3 -c 'import time; print("%.3f" % time.time())'; }
mkdir "${runs}/${label}.started" 2>/dev/null || exit 0
"${HOME}/MenuWitness" watch "${pid}" "${runs}/${label}.w" >/dev/null 2>&1 &
for _ in $(seq 1 100); do
    [ -e "${runs}/${label}.w/ready.json" ] && break
    sleep 0.1
done
began="$(now)"
"$@" >"${runs}/${label}.tmp" 2>"${runs}/${label}.err"
ended="$(now)"
echo "${began} ${ended}" >"${runs}/${label}.time"
mv "${runs}/${label}.tmp" "${runs}/${label}.json"
# The settle time lets an app react after the call, such as by activation.
sleep "${settle}"
touch "${runs}/${label}.w/stop"
for _ in $(seq 1 50); do
    [ -e "${runs}/${label}.w/witness.json" ] && break
    sleep 0.1
done

#!/bin/bash
# Runs in the guest of scripts/vm-check-app-menus.sh, never on the host. It runs
# one action of the app menu probe while the menu witness watches the app, all
# in one guest command. So the witness starts before the action and stops after
# it, with no guest round trip between them.
#
# usage: vm-app-menus-guest.sh <label> <pid> <settle seconds> <probe arguments...>
#
# The probe writes $HOME/runs/<label>.json. The witness writes
# $HOME/runs/<label>.w/witness.json. The TestAnyware agent can report a complete
# command as timed out, and the host then repeats it. So the first run takes a
# guard directory, and a repeat does nothing.
set -u

label="$1"
pid="$2"
settle="$3"
shift 3
runs="${HOME}/runs"
mkdir "${runs}/${label}.started" 2>/dev/null || exit 0
"${HOME}/MenuWitness" watch "${pid}" "${runs}/${label}.w" >/dev/null 2>&1 &
for _ in $(seq 1 100); do
    [ -e "${runs}/${label}.w/ready.json" ] && break
    sleep 0.1
done
"${HOME}/AppMenuProbe" "$@" --out "${runs}/${label}.json" >/dev/null
# The settle time lets an app react after the action, such as by activation.
sleep "${settle}"
touch "${runs}/${label}.w/stop"
for _ in $(seq 1 50); do
    [ -e "${runs}/${label}.w/witness.json" ] && break
    sleep 0.1
done

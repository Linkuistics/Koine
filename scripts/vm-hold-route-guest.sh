#!/bin/bash
# Runs in the guest of scripts/vm-check-hold-route.sh, never on the host. It
# runs one part of a hold while the hold witness watches the keyboard states
# and the front app, all in one guest command. So the watch starts before the
# post and stops after it, with no guest round trip between them.
#
# usage: vm-hold-route-guest.sh <label> <settle seconds> <probe arguments...>
#
# The probe writes $HOME/runs/<label>.json. The witness writes
# $HOME/runs/<label>.w/witness.json. The TestAnyware agent can report a complete
# command as timed out, and the host then repeats it. So the first run takes a
# guard directory, and a repeat posts nothing.
set -u

label="$1"
settle="$2"
shift 2
runs="${HOME}/runs"
mkdir -p "${runs}"
mkdir "${runs}/${label}.started" 2>/dev/null || exit 0
"${HOME}/HoldWitness" watch "${runs}/${label}.w" 60 >/dev/null 2>&1 &
for _ in $(seq 1 100); do
    [ -e "${runs}/${label}.w/ready.json" ] && break
    sleep 0.1
done
"${HOME}/KeystrokeProbe" "$@" --out "${runs}/${label}.json" >/dev/null
# The settle time lets the app react after the post, such as by activation.
sleep "${settle}"
touch "${runs}/${label}.w/stop"
for _ in $(seq 1 50); do
    [ -e "${runs}/${label}.w/witness.json" ] && break
    sleep 0.1
done

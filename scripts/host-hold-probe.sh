#!/bin/bash
# The host part of the hold probe (hold-probe-k2), on Antony's Mac, at a time
# that he sets and with the walks that he approved. A VM cannot run Dia past its
# account, so the probe walks Dia's recent-tab switcher here, from the terminal
# of the session, with the Accessibility consent and the posting access that
# the terminal holds. The procedure and its recorded evidence:
# docs/verification/hold-probe.md
#
# Each walk is one command, with timed pauses between its posts. Antony watches
# Dia, and he reports what he saw after the walk ends. A reply typed into the
# terminal during a walk would take the front from Dia.
#
#   consent      reads the consent of the terminal, Dia and the front app. It posts nothing
#   commit       Control down and Tab, a 5 s pause, Tab, Shift-Tab, then the release of Control
#   cancel       Control down and Tab, Tab, then Escape and the release of Control
#   real-input   Control down and Tab, a 12 s pause for Antony's Shift press and pointer
#                move, then Escape and the release of Control
#   front-change Control down and Tab, then the key witness opens in front, and the probe
#                sends Escape and the release of Control to Dia
#   commit-hid   the commit walk at the HID event tap, the control for a session-wide
#                hold. Control stays down in the session for about 12 s
#   release      Escape and the release of Control to Dia: the recovery after a failed walk
#
# The session-route walks (held-interactions-k3) test the design's session
# route. Control goes down and up at the HID event tap, while Dia is in front.
# Each chord goes to Dia alone with CGEventPostToPid, with the Control flag:
#
#   commit-session        Control down, Tab, a 5 s pause, Tab, Shift-Tab, then the release
#   cancel-session        Control down, Tab, Tab, then Escape and the release
#   front-change-session  Control down and Tab, then the key witness opens in front.
#                         Escape goes to Dia alone, and the release goes to the HID event tap
#   release-session       Escape to Dia, then the release of Control at the HID event tap
#
# Each walk refuses unless KOINE_HOST_PROBE=approved, so nothing runs by
# accident. Each walk brings Dia to the front, and it refuses when Dia does not
# come to the front. The keystroke probe posts each part with CGEventPostToPid
# to Dia alone. The hold witness watches the session keyboard state during each
# post. Only commit-hid posts at the HID event tap, and only while Dia is in
# front. It reads the front tab of Dia through Accessibility at the start and at
# the end of each walk, and it logs whether the tab changed, never a title.
# No step types text or closes a tab. If a walk stops early, the exit trap
# sends Escape and the release of Control to Dia. After commit-hid, it sends
# only the release, because an Escape at the HID event tap goes to the front app.
# After a session-route walk, it sends Escape to Dia alone and the release at
# the HID event tap.
set -euo pipefail

cd "$(dirname "$0")/.."
[ "${KOINE_HOST_PROBE:-}" = approved ] || {
    echo "Error: the host probe runs only at the time Antony set, with KOINE_HOST_PROBE=approved." >&2
    exit 2
}
DIA_BUNDLE=company.thebrowser.dia
BUILD="$(pwd)/.build/hold-probe"
EVIDENCE="$(pwd)/.build/hold-probe-host"
PROBE="${BUILD}/KeystrokeProbe"
WITNESS="${BUILD}/HoldWitness"
KEY_WITNESS="${BUILD}/KeyWitness.app"
# The source user data of the probe's events (probeTag in its main.swift).
TAG=21202244876653122
mkdir -p "${EVIDENCE}/runs"
chmod 700 "${EVIDENCE}"
exec > >(tee -a "${EVIDENCE}/host.log") 2>&1

say() { printf '\n== %s %s\n' "$(date '+%H:%M:%S')" "$*"; }
fail() {
    echo "FAILED: $*"
    exit 1
}
for tool in "${PROBE}" "${WITNESS}" "${KEY_WITNESS}/Contents/MacOS/KeyWitness"; do
    [ -x "${tool}" ] || fail "${tool} is missing. Build it with Fixtures/*/build.sh .build/hold-probe"
done
dia_pid() { pgrep -x Dia | head -1 || true; }
front_bundle() { "${WITNESS}" state | jq -r '.front.bundle'; }

HOLD_OPEN=''
# On an early exit with a hold open, cancel it: Escape, then the release.
cleanup() {
    if [ "${HOLD_OPEN}" = session ]; then
        echo "The walk stopped with Control held in the session. Sending Escape to Dia and the release of Control."
        "${PROBE}" hold-step "${DIA}" ctrl escape >/dev/null || true
        "${PROBE}" hold-up hid ctrl >/dev/null || true
    elif [ "${HOLD_OPEN}" = hid ]; then
        echo "The walk stopped with Control held in the session. Sending the release of Control."
        "${PROBE}" hold-up hid ctrl >/dev/null || true
    elif [ -n "${HOLD_OPEN}" ]; then
        echo "The walk stopped with Control held in Dia. Sending Escape and the release of Control."
        "${PROBE}" hold-step "${HOLD_OPEN}" ctrl escape >/dev/null || true
        "${PROBE}" hold-up "${HOLD_OPEN}" ctrl >/dev/null || true
    fi
}
trap cleanup EXIT

# part <label> <probe arguments...>: one post while the hold witness watches.
# Fails unless the watch began before the post and ended after it. With
# EXPECT=route-a, it fails unless the session keyboard state and the HID system
# state stayed without Control. With EXPECT=hid, it fails unless the session
# state held Control and Dia stayed the front app. With EXPECT=held, it fails
# unless the session state held Control, whichever app was in front.
EXPECT=route-a
part() {
    local label="$1" dir probe witness
    shift
    dir="${EVIDENCE}/runs/$(date +%H%M%S)-${label}"
    "${WITNESS}" watch "${dir}" 30 >/dev/null 2>&1 &
    for _ in $(seq 1 100); do
        [ -e "${dir}/ready.json" ] && break
        sleep 0.1
    done
    probe="$("${PROBE}" "$@")"
    sleep 0.3
    touch "${dir}/stop"
    for _ in $(seq 1 50); do
        [ -e "${dir}/witness.json" ] && break
        sleep 0.1
    done
    witness="$(cat "${dir}/witness.json" 2>/dev/null || true)"
    [ -n "${witness}" ] || fail "the hold witness wrote no answer for ${label}"
    jq -e '.trusted and .postAccess and .posted' >/dev/null <<<"${probe}" || fail "the probe could not post ${label}: ${probe}"
    echo "${label}: $(jq -c '{command, held, chord, target, events: [.events[] | [.keycode, .down, .flags]]}' <<<"${probe}")"
    echo "  witness: $(jq -c '{samples, sessionControl, hidControl, fronts: [.fronts[].bundle]}' <<<"${witness}")"
    jq -e --argjson p "${probe}" '.endedBy == "stop" and .began < $p.started and .ended > $p.time' >/dev/null <<<"${witness}" ||
        fail "the watch of ${label} did not span the post"
    if [ "${EXPECT}" = hid ]; then
        jq -e --arg dia "${DIA_BUNDLE}" '.sessionControl and ([.fronts[].bundle] | unique == [$dia])' >/dev/null <<<"${witness}" ||
            fail "the session state did not hold Control during ${label}, or Dia left the front"
    elif [ "${EXPECT}" = held ]; then
        jq -e '.sessionControl' >/dev/null <<<"${witness}" ||
            fail "the session state did not hold Control during ${label}"
    else
        jq -e '(.sessionControl or .hidControl) | not' >/dev/null <<<"${witness}" ||
            fail "a keyboard state held Control during ${label}"
    fi
}
# dia_front: brings Dia to the front, and refuses unless it is there. Leaves its pid in DIA.
dia_front() {
    DIA="$(dia_pid)"
    [ -n "${DIA}" ] || fail "Dia is not running"
    open -b "${DIA_BUNDLE}"
    for _ in $(seq 1 20); do
        [ "$(front_bundle)" = "${DIA_BUNDLE}" ] && break
        sleep 0.2
    done
    [ "$(front_bundle)" = "${DIA_BUNDLE}" ] || fail "Dia did not come to the front"
    # Dia can be in another Space. The switch to its Space animates after
    # activation, so the walk waits until the animation ends.
    sleep 3
    [ "$(front_bundle)" = "${DIA_BUNDLE}" ] || fail "Dia left the front during the switch of Space"
    echo "Dia in front, pid ${DIA}"
}
tab_record() { "${WITNESS}" tab "${DIA}" "${EVIDENCE}/tab" record | jq -c '{window, titlePresent, tabs, selectedIndex}'; }
tab_changed() {
    local answer
    answer="$("${WITNESS}" tab "${DIA}" "${EVIDENCE}/tab" compare)"
    echo "front tab: $(jq -c '{titlePresent, tabs, selectedIndex, changed}' <<<"${answer}")"
}
# open_walk: Dia in front, the start tab recorded, then Control down and Tab.
open_walk() {
    dia_front
    echo "start tab: $(tab_record)"
    sleep 2
    HOLD_OPEN="${DIA}"
    part down hold-down "${DIA}" ctrl
    part open hold-step "${DIA}" ctrl tab
}
end_walk() {
    part escape hold-step "${DIA}" ctrl escape
    part release hold-up "${DIA}" ctrl
    HOLD_OPEN=''
}
# open_session_walk: Dia in front, the start tab recorded, then Control down at
# the HID event tap and Tab to Dia alone.
open_session_walk() {
    dia_front
    echo "start tab: $(tab_record)"
    sleep 2
    EXPECT=hid
    HOLD_OPEN=session
    part down hold-down hid ctrl
    part open hold-step "${DIA}" ctrl tab
}
# released: fails unless neither keyboard state holds Control.
released() {
    "${PROBE}" keystate | jq -e '(.session.control or .hid.control) | not' >/dev/null ||
        fail "a keyboard state still holds Control after the release"
    echo "after the release: $("${PROBE}" keystate | jq -c '{session: .session.control, hid: .hid.control}')"
}

case "${1:-}" in
consent)
    say "The consent of the terminal, read without a dialog"
    "${PROBE}" keystate | jq -c '{trusted, postAccess, listenAccess, session, hid, front: .front.bundle}'
    "${PROBE}" keystate | jq -e '.trusted and .postAccess' >/dev/null ||
        fail "the terminal lacks Accessibility consent or posting access. Stop and ask Antony."
    echo "Dia: pid $(dia_pid), $(defaults read /Applications/Dia.app/Contents/Info.plist CFBundleShortVersionString 2>/dev/null || echo 'version unknown')"
    echo "macOS: $(sw_vers -productVersion) ($(sw_vers -buildVersion))"
    ;;
commit)
    say "Walk: open, stay open, Tab and Shift-Tab, then the release of Control"
    open_walk
    sleep 5
    part tab hold-step "${DIA}" ctrl tab
    sleep 3
    part shift-tab hold-step "${DIA}" ctrl shift+tab
    sleep 3
    part release hold-up "${DIA}" ctrl
    HOLD_OPEN=''
    sleep 1
    tab_changed
    echo "Antony reports: did the switcher open and stay open, did the highlight move, and did Dia switch tabs?"
    ;;
cancel)
    say "Walk: open, Tab, then Escape and the release of Control"
    open_walk
    sleep 3
    part tab hold-step "${DIA}" ctrl tab
    sleep 3
    end_walk
    sleep 1
    tab_changed
    echo "Dia must stay on its tab: changed must be false."
    ;;
real-input)
    say "Walk: open, then 12 s for Antony's Shift press and pointer move, then Escape and the release"
    open_walk
    echo "Press Shift once now, then move the pointer."
    sleep 12
    end_walk
    sleep 1
    tab_changed
    echo "Antony reports what Dia did after the Shift press and after the pointer move."
    ;;
front-change)
    say "Walk: open, then the key witness in front, then Escape and the release to Dia"
    open_walk
    sleep 3
    : >"${EVIDENCE}/keywitness.jsonl"
    open "${KEY_WITNESS}" --args "${EVIDENCE}/keywitness.jsonl"
    for _ in $(seq 1 30); do
        [ "$(front_bundle)" = dev.koine.test.KeyWitness ] && break
        sleep 0.2
    done
    [ "$(front_bundle)" = dev.koine.test.KeyWitness ] || fail "the key witness did not come to the front"
    echo "key witness in front"
    sleep 2
    end_walk
    sleep 1
    echo "key witness: $(jq -sc "[.[] | [.kind, .keycode, .flags, (.sourceUserData == ${TAG})]]" "${EVIDENCE}/keywitness.jsonl")"
    jq -se 'map(select(.sourceUserData == '"${TAG}"')) == []' "${EVIDENCE}/keywitness.jsonl" >/dev/null ||
        fail "a probe event reached the key witness"
    pkill -x KeyWitness || true
    dia_front
    tab_changed
    echo "Antony reports what Dia did when the key witness came to the front, and after the release."
    ;;
commit-hid)
    say "Control walk at the HID event tap: open, stay open, Tab and Shift-Tab, then the release"
    dia_front
    echo "start tab: $(tab_record)"
    sleep 2
    EXPECT=hid
    HOLD_OPEN=hid
    part down hold-down hid ctrl
    part open hold-step hid ctrl tab
    sleep 5
    part tab hold-step hid ctrl tab
    sleep 3
    part shift-tab hold-step hid ctrl shift+tab
    sleep 3
    part release hold-up hid ctrl
    HOLD_OPEN=''
    "${PROBE}" keystate | jq -e '(.session.control or .hid.control) | not' >/dev/null ||
        fail "a keyboard state still holds Control after the release"
    echo "after the release: $("${PROBE}" keystate | jq -c '{session: .session.control, hid: .hid.control}')"
    sleep 1
    tab_changed
    echo "Antony reports: did the switcher open and stay open, did the highlight move, and did Dia switch tabs?"
    ;;
commit-session)
    say "Session-route walk: open, stay open, Tab and Shift-Tab to Dia alone, then the release"
    open_session_walk
    sleep 5
    part tab hold-step "${DIA}" ctrl tab
    sleep 3
    part shift-tab hold-step "${DIA}" ctrl shift+tab
    sleep 3
    part release hold-up hid ctrl
    HOLD_OPEN=''
    released
    sleep 1
    tab_changed
    echo "Antony reports: did the list open and stay open, did the highlight move, and did Dia switch tabs?"
    ;;
cancel-session)
    say "Session-route walk: open, Tab to Dia alone, then Escape to Dia and the release"
    open_session_walk
    sleep 3
    part tab hold-step "${DIA}" ctrl tab
    sleep 3
    part escape hold-step "${DIA}" ctrl escape
    part release hold-up hid ctrl
    HOLD_OPEN=''
    released
    sleep 1
    tab_changed
    echo "Dia must stay on its tab: changed must be false."
    ;;
front-change-session)
    say "Session-route walk: open, then the key witness in front, then Escape to Dia and the release"
    open_session_walk
    sleep 3
    : >"${EVIDENCE}/keywitness.jsonl"
    open "${KEY_WITNESS}" --args "${EVIDENCE}/keywitness.jsonl"
    for _ in $(seq 1 30); do
        [ "$(front_bundle)" = dev.koine.test.KeyWitness ] && break
        sleep 0.2
    done
    [ "$(front_bundle)" = dev.koine.test.KeyWitness ] || fail "the key witness did not come to the front"
    echo "key witness in front"
    sleep 2
    EXPECT=held
    part escape hold-step "${DIA}" ctrl escape
    part release hold-up hid ctrl
    HOLD_OPEN=''
    released
    sleep 1
    echo "key witness: $(jq -sc "[.[] | [.kind, .keycode, .flags, (.sourceUserData == ${TAG})]]" "${EVIDENCE}/keywitness.jsonl")"
    # Only the release of Control (key code 59) may reach the new front app.
    jq -se 'map(select(.sourceUserData == '"${TAG}"' and .keycode != 59)) == []' "${EVIDENCE}/keywitness.jsonl" >/dev/null ||
        fail "a probe event other than the release of Control reached the key witness"
    pkill -x KeyWitness || true
    dia_front
    tab_changed
    echo "Antony reports what Dia did when the key witness came to the front, and after the release. Dia should keep its tab."
    ;;
release-session)
    say "Recovery: Escape to Dia, then the release of Control at the HID event tap"
    DIA="$(dia_pid)"
    [ -n "${DIA}" ] || fail "Dia is not running"
    "${PROBE}" hold-step "${DIA}" ctrl escape >/dev/null
    "${PROBE}" hold-up hid ctrl >/dev/null
    released
    ;;
release)
    say "Recovery: Escape and the release of Control to Dia"
    DIA="$(dia_pid)"
    [ -n "${DIA}" ] || fail "Dia is not running"
    end_walk
    ;;
*)
    echo "usage: KOINE_HOST_PROBE=approved $0 consent|commit|commit-hid|cancel|real-input|front-change|release|commit-session|cancel-session|front-change-session|release-session" >&2
    exit 2
    ;;
esac

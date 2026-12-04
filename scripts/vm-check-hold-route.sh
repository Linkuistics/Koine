#!/bin/bash
# shellcheck disable=SC2016  # guest-side $HOME
# Probes the per-process route for a hold (hold-probe-k2) in a clean clone of
# the prepared launcher image (task launchers:prepare), never on the host. A
# hold keeps Control down in a target app across several posts, and route A
# sends each post into the target's own event stream with CGEventPostToPid.
#
# Fixtures/KeystrokeProbe posts the parts of a hold as Modaliser's
# KeystrokeEmitter builds them: the Control key-down event, step chords with
# the held flag, a cancel chord and the Control key-up event. Three witnesses
# share no code with the probe:
#
#   - Fixtures/HoldWitness watches the session keyboard state, the HID system
#     state and the front app during each post, in the same guest command.
#   - OCR reads Zed's tab switcher and the word in the editor. Zed previews the
#     highlighted tab, so the word names the highlighted tab while the switcher
#     is open, and the active tab after it closes.
#   - Fixtures/KeyWitness records each key that reaches it while it is in front.
#
# The run walks Zed's tab switcher, and the key witness once:
#
#   1. Route A: open, stay open, Tab and Shift-Tab, then the release of Control.
#   2. Control run at the HID event tap: the same walk with a session-wide hold.
#   3. Route A: open, Tab, then Escape and the release.
#   4. Route A: a real Shift-F19 press and pointer moves during the hold. The
#      VNC channel sends Shift only as the modifier of another key, and Zed
#      binds no action to F19.
#   5. Route A: the hold while Zed is in the background.
#   6. Route A: the front app changes during the hold, and then the probe sends
#      Escape and the release to Zed.
#   7. Route A: Control down, Tab and the release to the key witness, three
#      times. The key witness records the class property NSEvent.modifierFlags
#      with each event. GPUI reads this value only when a window becomes
#      active or inactive.
#   8. Route A: walk 1 in Zed ten times, to count how often the release commits.
#   9. Route A: a pointer move over Zed between the Control-down and the Tab, a
#      pointer move between the Tab and the release, and an activation of Zed
#      between the Control-down and the Tab, three times each. GPUI keeps the
#      modifiers from the app's own flagsChanged events, and each mouse event
#      and each activation replaces them with the session state. So the source
#      predicts that a pointer move or an activation before the Tab stops the
#      release from committing.
#
# Koine is not installed. The procedure and its recorded evidence:
# docs/verification/hold-probe.md
#
# Exit 0: the run recorded every walk. Exit 3: Zed did not open its switcher on
# the route A hold. Exit 4: the control run at the HID event tap did not commit
# a tab, so the run cannot tell the route from the harness.
# KOINE_LAUNCHERS_IMAGE is the prepared image (default koine-launchers-prepared).
# KOINE_VM_KEEP=1 leaves the VM running afterwards, for inspection.
set -euo pipefail

cd "$(dirname "$0")/.."
# shellcheck source=scripts/signing-env.sh
source scripts/signing-env.sh

# shellcheck disable=SC2034  # read by vm-verify-lib.sh
KOINE_VM_NO_APP=1
# shellcheck disable=SC2034  # read by vm-verify-lib.sh
KOINE_VM_LOG_PREFIX="hold-route-"
# shellcheck disable=SC2034  # read by vm-verify-lib.sh
KOINE_VM_BASE="${KOINE_LAUNCHERS_IMAGE:-koine-launchers-prepared}"
# shellcheck source=scripts/vm-verify-lib.sh
source scripts/vm-verify-lib.sh
# shellcheck source=scripts/vm-verify-desktop-lib.sh
source scripts/vm-verify-desktop-lib.sh

BUILT="$(Fixtures/KeystrokeProbe/build.sh .build/hold-probe)"
PROBE="$(sed -n 1p <<<"${BUILT}")"
HOLD_WITNESS="$(Fixtures/HoldWitness/build.sh .build/hold-probe)"
WITNESS_APP="$(Fixtures/KeyWitness/build.sh .build/hold-probe)"
WINDOWS="$(Fixtures/WindowIdentityProbe/build.sh .build/probe)"
# The source user data of the probe's events (probeTag in its main.swift).
TAG=21202244876653122
WLOG='$HOME/keywitness.jsonl'
# The one word in each file. A file name never contains its word.
WORDS="Kilimanjaro Matterhorn Everest"
OBSERVED=()

observe() {
    echo "OBSERVED: $*"
    OBSERVED+=("$*")
}

# part <label> <settle seconds> <probe arguments...>: one post while the hold
# witness watches, in one guest command. Fails unless the watch began before
# the probe began and ended after it. Leaves PART_CONTROL, true when either
# keyboard state held Control, and PART_FRONTS.
part() {
    local label="$1" settle="$2" probe witness
    shift 2
    guest "bash \$HOME/vm-hold-route-guest.sh ${label} ${settle} $*" >/dev/null || true
    probe="$(guest_text "cat \$HOME/runs/${label}.json" | grep '^{' | tail -1 || true)"
    witness="$(guest_text "cat \$HOME/runs/${label}.w/witness.json" | grep '^{' | tail -1 || true)"
    [ -n "${probe}" ] || fail "the probe wrote no answer for ${label}"
    [ -n "${witness}" ] || fail "the hold witness wrote no answer for ${label}"
    jq -e '.trusted and .postAccess and .posted' >/dev/null <<<"${probe}" || fail "the probe could not post ${label}: ${probe}"
    jq -e --argjson p "${probe}" '.endedBy == "stop" and .began < $p.started and .ended > $p.time' >/dev/null <<<"${witness}" ||
        fail "the watch of ${label} did not span the post: ${witness} ${probe}"
    echo "${label}: $(jq -c '{command, route, held, chord, events: [.events[] | [.keycode, .down, .flags]]}' <<<"${probe}")"
    echo "  witness: $(jq -c '{samples, sessionControl, hidControl, fronts: [.fronts[].name]}' <<<"${witness}")"
    PART_CONTROL="$(jq -r '.sessionControl or .hidControl' <<<"${witness}")"
    PART_FRONTS="$(jq -c '[.fronts[].name]' <<<"${witness}")"
}
# route_a_part: a route A part, whose watch must show no Control in either state.
route_a_part() {
    part "$@"
    [ "${PART_CONTROL}" = false ] || fail "a keyboard state held Control during the route A post $1"
}

front_json() { guest_json '$HOME/WindowIdentityProbe focused' | jq -c '.application'; }
# bring_front <name> <guest command>: runs the command, then waits until the
# window witness names the app in front.
bring_front() {
    local app
    guest "$2" >/dev/null || true
    for _ in $(seq 1 20); do
        app="$(front_json 2>/dev/null || echo null)"
        if [ "$(jq -r '.name // ""' <<<"${app}")" = "$1" ]; then
            echo "front app: $1 (pid $(jq -r '.pid' <<<"${app}"))"
            return 0
        fi
        sleep 2
    done
    fail "$1 did not come to the front; front app: ${app}"
}
# ocr <text>: one OCR answer for the text, retried until the screen reads.
ocr() {
    local found
    for _ in 1 2 3; do
        found="$(testanyware screen find-text "$1" --json 2>/dev/null)" || true
        if jq -e '.ok == true' >/dev/null 2>&1 <<<"${found}"; then
            echo "${found}"
            return 0
        fi
        sleep 2
    done
    fail "the screen could not be read for \"$1\""
}
# zed_state: "<word> <rows>", the words in Zed's editor (joined by "+", or
# none) and the rows of the tab switcher. OCR can lag a redraw, so it reads
# until two reads agree. The rows are the file names below the tab bar and
# right of the breadcrumb in Zed's window.
zed_state() {
    local last='' now word rows w
    for _ in 1 2 3 4 5 6; do
        sleep 1
        word=''
        for w in ${WORDS}; do
            if [ "$(ocr "${w}" | jq -r '.total')" -ge 1 ]; then word="${word:+${word}+}${w}"; fi
        done
        rows="$(ocr '.txt' | jq --argjson r "${ZED_FRAME}" '[.detections[] | select((.text | endswith(".txt")) and .y > ($r[1] + 80) and .y < ($r[1] + $r[3] - 60) and .x > ($r[0] + 150))] | length')"
        now="${word:-none} ${rows}"
        if [ "${now}" = "${last}" ]; then
            echo "${now}"
            return 0
        fi
        last="${now}"
    done
    echo "${last}"
}
# read_zed <label>: reads Zed into WORD and ROWS, prints them and captures the screen.
read_zed() {
    read -r WORD ROWS <<<"$(zed_state)"
    echo "zed ($1): word ${WORD}, switcher rows ${ROWS}"
    testanyware screen capture -o "${LOG%.log}-$1.png" >/dev/null 2>&1 || true
}
# open_switcher <label> <pid|hid>: the Control key-down event and Control-Tab.
# Leaves the highlighted word in WORD.
open_switcher() {
    if [ "$2" = hid ]; then
        part "$1-down" 0.5 hold-down hid ctrl
        part "$1-open" 1 hold-step hid ctrl tab
    else
        route_a_part "$1-down" 0.5 hold-down "$2" ctrl
        route_a_part "$1-open" 1 hold-step "$2" ctrl tab
    fi
    read_zed "$1-open"
}
# close_switcher <label>: a plain Escape by route A when the switcher is still open.
close_switcher() {
    read_zed "$1-check"
    if [ "${ROWS}" -ge 3 ]; then
        route_a_part "$1-close" 1 send "${ZED_PID}" escape
        read_zed "$1-closed"
    fi
}
witness_clear() { guest ": > ${WLOG}"; }
# witness_events: the keys that reached the key witness, one compact array.
# With no key, grep matches nothing, and its status must not fail the pipeline.
witness_events() {
    guest_text "cat ${WLOG}" | { grep '^{' || true; } | jq -sc "[.[] | [.kind, .keycode, .flags, .active, (.sourceUserData == ${TAG})]]"
}
session_state() { guest_json '$HOME/HoldWitness state' | jq -c '{session, hid, front: .front.name}'; }

start_vm
for file in "${PROBE}" "${HOLD_WITNESS}" "${WINDOWS}" scripts/vm-hold-route-guest.sh; do
    testanyware file upload "${file}" "/Users/admin/$(basename "${file}")" >/dev/null
done
ditto -c -k --keepParent "${WITNESS_APP}" "${WORK}/KeyWitness.zip"
testanyware file upload "${WORK}/KeyWitness.zip" /Users/admin/KeyWitness.zip >/dev/null
guest 'cd $HOME && chmod +x KeystrokeProbe HoldWitness WindowIdentityProbe && ditto -x -k KeyWitness.zip . && mkdir -p hold && echo Kilimanjaro > hold/alpha.txt && echo Matterhorn > hold/bravo.txt && echo Everest > hold/charlie.txt && ls hold'
echo "Zed: $(guest_text 'defaults read /Applications/Zed.app/Contents/Info.plist CFBundleShortVersionString')"

step "Zed in front with three tabs"
# Zed opens the files in Restricted Mode and asks whether to trust them. The
# run stays in Restricted Mode, which does not change the tab switcher.
guest 'mkdir $HOME/zed.started 2>/dev/null || exit 0; /Applications/Zed.app/Contents/MacOS/cli $HOME/hold/alpha.txt $HOME/hold/bravo.txt $HOME/hold/charlie.txt >/dev/null 2>&1 &'
for _ in $(seq 1 20); do
    sleep 2
    stay="$(ocr "Stay in Restricted Mode" | jq -c '[.detections[] | select(.text | startswith("Stay in Restricted Mode"))][0]')"
    [ "${stay}" = null ] || break
done
if [ "${stay}" != null ]; then
    # shellcheck disable=SC2046
    testanyware input click $(jq -r '"\(.x + 40 | floor) \(.y + .height / 2 | floor)"' <<<"${stay}") >/dev/null
    sleep 2
fi
bring_front Zed 'open -a Zed'
ZED_PID="$(guest_text 'pgrep -x zed' | grep -E '^[0-9]+$' | head -1)"
ZED_FRAME="$(guest_json "\$HOME/WindowIdentityProbe stack ${ZED_PID}" | jq -c --argjson p "${ZED_PID}" '[.entries[] | select(.pid == $p and .layer == 0)][0].rect')"
echo "Zed pid ${ZED_PID}, window ${ZED_FRAME}"
[ "${ZED_FRAME}" != null ] || fail "Zed shows no window"
read_zed start
[ "${ROWS}" = 0 ] || fail "Zed shows switcher rows before the first hold"
case "${WORD}" in Kilimanjaro | Matterhorn | Everest) ;; *) fail "Zed does not show one file: ${WORD}" ;; esac
echo "session keyboard state: $(session_state)"

step "Walk 1, route A: open, stay open, Tab and Shift-Tab, then the release of Control"
START="${WORD}"
open_switcher w1 "${ZED_PID}"
if [ "${ROWS}" != 3 ]; then
    echo "RESULT: Zed did not open its tab switcher on the route A hold. Stop and ask Antony."
    exit 3
fi
FIRST="${WORD}"
sleep 5
read_zed w1-later
[ "${ROWS}" = 3 ] || fail "the switcher closed during the hold"
echo "session keyboard state during the hold: $(session_state)"
guest_json '$HOME/HoldWitness state' | jq -e '.session.control or .hid.control | not' >/dev/null ||
    fail "a keyboard state held Control during the route A hold"
route_a_part w1-next 1 hold-step "${ZED_PID}" ctrl tab
read_zed w1-next
[ "${ROWS}" = 3 ] && [ "${WORD}" != "${FIRST}" ] || fail "Tab did not move the highlight"
route_a_part w1-back 1 hold-step "${ZED_PID}" ctrl shift+tab
read_zed w1-back
[ "${ROWS}" = 3 ] && [ "${WORD}" = "${FIRST}" ] || fail "Shift-Tab did not move the highlight back"
route_a_part w1-release 1 hold-up "${ZED_PID}" ctrl
read_zed w1-release
if [ "${ROWS}" = 0 ] && [ "${WORD}" = "${FIRST}" ]; then
    observe "walk 1: the route A release of Control closed the switcher and switched to the highlighted tab (${START} -> ${WORD})"
else
    observe "walk 1: after the route A release of Control, the switcher shows ${ROWS} rows and the editor ${WORD}; the highlighted tab was ${FIRST}, and the start tab ${START}"
fi
close_switcher w1
observe "walk 1: after a plain Escape, the editor shows ${WORD}"

step "Walk 2, control run at the HID event tap: the same walk with a session-wide hold"
START="${WORD}"
open_switcher w2 hid
[ "${PART_CONTROL}" = true ] || fail "the hold witness saw no Control during the HID hold, so it cannot witness one"
[ "${ROWS}" = 3 ] || fail "Zed did not open its switcher on the HID hold"
FIRST="${WORD}"
part w2-next 1 hold-step hid ctrl tab
read_zed w2-next
[ "${ROWS}" = 3 ] && [ "${WORD}" != "${FIRST}" ] || fail "Tab did not move the highlight in the HID hold"
SECOND="${WORD}"
part w2-release 1 hold-up hid ctrl
read_zed w2-release
echo "session keyboard state after the release: $(session_state)"
if [ "${ROWS}" != 0 ] || [ "${WORD}" != "${SECOND}" ]; then
    echo "HARNESS LIMIT: the HID release did not switch Zed to the highlighted tab (${ROWS} rows, ${WORD}, highlighted ${SECOND})"
    exit 4
fi
observe "walk 2: the HID release of Control closed the switcher and switched to the highlighted tab (${START} -> ${WORD})"

step "Walk 3, route A: open, Tab, then Escape and the release"
START="${WORD}"
open_switcher w3 "${ZED_PID}"
[ "${ROWS}" = 3 ] || fail "Zed did not open its switcher in walk 3"
route_a_part w3-next 1 hold-step "${ZED_PID}" ctrl tab
read_zed w3-next
HIGHLIGHT="${WORD}"
route_a_part w3-escape 1 hold-step "${ZED_PID}" ctrl escape
read_zed w3-escape
observe "walk 3: after Escape, the switcher shows ${ROWS} rows and the editor ${WORD} (start ${START}, highlighted ${HIGHLIGHT})"
route_a_part w3-release 1 hold-up "${ZED_PID}" ctrl
read_zed w3-release
if [ "${WORD}" = "${START}" ]; then UNCHANGED=yes; else UNCHANGED=no; fi
observe "walk 3: after the release, the switcher shows ${ROWS} rows and the editor ${WORD}; the tab is unchanged: ${UNCHANGED}"
close_switcher w3

step "Walk 4, route A: a real Shift-F19 press and pointer moves during the hold"
START="${WORD}"
open_switcher w4 "${ZED_PID}"
[ "${ROWS}" = 3 ] || fail "Zed did not open its switcher in walk 4"
FIRST="${WORD}"
testanyware input key f19 --modifiers shift >/dev/null
read_zed w4-shift
observe "walk 4: after a real Shift-F19 press, the switcher shows ${ROWS} rows and the editor ${WORD} (highlighted ${FIRST})"
read -r X Y W H <<<"$(jq -r 'map(tostring) | join(" ")' <<<"${ZED_FRAME}")"
testanyware input move "$((X + W / 2))" "$((Y + H / 2))" >/dev/null
sleep 1
testanyware input move "$((X + W / 2 + 120))" "$((Y + H / 2 + 80))" >/dev/null
read_zed w4-pointer
observe "walk 4: after pointer moves over Zed, the switcher shows ${ROWS} rows and the editor ${WORD}"
route_a_part w4-escape 1 hold-step "${ZED_PID}" ctrl escape
route_a_part w4-release 1 hold-up "${ZED_PID}" ctrl
read_zed w4-end
observe "walk 4: after Escape and the release, the switcher shows ${ROWS} rows and the editor ${WORD} (start ${START})"
close_switcher w4

step "Walk 5, route A: the hold while Zed is in the background"
START="${WORD}"
bring_front "Key Witness" "open \$HOME/KeyWitness.app --args ${WLOG}"
witness_clear
route_a_part w5-down 0.5 hold-down "${ZED_PID}" ctrl
route_a_part w5-open 2 hold-step "${ZED_PID}" ctrl tab
read_zed w5-open
observe "walk 5: with the key witness in front, Control and Tab to Zed: the front app during the post ${PART_FRONTS}, the switcher shows ${ROWS} rows and the editor ${WORD} (start ${START})"
route_a_part w5-next 1 hold-step "${ZED_PID}" ctrl tab
read_zed w5-next
observe "walk 5: after Tab, the front app during the post ${PART_FRONTS}, the switcher shows ${ROWS} rows and the editor ${WORD}"
route_a_part w5-release 1 hold-up "${ZED_PID}" ctrl
read_zed w5-release
observe "walk 5: after the release, the front app during the post ${PART_FRONTS}, the switcher shows ${ROWS} rows and the editor ${WORD}"
echo "key witness: $(witness_events)"
witness_events | jq -e 'map(select(.[4])) == []' >/dev/null || fail "a probe event reached the key witness in walk 5"
bring_front Zed 'open -a Zed'
read_zed w5-front
observe "walk 5: with Zed in front again, the switcher shows ${ROWS} rows and the editor ${WORD}"
close_switcher w5

step "Walk 6, route A: the front app changes during the hold"
START="${WORD}"
open_switcher w6 "${ZED_PID}"
[ "${ROWS}" = 3 ] || fail "Zed did not open its switcher in walk 6"
FIRST="${WORD}"
bring_front "Key Witness" "open \$HOME/KeyWitness.app"
witness_clear
read_zed w6-away
observe "walk 6: with the key witness in front, the switcher shows ${ROWS} rows and the editor ${WORD} (start ${START}, highlighted ${FIRST})"
route_a_part w6-escape 1 hold-step "${ZED_PID}" ctrl escape
[ "${PART_FRONTS}" = '["Key Witness"]' ] || fail "the front app changed during the Escape post: ${PART_FRONTS}"
route_a_part w6-release 1 hold-up "${ZED_PID}" ctrl
[ "${PART_FRONTS}" = '["Key Witness"]' ] || fail "the front app changed during the release post: ${PART_FRONTS}"
EVENTS="$(witness_events)"
echo "key witness: ${EVENTS}"
jq -e 'map(select(.[4])) == []' >/dev/null <<<"${EVENTS}" || fail "a probe event reached the key witness in front"
observe "walk 6: the key witness in front recorded $(jq 'length' <<<"${EVENTS}") key events, and none from the probe"
bring_front Zed 'open -a Zed'
read_zed w6-front
if [ "${WORD}" = "${START}" ]; then UNCHANGED=yes; else UNCHANGED=no; fi
observe "walk 6: with Zed in front again, the switcher shows ${ROWS} rows and the editor ${WORD}; the tab is unchanged: ${UNCHANGED}"
close_switcher w6

step "Walk 7, route A: what NSEvent.modifierFlags reports in the key witness"
bring_front "Key Witness" "open \$HOME/KeyWitness.app"
WPID="$(front_json | jq -r '.pid')"
for n in 1 2 3; do
    witness_clear
    route_a_part "w7-${n}-down" 0.5 hold-down "${WPID}" ctrl
    route_a_part "w7-${n}-tab" 0.5 hold-step "${WPID}" ctrl tab
    route_a_part "w7-${n}-up" 0.5 hold-up "${WPID}" ctrl
    EVENTS="$(guest_text "cat ${WLOG}" | { grep '^{' || true; } | jq -sc "[.[] | select(.sourceUserData == ${TAG}) | [.kind, .keycode, .flags, .classFlags]]")"
    echo "key witness (kind, key, event flags, class flags): ${EVENTS}"
    TAB_CLASS="$(jq -r '[.[] | select(.[0] == "keyDown" and .[1] == 48)][0][3] // "none"' <<<"${EVENTS}")"
    observe "walk 7, try ${n}: at the route A Tab, NSEvent.modifierFlags in the key witness was ${TAB_CLASS} (Control is 262144)"
done

step "Walk 8, route A: walk 1 in Zed ten times"
bring_front Zed 'open -a Zed'
COMMITS=0
for n in 1 2 3 4 5 6 7 8 9 10; do
    route_a_part "w8-${n}-down" 0.5 hold-down "${ZED_PID}" ctrl
    route_a_part "w8-${n}-open" 1 hold-step "${ZED_PID}" ctrl tab
    read_zed "w8-${n}-open"
    [ "${ROWS}" = 3 ] || fail "Zed did not open its switcher in walk 8, try ${n}"
    FIRST="${WORD}"
    route_a_part "w8-${n}-release" 1 hold-up "${ZED_PID}" ctrl
    read_zed "w8-${n}-release"
    if [ "${ROWS}" = 0 ] && [ "${WORD}" = "${FIRST}" ]; then
        COMMITS=$((COMMITS + 1))
        echo "try ${n}: the release committed"
    else
        echo "try ${n}: the release did not commit"
    fi
    close_switcher "w8-${n}"
done
observe "walk 8: the route A release of Control committed the highlighted tab in ${COMMITS} of 10 walks"
echo "session keyboard state at the end: $(session_state)"

step "Walk 9, route A: a pointer move or an activation during the hold"
read -r X Y W H <<<"$(jq -r 'map(tostring) | join(" ")' <<<"${ZED_FRAME}")"
# move_over_zed: two pointer moves in the lower left quarter of Zed, away from the switcher.
move_over_zed() {
    testanyware input move "$((X + W / 4))" "$((Y + H * 3 / 4))" >/dev/null
    sleep 0.5
    testanyware input move "$((X + W / 4 + 90))" "$((Y + H * 3 / 4 + 40))" >/dev/null
    sleep 0.5
}
# hold_case <case> <try>: one walk. Leaves commit, open or another outcome in OUTCOME.
hold_case() {
    local label="w9-$1-$2"
    if [ "$1" = activation ]; then
        bring_front "Key Witness" "open \$HOME/KeyWitness.app"
    fi
    route_a_part "${label}-down" 0.5 hold-down "${ZED_PID}" ctrl
    case "$1" in
    pointer-before) move_over_zed ;;
    activation) bring_front Zed 'open -a Zed' ;;
    esac
    route_a_part "${label}-open" 1 hold-step "${ZED_PID}" ctrl tab
    read_zed "${label}-open"
    FIRST="${WORD}"
    if [ "${ROWS}" != 3 ]; then
        OUTCOME="no switcher"
    else
        [ "$1" = pointer-after ] && move_over_zed
        route_a_part "${label}-release" 1 hold-up "${ZED_PID}" ctrl
        read_zed "${label}-release"
        if [ "${ROWS}" = 0 ] && [ "${WORD}" = "${FIRST}" ]; then
            OUTCOME=commit
        elif [ "${ROWS}" = 3 ]; then
            OUTCOME=open
        else
            OUTCOME="switcher ${ROWS} rows, editor ${WORD}, highlighted ${FIRST}"
        fi
    fi
    echo "${label}: ${OUTCOME}"
    if [ "${OUTCOME}" = "no switcher" ]; then
        route_a_part "${label}-up" 0.5 hold-up "${ZED_PID}" ctrl
    fi
    close_switcher "${label}"
}
for case_name in pointer-before pointer-after activation; do
    RESULTS=''
    for n in 1 2 3; do
        hold_case "${case_name}" "${n}"
        RESULTS="${RESULTS:+${RESULTS}, }${OUTCOME}"
    done
    observe "walk 9, ${case_name}: the release outcomes in three walks were ${RESULTS}"
done
echo "session keyboard state at the end: $(session_state)"

step "Result"
for line in "${OBSERVED[@]}"; do echo "- ${line}"; done
echo "RESULT: every walk ran, and each route A post left both keyboard states without Control"

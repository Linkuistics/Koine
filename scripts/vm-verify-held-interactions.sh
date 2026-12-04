#!/bin/bash
# shellcheck disable=SC2016  # guest-side $HOME
# The V seam of held interactions (Koine 0.9.0, input 1.1.0), on the signed
# Koine.app in ONE clean clone of the prepared launcher image (task
# launchers:prepare), which holds Zed past its first run.
#
#   - The Settings window shows the served input disclosures, with the reach of
#     a hold, for a new grant, a grant request and the grant list. It shows
#     them again for the existing grants after a restart.
#   - On the process route in Zed, Start opens the tab switcher, and Step moves
#     the highlight. Confirm switches the tab, and Cancel leaves the tab
#     unchanged.
#   - On the process route, and then on the session route, Koine ends a hold in
#     the four cases that the client does not choose: a change of the front
#     app, the inactivity bound, a revocation and an orderly quit. Zed is in
#     front at each Start. Each end leaves the tab unchanged, and a later call
#     reports the end and its cleanup.
#   - After each end on either route, the hold witness reads both keyboard
#     states without Control. During a session hold, it reads Control in the
#     session keyboard state, so the witness can see a held Control.
#   - At a change of the front app, the key witness in front records no key on
#     the process route. On the session route, it records the release of
#     Control and no other key.
#   - A process hold on Zed in the background: the run records what Zed shows,
#     and the key witness in front records no key.
#   - No permission dialog appears.
#
# Koine never witnesses its own posts. Fixtures/HoldWitness reads the session
# keyboard state, the HID system state and the front app around each action, in
# the same guest command (scripts/vm-held-interactions-guest.sh).
# Fixtures/KeyWitness records each key that reaches it while it is in front. OCR
# reads Zed's tab switcher and the word in the editor. Zed previews the
# highlighted tab, so the word names the highlighted tab while the switcher is
# open, and the active tab after it closes. Fixtures/WindowIdentityProbe reads
# the front app. Every hold operation is sent with the text of
# docs/design/input-operations.graphql. Nothing here runs the application or
# posts an event on the host. The procedure and its recorded evidence:
# docs/verification/held-interactions-vm.md
#
# Exit 0: every check passed. Exit 3: Zed did not open its tab switcher on the
# process route (stop and ask Antony). Exit 1: any other failure.
# KOINE_LAUNCHERS_IMAGE is the prepared image (default koine-launchers-prepared).
# KOINE_VM_KEEP=1 leaves the VM running afterwards, for inspection.
# KOINE_VM_PASSWORD is the VM account's password (the golden image's default: admin).
set -euo pipefail

cd "$(dirname "$0")/.."
# shellcheck source=scripts/signing-env.sh
source scripts/signing-env.sh

# shellcheck disable=SC2034  # read by vm-verify-lib.sh
KOINE_VM_LOG_PREFIX="held-interactions-"
# shellcheck disable=SC2034  # read by vm-verify-lib.sh
KOINE_VM_BASE="${KOINE_LAUNCHERS_IMAGE:-koine-launchers-prepared}"
# shellcheck source=scripts/vm-verify-lib.sh
source scripts/vm-verify-lib.sh
# shellcheck source=scripts/vm-verify-desktop-lib.sh
source scripts/vm-verify-desktop-lib.sh

HOLD_WITNESS="$(Fixtures/HoldWitness/build.sh .build/hold-probe)"
WITNESS_APP="$(Fixtures/KeyWitness/build.sh .build/hold-probe)"
WINDOWS="$(Fixtures/WindowIdentityProbe/build.sh .build/probe)"
OPERATIONS='$HOME/input-operations.graphql'
REQUESTER='$HOME/koine-secret-hold-requester'
CONTROLLER_FILE='$HOME/koine-hold-controller'
REVOKED_PROCESS_FILE='$HOME/koine-hold-revoked-process'
REVOKED_SESSION_FILE='$HOME/koine-hold-revoked-session'
WLOG='$HOME/keywitness.jsonl'
WITNESS_PATH='$HOME/KeyWitness.app'
# The one word in each file. A file name never contains its word.
WORDS="Kilimanjaro Matterhorn Everest"
OBSERVED=()

observe() {
    echo "OBSERVED: $*"
    OBSERVED+=("$*")
}

# What the served input disclosures must state (docs/specs/machine.md, "Capability
# disclosures"). The last five phrases state the reach of a hold.
CONTROL_PHRASES=("Sends a chord, one key with modifier keys such as Command-L" "a chord sent to a terminal can type and run commands"
    "answer a consent, password or security prompt" "Koine never brings an app to the front, and it never sends a chord to itself"
    "An app in the background can ignore a chord, act on a window behind other apps, or come to the front"
    "No other app receives the chord" "With desktop:control too, it switches to Mission Control desktop 1 to 9"
    "can change in the instant before macOS reads the chord"
    "It can also hold modifier keys down in a chosen app across several steps"
    "A hold can reach the whole session. Then every app sees the keys as down"
    "Koine ends a hold when another app comes to the front, or after 10 seconds with no call from the client"
    "It also ends a hold when this grant is revoked, and when Koine quits"
    "If Koine crashes during a hold, press Escape in that app, and then press and release each held key")
READ_PHRASES=("Reads which app is the front app" "It reads no window titles and no window contents, and it sends no keys"
    "Sending a chord needs input:control")

no_errors() { expect '(.response.errors // []) | length == 0' "$1 reported errors"; }
# input_client <credential file> <case> [argument...]: one guest client call, for a
# read that can be repeated; its one JSON line is left in ANSWER.
input_client() {
    local file="$1"
    shift
    ANSWER="$(guest_json "python3 \$HOME/vm-verify-app-input-client.py \"${file}\" \"${OPERATIONS}\" $*")" ||
        fail "the app input client printed no JSON for: $*"
    echo "${ANSWER}"
}
front_json() { guest_json '$HOME/WindowIdentityProbe focused' | jq -c '.application'; }
# bring_front <name> <guest command>: runs the command, then waits until the
# window witness names the app in front. Leaves its pid in FRONT_PID.
bring_front() {
    local app
    guest "$2" >/dev/null || true
    for _ in $(seq 1 20); do
        app="$(front_json 2>/dev/null || echo null)"
        if [ "$(jq -r '.name // ""' <<<"${app}")" = "$1" ]; then
            FRONT_PID="$(jq -r '.pid' <<<"${app}")"
            echo "front app: $1 (pid ${FRONT_PID})"
            return 0
        fi
        sleep 2
    done
    fail "$1 did not come to the front; front app: ${app}"
}
# screen_count <text>: how often OCR finds the text on the guest screen.
screen_count() {
    local found
    for _ in 1 2 3; do
        found="$(testanyware screen find-text "$1" --json 2>/dev/null)" || true
        if jq -e '.ok == true' >/dev/null 2>&1 <<<"${found}"; then
            jq -r '.total' <<<"${found}"
            return 0
        fi
        sleep 2
    done
    fail "the screen could not be read for \"$1\""
}
capture() { testanyware screen capture -o "${LOG%.log}-$1.png" >/dev/null 2>&1 || true; }
# No consent dialog of any kind names Koine. OCR reads nothing true when Vision
# misreads the screen, and an absent phrase then reads clean. So the menu bar's
# "Help" must be found first, on the same screen.
no_dialog() {
    [ "$(screen_count Help)" -ge 1 ] || fail "OCR cannot read the screen, so it cannot show that no dialog is there: $1"
    no_consent_dialog "$1"
    [ "$(screen_count "would like to")" = 0 ] || fail "a permission dialog is showing: $1"
}
# disclosure_of <element id>: the one disclosure text the window shows there,
# whitespace collapsed, after proving the element is on screen.
disclosure_of() {
    reveal ".id==\"$1\""
    element ".id==\"$1\"" | jq -r --arg id "$1" '[.. | strings] | map(select(length > 40 and . != $id)) | first // empty' | tr -s '[:space:]' ' ' | sed 's/ $//'
}
# expect_served <element id> <what> <capability>: on screen, in the words that
# koine:manage clients are served, naming the reach that the contract requires.
expect_served() {
    local shown served phrases
    served="$(jq -r --arg c "$3" '.response.data.koineManagement.capabilityDisclosures[] | select(.capability == $c) | .disclosure' <<<"${DISCLOSURES}" | tr -s '[:space:]' ' ' | sed 's/ $//')"
    shown="$(disclosure_of "$1")"
    echo "$2: ${shown}"
    [ -n "${served}" ] && [ "${shown}" = "${served}" ] || fail "$2 is not the served $3 disclosure"
    if [ "$3" = input:control ]; then phrases=("${CONTROL_PHRASES[@]}"); else phrases=("${READ_PHRASES[@]}"); fi
    for phrase in "${phrases[@]}"; do
        grep -qF -- "${phrase}" <<<"${shown}" || fail "$2 does not state: ${phrase}"
    done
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
# zed_state: "<word> <rows>", the words in Zed's editor (joined by "+", or none)
# and the rows of the tab switcher. OCR can lag a redraw, so it reads until two
# reads agree. The rows are the file names below the tab bar and right of the
# breadcrumb in Zed's window. The same reader serves docs/verification/hold-probe.md.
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
    capture "$1"
}

# part <label> <settle seconds> <action...>: one action of a hold while the hold
# witness watches, in one guest command (scripts/vm-held-interactions-guest.sh).
# Fails unless the watch began before the action began and ended after it. Leaves
# the action's answer in ANSWER. PART_CONTROL is true when either keyboard state
# held Control during the watch, and AFTER_CONTROL when either held it at the read
# after the watch. PART_FRONTS lists the front apps during the watch.
part() {
    local label="$1" settle="$2" witness times after began ended
    shift 2
    guest "bash \$HOME/vm-held-interactions-guest.sh ${label} ${settle} $*" >/dev/null || true
    ANSWER="$(guest_text "cat \$HOME/runs/${label}.json" | grep '^{' | tail -1 || true)"
    times="$(guest_text "cat \$HOME/runs/${label}.time" | grep -E '^[0-9.]+ [0-9.]+$' | tail -1 || true)"
    witness="$(guest_text "cat \$HOME/runs/${label}.w/witness.json" | grep '^{' | tail -1 || true)"
    after="$(guest_text "cat \$HOME/runs/${label}.state.json" | grep '^{' | tail -1 || true)"
    [ -n "${ANSWER}" ] || fail "the action of ${label} wrote no answer: $(guest_text "cat \$HOME/runs/${label}.err")"
    [ -n "${times}" ] || fail "the guest recorded no time for ${label}"
    [ -n "${witness}" ] || fail "the hold witness wrote no answer for ${label}"
    [ -n "${after}" ] || fail "the hold witness read no state after ${label}"
    read -r began ended <<<"${times}"
    jq -e --argjson b "${began}" --argjson e "${ended}" '.endedBy == "stop" and .began < $b and .ended > $e' >/dev/null <<<"${witness}" ||
        fail "the watch of ${label} did not span the action: ${witness} ${times}"
    echo "${label}: ${ANSWER}"
    echo "  witness: $(jq -c '{samples, sessionControl, hidControl, fronts: [.fronts[].name]}' <<<"${witness}")"
    echo "  after: $(jq -c '{session: .session.control, hid: .hid.control, front: .front.name}' <<<"${after}")"
    PART_CONTROL="$(jq -r '.sessionControl or .hidControl' <<<"${witness}")"
    PART_FRONTS="$(jq -c '[.fronts[].name]' <<<"${witness}")"
    AFTER_CONTROL="$(jq -r '.session.control or .hid.control' <<<"${after}")"
}
# held <label> <route>: the keyboard states during a hold. On the process route,
# neither state holds Control at any sample. On the session route, the session
# state holds Control during the watch and at the read after it.
held() {
    if [ "$2" = process ]; then
        [ "${PART_CONTROL}" = false ] && [ "${AFTER_CONTROL}" = false ] ||
            fail "a keyboard state held Control during the process hold ($1)"
    else
        [ "${PART_CONTROL}" = true ] && [ "${AFTER_CONTROL}" = true ] ||
            fail "the keyboard states did not hold Control during the session hold ($1)"
    fi
}
cleared() { [ "${AFTER_CONTROL}" = false ] || fail "a keyboard state still holds Control after $1"; }
# start_hold <label> <credential file> <route>: Start on Zed, which must report
# STARTED. Leaves the hold reference in HOLD and the highlighted word in FIRST.
start_hold() {
    part "$1-start" 1 start "$2" "'${TARGET}'" "$3"
    expect '((.response.errors // []) | length == 0) and .response.data.inputStartHold.outcome == "STARTED" and .response.data.inputStartHold.end == null' \
        "$1: Start did not report STARTED"
    HOLD="$(jq -r '.response.data.inputStartHold.hold' <<<"${ANSWER}")"
    held "$1-start" "$3"
    read_zed "$1-start"
    FIRST="${WORD}"
}
# step_hold <label> <credential file> <next|previous> <route>: one Step, which must
# report STEPPED.
step_hold() {
    part "$1" 1 call "$2" step "'${HOLD}'" "$3"
    expect '((.response.errors // []) | length == 0) and .response.data.inputStepHold.outcome == "STEPPED"' "$1: Step did not report STEPPED"
    held "$1" "$4"
    read_zed "$1"
}
# later <label> <reason> <cleanup>: a Step on the ended hold, which must report ENDED
# with that end and post nothing.
later() {
    part "$1-later" 1 call "${CONTROLLER_FILE}" step "'${HOLD}'" next
    expect "((.response.errors // []) | length == 0) and .response.data.inputStepHold == {outcome: \"ENDED\", end: {reason: \"$2\", cleanup: \"$3\"}}" \
        "$1: a later call did not report ENDED with $2 and $3"
    [ "${PART_CONTROL}" = false ] && [ "${AFTER_CONTROL}" = false ] || fail "a keyboard state held Control at the later call of $1"
}
# unchanged <label>: Zed in front shows the start tab with the switcher closed.
unchanged() {
    read_zed "$1-end"
    [ "${ROWS}" = 0 ] && [ "${WORD}" = "${START}" ] ||
        fail "$1: the tab changed or the switcher stayed open (${ROWS} rows, editor ${WORD}, start ${START})"
}
stop_renewer() { guest 'touch $HOME/runs/renew.stop' >/dev/null || true; }
witness_clear() { guest ": > ${WLOG}"; }
# witness_events: the keys that reached the key witness, one compact array of
# [kind, key code, flags, active, source pid].
witness_events() {
    guest_text "cat ${WLOG}" | { grep '^{' || true; } | jq -sc '[.[] | [.kind, .keycode, .flags, .active, .sourcePid]]'
}
koine_pid() { guest_text 'pgrep -f /Applications/Koine.app/Contents/MacOS' | grep -E '^[0-9]+$' | head -1; }
zed_front() {
    bring_front Zed 'open -a Zed'
    [ "${FRONT_PID}" = "${ZED_PID}" ] || fail "the Zed in front is not the process that Koine captured"
}
# capture_zed: target capture under input:read, with Zed in front. Leaves TARGET.
capture_zed() {
    input_client "${CREDENTIAL_FILE}" front
    no_errors "InputFrontTarget"
    expect ".response.data.inputFrontTarget | .name == \"Zed\" and .bundleIdentifier == \"dev.zed.Zed\" and .protection == \"ADDRESSABLE\" and (.ref | startswith(\"koine://input/target/${ZED_PID}/\"))" \
        "the front target is not Zed with pid ${ZED_PID}"
    TARGET="$(jq -r '.response.data.inputFrontTarget.ref' <<<"${ANSWER}")"
}

# The four ends that Koine chooses. Each runs on a hold that Start opened and one
# Step moved, with Zed in front and the renewer running.
#
# end_front <label> <route>: the key witness comes to the front.
end_front() {
    local events
    witness_clear
    part "$1-front" 3 front "${WITNESS_PATH}"
    jq -e 'last == "Key Witness"' >/dev/null <<<"${PART_FRONTS}" || fail "$1: the key witness did not come to the front: ${PART_FRONTS}"
    cleared "$1-front"
    stop_renewer
    events="$(witness_events)"
    echo "key witness (kind, key, flags, active, source pid; Koine is pid ${KOINE_PID}): ${events}"
    if [ "$2" = process ]; then
        [ "${events}" = '[]' ] || fail "$1: a key reached the key witness in front on the process route: ${events}"
        observe "$1: the key witness in front recorded no key"
    else
        # Control is the flag 262144. The release carries no Control flag.
        jq -e 'length == 1 and (.[0] | .[0] == "flagsChanged" and .[1] == 59 and (.[2] / 262144 | floor) % 2 == 0)' >/dev/null <<<"${events}" ||
            fail "$1: the key witness did not record the release of Control alone: ${events}"
        observe "$1: the key witness in front recorded one key, the release of Control (key code 59), with the source pid $(jq '.[0][4]' <<<"${events}") (Koine is ${KOINE_PID})"
    fi
    later "$1" FRONT_APP_CHANGED SENT
    read_zed "$1-background"
    observe "$1: with the key witness in front, Zed shows ${ROWS} switcher rows and the editor ${WORD}"
    zed_front
    unchanged "$1"
}
# end_idle <label>: no call for 13 seconds, past the 10-second bound.
end_idle() {
    part "$1-idle" 1 idle 13
    expect '.renewerStopped == true' "$1: the renewer did not stop"
    [ "${PART_FRONTS}" = '["Zed"]' ] || fail "$1: the front app changed while the hold was idle: ${PART_FRONTS}"
    cleared "$1-idle"
    later "$1" INACTIVE SENT
    unchanged "$1"
}
# end_revoked <label> <grant id>: the reading grant's koine:manage revokes the grant
# that started the hold. Koine's window stays closed, so the front app stays Zed.
end_revoked() {
    part "$1-revoke" 2 call "${CREDENTIAL_FILE}" revoke "$2"
    expect "((.response.errors // []) | length == 0) and .response.data.koineRevokeGrant.grantId == \"$2\" and .response.data.koineRevokeGrant.state == \"REVOKED\"" \
        "$1: the revocation did not report REVOKED"
    [ "${PART_FRONTS}" = '["Zed"]' ] || fail "$1: the front app changed at the revocation: ${PART_FRONTS}"
    cleared "$1-revoke"
    stop_renewer
    later "$1" GRANT_REVOKED SENT
    unchanged "$1"
}
# end_quit <label>: Koine quits in order, with the quit Apple event, and starts again.
# A call with the hold reference of the earlier run reports KOINE_STOPPED.
end_quit() {
    part "$1-quit" 2 quit
    expect '.exited == true' "$1: Koine did not exit after the quit event"
    [ "${PART_FRONTS}" = '["Zed"]' ] || fail "$1: the front app changed at the quit: ${PART_FRONTS}"
    cleared "$1-quit"
    stop_renewer
    unchanged "$1"
    launch
    KOINE_PID="$(koine_pid)"
    later "$1" KOINE_STOPPED UNCONFIRMED
}
# close_settings: OCR misreads whole screens with the dense text of Koine's Settings
# window on screen, so the window closes before the walks.
close_settings() {
    testanyware agent window-close --window "${WINDOW_TITLE}" >/dev/null || true
    sleep 2
}

start_vm
install_app
testanyware file upload scripts/vm-verify-app-input-client.py /Users/admin/vm-verify-app-input-client.py >/dev/null
testanyware file upload scripts/vm-verify-enrollment-client.py /Users/admin/vm-verify-enrollment-client.py >/dev/null
testanyware file upload scripts/vm-held-interactions-guest.sh /Users/admin/vm-held-interactions-guest.sh >/dev/null
testanyware file upload docs/design/input-operations.graphql /Users/admin/input-operations.graphql >/dev/null
for file in "${HOLD_WITNESS}" "${WINDOWS}"; do
    testanyware file upload "${file}" "/Users/admin/$(basename "${file}")" >/dev/null
done
ditto -c -k --keepParent "${WITNESS_APP}" "${WORK}/KeyWitness.zip"
testanyware file upload "${WORK}/KeyWitness.zip" /Users/admin/KeyWitness.zip >/dev/null
guest 'cd $HOME && chmod +x HoldWitness WindowIdentityProbe && ditto -x -k KeyWitness.zip . && mkdir -p hold runs && echo Kilimanjaro > hold/alpha.txt && echo Matterhorn > hold/bravo.txt && echo Everest > hold/charlie.txt && ls hold'
echo "Zed: $(guest_text 'defaults read /Applications/Zed.app/Contents/Info.plist CFBundleShortVersionString')"
echo "Koine: $(guest_text "defaults read ${INSTALLED}/Contents/Info.plist CFBundleShortVersionString")"
echo "Input provider: $(guest_text "cat ${INSTALLED}/Contents/PlugIns/Input.koineprovider/manifest.json" | jq -c '{version, framework, requiredFeatures}' 2>/dev/null || true)"

step "Launch Koine and create the grants in the window"
launch
create_grant "vm-hold-reader" "${CREDENTIAL_FILE}" koine:manage input:read

step "The served input disclosures state the reach of a hold"
input_client "${CREDENTIAL_FILE}" disclosures
no_errors "capabilityDisclosures"
expect '.response.data.koineManagement.capabilityDisclosures | map(.capability) | sort == ["desktop:control","desktop:read","input:control","input:read","menus:control","menus:read","workspace:control","workspace:read"]' \
    "the served disclosures are not the two of each of desktop, input, menus and workspace"
DISCLOSURES="${ANSWER}"

step "The create-grant view: a new grant shows both input disclosures"
expect_served "disclosure-input:read" "the create-grant view, for input read" input:read
expect_served "disclosure-input:control" "the create-grant view, for input control" input:control
capture create-grant
create_grant "vm-hold-controller" "${CONTROLLER_FILE}" input:control
create_grant "vm-hold-revoked-process" "${REVOKED_PROCESS_FILE}" input:control
create_grant "vm-hold-revoked-session" "${REVOKED_SESSION_FILE}" input:control

step "The request view: a pending request for input read and input control shows both disclosures"
ANSWER="$(guest_json "python3 \$HOME/vm-verify-enrollment-client.py \"${REQUESTER}\" enrol hold-requester input:read input:control")" ||
    fail "the enrollment client printed no JSON"
echo "${ANSWER}"
expect '.status == 200 and ((.response.errors // []) | length == 0)' "enrollment was refused"
REQUEST_ID="$(jq -r .response.data.koineRequestGrant.requestId <<<"${ANSWER}")"
await_element ".id==\"request-${REQUEST_ID}\"" present
expect_served "request-disclosure-${REQUEST_ID}-input:read" "the request view, for input read" input:read
expect_served "request-disclosure-${REQUEST_ID}-input:control" "the request view, for input control" input:control
capture request-view
reveal_click ".id==\"approve-${REQUEST_ID}\""
await_element ".id==\"request-${REQUEST_ID}\"" absent

step "The grant list: each grant shows the disclosure of each input capability it holds"
input_client "${CREDENTIAL_FILE}" grants
no_errors "koineManagement.grants"
GRANTS_BEFORE="$(jq -c '.response.data.koineManagement.grants' <<<"${ANSWER}")"
grant_id() { jq -r --arg l "$1" 'map(select(.clientLabel == $l))[0].grantId' <<<"${GRANTS_BEFORE}"; }
READER_GRANT="$(grant_id vm-hold-reader)"
CONTROLLER_GRANT="$(grant_id vm-hold-controller)"
REVOKED_PROCESS_GRANT="$(grant_id vm-hold-revoked-process)"
REVOKED_SESSION_GRANT="$(grant_id vm-hold-revoked-session)"
REQUESTER_GRANT="$(grant_id hold-requester)"
jq -e 'map(select(.clientLabel == "hold-requester"))[0] | .state == "ACTIVE" and (.capabilities | sort) == ["input:control","input:read"]' >/dev/null <<<"${GRANTS_BEFORE}" ||
    fail "the approved grant is not input:read and input:control"
expect_served "grant-disclosure-${READER_GRANT}-input:read" "the reading grant's row" input:read
expect_served "grant-disclosure-${CONTROLLER_GRANT}-input:control" "the controlling grant's row" input:control
expect_served "grant-disclosure-${REQUESTER_GRANT}-input:read" "the approved grant's row, for input read" input:read
expect_served "grant-disclosure-${REQUESTER_GRANT}-input:control" "the approved grant's row, for input control" input:control
capture grant-list

step "Give Koine Accessibility consent in System Settings"
grant_accessibility
close_settings
no_dialog "before the holds"
KOINE_PID="$(koine_pid)"
echo "Koine pid ${KOINE_PID}"

step "Zed in front with three tabs, and the key witness running behind it"
bring_front "Key Witness" "open ${WITNESS_PATH} --args ${WLOG}"
# Zed opens the files in Restricted Mode and asks whether to trust them. The run
# stays in Restricted Mode, which does not change the tab switcher.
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
ZED_PID="${FRONT_PID}"
ZED_FRAME="$(guest_json "\$HOME/WindowIdentityProbe stack ${ZED_PID}" | jq -c --argjson p "${ZED_PID}" '[.entries[] | select(.pid == $p and .layer == 0)][0].rect')"
echo "Zed pid ${ZED_PID}, window ${ZED_FRAME}"
[ "${ZED_FRAME}" != null ] || fail "Zed shows no window"
read_zed start
[ "${ROWS}" = 0 ] || fail "Zed shows switcher rows before the first hold"
case "${WORD}" in Kilimanjaro | Matterhorn | Everest) ;; *) fail "Zed does not show one file: ${WORD}" ;; esac
capture_zed

step "Process route: Start opens the switcher, Step moves the highlight, and Confirm switches the tab"
START="${WORD}"
start_hold p-confirm "${CONTROLLER_FILE}" process
if [ "${ROWS}" != 3 ]; then
    stop_renewer
    echo "RESULT: Zed did not open its tab switcher on the process route. Stop and ask Antony."
    exit 3
fi
[ "${FIRST}" != "${START}" ] || fail "the switcher highlights the start tab"
step_hold p-confirm-next "${CONTROLLER_FILE}" next process
[ "${ROWS}" = 3 ] && [ "${WORD}" != "${FIRST}" ] || fail "Step did not move the highlight"
step_hold p-confirm-back "${CONTROLLER_FILE}" previous process
[ "${ROWS}" = 3 ] && [ "${WORD}" = "${FIRST}" ] || fail "Step with Shift did not move the highlight back"
part p-confirm-confirm 1 call "${CONTROLLER_FILE}" confirm "'${HOLD}'"
expect '((.response.errors // []) | length == 0) and .response.data.inputConfirmHold == {outcome: "CONFIRMED", end: {reason: "CONFIRMED", cleanup: "SENT"}}' \
    "Confirm did not report CONFIRMED"
cleared p-confirm-confirm
stop_renewer
read_zed p-confirm-end
[ "${ROWS}" = 0 ] && [ "${WORD}" = "${FIRST}" ] || fail "Confirm did not switch to the highlighted tab (${ROWS} rows, editor ${WORD}, highlighted ${FIRST})"
observe "process route: Start opened the switcher, Step moved the highlight and back, and Confirm switched the tab (${START} -> ${WORD})"

step "Process route: Cancel leaves the tab unchanged"
START="${WORD}"
start_hold p-cancel "${CONTROLLER_FILE}" process
[ "${ROWS}" = 3 ] || fail "Zed did not open its switcher for the Cancel walk"
step_hold p-cancel-next "${CONTROLLER_FILE}" next process
[ "${ROWS}" = 3 ] || fail "the switcher closed at the Step of the Cancel walk"
part p-cancel-cancel 1 call "${CONTROLLER_FILE}" cancel "'${HOLD}'"
expect '((.response.errors // []) | length == 0) and .response.data.inputCancelHold == {outcome: "CANCELLED", end: {reason: "CANCELLED", cleanup: "SENT"}}' \
    "Cancel did not report CANCELLED"
cleared p-cancel-cancel
stop_renewer
unchanged p-cancel
observe "process route: Cancel closed the switcher, and the tab stayed ${WORD}"

# walk_end <label> <route> <credential file> <end function> [argument]: Start and one
# Step on Zed, then the end that Koine chooses.
walk_end() {
    local label="$1" route="$2" file="$3" end="$4"
    shift 4
    zed_front
    read_zed "${label}-before"
    [ "${ROWS}" = 0 ] || fail "${label}: the switcher is open before Start"
    START="${WORD}"
    start_hold "${label}" "${file}" "${route}"
    [ "${ROWS}" = 3 ] || fail "${label}: Zed did not open its switcher"
    step_hold "${label}-next" "${file}" next "${route}"
    [ "${ROWS}" = 3 ] && [ "${WORD}" != "${START}" ] || fail "${label}: the Step did not highlight another tab"
    "${end}" "${label}" "$@"
    observe "${label}: the end left the tab ${WORD} unchanged and both keyboard states without Control"
}

step "Process route: a change of the front app ends the hold as a cancel"
walk_end p-front process "${CONTROLLER_FILE}" end_front process
step "Process route: the inactivity bound ends the hold as a cancel"
walk_end p-idle process "${CONTROLLER_FILE}" end_idle
step "Process route: a revocation ends the hold as a cancel"
walk_end p-revoked process "${REVOKED_PROCESS_FILE}" end_revoked "${REVOKED_PROCESS_GRANT}"

step "Process route: an orderly quit ends the hold as a cancel"
input_client "${CREDENTIAL_FILE}" grants
no_errors "koineManagement.grants"
GRANTS_BEFORE="$(jq -c '.response.data.koineManagement.grants' <<<"${ANSWER}")"
walk_end p-quit process "${CONTROLLER_FILE}" end_quit

step "After the restart, the existing grants keep their disclosures, and nothing was revoked or reauthorised"
input_client "${CREDENTIAL_FILE}" grants
no_errors "koineManagement.grants"
GRANTS_AFTER="$(jq -c '.response.data.koineManagement.grants' <<<"${ANSWER}")"
[ "${GRANTS_BEFORE}" = "${GRANTS_AFTER}" ] || fail "the restart changed the grants: ${GRANTS_BEFORE} -> ${GRANTS_AFTER}"
expect_served "grant-disclosure-${READER_GRANT}-input:read" "the reading grant's row after the restart" input:read
expect_served "grant-disclosure-${CONTROLLER_GRANT}-input:control" "the controlling grant's row after the restart" input:control
expect_served "grant-disclosure-${REQUESTER_GRANT}-input:read" "the approved grant's row after the restart, for input read" input:read
expect_served "grant-disclosure-${REQUESTER_GRANT}-input:control" "the approved grant's row after the restart, for input control" input:control
capture after-restart
close_settings
zed_front
capture_zed

step "Session route: a change of the front app ends the hold as a cancel"
walk_end s-front session "${CONTROLLER_FILE}" end_front session
step "Session route: the inactivity bound ends the hold as a cancel"
walk_end s-idle session "${CONTROLLER_FILE}" end_idle
step "Session route: a revocation ends the hold as a cancel"
walk_end s-revoked session "${REVOKED_SESSION_FILE}" end_revoked "${REVOKED_SESSION_GRANT}"
step "Session route: an orderly quit ends the hold as a cancel"
walk_end s-quit session "${CONTROLLER_FILE}" end_quit
close_settings
zed_front
capture_zed

step "Zed in the background: a process hold while the key witness is in front"
read_zed bg-before
START="${WORD}"
bring_front "Key Witness" "open ${WITNESS_PATH}"
witness_clear
start_hold bg "${CONTROLLER_FILE}" process
observe "background: after Start, Zed shows ${ROWS} switcher rows and the editor ${WORD} (start ${START}); the front apps during the post ${PART_FRONTS}"
step_hold bg-next "${CONTROLLER_FILE}" next process
observe "background: after Step, Zed shows ${ROWS} switcher rows and the editor ${WORD}"
HIGHLIGHT="${WORD}"
part bg-confirm 1 call "${CONTROLLER_FILE}" confirm "'${HOLD}'"
expect '((.response.errors // []) | length == 0) and .response.data.inputConfirmHold == {outcome: "CONFIRMED", end: {reason: "CONFIRMED", cleanup: "SENT"}}' \
    "Confirm in the background did not report CONFIRMED"
cleared bg-confirm
stop_renewer
read_zed bg-confirm
observe "background: after Confirm, Zed shows ${ROWS} switcher rows and the editor ${WORD} (highlighted ${HIGHLIGHT})"
EVENTS="$(witness_events)"
echo "key witness: ${EVENTS}"
[ "${EVENTS}" = '[]' ] || fail "a key of the background hold reached the key witness in front: ${EVENTS}"
observe "background: the key witness in front recorded no key"
zed_front
read_zed bg-front
observe "background: with Zed in front again, Zed shows ${ROWS} switcher rows and the editor ${WORD}"
if [ "${ROWS}" -ge 3 ]; then
    testanyware input key escape >/dev/null
    read_zed bg-closed
    observe "background: after a real Escape, Zed shows ${ROWS} switcher rows and the editor ${WORD}"
fi

no_dialog "after the holds"
echo "session keyboard state at the end: $(guest_json '$HOME/HoldWitness state' | jq -c '{session, hid, front: .front.name}')"

step "Quit Koine"
guest 'pkill -x Zed; pkill -x zed; pkill -f KeyWitness; true' || true
sleep 2
quit_koine

step "Result"
for line in "${OBSERVED[@]}"; do echo "- ${line}"; done
step "PASSED — transcript in ${LOG}"

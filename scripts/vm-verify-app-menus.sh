#!/bin/bash
# shellcheck disable=SC2016  # guest-side $HOME
# The V seam of the app menu bar (Koine 0.8.0, menus 1.0.0), on the signed
# Koine.app in ONE clean clone of the prepared launcher image (task
# launchers:prepare), which holds Zed, Zotero and Obsidian past their first runs.
#
#   - The Settings window shows the served menus disclosures, and the Apple menu
#     sentences of the desktop:control disclosure, for a new grant, a grant
#     request and the grant list, and again for the existing grants after a
#     restart. The served descriptions of the reads and presses state their reach.
#   - Koine reads the app menu bars of Safari, Finder, TextEdit, Zed, Zotero and
#     Obsidian in the background. Fixtures/AppMenuProbe, an Accessibility reader
#     that shares no code with Koine, agrees with each read. The menu witness sees
#     no menu open and no change of the front app during any read. The Apple menu
#     appears only in its own read, and the probe agrees with that read too.
#   - Under menus:control alone, Koine presses Safari File > New Tab with TextEdit
#     in front, TextEdit File > New with Safari in front, and Finder's path bar
#     item (View > Show Path Bar or Hide Path Bar) with Finder in front. A witness
#     sees each effect, and the front app does not change.
#   - Koine refuses a disabled item (the path bar item in the background), an item with
#     a submenu (File > Open Recent) and a replaced Open Recent entry, and each
#     refusal leaves no effect and opens no menu. The second of two Safari windows
#     of one title is the window that the second Window entry focuses.
#   - With menus:control alone, the press of About This Mac refuses. With
#     menus:control and desktop:control, it opens the window of System Information.
#   - No permission dialog appears.
#
# Koine never witnesses its own reads or presses. Fixtures/AppMenuProbe reads the
# menu trees. Fixtures/MenuWitness watches the app during each read and press, in
# the same guest command (scripts/vm-app-menus-accept-guest.sh). Fixtures/
# WindowIdentityProbe names the front app and the focused window and lists the
# windows of an app. The TestAnyware agent's accessibility snapshot counts
# Safari's tabs, `defaults` reads Finder's path bar setting, and OCR reads the
# screen. Every operation is sent with the text of
# docs/design/menus-operations.graphql. Nothing here runs the application or
# reads or presses a menu on the host. The run never presses Sleep, Lock Screen,
# Log Out, Restart or Shut Down. The procedure and its recorded evidence:
# docs/verification/app-menus-acceptance-vm.md
#
# Exit 0: every check passed. Exit 3: a read did not agree with the probe. Exit 4:
# a permission dialog appeared (consent posture is Antony's decision, so stop).
# Exit 5: a press did not act. Exit 6: a read or a press opened a menu or changed
# the front app. Exit 1: any other failure.
# KOINE_LAUNCHERS_IMAGE is the prepared image (default koine-launchers-prepared).
# KOINE_VM_KEEP=1 leaves the VM running afterwards, for inspection.
# KOINE_VM_PASSWORD is the VM account's password (the golden image's default: admin).
set -euo pipefail

cd "$(dirname "$0")/.."
# shellcheck source=scripts/signing-env.sh
source scripts/signing-env.sh

# shellcheck disable=SC2034  # read by vm-verify-lib.sh
KOINE_VM_LOG_PREFIX="app-menus-acceptance-"
# shellcheck disable=SC2034  # read by vm-verify-lib.sh
KOINE_VM_BASE="${KOINE_LAUNCHERS_IMAGE:-koine-launchers-prepared}"
# shellcheck source=scripts/vm-verify-lib.sh
source scripts/vm-verify-lib.sh
# shellcheck source=scripts/vm-verify-desktop-lib.sh
source scripts/vm-verify-desktop-lib.sh

PROBE="$(Fixtures/AppMenuProbe/build.sh .build/app-menus)"
WITNESS="$(Fixtures/MenuWitness/build.sh .build/app-menus)"
WINDOWS="$(Fixtures/WindowIdentityProbe/build.sh .build/probe)"
CHECK=scripts/vm-verify-app-menus-check.py
# The answers, the trees and the witness reports of this run, beside its transcript.
EVIDENCE="${LOG%.log}"
mkdir -p "${EVIDENCE}"
RUNS='$HOME/runs'
OPERATIONS='$HOME/menus-operations.graphql'
CLIENT='$HOME/vm-verify-app-menus-client.py'
REQUESTER='$HOME/koine-secret-menus-requester'
CONTROLLER_FILE='$HOME/koine-menus-controller'
DISAGREED=()
NOT_PASSIVE=()
NOT_ACTED=()
READ_FAILURES=()

# What the served disclosures must state (docs/specs/machine.md, "Capability disclosures").
MENUS_READ_PHRASES=("Reads the menu bar of an app that a client names, in front or in the background"
    "Titles can name open windows, recent documents and visited web pages"
    "It reads the Apple menu in a read of its own, and its Recent Items submenu can name recent apps and documents"
    "It never opens a menu, brings an app to the front or sends a key, and it reads no menu of Koine"
    "Pressing an item needs menus:control")
MENUS_CONTROL_PHRASES=("Presses an item in the menu bar of an app, in front or in the background, as if the user chose it"
    "destructive items included, such as Quit, Move to Trash or Empty Trash"
    "it can open or focus a window, or come to the front" "it never presses an item of Koine"
    "Koine does not press a disabled item" "It opens no menu or submenu"
    "With desktop:control too, it presses the items of the Apple menu, such as About This Mac, Sleep, Restart, Shut Down, Lock Screen and Log Out"
    "Restart, Shut Down and Log Out each have an item that acts at once, without asking")
DESKTOP_CONTROL_PHRASES=("With menus:control in the same grant, it presses the items of the Apple menu, such as About This Mac, Sleep, Restart, Shut Down, Lock Screen and Log Out"
    "Restart, Shut Down and Log Out each have an item that acts at once, without asking")

no_errors() { expect '(.response.errors // []) | length == 0' "$1 reported errors"; }
# menus <credential file> <case> [argument...]: one guest client call that can be
# repeated, such as a capture or a management read; its one JSON line is left in ANSWER.
menus() {
    local file="$1"
    shift
    ANSWER="$(guest_json "python3 ${CLIENT} \"${file}\" \"${OPERATIONS}\" $*")" ||
        fail "the app menus client printed no JSON for: $*"
    echo "${ANSWER}" | cut -c1-600
}

# watched <label> <pid> <settle seconds> <credential file> <case> [argument...]: one
# client call while the menu witness watches the app, in one guest command. The
# guard directory of the guest script runs a press once, whatever the agent reports.
# The full answer is downloaded to EVIDENCE/<label>.json and left in ANSWER, and the
# witness report in WITNESSED. The run fails when the witness did not watch from
# before the call until after it, or when the stop file did not end the watch.
watched() {
    local label="$1" pid="$2" settle="$3" file="$4" times=''
    shift 4
    guest "bash \$HOME/vm-app-menus-accept-guest.sh ${label} ${pid} ${settle} python3 ${CLIENT} \"${file}\" \"${OPERATIONS}\" $*" >/dev/null || true
    for _ in $(seq 1 30); do
        times="$(guest_text "cat ${RUNS}/${label}.time 2>/dev/null" | grep -E '^[0-9.]+ [0-9.]+$' | tail -1)" || times=''
        WITNESSED="$(guest_json "cat ${RUNS}/${label}.w/witness.json" 2>/dev/null)" && [ -n "${times}" ] && break
        WITNESSED=''
        sleep 2
    done
    [ -n "${WITNESSED}" ] || fail "the menu witness gave no answer for ${label}"
    [ -n "${times}" ] || fail "the guest recorded no time for ${label}"
    testanyware file download "/Users/admin/runs/${label}.json" "${EVIDENCE}/${label}.json" >/dev/null 2>&1 ||
        fail "the answer of ${label} did not download"
    jq -e . "${EVIDENCE}/${label}.json" >/dev/null 2>&1 ||
        fail "the answer of ${label} is not JSON: $(
            head -c 300 "${EVIDENCE}/${label}.json"
            guest_text "cat ${RUNS}/${label}.err"
        )"
    ANSWER="$(cat "${EVIDENCE}/${label}.json")"
    echo "${WITNESSED}" >"${EVIDENCE}/${label}.witness.json"
    read -r BEGAN ENDED <<<"${times}"
    jq -en --argjson w "${WITNESSED}" --argjson b "${BEGAN}" --argjson e "${ENDED}" \
        '$w.stoppedBy == "stop" and $w.began <= ($b - 0.05) and $e <= $w.ended' >/dev/null ||
        fail "the witness did not watch the whole of ${label}"
    echo "witness of ${label} ($(awk -v b="${BEGAN}" -v e="${ENDED}" 'BEGIN { printf "%.0f ms", (e - b) * 1000 }')): $(jq -c '{trusted, stoppedBy,
        menuWindows: [.newMenuWindows[] | .owner], notifications: [.notifications[] | "\(.name) \(.role) \(.title)"],
        fronts: [.fronts[].front]}' <<<"${WITNESSED}")"
}
# quiet <label>: the witness saw no menu window, no AXMenuOpened and one front app.
quiet() {
    if jq -e '(.newMenuWindows | length) == 0 and ([.notifications[] | select(.name == "AXMenuOpened")] | length) == 0
        and (.fronts | length) == 1' >/dev/null <<<"${WITNESSED}"; then
        echo "PASSIVE: $1"
    else
        echo "NOT PASSIVE: $1"
        NOT_PASSIVE+=("$1")
    fi
}
front_json() { guest_json '$HOME/WindowIdentityProbe focused' | jq -c '.application'; }
front_name() { front_json | jq -r '.name // "none"'; }
focused_window() { guest_json '$HOME/WindowIdentityProbe focused' | jq -r '.window.privateWindowId // "none"'; }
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
# capture_front <name> <bundle identifier>: target capture under menus:read. The front
# target must be the app that the window witness names, with that pid in its reference.
capture_front() {
    menus "${CREDENTIAL_FILE}" front
    no_errors "MenusFrontTarget"
    expect ".response.data.menusFrontTarget | .name == \"$1\" and .bundleIdentifier == \"$2\" and .protection == \"ADDRESSABLE\" and (.ref | startswith(\"koine://menus/target/${FRONT_PID}/\"))" \
        "the front target is not $1 with pid ${FRONT_PID}"
    TARGET="$(jq -r '.response.data.menusFrontTarget.ref' <<<"${ANSWER}")"
}
# The pid and the target reference kept for each app. The script runs under
# /bin/bash 3.2 on the host, which has no associative arrays.
pid_of() {
    case "$1" in
    Safari) echo "${SAFARI}" ;; Finder) echo "${FINDER}" ;; TextEdit) echo "${TEXTEDIT}" ;;
    Zed) echo "${ZED}" ;; Zotero) echo "${ZOTERO}" ;; Obsidian) echo "${OBSIDIAN}" ;;
    *) fail "no process identifier for $1" ;;
    esac
}
target_of() {
    case "$1" in
    Safari) echo "${SAFARI_TARGET}" ;; Finder) echo "${FINDER_TARGET}" ;; TextEdit) echo "${TEXTEDIT_TARGET}" ;;
    Zed) echo "${ZED_TARGET}" ;; Zotero) echo "${ZOTERO_TARGET}" ;; Obsidian) echo "${OBSIDIAN_TARGET}" ;;
    *) fail "no target for $1" ;;
    esac
}

# koine_read <label> <app> [apple]: Koine reads the app menu bar, or the Apple menu,
# with the witness watching. The answer is left in EVIDENCE/<label>.json.
# A read that an element does not answer in time fails, and the contract says that the
# client reads again ("Limits of a read"). So the run records such a failure, waits 10 s
# and reads once more, under the label <label>-retry. The answer it keeps is the last one.
koine_read() {
    local case=bar field=menusAppMenuBar label="$1"
    if [ "${3:-}" = apple ]; then case=apple field=menusAppleMenu; fi
    watched "$1" "$(pid_of "$2")" 1 "${CREDENTIAL_FILE}" "${case}" "'$(target_of "$2")'"
    if jq -e '.response.errors[0].extensions.kind == "failed"' >/dev/null <<<"${ANSWER}"; then
        echo "READ FAILED: $1: $(jq -c '.response.errors[0].message' <<<"${ANSWER}"), after $(awk -v b="${BEGAN}" -v e="${ENDED}" 'BEGIN { printf "%.0f ms", (e - b) * 1000 }'). The client reads again."
        READ_FAILURES+=("$1")
        quiet "$1"
        sleep 10
        watched "$1-retry" "$(pid_of "$2")" 1 "${CREDENTIAL_FILE}" "${case}" "'$(target_of "$2")'"
        cp "${EVIDENCE}/$1-retry.json" "${EVIDENCE}/$1.json"
        label="$1-retry"
    fi
    no_errors "the read ${label}"
    expect ".response.data.${field}.status == \"READ\"" "the read $1 did not report READ"
    jq -c ".response.data.${field} | {status, menus: [(.menus // [])[] | \"\(.title) (\(.items | length))\"],
        items: ((.items // []) | length), unknown: [(.menus // [])[] as \$m | \$m.items[] | select(.submenu == \"UNKNOWN\") | \"\(\$m.title)>\(.title)\"]}" \
        "${EVIDENCE}/$1.json"
    quiet "${label}"
}
# probe_read <label> <app>: the independent reader reads the same app at once.
probe_read() {
    local pid
    pid="$(pid_of "$2")"
    guest "mkdir ${RUNS}/$1.probe 2>/dev/null || exit 0; \$HOME/AppMenuProbe read ${pid} --tree ${RUNS}/$1.tree.json --out ${RUNS}/$1.probe.json >/dev/null" || true
    for _ in $(seq 1 15); do
        testanyware file download "/Users/admin/runs/$1.tree.json" "${EVIDENCE}/$1.tree.json" >/dev/null 2>&1 &&
            jq -e . "${EVIDENCE}/$1.tree.json" >/dev/null 2>&1 && return 0
        sleep 2
    done
    fail "the probe gave no tree for $1"
}
# agree <label> <app> [apple]: Koine's read and the probe's tree agree. A menu can
# change between the two reads, so a disagreement reads both once more.
agree() {
    local command=compare result
    if [ "${3:-}" = apple ]; then command=compare-apple; fi
    koine_read "$1" "$2" "${3:-}"
    probe_read "$1" "$2"
    if result="$(python3 "${CHECK}" "${command}" "${EVIDENCE}/$1.json" "${EVIDENCE}/$1.tree.json")"; then
        echo "AGREE: $1: ${result}"
        return 0
    fi
    echo "first comparison of $1: ${result}"
    koine_read "$1-again" "$2" "${3:-}"
    probe_read "$1-again" "$2"
    if result="$(python3 "${CHECK}" "${command}" "${EVIDENCE}/$1-again.json" "${EVIDENCE}/$1-again.tree.json")"; then
        echo "AGREE: $1, on the second reads: ${result}"
    else
        echo "DISAGREE: $1: ${result}"
        DISAGREED+=("$1")
    fi
}
# item <label> <path>: the item of the read at a path of titles; the JSON is left in
# ITEM and its reference in REF.
item() {
    ITEM="$(python3 "${CHECK}" item "${EVIDENCE}/$1.json" "$2")" || fail "no single item $2 in $1: ${ITEM}"
    REF="$(jq -r '.ref' <<<"${ITEM}")"
    echo "item $2: $(jq -c 'del(.ref)' <<<"${ITEM}")"
}
# press <label> <app whose pid the witness watches> <credential file> <case> <reference>:
# one press with the witness watching; the outcome is left in OUTCOME.
press() {
    watched "$1" "$(pid_of "$2")" 3 "$3" "$4" "'$5'"
    OUTCOME="$(jq -r '.response.data | (.menusPressItem // .menusPressAppleMenuItem // {}) | .outcome // "none"' <<<"${ANSWER}")"
    echo "press $1: $(jq -c '.response' <<<"${ANSWER}")"
}
expect_outcome() { [ "${OUTCOME}" = "$2" ] || fail "$1: Koine reported ${OUTCOME}, not $2"; }
acted() {
    if [ "$2" = 1 ]; then echo "ACTED: $1"; else
        echo "DID NOT ACT: $1"
        NOT_ACTED+=("$1")
    fi
}

# The witnesses of the effects.
safari_tabs() {
    testanyware agent snapshot --mode full --window Safari --depth 25 --json |
        jq '[.. | objects | select(.platformRole == "AXRadioButton" and ((.id // "") | startswith("TabBarTab")))] | length'
}
windows_of() { guest_json "\$HOME/WindowIdentityProbe windows $1"; }
standard_windows() { windows_of "$1" | jq '[.windows[] | select(.subrole == "AXStandardWindow")] | length'; }
window_titles() { windows_of "$1" | jq -c '[.windows[] | select(.role == "AXWindow") | .title]'; }
path_bar() { guest_text 'defaults read com.apple.finder ShowPathbar 2>/dev/null || echo absent' | tail -1; }
layer0_windows() {
    guest_json "\$HOME/WindowIdentityProbe stack ${SAFARI}" | jq -r '.entries[] | select(.layer == 0) | "\(.windowNumber) \(.pid)"' | sort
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
capture() { testanyware screen capture -o "${EVIDENCE}/$1.png" >/dev/null 2>&1 || true; }
# No consent dialog of any kind names Koine. OCR reads nothing true when Vision
# misreads the screen, so the menu bar's "Help" must be found first.
no_dialog() {
    capture "dialog-$(tr -c 'a-zA-Z0-9\n' '-' <<<"$1")"
    [ "$(screen_count Help)" -ge 1 ] || fail "OCR cannot read the screen, so it cannot show that no dialog is there: $1"
    no_consent_dialog "$1"
    if [ "$(screen_count "would like to")" != 0 ]; then
        echo "PERMISSION DIALOG: a consent dialog shows at \"$1\". Stop: consent posture is Antony's decision."
        exit 4
    fi
    echo "no permission dialog: $1"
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
    case "$3" in
    menus:read) phrases=("${MENUS_READ_PHRASES[@]}") ;;
    menus:control) phrases=("${MENUS_CONTROL_PHRASES[@]}") ;;
    desktop:control) phrases=("${DESKTOP_CONTROL_PHRASES[@]}") ;;
    *) fail "no phrases for $3" ;;
    esac
    for phrase in "${phrases[@]}"; do
        grep -qF -- "${phrase}" <<<"${shown}" || fail "$2 does not state: ${phrase}"
    done
}
# description_of <Query|Mutation> <field>: the served description, from DESCRIPTIONS.
description_of() {
    jq -r --arg t "$1" --arg f "$2" '.response.data[if $t == "Query" then "query" else "mutation" end].fields[] | select(.name == $f) | .description' <<<"${DESCRIPTIONS}"
}
expect_description() {
    local text
    text="$(description_of "$1" "$2")"
    grep -qF -- "$3" <<<"${text}" || fail "the description of $2 does not state: $3"
    echo "description of $2 states: $3"
}

start_vm
install_app
for file in scripts/vm-verify-app-menus-client.py scripts/vm-verify-enrollment-client.py scripts/vm-app-menus-accept-guest.sh \
    docs/design/menus-operations.graphql "${PROBE}" "${WITNESS}" "${WINDOWS}"; do
    testanyware file upload "${file}" "/Users/admin/$(basename "${file}")" >/dev/null
done
# The setup commands are safe to repeat, and later reads prove that they ran.
guest 'cd $HOME && chmod +x AppMenuProbe MenuWitness WindowIdentityProbe && mkdir -p runs menus' || true
guest 'cd $HOME/menus && echo "TextEdit stays in front" > front.txt && for n in alpha beta gamma; do echo "$n" > $n.txt; done; ls' || true
guest 'mkdir -p $HOME/KoineVault && echo "# Welcome" > $HOME/KoineVault/Welcome.md && printf "{\"vaults\":{\"6b6f696e65766c74\":{\"path\":\"%s/KoineVault\",\"ts\":1795787000000,\"open\":true}}}" "$HOME" > "$HOME/Library/Application Support/obsidian/obsidian.json"' || true

step "Launch Koine and create a reading grant in the window"
launch
create_grant "vm-menus-reader" "${CREDENTIAL_FILE}" koine:manage menus:read

step "The served disclosures include menus read and menus control"
menus "${CREDENTIAL_FILE}" disclosures
no_errors "capabilityDisclosures"
expect '.response.data.koineManagement.capabilityDisclosures | map(.capability) | sort == ["desktop:control","desktop:read","input:control","input:read","menus:control","menus:read","workspace:control","workspace:read"]' \
    "the served disclosures are not the two of each of desktop, input, menus and workspace"
DISCLOSURES="${ANSWER}"

step "The served descriptions of the reads and the presses state their reach"
menus "${CREDENTIAL_FILE}" descriptions >/dev/null
no_errors "the descriptions"
DESCRIPTIONS="${ANSWER}"
expect_description Query menusAppMenuBar "Koine never opens a menu, brings the app to the front or sends a key"
expect_description Query menusAppMenuBar "Item titles can name open windows, recent documents and visited web pages"
expect_description Query menusAppleMenu "its Recent Items submenu can name recent apps and documents"
expect_description Mutation menusPressItem "So a press can run a destructive item, such as Quit or Empty Trash"
expect_description Mutation menusPressAppleMenuItem "menus:control AND desktop:control"
expect_description Mutation menusPressAppleMenuItem "They include Sleep, Restart, Shut Down, Lock Screen and Log Out"

step "The create-grant view: a new grant shows both menus disclosures and the Apple menu reach of desktop control"
expect_served "disclosure-menus:read" "the create-grant view, for menus read" menus:read
expect_served "disclosure-menus:control" "the create-grant view, for menus control" menus:control
expect_served "disclosure-desktop:control" "the create-grant view, for desktop control" desktop:control
capture create-grant
create_grant "vm-menus-controller" "${CONTROLLER_FILE}" menus:control

step "The request view: a pending request for menus read, menus control and desktop control shows each disclosure"
ANSWER="$(guest_json "python3 \$HOME/vm-verify-enrollment-client.py \"${REQUESTER}\" enrol menus-requester menus:read menus:control desktop:control")" ||
    fail "the enrollment client printed no JSON"
echo "${ANSWER}"
expect '.status == 200 and ((.response.errors // []) | length == 0)' "enrollment was refused"
REQUEST_ID="$(jq -r .response.data.koineRequestGrant.requestId <<<"${ANSWER}")"
await_element ".id==\"request-${REQUEST_ID}\"" present
expect_served "request-disclosure-${REQUEST_ID}-menus:read" "the request view, for menus read" menus:read
expect_served "request-disclosure-${REQUEST_ID}-menus:control" "the request view, for menus control" menus:control
expect_served "request-disclosure-${REQUEST_ID}-desktop:control" "the request view, for desktop control" desktop:control
capture request-view
reveal_click ".id==\"approve-${REQUEST_ID}\""
await_element ".id==\"request-${REQUEST_ID}\"" absent

step "The grant list: each grant shows the disclosure of each capability it holds"
menus "${CREDENTIAL_FILE}" grants
no_errors "koineManagement.grants"
GRANTS_BEFORE="$(jq -c '.response.data.koineManagement.grants' <<<"${ANSWER}")"
grant_id() { jq -r --arg l "$1" 'map(select(.clientLabel == $l))[0].grantId' <<<"${GRANTS_BEFORE}"; }
READER_GRANT="$(grant_id vm-menus-reader)"
CONTROLLER_GRANT="$(grant_id vm-menus-controller)"
REQUESTER_GRANT="$(grant_id menus-requester)"
jq -e 'map(select(.clientLabel == "menus-requester"))[0] | .state == "ACTIVE" and (.capabilities | sort) == ["desktop:control","menus:control","menus:read"]' >/dev/null <<<"${GRANTS_BEFORE}" ||
    fail "the approved grant is not menus:read, menus:control and desktop:control"
jq -e 'map(select(.clientLabel == "vm-menus-controller"))[0] | .capabilities == ["menus:control"]' >/dev/null <<<"${GRANTS_BEFORE}" ||
    fail "the controlling grant is not menus:control alone"
grant_rows() {
    expect_served "grant-disclosure-${READER_GRANT}-menus:read" "the reading grant's row$1" menus:read
    expect_served "grant-disclosure-${CONTROLLER_GRANT}-menus:control" "the controlling grant's row$1" menus:control
    expect_served "grant-disclosure-${REQUESTER_GRANT}-menus:read" "the approved grant's row$1, for menus read" menus:read
    expect_served "grant-disclosure-${REQUESTER_GRANT}-menus:control" "the approved grant's row$1, for menus control" menus:control
    expect_served "grant-disclosure-${REQUESTER_GRANT}-desktop:control" "the approved grant's row$1, for desktop control" desktop:control
}
grant_rows ""
capture grant-list

step "Give Koine Accessibility consent in System Settings"
grant_accessibility
# With the dense text of Koine's Settings window on screen, Vision misread whole
# screens in the app input run. The window closes here, and the restart opens it again.
testanyware agent window-close --window "${WINDOW_TITLE}" >/dev/null
sleep 2

step "Start the apps, and capture each as the front target"
bring_front Finder 'open $HOME/menus'
FINDER="${FRONT_PID}"
capture_front Finder com.apple.finder
FINDER_TARGET="${TARGET}"
bring_front Safari 'open -a Safari'
SAFARI="${FRONT_PID}"
capture_front Safari com.apple.Safari
SAFARI_TARGET="${TARGET}"
bring_front Zed 'open -a Zed'
ZED="${FRONT_PID}"
sleep 3
capture_front Zed dev.zed.Zed
ZED_TARGET="${TARGET}"
bring_front Zotero 'open -a Zotero'
ZOTERO="${FRONT_PID}"
sleep 3
capture_front Zotero org.zotero.zotero
ZOTERO_TARGET="${TARGET}"
bring_front Obsidian 'open -a Obsidian'
OBSIDIAN="${FRONT_PID}"
sleep 3
capture_front Obsidian md.obsidian
OBSIDIAN_TARGET="${TARGET}"
bring_front TextEdit 'open -a TextEdit $HOME/menus/front.txt'
TEXTEDIT="${FRONT_PID}"
capture_front TextEdit com.apple.TextEdit
TEXTEDIT_TARGET="${TARGET}"
sleep 3
guest_text 'sw_vers -productVersion; for a in /Applications/Safari.app /System/Applications/TextEdit.app /Applications/Zed.app /Applications/Zotero.app /Applications/Obsidian.app; do [ -d "$a" ] && echo "$a $(defaults read "$a/Contents/Info" CFBundleShortVersionString)"; done; true'

step "A captured process incarnation resolves to the same target"
# The client captured Safari's pid and start instant, here from its reference.
start="${SAFARI_TARGET##*/}"
menus "${CREDENTIAL_FILE}" target "${SAFARI}" "${start}"
no_errors "MenusTargetForProcess"
expect ".response.data.menusTarget | .name == \"Safari\" and .ref == \"${SAFARI_TARGET}\"" "the captured Safari does not resolve to its front target"
no_dialog "before the reads"

step "Koine reads each app menu bar in the background, with TextEdit in front, and the probe agrees"
for app in Safari Finder Zed Zotero Obsidian; do
    step "Read ${app} in the background"
    agree "read-${app}" "${app}"
    python3 "${CHECK}" apple-apart "${EVIDENCE}/read-${app}.json" || fail "the read of ${app} holds the Apple menu"
done
step "Read TextEdit in the background, with Finder in front"
bring_front Finder 'open $HOME/menus'
agree "read-TextEdit" TextEdit
python3 "${CHECK}" apple-apart "${EVIDENCE}/read-TextEdit.json" || fail "the read of TextEdit holds the Apple menu"

step "Koine reads the Apple menu through Safari in the background, and the probe agrees"
bring_front TextEdit 'open -a TextEdit $HOME/menus/front.txt'
agree "read-apple" Safari apple
jq -e '.response.data.menusAppleMenu.items[0].title == "About This Mac"' "${EVIDENCE}/read-apple.json" >/dev/null ||
    fail "the first item of the Apple menu is not About This Mac"
no_dialog "after the reads"

step "Control: the witness sees a menu that a click opens"
# TextEdit is in front. A click on its File menu opens the menu, as a user does,
# and the witness must see it. So a quiet read is evidence.
FILE_FRAME="$(guest_json "cat ${RUNS}/read-TextEdit.probe.json" | jq -r '.topLevel[] | select(.title == "File") | .frame | "\(.[0] + .[2] / 2 | floor) \(.[1] + .[3] / 2 | floor)"')"
[ -n "${FILE_FRAME}" ] || fail "the probe gave no frame for TextEdit's File menu"
guest "mkdir ${RUNS}/control-click.wstarted 2>/dev/null || exit 0; nohup \$HOME/MenuWitness watch ${TEXTEDIT} ${RUNS}/control-click.w >/dev/null 2>&1 &" || true
for _ in $(seq 1 20); do
    guest "[ -e ${RUNS}/control-click.w/ready.json ]" >/dev/null 2>&1 && break
    sleep 1
done
# shellcheck disable=SC2086  # two coordinates
testanyware input click ${FILE_FRAME} >/dev/null
sleep 2
capture control-menu
testanyware input key escape >/dev/null
sleep 1
guest "touch ${RUNS}/control-click.w/stop" || true
WITNESSED=''
for _ in $(seq 1 20); do
    WITNESSED="$(guest_json "cat ${RUNS}/control-click.w/witness.json" 2>/dev/null)" && break
    WITNESSED=''
    sleep 1
done
echo "${WITNESSED}" >"${EVIDENCE}/control-click.witness.json"
jq -e '.stoppedBy == "stop" and (.newMenuWindows | length) > 0 and any(.notifications[]; .name == "AXMenuOpened")' >/dev/null <<<"${WITNESSED}" ||
    fail "the witness did not see the menu that the click opened: ${WITNESSED}"
echo "the witness saw the menu that the click opened"

step "Control: the witness sees a change of the front app"
guest "mkdir ${RUNS}/control-front.wstarted 2>/dev/null || exit 0; nohup \$HOME/MenuWitness watch ${SAFARI} ${RUNS}/control-front.w >/dev/null 2>&1 &" || true
for _ in $(seq 1 20); do
    guest "[ -e ${RUNS}/control-front.w/ready.json ]" >/dev/null 2>&1 && break
    sleep 1
done
bring_front Safari 'open -a Safari'
sleep 1
guest "touch ${RUNS}/control-front.w/stop" || true
WITNESSED=''
for _ in $(seq 1 20); do
    WITNESSED="$(guest_json "cat ${RUNS}/control-front.w/witness.json" 2>/dev/null)" && break
    WITNESSED=''
    sleep 1
done
echo "${WITNESSED}" >"${EVIDENCE}/control-front.witness.json"
jq -e '.stoppedBy == "stop" and (.fronts | length) > 1' >/dev/null <<<"${WITNESSED}" || fail "the witness did not see Safari come to the front"
echo "the witness saw Safari come to the front"

step "Press Safari File > New Tab in the background, with TextEdit in front, under menus control alone"
bring_front TextEdit 'open -a TextEdit $HOME/menus/front.txt'
koine_read bar-safari-1 Safari
item bar-safari-1 "File>New Tab"
before="$(safari_tabs)"
press press-safari-new-tab Safari "${CONTROLLER_FILE}" press "${REF}"
expect_outcome "Safari New Tab" PRESSED
sleep 1
after="$(safari_tabs)"
echo "Safari tab elements: ${before} -> ${after}; front app afterwards: $(front_name)"
quiet press-safari-new-tab
[ "$(front_name)" = TextEdit ] || fail "TextEdit is not in front after the press in Safari"
if [ "${after}" -gt "${before}" ]; then acted press-safari-new-tab 1; else acted press-safari-new-tab 0; fi
capture press-safari-new-tab

step "Press TextEdit File > New in the background, with Safari in front"
bring_front Safari 'open -a Safari'
koine_read bar-textedit-1 TextEdit
item bar-textedit-1 "File>New"
before="$(standard_windows "${TEXTEDIT}")"
press press-textedit-new TextEdit "${CONTROLLER_FILE}" press "${REF}"
expect_outcome "TextEdit New" PRESSED
sleep 1
after="$(standard_windows "${TEXTEDIT}")"
echo "TextEdit standard windows: ${before} -> ${after}; front app afterwards: $(front_name)"
quiet press-textedit-new
[ "$(front_name)" = Safari ] || fail "Safari is not in front after the press in TextEdit"
if [ "${after}" -gt "${before}" ]; then acted press-textedit-new 1; else acted press-textedit-new 0; fi

step "Refuse a disabled item: Finder View > Show Path Bar or Hide Path Bar in the background"
bring_front TextEdit 'open -a TextEdit $HOME/menus/front.txt'
koine_read bar-finder-1 Finder
# path_item <read>: the title of the path bar item in that read. Finder titled it "Hide Path
# Bar" in the background and "Show Path Bar" in front, with ShowPathbar absent. The press sets
# ShowPathbar to 1 from Show Path Bar, and to 0 from Hide Path Bar.
path_item() {
    if python3 "${CHECK}" item "${EVIDENCE}/$1.json" "View>Show Path Bar" >/dev/null; then
        PATH_TITLE="Show Path Bar" PATH_AFTER=1
    else
        PATH_TITLE="Hide Path Bar" PATH_AFTER=0
    fi
}
path_item bar-finder-1
item bar-finder-1 "View>${PATH_TITLE}"
jq -e '.enabled == false' >/dev/null <<<"${ITEM}" || fail "${PATH_TITLE} is enabled in the background, so this run cannot show the refusal"
PATH_BAR_REF="${REF}"
before="$(path_bar)"
press refuse-disabled Finder "${CONTROLLER_FILE}" press "${PATH_BAR_REF}"
expect_outcome "the disabled ${PATH_TITLE}" DISABLED
after="$(path_bar)"
echo "ShowPathbar: ${before} -> ${after}; front app afterwards: $(front_name)"
quiet refuse-disabled
[ "${after}" = "${before}" ] || fail "the refused press changed ShowPathbar"
[ "$(front_name)" = TextEdit ] || fail "TextEdit is not in front after the refusal"

step "Press the same reference with Finder in front: the path bar item acts"
bring_front Finder 'open $HOME/menus'
before="$(path_bar)"
press press-finder-path-bar Finder "${CONTROLLER_FILE}" press "${PATH_BAR_REF}"
if [ "${OUTCOME}" = CHANGED ]; then
    echo "the focus changed a title or a shortcut in the View menu, so the client reads again"
    koine_read bar-finder-2 Finder
    path_item bar-finder-2
    item bar-finder-2 "View>${PATH_TITLE}"
    press press-finder-path-bar-again Finder "${CONTROLLER_FILE}" press "${REF}"
fi
expect_outcome "Finder ${PATH_TITLE} in front" PRESSED
sleep 1
after="$(path_bar)"
echo "ShowPathbar: ${before} -> ${after}; front app afterwards: $(front_name)"
quiet "the press of ${PATH_TITLE} in front"
if [ "${after}" = "${PATH_AFTER}" ] && [ "${before}" != "${PATH_AFTER}" ]; then acted press-finder-path-bar 1; else acted press-finder-path-bar 0; fi
capture press-finder-path-bar

step "Refuse an item with a submenu: TextEdit File > Open Recent"
bring_front TextEdit 'open -a TextEdit $HOME/menus/alpha.txt'
bring_front TextEdit 'open -a TextEdit $HOME/menus/beta.txt'
sleep 2
koine_read bar-textedit-2 TextEdit
item bar-textedit-2 "File>Open Recent"
jq -e '.submenu == "LISTED"' >/dev/null <<<"${ITEM}" || fail "Open Recent does not list its entries"
press refuse-submenu TextEdit "${CONTROLLER_FILE}" press "${REF}"
expect_outcome "Open Recent" HAS_SUBMENU
quiet refuse-submenu
jq -e '(.newMenuWindows | length) == 0 and ([.notifications[] | select(.name == "AXMenuOpened")] | length) == 0' >/dev/null <<<"${WITNESSED}" ||
    fail "the refused press of Open Recent opened a menu"

step "Refuse a replaced Open Recent entry: TextEdit replaces beta.txt with gamma.txt"
item bar-textedit-2 "File>Open Recent>beta.txt"
OLD_ENTRY="${REF}"
bring_front TextEdit 'open -a TextEdit $HOME/menus/gamma.txt'
sleep 2
[ "$(window_titles "${TEXTEDIT}" | jq '[.[] | select(. == "gamma.txt")] | length')" = 1 ] || fail "gamma.txt did not open"
# gamma.txt is the front window of TextEdit, and Command-W closes it, as a user does.
testanyware input key w --modifiers cmd >/dev/null
sleep 2
echo "TextEdit windows: $(window_titles "${TEXTEDIT}")"
[ "$(window_titles "${TEXTEDIT}" | jq '[.[] | select(. == "gamma.txt")] | length')" = 0 ] || fail "the window of gamma.txt did not close"
press refuse-replaced TextEdit "${CONTROLLER_FILE}" press "${OLD_ENTRY}"
expect_outcome "the replaced Open Recent entry" CHANGED
sleep 1
echo "TextEdit windows after the refusal: $(window_titles "${TEXTEDIT}")"
quiet refuse-replaced
[ "$(window_titles "${TEXTEDIT}" | jq '[.[] | select(. == "gamma.txt")] | length')" = 0 ] || fail "the refused press opened gamma.txt"
step "Control: a fresh read gives gamma.txt, and its press opens it"
koine_read bar-textedit-3 TextEdit
item bar-textedit-3 "File>Open Recent>gamma.txt"
press press-recent-gamma TextEdit "${CONTROLLER_FILE}" press "${REF}"
expect_outcome "the fresh Open Recent entry" PRESSED
sleep 2
echo "TextEdit windows: $(window_titles "${TEXTEDIT}")"
if [ "$(window_titles "${TEXTEDIT}" | jq '[.[] | select(. == "gamma.txt")] | length')" = 1 ]; then acted press-recent-gamma 1; else acted press-recent-gamma 0; fi

step "Two Safari windows of one title: the second Window entry focuses the second window"
bring_front TextEdit 'open -a TextEdit $HOME/menus/front.txt'
koine_read bar-safari-2 Safari
item bar-safari-2 "File>New Window"
press press-safari-new-window Safari "${CONTROLLER_FILE}" press "${REF}"
expect_outcome "Safari New Window" PRESSED
sleep 2
bring_front Safari 'open -a Safari'
sleep 2
koine_read bar-safari-3 Safari
TWINS="$(python3 "${CHECK}" twins "${EVIDENCE}/bar-safari-3.json" Window)" || fail "${TWINS}"
echo "the Window menu: $(jq -c 'map({title, ticked, enabled})' <<<"${TWINS}")"
# The ticked entry names the key window. The other entry is pressed first and must
# focus another window, and then the ticked entry must focus its own window again.
KEY_INDEX="$(jq -r 'if .[1].ticked and (.[0].ticked | not) then 1 elif .[0].ticked and (.[1].ticked | not) then 0 else "none" end' <<<"${TWINS}")"
[ "${KEY_INDEX}" != none ] || fail "exactly one of the two entries must name the key window"
OTHER_INDEX=$((1 - KEY_INDEX))
KEY_WINDOW="$(focused_window)"
echo "focused window before: ${KEY_WINDOW}, which entry $((KEY_INDEX + 1)) of 2 names"
press press-window-other Safari "${CONTROLLER_FILE}" press "$(jq -r ".[${OTHER_INDEX}].ref" <<<"${TWINS}")"
expect_outcome "Window entry $((OTHER_INDEX + 1))" PRESSED
sleep 2
OTHER_WINDOW="$(focused_window)"
echo "focused window after the press on entry $((OTHER_INDEX + 1)): ${OTHER_WINDOW}"
if [ "${OTHER_WINDOW}" != "${KEY_WINDOW}" ] && [ "${OTHER_WINDOW}" != none ]; then acted press-window-other 1; else acted press-window-other 0; fi
press press-window-key Safari "${CONTROLLER_FILE}" press "$(jq -r ".[${KEY_INDEX}].ref" <<<"${TWINS}")"
if [ "${OUTCOME}" = CHANGED ]; then
    echo "the Window menu changed a title or a shortcut, so the client reads again"
    koine_read bar-safari-4 Safari
    TWINS="$(python3 "${CHECK}" twins "${EVIDENCE}/bar-safari-4.json" Window)" || fail "${TWINS}"
    echo "the Window menu: $(jq -c 'map({title, ticked, enabled})' <<<"${TWINS}")"
    press press-window-key-again Safari "${CONTROLLER_FILE}" press "$(jq -r ".[${KEY_INDEX}].ref" <<<"${TWINS}")"
fi
expect_outcome "Window entry $((KEY_INDEX + 1))" PRESSED
sleep 2
AFTER_WINDOW="$(focused_window)"
echo "focused window after the press on entry $((KEY_INDEX + 1)): ${AFTER_WINDOW}"
if [ "${AFTER_WINDOW}" = "${KEY_WINDOW}" ]; then acted press-window-key 1; else acted press-window-key 0; fi
capture two-windows

step "About This Mac: with menus control alone, the press refuses"
bring_front TextEdit 'open -a TextEdit $HOME/menus/front.txt'
koine_read apple-safari Safari apple
item apple-safari "About This Mac"
ABOUT="${REF}"
before="$(layer0_windows)"
[ -n "${before}" ] || fail "the window witness listed no window before the press"
press refuse-apple-control-alone Safari "${CONTROLLER_FILE}" press-apple "${ABOUT}"
jq -e '.status == 403 and (.response.data.menusPressAppleMenuItem // null) == null and (.response.errors[0].extensions | .kind == "permission" and .permissionClass == "capability"
    and .requiredCapabilities == ["menus:control", "desktop:control"])' >/dev/null <<<"${ANSWER}" ||
    fail "the Apple menu press under menus control alone was not refused for desktop:control"
press refuse-apple-as-app-item Safari "${CONTROLLER_FILE}" press "${ABOUT}"
expect_outcome "About This Mac through the press of app items" APPLE_MENU_ITEM
sleep 1
after="$(layer0_windows)"
[ "${after}" = "${before}" ] || fail "a refused press opened a window: $(comm -13 <(echo "${before}") <(echo "${after}"))"
echo "no new window after the two refusals; front app: $(front_name)"

step "About This Mac: with menus control and desktop control, the press opens System Information"
press press-about-this-mac Safari "${REQUESTER}" press-apple "${ABOUT}"
expect_outcome "About This Mac" PRESSED
sleep 2
after="$(layer0_windows)"
new_windows="$(comm -13 <(echo "${before}") <(echo "${after}"))"
capture about-this-mac
echo "new windows at layer 0: ${new_windows:-none}; front app afterwards: $(front_name)"
opened=0
while read -r number pid; do
    [ -n "${pid:-}" ] || continue
    command="$(guest_text "ps -p ${pid} -o comm= | tail -1" | tail -1)"
    echo "window ${number}: pid ${pid}, ${command}"
    case "${command}" in */System\ Information.app/*) opened=1 ;; esac
done <<<"${new_windows}"
echo "\"macOS\" on screen: $(screen_count macOS)"
acted press-about-this-mac "${opened}"
no_dialog "after the presses"

step "Quit and restart Koine: the existing grants keep their disclosures"
# The test apps go first, so that Koine's window can come to the front for Command-Q.
guest 'pkill -x Safari; pkill -x TextEdit; pkill -x zed; pkill -x Zed; pkill -x zotero; pkill -x Zotero; pkill -x Obsidian; pkill -x "System Information"; true' || true
sleep 2
quit_koine
launch
menus "${CREDENTIAL_FILE}" grants
no_errors "koineManagement.grants"
GRANTS_AFTER="$(jq -c '.response.data.koineManagement.grants' <<<"${ANSWER}")"
[ "${GRANTS_BEFORE}" = "${GRANTS_AFTER}" ] || fail "the restart changed the grants: ${GRANTS_BEFORE} -> ${GRANTS_AFTER}"
grant_rows " after the restart"
capture after-restart

step "Quit Koine"
quit_koine

step "Result"
status=0
if [ "${#READ_FAILURES[@]}" -gt 0 ]; then
    echo "RECORDED: a read failed in time, and the read again succeeded: ${READ_FAILURES[*]}"
fi
if [ "${#NOT_ACTED[@]}" -gt 0 ]; then
    echo "RESULT: a press did not act: ${NOT_ACTED[*]}"
    status=5
fi
if [ "${#NOT_PASSIVE[@]}" -gt 0 ]; then
    echo "RESULT: a read or a press opened a menu or changed the front app: ${NOT_PASSIVE[*]}"
    status=6
fi
if [ "${#DISAGREED[@]}" -gt 0 ]; then
    echo "RESULT: a read did not agree with the probe: ${DISAGREED[*]}"
    status=3
fi
[ "${status}" != 0 ] || step "PASSED — transcript in ${LOG}"
exit "${status}"

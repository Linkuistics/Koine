#!/bin/bash
# shellcheck disable=SC2016  # guest-side $HOME
# Probes the menu bars of apps through public Accessibility (menu-probe-k2) in a
# clean clone of the prepared launcher image (task launchers:prepare), never on
# the host. Fixtures/AppMenuProbe reads and presses. Fixtures/MenuWitness
# watches the app during each read and press, and it shares no code with the
# probe. scripts/vm-app-menus-guest.sh runs each read and press with the
# witness in one guest command. Fixtures/WindowIdentityProbe names the front
# app and lists windows.
# The run checks:
#
#   - The probe reads the menu bars of Safari, Finder, TextEdit, Zed, Zotero
#     and Obsidian, twice in the background and once in front. The witness
#     sees no menu open and no change of the front app.
#   - Which submenus list no items, and whether a second read fills them.
#   - Where the Apple menu is, and what tells it apart without its title.
#   - Which item attributes each app gives, and how long a read takes.
#   - Presses in Safari, Finder and TextEdit while another app is in front.
#     Finder View > Show Path Bar is tried in the background and pressed in
#     front, because Finder disables its window items in the background.
#   - How many items of each app are enabled in front and in the background.
#   - A held Open Recent element of TextEdit when TextEdit replaces the entry.
#   - Two Safari windows of one title in the Window menu, under CFEqual.
#   - A press on About This Mac in the Apple menu.
#
# Koine is not installed. The run never presses Sleep, Lock Screen, Log Out,
# Restart or Shut Down. The procedure and its recorded evidence:
# docs/verification/app-menus-vm.md
#
# Exit 0: every check passed. Exit 3: a top-level menu of an app listed no
# items, so stop and ask Antony whether opening comes into 0.8.0. Exit 4: a
# permission dialog appeared, so stop, because consent posture is Antony's
# decision. Exit 5: a press did not act while its app was in the background, so
# stop and ask Antony. Exit 6: a read opened a menu or changed the front app.
# Exit 7: an item that acts in front was disabled in the background, so stop
# and ask Antony.
# KOINE_LAUNCHERS_IMAGE is the prepared image (default koine-launchers-prepared).
# KOINE_VM_KEEP=1 leaves the VM running afterwards, for inspection.
set -euo pipefail

cd "$(dirname "$0")/.."
# shellcheck source=scripts/signing-env.sh
source scripts/signing-env.sh

# shellcheck disable=SC2034  # read by vm-verify-lib.sh
KOINE_VM_NO_APP=1
# shellcheck disable=SC2034  # read by vm-verify-lib.sh
KOINE_VM_LOG_PREFIX="app-menus-"
# shellcheck disable=SC2034  # read by vm-verify-lib.sh
KOINE_VM_BASE="${KOINE_LAUNCHERS_IMAGE:-koine-launchers-prepared}"
# shellcheck source=scripts/vm-verify-lib.sh
source scripts/vm-verify-lib.sh
# shellcheck source=scripts/vm-verify-desktop-lib.sh
source scripts/vm-verify-desktop-lib.sh

PROBE="$(Fixtures/AppMenuProbe/build.sh .build/app-menus)"
WITNESS="$(Fixtures/MenuWitness/build.sh .build/app-menus)"
WINDOWS="$(Fixtures/WindowIdentityProbe/build.sh .build/probe)"
# The read answers and the menu trees of this run, beside its transcript.
EVIDENCE="${LOG%.log}"
mkdir -p "${EVIDENCE}"
RUNS='$HOME/runs'
UNKNOWN_TOP=()
NOT_PASSIVE=()
BACKGROUND_FAILED=()
DISABLED_BEHIND=()

# watch_begin <name> <pid>: starts the menu witness on the app, and waits until
# it watches.
watch_begin() {
    # The ready poll below proves the start, so a false timeout is not fatal.
    guest "mkdir ${RUNS}/$1.wstarted 2>/dev/null || exit 0; nohup \$HOME/MenuWitness watch $2 ${RUNS}/$1.w >/dev/null 2>&1 &" || true
    for _ in $(seq 1 20); do
        guest "[ -e ${RUNS}/$1.w/ready.json ]" >/dev/null 2>&1 && return 0
        sleep 1
    done
    fail "the menu witness did not start for $1"
}
# watch_end <name>: stops the witness, prints what it saw, and leaves its JSON
# in WITNESSED.
watch_end() {
    WITNESSED=''
    guest "touch ${RUNS}/$1.w/stop" || true
    for _ in $(seq 1 20); do
        WITNESSED="$(guest_json "cat ${RUNS}/$1.w/witness.json" 2>/dev/null)" && break
        WITNESSED=''
        sleep 1
    done
    [ -n "${WITNESSED}" ] || fail "the menu witness printed no answer for $1"
    echo "${WITNESSED}" >"${EVIDENCE}/$1.witness.json"
    echo "witness: $(jq -c '{trusted, stoppedBy, observer: .observerAXError, registered: ([.registrationAXErrors[]] | unique),
        samples, menuWindows: [.newMenuWindows[] | .owner], notifications: [.notifications[] | "\(.name) \(.role) \(.title)"],
        fronts: [.fronts[].front]}' <<<"${WITNESSED}")"
}
# covered <probe answer>: the witness watched from before the probe acted until
# after it answered, and the stop file ended the watch. Otherwise the witness
# read nothing, and the run fails rather than count a quiet watch as evidence.
covered() {
    jq -en --argjson w "${WITNESSED}" --argjson p "$1" \
        '$w.stoppedBy == "stop" and $w.began <= ($p.time - (($p.milliseconds // 0) / 1000) - 0.05) and $p.time <= $w.ended' \
        >/dev/null
}
# watched <label> <pid> <settle seconds> <probe arguments>: one probe action
# with the witness watching, in one guest command (scripts/vm-app-menus-guest.sh).
# Leaves the probe's answer in ANSWER and the witness's in WITNESSED. A false
# timeout of the agent is not fatal, because the answer files prove the run.
watched() {
    local label="$1"
    guest "bash \$HOME/vm-app-menus-guest.sh $1 $2 $3 $4" >/dev/null || true
    ANSWER=''
    for _ in $(seq 1 30); do
        ANSWER="$(guest_json "cat ${RUNS}/${label}.json" 2>/dev/null)" && break
        ANSWER=''
        sleep 2
    done
    [ -n "${ANSWER}" ] || fail "the probe printed no answer for ${label}"
    WITNESSED=''
    for _ in $(seq 1 30); do
        WITNESSED="$(guest_json "cat ${RUNS}/${label}.w/witness.json" 2>/dev/null)" && break
        WITNESSED=''
        sleep 2
    done
    [ -n "${WITNESSED}" ] || fail "the menu witness printed no answer for ${label}"
    echo "${WITNESSED}" >"${EVIDENCE}/${label}.witness.json"
    echo "witness: $(jq -c '{trusted, stoppedBy, observer: .observerAXError, registered: ([.registrationAXErrors[]] | unique),
        samples, menuWindows: [.newMenuWindows[] | .owner], notifications: [.notifications[] | "\(.name) \(.role) \(.title)"],
        fronts: [.fronts[].front]}' <<<"${WITNESSED}")"
}
# quiet: the witness saw no menu window, no AXMenuOpened and one front app.
quiet() {
    jq -e '(.newMenuWindows | length) == 0 and ([.notifications[] | select(.name == "AXMenuOpened")] | length) == 0
        and (.fronts | length) == 1' >/dev/null <<<"${WITNESSED}"
}
front_json() { guest_json '$HOME/WindowIdentityProbe focused' | jq -c '.application'; }
front_name() { front_json | jq -r '.name // ""'; }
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
# no_dialog <label>: no consent dialog shows. OCR reads nothing true when Vision
# misreads the screen, so the menu bar's "Help" must be found first.
no_dialog() {
    testanyware screen capture -o "${EVIDENCE}/dialog-$1.png" >/dev/null 2>&1 || true
    [ "$(screen_count Help)" -ge 1 ] || fail "OCR cannot read the screen, so it cannot show that no dialog is there: $1"
    if [ "$(screen_count "would like to")" != 0 ]; then
        echo "PERMISSION DIALOG: a consent dialog shows at \"$1\". Stop: consent posture is Antony's decision."
        exit 4
    fi
    echo "no permission dialog: $1"
}

# read_app <label> <pid>: one read of the app's menu bar, with the witness
# watching. Leaves the answer in READ. When the app gives no menu bar, the run
# records the error and reads once more after a pause.
read_app() {
    read_once "$1" "$2"
    if ! jq -e '.menuBarAXError == 0' >/dev/null <<<"${READ}"; then
        echo "READ FAILED: $1: AX error $(jq -r '.menuBarAXError' <<<"${READ}") after $(jq -r '.milliseconds' <<<"${READ}") ms"
        sleep 10
        read_once "$1-retry" "$2"
    fi
}
read_once() {
    local label="$1" pid="$2"
    watched "${label}" "${pid}" 1 "read ${pid} --tree ${RUNS}/${label}.tree.json"
    READ="${ANSWER}"
    echo "${READ}" >"${EVIDENCE}/${label}.json"
    testanyware file download "/Users/admin/runs/${label}.tree.json" "${EVIDENCE}/${label}.tree.json" >/dev/null 2>&1 ||
        echo "(the tree of ${label} did not download)"
    jq -e '.trusted' >/dev/null <<<"${READ}" || fail "the probe has no Accessibility consent: ${READ}"
    covered "${READ}" || fail "the witness did not watch the whole of ${label}"
    jq -c '{target, ms: .milliseconds, items, itemErrors, menuBarAXError,
        top: [.topLevel[] | "\(.index) \(.title) (\(.itemCount))"], topLevelWithNoItems, emptySubmenus}' <<<"${READ}"
    if quiet; then
        echo "PASSIVE: ${label}"
    else
        echo "NOT PASSIVE: ${label}"
        NOT_PASSIVE+=("${label}")
    fi
    if jq -e '.topLevelWithNoItems | length > 0' >/dev/null <<<"${READ}"; then
        echo "UNKNOWN TOP-LEVEL MENU: ${label}: $(jq -c '.topLevelWithNoItems' <<<"${READ}")"
        UNKNOWN_TOP+=("${label}")
    fi
}
# describe_read: the Apple menu, the attributes and the alternates of READ.
describe_read() {
    jq -c '{apple: (.topLevel[0] // {} | {title, identifier, subrole, ownerPid, frame, firstItems}),
        firstAppMenu: (.topLevel[1] // {} | {title, identifier, subrole, ownerPid, frame}),
        appleOnlyNames: ((.topLevel[0].attributeNames // []) - (.topLevel[1].attributeNames // [])),
        appOnlyNames: ((.topLevel[1].attributeNames // []) - (.topLevel[0].attributeNames // []))}' <<<"${READ}"
    jq -c '{attributeCounts, supportedNames, alternates: (.alternates | length), alternateExamples: .alternates[0:3],
        primaryIsItself, untitledItemShapes}' <<<"${READ}"
}

# press_app <label> <pid> <path>: one press, with the witness watching. Leaves
# the answer in PRESS.
press_app() {
    local label="$1" pid="$2"
    watched "${label}" "${pid}" 3 "press ${pid} '$3'"
    PRESS="${ANSWER}"
    echo "${PRESS}" >"${EVIDENCE}/${label}.json"
    covered "${PRESS}" || fail "the witness did not watch the whole of ${label}"
    echo "probe: $(jq -c '{target, path, refused, pressAXError, ms: .milliseconds, title: .item.AXTitle,
        enabled: .item.AXEnabled, frontBefore: .frontBefore.name, frontAfter: .frontAfter.name}' <<<"${PRESS}")"
    if quiet; then echo "NO MENU AND NO FRONT CHANGE: ${label}"; else echo "OBSERVED: a menu or a front change at ${label}"; fi
}
# background_result <label> <acted|none>
background_result() {
    if [ "$2" = acted ]; then
        echo "BACKGROUND PRESS ACTED: $1"
    else
        echo "BACKGROUND PRESS DID NOT ACT: $1"
        BACKGROUND_FAILED+=("$1")
    fi
    testanyware screen capture -o "${EVIDENCE}/$1.png" >/dev/null 2>&1 || true
}

SERVE="${RUNS}/serve"
# serve <name> <tab-separated command>: sends one command to the holding probe
# once, and prints its answer.
serve() {
    local answer=''
    guest "mkdir ${SERVE}/$1.sent 2>/dev/null || exit 0; printf '%b' '$2' > ${SERVE}/$1.tmp && mv ${SERVE}/$1.tmp ${SERVE}/$1.cmd" || true
    for _ in $(seq 1 20); do
        answer="$(guest_json "cat ${SERVE}/$1.json" 2>/dev/null)" && break
        answer=''
        sleep 1
    done
    [ -n "${answer}" ] || fail "the holding probe gave no answer to $1"
    echo "${answer}" >"${EVIDENCE}/serve-$1.json"
    echo "${answer}"
}
held_rows() { jq -c '.held[] | {index, title: .AXTitle, enabled: .AXEnabled, mark: .AXMenuItemMarkChar, roleAXError,
    copyAXError, fresh: .cfEqualFreshIndices}'; }

safari_tabs() {
    testanyware agent snapshot --mode full --window Safari --depth 25 --json |
        jq '[.. | objects | select(.platformRole == "AXRadioButton" and ((.id // "") | startswith("TabBarTab")))] | length'
}
standard_windows() {
    guest_json "\$HOME/WindowIdentityProbe windows $1" | jq '[.windows[] | select(.subrole == "AXStandardWindow")] | length'
}
path_bar() { guest_text 'defaults read com.apple.finder ShowPathbar 2>/dev/null || echo absent' | tail -1; }
# layer0_windows: the on-screen windows at layer 0, as "number pid" lines. The
# window witness lists every on-screen window, but its `stack` command needs at
# least one process identifier.
layer0_windows() {
    guest_json "\$HOME/WindowIdentityProbe stack ${SAFARI}" | jq -r '.entries[] | select(.layer == 0) | "\(.windowNumber) \(.pid)"' | sort
}

start_vm
for file in "${PROBE}" "${WITNESS}" "${WINDOWS}" scripts/vm-app-menus-guest.sh; do
    testanyware file upload "${file}" "/Users/admin/$(basename "${file}")" >/dev/null
done
# The setup commands are safe to repeat, and the reads prove that they ran.
guest 'cd $HOME && chmod +x AppMenuProbe MenuWitness WindowIdentityProbe && mkdir -p runs/serve menus' || true
guest 'cd $HOME/menus && echo "TextEdit stays in front" > front.txt && for n in alpha beta gamma; do echo "$n" > $n.txt; done; ls' || true
guest 'mkdir -p $HOME/KoineVault && echo "# Welcome" > $HOME/KoineVault/Welcome.md && printf "{\"vaults\":{\"6b6f696e65766c74\":{\"path\":\"%s/KoineVault\",\"ts\":1795787000000,\"open\":true}}}" "$HOME" > "$HOME/Library/Application Support/obsidian/obsidian.json"' || true

step "Start the apps"
bring_front Finder 'open $HOME/menus'
FINDER="${FRONT_PID}"
bring_front Safari 'open -a Safari'
SAFARI="${FRONT_PID}"
bring_front Zed 'open -a Zed'
ZED="${FRONT_PID}"
bring_front Zotero 'open -a Zotero'
ZOTERO="${FRONT_PID}"
bring_front Obsidian 'open -a Obsidian'
OBSIDIAN="${FRONT_PID}"
bring_front TextEdit 'open -a TextEdit $HOME/menus/front.txt'
TEXTEDIT="${FRONT_PID}"
# pid_of <app>: the process identifier kept for the app. The script runs under
# /bin/bash 3.2 on the host, which has no associative arrays.
pid_of() {
    case "$1" in
    Safari) echo "${SAFARI}" ;;
    Finder) echo "${FINDER}" ;;
    Zed) echo "${ZED}" ;;
    Zotero) echo "${ZOTERO}" ;;
    Obsidian) echo "${OBSIDIAN}" ;;
    TextEdit) echo "${TEXTEDIT}" ;;
    *) fail "no process identifier for $1" ;;
    esac
}
sleep 3
guest_text 'sw_vers -productVersion; for a in /Applications/Safari.app /Applications/TextEdit.app /System/Applications/TextEdit.app /Applications/Zed.app /Applications/Zotero.app /Applications/Obsidian.app; do [ -d "$a" ] && echo "$a $(defaults read "$a/Contents/Info" CFBundleShortVersionString)"; done; true'
no_dialog start

step "Read each menu bar in the background, with TextEdit in front"
for app in Safari Finder Zed Zotero Obsidian; do
    step "Read ${app} in the background (first read)"
    read_app "${app}-background-1" "$(pid_of "${app}")"
    describe_read
done
step "Read TextEdit in the background, with Finder in front (first read)"
bring_front Finder 'open $HOME/menus'
read_app "TextEdit-background-1" "${TEXTEDIT}"
describe_read
bring_front TextEdit 'open -a TextEdit $HOME/menus/front.txt'

step "Read each menu bar in the background again"
for app in Safari Finder Zed Zotero Obsidian; do
    step "Read ${app} in the background (second read)"
    read_app "${app}-background-2" "$(pid_of "${app}")"
done
bring_front Finder 'open $HOME/menus'
step "Read TextEdit in the background (second read)"
read_app "TextEdit-background-2" "${TEXTEDIT}"

step "Read each menu bar with its app in front"
for app in Safari Finder Zed Zotero Obsidian TextEdit; do
    case "${app}" in
    Finder) bring_front Finder 'open $HOME/menus' ;;
    TextEdit) bring_front TextEdit 'open -a TextEdit $HOME/menus/front.txt' ;;
    *) bring_front "${app}" "open -a ${app}" ;;
    esac
    step "Read ${app} in front"
    read_app "${app}-front" "$(pid_of "${app}")"
done
TEXTEDIT_FILE_FRAME="$(jq -r '.topLevel[] | select(.title == "File") | .frame | "\(.[0] + .[2] / 2 | floor) \(.[1] + .[3] / 2 | floor)"' <<<"${READ}")"
no_dialog "after the reads"

step "Control: the witness sees a menu that a click opens"
# TextEdit is in front. A click on its File menu opens the menu, as a user
# does, and the witness must see it. This proves that a quiet read is evidence.
watch_begin control-menu "${TEXTEDIT}"
# shellcheck disable=SC2086  # two coordinates
testanyware input click ${TEXTEDIT_FILE_FRAME} >/dev/null
sleep 2
testanyware screen capture -o "${EVIDENCE}/control-menu.png" >/dev/null 2>&1 || true
testanyware input key escape >/dev/null
sleep 1
watch_end control-menu
jq -e '.stoppedBy == "stop" and (.newMenuWindows | length) > 0 and any(.notifications[]; .name == "AXMenuOpened")' >/dev/null <<<"${WITNESSED}" ||
    fail "the witness did not see the menu that the click opened"

step "Control: the witness sees a change of the front app"
watch_begin control-front "${SAFARI}"
bring_front Safari 'open -a Safari'
sleep 1
watch_end control-front
jq -e '.stoppedBy == "stop" and (.fronts | length) > 1' >/dev/null <<<"${WITNESSED}" || fail "the witness did not see Safari come to the front"
bring_front TextEdit 'open -a TextEdit $HOME/menus/front.txt'

step "Press Finder: File > New Finder Window, with TextEdit in front"
before="$(standard_windows "${FINDER}")"
press_app finder-new-window "${FINDER}" 'File>New Finder Window'
sleep 1
after="$(standard_windows "${FINDER}")"
echo "Finder standard windows: ${before} -> ${after}; front app afterwards: $(front_name)"
if [ "${after}" -gt "${before}" ]; then background_result finder-new-window acted; else background_result finder-new-window none; fi
bring_front TextEdit 'open -a TextEdit $HOME/menus/front.txt'

step "Try Finder: View > Show Path Bar, with TextEdit in front"
before="$(path_bar)"
press_app finder-path-bar-behind "${FINDER}" 'View>Show Path Bar'
after="$(path_bar)"
echo "ShowPathbar: ${before} -> ${after}"
if jq -e '.refused == "the item is not enabled"' >/dev/null <<<"${PRESS}"; then
    echo "DISABLED IN THE BACKGROUND: Finder View > Show Path Bar"
    DISABLED_BEHIND+=("finder-path-bar")
fi

step "Press Finder: View > Show Path Bar, with Finder in front"
bring_front Finder 'open $HOME/menus'
before="$(path_bar)"
press_app finder-path-bar-front "${FINDER}" 'View>Show Path Bar'
sleep 1
after="$(path_bar)"
echo "ShowPathbar: ${before} -> ${after}; front app afterwards: $(front_name)"
if [ "${after}" = 1 ] && [ "${before}" != 1 ]; then echo "FRONT PRESS ACTED: finder-path-bar-front"; else echo "FRONT PRESS DID NOT ACT: finder-path-bar-front"; fi
bring_front TextEdit 'open -a TextEdit $HOME/menus/front.txt'

step "Press Safari: File > New Tab, with TextEdit in front"
before="$(safari_tabs)"
press_app safari-new-tab "${SAFARI}" 'File>New Tab'
sleep 1
after="$(safari_tabs)"
echo "Safari tab elements: ${before} -> ${after}; front app afterwards: $(front_name)"
if [ "${after}" -gt "${before}" ]; then background_result safari-new-tab acted; else background_result safari-new-tab none; fi

step "Press TextEdit: File > New, with Safari in front"
bring_front Safari 'open -a Safari'
before="$(standard_windows "${TEXTEDIT}")"
press_app textedit-new "${TEXTEDIT}" 'File>New'
sleep 1
after="$(standard_windows "${TEXTEDIT}")"
echo "TextEdit standard windows: ${before} -> ${after}; front app afterwards: $(front_name)"
if [ "${after}" -gt "${before}" ]; then background_result textedit-new acted; else background_result textedit-new none; fi
no_dialog "after the background presses"

step "Start the holding probe"
guest "mkdir ${RUNS}/serve.started 2>/dev/null || exit 0; nohup \$HOME/AppMenuProbe serve ${SERVE} >/dev/null 2>&1 &" || true
for _ in $(seq 1 20); do
    guest "[ -e ${SERVE}/ready.json ]" >/dev/null 2>&1 && break
    sleep 1
done
guest_json "cat ${SERVE}/ready.json" | jq -c '{trusted}'

step "Open Recent in TextEdit: hold the entries, then replace them"
bring_front TextEdit 'open -a TextEdit $HOME/menus/alpha.txt'
bring_front TextEdit 'open -a TextEdit $HOME/menus/beta.txt'
sleep 2
answer="$(serve recent-hold "hold\trecent\t${TEXTEDIT}\tFile>Open Recent")"
held_rows <<<"${answer}"
bring_front TextEdit 'open -a TextEdit $HOME/menus/gamma.txt'
sleep 3
answer="$(serve recent-check-1 'check\trecent')"
echo "fresh entries: $(jq -c '.fresh' <<<"${answer}")"
held_rows <<<"${answer}"
step "Read TextEdit's menu bar after the replacement"
read_app "TextEdit-after-recent" "${TEXTEDIT}"
jq -r '.menuBar[] | select(.AXTitle == "File") | .submenu[] | select(.AXTitle == "Open Recent") | [.submenu[]? | .AXTitle]' \
    "${EVIDENCE}/TextEdit-after-recent.tree.json" 2>/dev/null || echo "(no tree to read)"
answer="$(serve recent-check-2 'check\trecent')"
echo "fresh entries after the read: $(jq -c '.fresh' <<<"${answer}")"
held_rows <<<"${answer}"

step "Two Safari windows of one title in the Window menu"
press_app safari-new-window "${SAFARI}" 'File>New Window'
sleep 2
bring_front Safari 'open -a Safari'
answer="$(serve window-hold "hold\twindows\t${SAFARI}\tWindow")"
held_rows <<<"${answer}"
echo "same title: $(jq -c '.sameTitle' <<<"${answer}")"
pair="$(jq -r '.sameTitle[0].indices // [] | join(" ")' <<<"${answer}")"
if [ -n "${pair}" ]; then
    read -r FIRST SECOND <<<"${pair}"
    answer="$(serve window-check 'check\twindows')"
    held_rows <<<"${answer}"
    focused_window() { guest_json '$HOME/WindowIdentityProbe focused' | jq -c '{app: .application.name, window: .window.privateWindowId, title: .window.title}'; }
    echo "focused window before: $(focused_window)"
    serve window-press-second "press\twindows\t${SECOND}" | jq -c '{refused, pressAXError, title: .item.AXTitle}'
    sleep 2
    echo "focused window after the press on entry ${SECOND}: $(focused_window)"
    serve window-press-first "press\twindows\t${FIRST}" | jq -c '{refused, pressAXError, title: .item.AXTitle}'
    sleep 2
    echo "focused window after the press on entry ${FIRST}: $(focused_window)"
else
    echo "OBSERVED: the Window menu holds no two items of one title"
fi
guest "printf 'stop' > ${SERVE}/stop.tmp && mv ${SERVE}/stop.tmp ${SERVE}/stop.cmd" || true

step "Press About This Mac in the Apple menu, through Safari in the background"
bring_front TextEdit 'open -a TextEdit $HOME/menus/front.txt'
before="$(layer0_windows)"
[ -n "${before}" ] || fail "the window witness listed no window before the press"
press_app about-this-mac "${SAFARI}" '#0>About This Mac'
sleep 2
after="$(layer0_windows)"
new_windows="$(comm -13 <(echo "${before}") <(echo "${after}"))"
testanyware screen capture -o "${EVIDENCE}/about-this-mac.png" >/dev/null 2>&1 || true
echo "new windows at layer 0: ${new_windows:-none}; front app afterwards: $(front_name)"
while read -r number pid; do
    [ -n "${pid:-}" ] || continue
    echo "window ${number}: pid ${pid}, $(guest_text "ps -p ${pid} -o comm= | tail -1" | tail -1)"
done <<<"${new_windows}"
echo "\"macOS\" on screen: $(screen_count macOS)"
# The run closes nothing here. The window can belong to a system process, and
# the VM stops at the end of the run.
no_dialog "at the end"

step "Enabled items in the background and in front"
# The count of enabled items under each top-level menu, from the trees of the
# first background read and of the read in front. The first count of each
# menu is its own bar item.
for app in Safari Finder Zed Zotero Obsidian TextEdit; do
    for read in background-1 front; do
        tree="${EVIDENCE}/${app}-${read}.tree.json"
        [ -e "${tree}" ] || tree="${EVIDENCE}/${app}-${read}-retry.tree.json"
        echo "${app} ${read}: $(jq -r '[.menuBar[] | "\(.AXTitle) \([.. | objects | select(.AXEnabled == true)] | length)"] | join(", ")' "${tree}" 2>/dev/null || echo "no tree")"
    done
done

step "Result"
status=0
if [ "${#NOT_PASSIVE[@]}" -gt 0 ]; then
    echo "RESULT: a read opened a menu or changed the front app: ${NOT_PASSIVE[*]}"
    status=6
fi
if [ "${#DISABLED_BEHIND[@]}" -gt 0 ]; then
    echo "RESULT: an item that acts in front was disabled in the background: ${DISABLED_BEHIND[*]}. Stop and ask Antony."
    status=7
fi
if [ "${#BACKGROUND_FAILED[@]}" -gt 0 ]; then
    echo "RESULT: a press did not act in the background: ${BACKGROUND_FAILED[*]}. Stop and ask Antony."
    status=5
fi
if [ "${#UNKNOWN_TOP[@]}" -gt 0 ]; then
    echo "RESULT: a top-level menu listed no items: ${UNKNOWN_TOP[*]}. Stop and ask Antony whether opening comes into 0.8.0."
    status=3
fi
[ "${status}" != 0 ] || echo "RESULT: every read was passive, every background press acted, and every top-level menu listed its items"
exit "${status}"

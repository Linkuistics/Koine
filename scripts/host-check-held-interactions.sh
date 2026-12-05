#!/bin/bash
# The scheduled host test of held interactions (held-interactions-host-k11), on
# Antony's Mac, at a time that he sets and with the procedure and actions that
# he approved. A VM cannot run Dia past its account. So the signed Koine 0.9.0
# candidate (.build/app/Koine.app, task app) walks Dia's list of recent tabs
# twice on the session route: once with Confirm and once with Cancel. The
# procedure and its recorded evidence: docs/verification/held-interactions-host.md
#
# The test runs in phases, because Antony acts between them:
#
#   record    the start state: the installed Koine, the candidate, the front app, Dia,
#             the consent of the terminal and both keyboard states. It changes nothing
#   backup    with the installed Koine quit, a manifest and a copy of its data directory
#   launch    the candidate, from its build path, on the same data directory
#   enrol     a grant request for input:read and input:control (Antony approves it in the window)
#   poll      the state of the request
#   walk <confirm|cancel>
#             Dia to the front, target capture, Start on the session route, Step forwards,
#             then Step back and Confirm, or Cancel. The hold witness watches the walk,
#             and the tab witness reads whether the front tab of Dia changed
#   front     the app that was in front at the start, to the front again
#   restore   with the candidate quit, the data directory exactly as the backup found it, and the
#             installed Koine again if it ran at the start
#
# Each phase refuses unless KOINE_HOST_CHECK=approved, so nothing runs by accident.
# Nothing here asks for a permission. The installed Koine's Accessibility consent
# covers the candidate, which has the same identifier and Team ID. The witnesses
# run from the terminal, which holds its own consent. Each walk reads that consent
# again first, without a dialog. Only the candidate posts events. The witnesses
# post nothing, and the tab witness never logs a title.
#
# If a walk stops with the hold open, the exit trap asks Koine to cancel it. If
# a keyboard state still holds Control after that, the trap prints the recovery
# that the disclosure states: press Escape in Dia, then press and release Control.
set -euo pipefail

cd "$(dirname "$0")/.."
[ "${KOINE_HOST_CHECK:-}" = approved ] || {
    echo "Error: the host test runs only at the time Antony set, with KOINE_HOST_CHECK=approved." >&2
    exit 2
}
CANDIDATE="$(pwd)/.build/app/Koine.app"
INSTALLED=/Applications/Koine.app
DATA="${HOME}/Library/Application Support/Koine"
BACKUP="${HOME}/Library/Application Support/Koine.host-check-backup"
EVIDENCE="$(pwd)/.build/host-check-held"
SECRET="${EVIDENCE}/secret"
OPERATIONS="$(pwd)/docs/design/input-operations.graphql"
WITNESS="$(pwd)/.build/hold-probe/HoldWitness"
PROBE="$(pwd)/.build/hold-probe/KeystrokeProbe"
DIA_BUNDLE=company.thebrowser.dia
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
mkdir -p "${EVIDENCE}/runs"
chmod 700 "${EVIDENCE}"
exec > >(tee -a "${EVIDENCE}/host-check.log") 2>&1

say() { printf '\n== %s %s\n' "$(date '+%H:%M:%S')" "$*"; }
fail() {
    echo "FAILED: $*"
    exit 1
}
for tool in "${WITNESS}" "${PROBE}"; do
    [ -x "${tool}" ] || fail "${tool} is missing. Build it with Fixtures/*/build.sh .build/hold-probe"
done
front_bundle() { "${WITNESS}" state | jq -r '.front.bundle'; }
koine_pids() { pgrep -f "$1/Contents/MacOS/Koine" || true; }
dia_pid() { pgrep -x Dia | head -1 || true; }
# manifest: one line per file of the data directory, with its SHA-256, in a stable order.
manifest() { (cd "$1" && find . -type f ! -name instance.lock -print0 | sort -z | xargs -0 shasum -a 256); }
client() { python3 scripts/vm-verify-app-input-client.py "${SECRET}" "${OPERATIONS}" "$@"; }
# consent: the Accessibility consent and the posting access of the terminal, read
# without a dialog. The keystroke probe reads them, and it posts nothing.
consent() {
    "${PROBE}" keystate | jq -c '{trusted, postAccess, session: .session.control, hid: .hid.control}'
    "${PROBE}" keystate | jq -e '.trusted and .postAccess' >/dev/null ||
        fail "the terminal lacks Accessibility consent or posting access. Stop and ask Antony."
}
# clear: fails unless neither keyboard state holds Control.
clear_states() {
    local state
    state="$("${WITNESS}" state)"
    echo "keyboard states $1: $(jq -c '{session: .session.control, hid: .hid.control}' <<<"${state}")"
    jq -e '(.session.control or .hid.control) | not' >/dev/null <<<"${state}" ||
        fail "a keyboard state holds Control $1"
}

HOLD=''
# On an early exit with the hold open, Koine cancels it. The recovery follows if Control stays down.
cleanup() {
    [ -n "${HOLD}" ] || return 0
    echo "The walk stopped with the hold open. Asking Koine to cancel it."
    client cancel "${HOLD}" || true
    sleep 1
    if "${WITNESS}" state | jq -e '.session.control or .hid.control' >/dev/null; then
        echo "A keyboard state still holds Control. Recovery: press Escape in Dia, then press and release Control."
    fi
}
trap cleanup EXIT

# call <label> <client arguments...>: one hold call. Prints the answer, and keeps it in ANSWER.
call() {
    local label="$1"
    shift
    ANSWER="$(client "$@")"
    echo "${label} $(date '+%H:%M:%S'): $(jq -c '.response' <<<"${ANSWER}")"
    jq -e '(.response.errors // []) | length == 0' >/dev/null <<<"${ANSWER}" || fail "${label} answered with an error"
}
# now: the time in seconds with a fraction, as the hold witness writes it.
now() { python3 -c 'import time; print(time.time())'; }
outcome() { jq -r '.response.data | to_entries[0].value.outcome' <<<"${ANSWER}"; }
ending() { jq -r '.response.data | to_entries[0].value.end | "\(.reason) \(.cleanup)"' <<<"${ANSWER}"; }

case "${1:-}" in
record)
    say "The start state"
    echo "installed Koine: $(defaults read "${INSTALLED}/Contents/Info.plist" CFBundleShortVersionString), $(codesign -dvvv "${INSTALLED}" 2>&1 | grep '^CDHash=')"
    if [ -n "$(koine_pids "${INSTALLED}")" ]; then echo yes; else echo no; fi >"${EVIDENCE}/installed-running-at-start"
    echo "installed Koine running: $(cat "${EVIDENCE}/installed-running-at-start") $(koine_pids "${INSTALLED}" | tr '\n' ' ')"
    echo "candidate: $(defaults read "${CANDIDATE}/Contents/Info.plist" CFBundleShortVersionString), $(codesign -dvvv "${CANDIDATE}" 2>&1 | grep '^CDHash=')"
    front_bundle >"${EVIDENCE}/front-at-start"
    echo "front app: $(cat "${EVIDENCE}/front-at-start")"
    echo "Dia: pid $(dia_pid), $(defaults read /Applications/Dia.app/Contents/Info.plist CFBundleShortVersionString 2>/dev/null || echo 'version unknown')"
    echo "macOS: $(sw_vers -productVersion) ($(sw_vers -buildVersion))"
    consent
    clear_states "at the start"
    echo "Antony quits the installed Koine from its menu, if it runs."
    ;;
backup)
    say "Copy the data directory of the installed Koine"
    [ -z "$(koine_pids "${INSTALLED}")" ] || fail "the installed Koine still runs. Quit it from its menu first."
    [ ! -e "${BACKUP}" ] || fail "${BACKUP} already exists. Look at it before anything replaces it."
    manifest "${DATA}" >"${EVIDENCE}/data-at-start.sha256"
    echo "data directory: $(wc -l <"${EVIDENCE}/data-at-start.sha256" | tr -d ' ') files, manifest $(shasum -a 256 "${EVIDENCE}/data-at-start.sha256" | cut -c1-12)"
    /usr/bin/ditto "${DATA}" "${BACKUP}"
    manifest "${BACKUP}" | diff - "${EVIDENCE}/data-at-start.sha256" || fail "the copy differs from the data directory"
    echo "copy: ${BACKUP}, identical to the record"
    ;;
launch)
    say "Launch the candidate from its build path"
    [ -d "${BACKUP}" ] || fail "no copy of the data directory. Run backup first."
    [ -z "$(koine_pids "${INSTALLED}")" ] || fail "the installed Koine runs"
    open "${CANDIDATE}"
    for _ in $(seq 1 20); do
        [ -n "$(koine_pids "${CANDIDATE}")" ] && [ "${DATA}/endpoint.json" -nt "${BACKUP}" ] && break
        sleep 1
    done
    [ -n "$(koine_pids "${CANDIDATE}")" ] || fail "the candidate did not start"
    echo "candidate running: pid $(koine_pids "${CANDIDATE}" | tr '\n' ' '); endpoint written $(stat -f '%Sm' "${DATA}/endpoint.json")"
    ;;
enrol)
    say "Request a grant for input:read and input:control"
    rm -f "${SECRET}" "${SECRET}".approve-*
    python3 scripts/vm-verify-enrollment-client.py "${SECRET}" enrol k11-host-check input:read input:control
    echo "Antony approves the request named k11-host-check in the candidate's Settings window."
    ;;
poll)
    python3 scripts/vm-verify-enrollment-client.py "${SECRET}" poll
    ;;
walk)
    case "${2:-}" in
    confirm | cancel) ;;
    *) fail "walk takes confirm or cancel" ;;
    esac
    say "Walk with ${2}, on the session route"
    [ -n "$(koine_pids "${CANDIDATE}")" ] || fail "the candidate does not run"
    [ ! -e "${EVIDENCE}/walked-${2}" ] || fail "the walk with ${2} already ran once"
    consent
    clear_states "before the walk"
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
    echo "start tab: $("${WITNESS}" tab "${DIA}" "${EVIDENCE}/tab" record | jq -c '{window, titlePresent, tabs, selectedIndex}')"
    call capture front
    jq -e --arg b "${DIA_BUNDLE}" '.response.data.inputFrontTarget.bundleIdentifier == $b and .response.data.inputFrontTarget.protection == "ADDRESSABLE"' >/dev/null <<<"${ANSWER}" ||
        fail "target capture did not name Dia"
    TARGET="$(jq -r '.response.data.inputFrontTarget.ref' <<<"${ANSWER}")"
    # The hold witness watches from before Start to after the end.
    RUN="${EVIDENCE}/runs/$(date +%H%M%S)-${2}"
    "${WITNESS}" watch "${RUN}" 60 >/dev/null 2>&1 &
    for _ in $(seq 1 100); do
        [ -e "${RUN}/ready.json" ] && break
        sleep 0.1
    done
    [ -e "${RUN}/ready.json" ] || fail "the hold witness did not start"
    touch "${EVIDENCE}/walked-${2}"
    FIRST="$(now)"
    call start start "${TARGET}" session
    [ "$(outcome)" = STARTED ] || fail "Start reported $(outcome)"
    HOLD="$(jq -r '.response.data.inputStartHold.hold' <<<"${ANSWER}")"
    sleep 3
    call step-forwards step "${HOLD}" next
    [ "$(outcome)" = STEPPED ] || fail "Step reported $(outcome)"
    sleep 3
    if [ "${2}" = confirm ]; then
        call step-back step "${HOLD}" previous
        [ "$(outcome)" = STEPPED ] || fail "Step reported $(outcome)"
        sleep 3
        call confirm confirm "${HOLD}"
        [ "$(outcome) $(ending)" = "CONFIRMED CONFIRMED SENT" ] || fail "Confirm reported $(outcome) $(ending)"
    else
        call cancel cancel "${HOLD}"
        [ "$(outcome) $(ending)" = "CANCELLED CANCELLED SENT" ] || fail "Cancel reported $(outcome) $(ending)"
    fi
    HOLD=''
    LAST="$(now)"
    sleep 0.5
    touch "${RUN}/stop"
    for _ in $(seq 1 50); do
        [ -e "${RUN}/witness.json" ] && break
        sleep 0.1
    done
    [ -e "${RUN}/witness.json" ] || fail "the hold witness wrote no answer"
    echo "witness: $(jq -c '{samples, sessionControl, hidControl, fronts: [.fronts[].bundle]}' "${RUN}/witness.json")"
    jq -e --argjson first "${FIRST}" --argjson last "${LAST}" '.endedBy == "stop" and .began < $first and .ended > $last' "${RUN}/witness.json" >/dev/null ||
        fail "the watch did not span the walk"
    # Each session hold is the positive control of the witness: it must see Control down.
    jq -e '.sessionControl' "${RUN}/witness.json" >/dev/null || fail "the session state never held Control during the hold"
    jq -e --arg dia "${DIA_BUNDLE}" '[.fronts[].bundle] | unique == [$dia]' "${RUN}/witness.json" >/dev/null ||
        fail "Dia left the front during the walk"
    clear_states "after the walk"
    sleep 1
    ANSWER="$("${WITNESS}" tab "${DIA}" "${EVIDENCE}/tab" compare)"
    echo "front tab: $(jq -c '{titlePresent, tabs, selectedIndex, changed}' <<<"${ANSWER}")"
    if [ "${2}" = confirm ]; then
        jq -e '.changed' >/dev/null <<<"${ANSWER}" || fail "Confirm left the front tab of Dia unchanged"
    else
        jq -e '.changed | not' >/dev/null <<<"${ANSWER}" || fail "Cancel changed the front tab of Dia"
    fi
    echo "Antony reports what Dia showed: did the list open, did the highlight move, and how did the list close?"
    ;;
front)
    say "The app that was in front at the start, to the front again"
    open -b "$(cat "${EVIDENCE}/front-at-start")"
    sleep 1
    echo "front app: $(front_bundle)"
    ;;
restore)
    say "Restore the data directory and the installed Koine"
    [ -z "$(koine_pids "${CANDIDATE}")" ] || fail "the candidate still runs. Quit it from its menu first."
    [ -d "${BACKUP}" ] || fail "no copy of the data directory"
    manifest "${BACKUP}" | diff - "${EVIDENCE}/data-at-start.sha256" || fail "the copy no longer matches the record"
    echo "what the candidate changed:"
    manifest "${DATA}" | diff "${EVIDENCE}/data-at-start.sha256" - || true
    rsync -a --delete "${BACKUP}/" "${DATA}/"
    manifest "${DATA}" | diff - "${EVIDENCE}/data-at-start.sha256" || fail "the restored data directory differs from the record"
    # Koine makes its provider staging read-only, so the copy is made writable before it goes.
    chmod -R u+w "${BACKUP}"
    rm -rf "${BACKUP}"
    "${LSREGISTER}" -u "${CANDIDATE}"
    "${LSREGISTER}" -f "${INSTALLED}"
    if [ "$(cat "${EVIDENCE}/installed-running-at-start")" = yes ]; then
        open "${INSTALLED}"
        sleep 3
    fi
    echo "installed Koine running: pids $(koine_pids "${INSTALLED}" | tr '\n' ' ')"
    echo "installed Koine: $(defaults read "${INSTALLED}/Contents/Info.plist" CFBundleShortVersionString), $(codesign -dvvv "${INSTALLED}" 2>&1 | grep '^CDHash=')"
    clear_states "after the restore"
    echo "data directory: identical to the record; the copy is removed; the candidate is unregistered from Launch Services"
    ;;
*)
    sed -n '2,34p' "$0" | sed 's/^# \{0,1\}//'
    exit 2
    ;;
esac

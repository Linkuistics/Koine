#!/bin/bash
# The check and its controls, for one conformance profile
# (docs/design/profiles/). Sourced by scripts/conformance.sh (the two profiles
# served by headless hosts) and scripts/vm-verify-conformance.sh (the profile
# served by the signed application); never run by itself.
#
# A profile is held to two claims a green run needs both of:
#   * the design SDL: the canonically printed file has the digest Koine served, which
#     covers declared order and needs nothing from introspection, and the difference
#     report against the introspected schema is empty;
#   * the candidates: the exact providers the host runs, pinned apart from the SDL,
#     because an identical schema and digest cannot say which binary ran.
# Neither alone would do; Tools/Conformance/main.swift says why.
#
# A difference report that finds nothing reads the same whether the schemas agree
# or the comparison never reached them. So every check is preceded by controls:
# mutated copies of the design file and mutated pins, each watched to turn the check
# red for the reason it names, before a clean run is believed.

step() { printf '\n== %s\n' "$*"; }
fail() { echo "FAILED: $*" >&2; exit 1; }

# conformance_design <profile.json>: the profile's design SDL as an absolute path (it
# is named relative to the profile file).
conformance_design() {
    python3 -c 'import json, os, sys
print(os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(sys.argv[1])), json.load(open(sys.argv[1]))["design"])))' "$1"
}

# conformance_controls <profile.json> <capture dir>
#   <capture dir> holds introspection.json, providers.json and digest (the
#   Koine.schemaDigest read in the same session as the introspection).
# Needs CHECK (the KoineConformance binary) in the environment.
conformance_controls() {
    local profile="$1" dir="$2"
    local capture="${dir}/introspection.json" providers="${dir}/providers.json"
    local digest design
    digest="$(cat "${dir}/digest")"
    design="$(conformance_design "${profile}")"
    [ -f "${design}" ] || fail "the profile's design SDL ${design} does not exist"
    local work="${dir}/controls"
    mkdir -p "${work}"

    step "The positive control: a mutated contract must turn this check red ($(jq -r .name "${profile}"))"
    # How many differences the unmutated contract has, so that a control's count is
    # the mutation's own rather than the baseline's. It is read, not asserted: the
    # contract's own verdict is the last step, and the controls have to run first.
    # `|| true` because a non-conformant contract is exactly the case this reads,
    # and under `set -o pipefail` its exit status would end the run here.
    local baseline
    baseline="$({ "${CHECK}" --introspection "${capture}" --design "${design}" 2>/dev/null || true; } |
        sed -n 's/^\([0-9][0-9]*\) difference(s) between.*/\1/p')"
    baseline="${baseline:-0}"
    echo "  (the unmutated contract reports ${baseline} difference(s); each control is judged against that)"

    # control <what> <python expression over the design text `s`, returning the mutated text>
    control() {
        local what="$1" file="${work}/control.graphql"
        python3 - "${design}" "${file}" "$2" <<'PY'
import sys
s = open(sys.argv[1]).read()
mutated = eval(sys.argv[3])
if mutated == s:
    raise SystemExit("the control changes nothing in %s" % sys.argv[1])
open(sys.argv[2], "w").write(mutated)
PY
        if "${CHECK}" --introspection "${capture}" --design "${file}" \
            ${digest:+--served-digest "${digest}"} >"${work}/control.log" 2>&1; then
            sed 's/^/  /' "${work}/control.log"
            fail "the check passed a contract with ${what}; it cannot be trusted when it passes"
        fi
        # Which half caught it, said plainly: the transposed case is caught by the
        # digest alone, because declared order is what the introspected text cannot
        # carry, and a control that did not say so would look like a weaker result.
        local caught="" count
        count="$(sed -n 's/^\([0-9][0-9]*\) difference(s) between.*/\1/p' "${work}/control.log")"
        count="${count:-0}"
        [ "${count}" -le "${baseline}" ] || caught="the report (${count} against ${baseline})"
        if grep -q 'they differ' "${work}/control.log"; then
            caught="${caught:+${caught} and }the digest"
        fi
        # A control that goes red because the mutated file no longer parses has
        # proved nothing about the comparison, so the reason is asserted, not printed.
        [ -n "${caught}" ] || {
            sed 's/^/  /' "${work}/control.log"
            fail "${what} made the check fail without reaching a comparison"
        }
        echo "  ${what}: red, caught by ${caught}"
    }
    control "a description removed" \
        "s.replace('\"Equality token for the served schema; compare, do not interpret.\"\n  schemaDigest', 'schemaDigest', 1)"
    control "a nullability marker removed" "s.replace('contractVersion: String!', 'contractVersion: String', 1)"
    control "an argument default introduced" \
        "s.replace('koineRevokeGrant(grantId: ID!)', 'koineRevokeGrant(grantId: ID! = \"x\")', 1)"
    control "two root fields transposed" \
        "s.replace('  \"Authenticated caller metadata. No provider capability required.\"\n  koine: Koine!\n  \"Proof of the submitted secret, or its resulting active grant; own request only.\"\n  koineGrantRequest: KoineGrantRequest', '  \"Proof of the submitted secret, or its resulting active grant; own request only.\"\n  koineGrantRequest: KoineGrantRequest\n  \"Authenticated caller metadata. No provider capability required.\"\n  koine: Koine!', 1)"
    if jq -e '.providers[] | select(.provider == "desktop" and (.schemaVersion == "1.0.1" or .schemaVersion == "1.0.2"))' "${profile}" >/dev/null; then
        # The first cut of window layout is three query roots, frame setting, display focus and the types
        # that they reach. Desktop 1.0.2 keeps them. The check holds each of them on its own.
        control "the window list root removed" \
            "__import__('re').sub(r'  \"desktop:read\\. Lists the windows[^\n]*\"\n  desktopWindows[^\n]*\n', '', s, count=1)"
        control "the point query root removed" \
            "__import__('re').sub(r'  \"desktop:read\\. Says whether this window is on top[^\n]*\"\n  desktopWindowOnTop[^\n]*\n', '', s, count=1)"
        control "an on-top value removed" "s.replace('ON_TOP NOT_ON_TOP UNKNOWN', 'ON_TOP NOT_ON_TOP', 1)"
        control "the frame setting root removed" \
            "__import__('re').sub(r'  \"desktop:control\\. Moves and resizes[^\n]*\"\n  desktopSetWindowFrame[^\n]*\n', '', s, count=1)"
        control "the display focus root removed" \
            "__import__('re').sub(r'  \"desktop:control\\. Focuses this display[^\n]*\"\n  desktopFocusDisplay[^\n]*\n', '', s, count=1)"
        control "a display focus outcome removed" \
            "s.replace('FRONT_WINDOW_UNKNOWN POINTER_BUTTON_HELD }', 'FRONT_WINDOW_UNKNOWN }', 1)"
        control "the window frame made non-null" "s.replace('  frame: DesktopRect\n', '  frame: DesktopRect!\n', 1)"
        control "a display field's description changed" \
            "s.replace('Koine never invents a visible frame.', 'Koine may invent a visible frame.', 1)"
        control "a visibility value removed" "s.replace('ON_SCREEN OFF_SCREEN UNKNOWN', 'ON_SCREEN OFF_SCREEN', 1)"
    fi
    if jq -e '.providers[] | select(.provider == "desktop" and .schemaVersion == "1.0.2")' "${profile}" >/dev/null; then
        # Pointer and media adds the position read, the nudge, the media keys and the types that they reach. The
        # check holds each of them on its own.
        control "the pointer position root removed" \
            "__import__('re').sub(r'  \"desktop:read\\. Where the pointer is now[^\n]*\"\n  desktopPointer[^\n]*\n', '', s, count=1)"
        control "the pointer nudge root removed" \
            "__import__('re').sub(r'  \"desktop:control\\. Nudges the pointer[^\n]*\"\n  desktopNudgePointer[^\n]*\n', '', s, count=1)"
        control "the pointer location made nullable" "s.replace('  location: DesktopPoint!\n', '  location: DesktopPoint\n', 1)"
        control "a nudge outcome removed" "s.replace('{ NUDGED POINTER_BUTTON_HELD }', '{ NUDGED }', 1)"
        control "the nudge description changed" \
            "s.replace('The pointer ends where it started.', 'The pointer ends near where it started.', 1)"
        control "the media key root removed" \
            "__import__('re').sub(r'  \"desktop:control\\. Posts one media key[^\n]*\"\n  desktopPostMediaKey[^\n]*\n', '', s, count=1)"
        control "a media key removed" "s.replace('VOLUME_UP VOLUME_DOWN MUTE }', 'VOLUME_UP VOLUME_DOWN }', 1)"
        control "the media key receipt made nullable" "s.replace('  key: DesktopMediaKey!\n', '  key: DesktopMediaKey\n', 1)"
        control "the media key description changed" \
            "s.replace('No media key is a keystroke', 'A media key can be a keystroke', 1)"
    fi
    if jq -e '[.providers[].provider] | index("input")' "${profile}" >/dev/null; then
        # Input 1.0.0 adds target capture, the keystroke operation and the Space switch. The check holds
        # each root and one outcome of each receipt on its own.
        control "the front target root removed" \
            "__import__('re').sub(r'  \"input:read\\. The front app as an input target[^\n]*\"\n  inputFrontTarget[^\n]*\n', '', s, count=1)"
        control "the keystroke root removed" \
            "__import__('re').sub(r'  \"input:control\\. Sends one chord to this target[^\n]*\"\n  inputSendKeystroke[^\n]*\n', '', s, count=1)"
        control "a keystroke outcome removed" "s.replace('{ SENT PROTECTED_TARGET }', '{ SENT }', 1)"
        control "the Space switch root removed" \
            "__import__('re').sub(r'  \"input:control AND desktop:control\\. Switches to this Mission Control desktop[^\n]*\"\n  inputSwitchSpace[^\n]*\n', '', s, count=1)"
        control "a Space switch outcome removed" "s.replace('NO_SUCH_DESKTOP PROTECTED_FRONT_APP }', 'NO_SUCH_DESKTOP }', 1)"
    fi
    if jq -e '[.providers[].provider] | index("menus")' "${profile}" >/dev/null; then
        # Menus 1.0.0 adds target capture, the two reads and the two presses. The check holds the
        # front target root, one read, each press and one press outcome on its own.
        control "the menus front target root removed" \
            "__import__('re').sub(r'  \"menus:read\\. The front app as a menus target[^\n]*\"\n  menusFrontTarget[^\n]*\n', '', s, count=1)"
        control "the app menu bar root removed" \
            "__import__('re').sub(r'  \"menus:read\\. Reads the app menu bar of this target[^\n]*\"\n  menusAppMenuBar[^\n]*\n', '', s, count=1)"
        control "the press root removed" \
            "__import__('re').sub(r'  \"menus:control\\. Presses one item that a read of the app menu bar listed[^\n]*\"\n  menusPressItem[^\n]*\n', '', s, count=1)"
        control "the Apple menu press root removed" \
            "__import__('re').sub(r'  \"menus:control AND desktop:control\\. Presses one item that a read of the Apple menu listed[^\n]*\"\n  menusPressAppleMenuItem[^\n]*\n', '', s, count=1)"
        control "a press outcome removed" "s.replace('DISABLED APPLE_MENU_ITEM PROTECTED_TARGET }', 'DISABLED PROTECTED_TARGET }', 1)"
    fi
    if jq -e '[.providers[].provider] | index("workspace")' "${profile}" >/dev/null; then
        # A workspace coordinate that is missing is a difference, never silently omitted.
        control "the workspace launch root removed" \
            "__import__('re').sub(r'  \"\"\"Requires workspace:control AND desktop:control\\. Launch or request[^\n]*\"\"\"\n  workspaceLaunchApplication[^\n]*\n', '', s, count=1)"
        control "the workspace URL root removed" \
            "__import__('re').sub(r'  \"\"\"Requires workspace:control AND desktop:control\\. Accept the ASCII[^\n]*\"\"\"\n  workspaceOpenURL[^\n]*\n', '', s, count=1)"
        control "the workspace path root removed" \
            "__import__('re').sub(r'  \"\"\"Requires workspace:control AND desktop:control\\. Open one literal[^\n]*\"\"\"\n  workspaceOpenPath[^\n]*\n', '', s, count=1)"
        control "the workspace reveal root removed" \
            "__import__('re').sub(r'  \"\"\"Requires workspace:control AND desktop:control\\. Reveal one literal[^\n]*\"\"\"\n  workspaceRevealPath[^\n]*\n', '', s, count=1)"
        control "a workspace type's description changed" \
            "s.replace('Closed reason for not submitting this action.', 'Closed reason for not submitting this action!', 1)"
        # Input's mutation fields sit between desktop's and workspace's from Koine 0.7.0, and menus'
        # follow them from Koine 0.8.0. They stay where they are, and only the last desktop field and
        # the workspace launch field change places.
        control "the workspace launch field moved before desktop's" \
            "__import__('re').sub(r'(  \"desktop:control\\. [^\n]*\n  desktop[A-Za-z]+\\([^\n]*\n)((?:  \"(?:input|menus):[^\n]*\n  (?:input|menus)[A-Za-z]+\\([^\n]*\n)*)(  \"\"\"Requires workspace:control AND desktop:control\\. Launch or request[^\n]*\"\"\"\n  workspaceLaunchApplication[^\n]*\n)', r'\\3\\2\\1', s, count=1)"
        if jq -e '.providers[] | select(.provider == "workspace" and (.schemaVersion == "1.0.1" or .schemaVersion == "1.0.2"))' "${profile}" >/dev/null; then
            # The action-only repair is the three appended descriptions and nothing else, so the
            # contract is held to each of them separately: a served schema that kept the retained
            # 1.0.0 text for one action must be red, naming that action's description.
            local index
            for index in 0 1 2; do
                control "the retained 1.0.0 description restored for action ${index} of the repair" \
                    "(lambda pairs: s.replace(pairs[${index}][1], pairs[${index}][0]))([(a, b) for a, b in zip(open('docs/design/workspace-schema.graphql').read().split('\n\n', 1)[1].split('\n'), open('docs/design/workspace-action-repair-schema.graphql').read().split('\n\n', 1)[1].split('\n')) if a != b])"
            done
            control "all three retained 1.0.0 descriptions restored (the repair undone)" \
                "__import__('functools').reduce(lambda t, p: t.replace(p[1], p[0]), [(a, b) for a, b in zip(open('docs/design/workspace-schema.graphql').read().split('\n\n', 1)[1].split('\n'), open('docs/design/workspace-action-repair-schema.graphql').read().split('\n\n', 1)[1].split('\n')) if a != b], s)"
        fi
        if jq -e '.providers[] | select(.provider == "workspace" and .schemaVersion == "1.0.2")' "${profile}" >/dev/null; then
            # The first cut of discovery is one query root and the types it reaches; each is held on its own.
            control "the special-locations root removed" \
                "__import__('re').sub(r'  \"Value-only Foundation lookup[^\n]*\"\n  workspaceSpecialLocations[^\n]*\n', '', s, count=1)"
            control "the special-locations root's description changed" \
                "s.replace('Never lists or inspects contents.', 'Lists contents.', 1)"
            control "a special-location type's description changed" \
                "s.replace('UID of Koine', 'UID of the client', 1)"
            control "a special-location field made nullable" \
                "s.replace('location: String!', 'location: String', 1)"
            control "a discovery source value removed" \
                "s.replace('FOUNDATION_LOCATIONS INDEXED_APPS', 'INDEXED_APPS', 1)"
        fi
    fi
    rm -f "${work}/control.graphql" "${work}/control.log"

    step "The positive control for the candidates: a mutated profile must turn the pin red"
    # The schema and its digest are unmoved by which binary ran, so the pin is its own
    # claim and gets its own controls: a wrong release, a required provider that is
    # not served, and a row the profile did not expect. Each must fail for its stated
    # reason, not because the mutated file no longer parses.
    profile_control() {
        local what="$1" expression="$2" expected="$3" file="${work}/control-profile.json"
        jq --arg design "${design}" ".design = \$design | ${expression}" "${profile}" >"${file}"
        if "${CHECK}" --introspection "${capture}" --profile "${file}" --providers "${providers}" \
            >"${work}/control.log" 2>&1; then
            sed 's/^/  /' "${work}/control.log"
            fail "the check passed a profile with ${what}; it cannot be trusted when it passes"
        fi
        grep -q "${expected}" "${work}/control.log" || {
            sed 's/^/  /' "${work}/control.log"
            fail "${what} turned the check red without the profile problem it should name (${expected})"
        }
        echo "  ${what}: red, naming '${expected}'"
    }
    profile_control "a different release pinned" '.providers[0].version = "9.9.9"' 'is not served as expected'
    # Koine 0.8.0 serves menus, so the unserved provider is iterm, which every host keeps reserved-only.
    profile_control "a required provider that is not served" \
        '.providers += [{"provider": "iterm", "version": "1.0.0", "schemaVersion": "1.0.0", "state": "ACTIVE"}]' 'is missing'
    profile_control "a served row the profile does not expect" '.providers = []' 'unexpected row desktop'
    if jq -e '.providers[] | select(.provider == "desktop" and .schemaVersion == "1.0.2" and .origin == "BUNDLED")' "${profile}" >/dev/null; then
        # Desktop 1.0.1 serves a subset under the earlier numbers, so the pins say that pointer and media ran.
        profile_control "the released desktop release 1.0.1 pinned for pointer and media" \
            '.providers |= map(if .provider == "desktop" then .version = "1.0.1" else . end)' 'is not served as expected'
        profile_control "the released desktop schema 1.0.1 pinned for pointer and media" \
            '.providers |= map(if .provider == "desktop" then .schemaVersion = "1.0.1" else . end)' 'is not served as expected'
    fi
    if jq -e '.providers[] | select(.provider == "desktop" and .schemaVersion == "1.0.1" and .origin == "BUNDLED")' "${profile}" >/dev/null; then
        # Desktop 1.0.0 serves a subset under the earlier numbers, so the pins say that window layout ran.
        profile_control "the released desktop release 1.0.0 pinned for window layout" \
            '.providers |= map(if .provider == "desktop" then .version = "1.0.0" else . end)' 'is not served as expected'
        profile_control "the released desktop schema 1.0.0 pinned for window layout" \
            '.providers |= map(if .provider == "desktop" then .schemaVersion = "1.0.0" else . end)' 'is not served as expected'
    fi
    if jq -e '[.providers[].provider] | index("workspace")' "${profile}" >/dev/null; then
        profile_control "workspace left out of the pin" \
            '.providers |= map(select(.provider != "workspace"))' 'unexpected row workspace'
        profile_control "another workspace release pinned" \
            '.providers |= map(if .provider == "workspace" then .version = "9.9.9" else . end)' 'is not served as expected'
        if jq -e '.providers[] | select(.provider == "workspace" and .schemaVersion == "1.0.2")' "${profile}" >/dev/null; then
            # The repair serves the same actions under the earlier numbers, so the pins say that this cut ran.
            profile_control "the repair's workspace release 1.0.1 pinned for the first cut" \
                '.providers |= map(if .provider == "workspace" then .version = "1.0.1" else . end)' 'is not served as expected'
            profile_control "the repair's workspace schema 1.0.1 pinned for the first cut" \
                '.providers |= map(if .provider == "workspace" then .schemaVersion = "1.0.1" else . end)' 'is not served as expected'
        fi
        if jq -e '.providers[] | select(.provider == "workspace" and (.schemaVersion == "1.0.1" or .schemaVersion == "1.0.2"))' "${profile}" >/dev/null; then
            # The retained binary serves the same shapes under the earlier numbers, so these pins are
            # what say that the repaired bundle ran, and neither number can stand in for the other.
            profile_control "the retained workspace release 1.0.0 pinned for the repair" \
                '.providers |= map(if .provider == "workspace" then .version = "1.0.0" else . end)' 'is not served as expected'
            profile_control "the retained workspace schema 1.0.0 pinned for the repair" \
                '.providers |= map(if .provider == "workspace" then .schemaVersion = "1.0.0" else . end)' 'is not served as expected'
        fi
    fi
    rm -f "${work}/control-profile.json" "${work}/control.log"
    rmdir "${work}" 2>/dev/null || true
}

# conformance_verdict <profile.json> <capture dir> [--sdl-out <file>]
conformance_verdict() {
    local profile="$1" dir="$2" sdl_out="${3:-${2}/served.graphql}"
    local digest design
    digest="$(cat "${dir}/digest")"
    design="$(jq -r .design "${profile}")"
    step "The contract as it stands ($(jq -r .name "${profile}"))"
    "${CHECK}" --introspection "${dir}/introspection.json" --profile "${profile}" --providers "${dir}/providers.json" \
        ${digest:+--served-digest "${digest}"} --sdl-out "${sdl_out}" || {
        echo
        echo "The served schema is not ${design}. Classify every difference above:"
        echo "  * the served schema is wrong  -> a finding; cut a repair leaf, do not edit the SDL"
        echo "  * the contract moved during implementation -> reconcile into ${design} AND"
        echo "    docs/specs/machine.md, where the contract is described"
        exit 1
    }
    echo "Canonical served SDL written to ${sdl_out}"
}

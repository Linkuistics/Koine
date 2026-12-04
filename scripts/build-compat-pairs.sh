#!/bin/bash
# Builds the binaries of the binary compatibility pairs
# (docs/verification/binary-compatibility.md) from two independent revisions,
# each in its own copy of the source tree with its own build directory:
#
#   baseline  the RELEASED revision (v0.1.0, or KOINE_BASELINE_REVISION): framework
#             1.0, before the additional-capabilities feature, with its host,
#             fixture and desktop provider (scripts/build-baseline-host.sh)
#   newer     this working tree as it is: framework 1.2, which serves
#             `additional-capabilities-v1` and `grant-bound-lifetimes-v1`, with its
#             host and fixture
#   later     later revisions of the fixture, from the newer tree's source, each
#             compiled against the framework its name says. One of them is compiled
#             against the framework 1.1 of the released Koine 0.7.0, so it needs
#             released-0.7.0 first
#   workspace the newer tree's workspace provider (release/schema 1.0.2), sealed and
#             approved as the application seals it (newer/products/WorkspaceProviders),
#             and the same source stating first-party-selection-v1, which an earlier
#             host requires of a per-user update (newer/workspace-per-user). Its old
#             sides are the RETAINED 1.0.0 bundle and the released Koine 0.3.0, whose
#             host refuses 1.0.2 and whose workspace is 1.0.1: scripts/build-retained-workspace.sh
#             keeps them apart under workspace-1.0.0 and workspace-1.0.1. Both must
#             exist first, and neither is rebuilt here. The released tree's own source
#             also gives the 1.0.1 per-user variant (workspace-1.0.1/workspace-per-user).
#   desktop   the newer tree's desktop provider (release/schema 1.0.2, pointer and media) is
#             in newer/products/DesktopProviders. The same source stating
#             first-party-selection-v1 is newer/desktop-per-user: an approved per-user
#             update over the bundled desktop 1.0.0 of the released Koine 0.4.1, whose
#             host refuses both because it lacks desktop-disclosures-v2. That host is
#             built by scripts/build-retained-workspace.sh under released-0.4.1. The
#             released Koine 0.5.0 host, under released-0.5.0, refuses both for the
#             same reason, and the same variant is a per-user update over its bundled
#             desktop 1.0.1.
#   input     the newer tree's input provider (release/schema 1.1.0) is in
#             newer/products/InputProviders, sealed and approved as the application
#             seals it. It needs framework 1.2. The same source stating
#             first-party-selection-v1 is newer/input-per-user: an approved per-user
#             update over the bundled input 1.0.0 of the released Koine 0.8.0. That
#             host, under released-0.8.0, supplies framework 1.1, so it refuses both
#             before load. Its own input 1.0.0 and menus 1.0.0 are built here into
#             released-0.8.0/InputProviders and released-0.8.0/MenusProviders, so its
#             sealed root holds the four bundles of the 0.8.0 application. An older
#             side is the released Koine 0.6.0, under released-0.6.0,
#             whose sealed catalogue keeps input reserved-only. That tree's own scripts
#             build its selection host as its "production" host, around that catalogue
#             and its own bundled Desktop 1.0.2 and Workspace 1.0.2, in
#             released-0.6.0/selection-hosts: the host that the signed 0.6.0 application
#             is, headless, which refuses a per-user input bundle before load.
#   menus     the newer tree's menus provider (release/schema 1.0.0) is in
#             newer/products/MenusProviders, sealed and approved as the application
#             seals it. Its old side is the released Koine 0.7.0, under released-0.7.0,
#             whose sealed catalogue keeps menus reserved-only. Its own input provider
#             is built here into released-0.7.0/InputProviders, so its sealed root
#             holds the three bundles of the 0.7.0 application. That tree's own scripts
#             build its selection host as its "production" host, around its own
#             Desktop 1.0.2 and Workspace 1.0.2, in released-0.7.0/selection-hosts.
#             That host keeps input reserved-only as well as menus, which is the one
#             change that the 0.7.0 tree makes to its shipped catalogue there.
#
# Nothing built in one tree sees the other: a pair is put together only when
# scripts/verify-compat-pairs.py installs one tree's bundle under the other
# tree's host. Every bundle is sealed and approved as Fixtures/FixtureProvider
# does it, so signing needs the identity of scripts/signing-env.sh.
#
# usage: build-compat-pairs.sh [debug|release]   (prints the pairs directory)
set -euo pipefail

cd "$(dirname "$0")/.."
CONFIGURATION="${1:-debug}"
PAIRS="$(pwd)/.build/compat/${CONFIGURATION}"
mkdir -p "${PAIRS}"
[ -f "${PAIRS}/workspace-1.0.0/retained.json" ] || {
    echo "Error: ${PAIRS}/workspace-1.0.0/retained.json does not exist. Run: task compat:workspace-baseline" >&2
    exit 1
}
[ -f "${PAIRS}/workspace-1.0.1/retained.json" ] || {
    echo "Error: ${PAIRS}/workspace-1.0.1/retained.json does not exist. Run: task compat:workspace-release" >&2
    exit 1
}
[ -f "${PAIRS}/released-0.4.1/retained.json" ] || {
    echo "Error: ${PAIRS}/released-0.4.1/retained.json does not exist. Run: task compat:released-0.4.1" >&2
    exit 1
}
[ -f "${PAIRS}/released-0.5.0/retained.json" ] || {
    echo "Error: ${PAIRS}/released-0.5.0/retained.json does not exist. Run: task compat:released-0.5.0" >&2
    exit 1
}
[ -f "${PAIRS}/released-0.6.0/retained.json" ] || {
    echo "Error: ${PAIRS}/released-0.6.0/retained.json does not exist. Run: task compat:released-0.6.0" >&2
    exit 1
}
[ -f "${PAIRS}/released-0.7.0/retained.json" ] || {
    echo "Error: ${PAIRS}/released-0.7.0/retained.json does not exist. Run: task compat:released-0.7.0" >&2
    exit 1
}
[ -f "${PAIRS}/released-0.8.0/retained.json" ] || {
    echo "Error: ${PAIRS}/released-0.8.0/retained.json does not exist. Run: task compat:released-0.8.0" >&2
    exit 1
}

# The old side is the released source, never a copy of this tree with edits.
scripts/build-baseline-host.sh "${CONFIGURATION}" >/dev/null

# The new side: this tree's sources alone; the copy keeps its own .build.
mkdir -p "${PAIRS}/newer/src"
rsync -a --delete --exclude .build --exclude .git --exclude .jj --exclude .grove \
    --exclude .playwright-mcp ./ "${PAIRS}/newer/src/"
scripts/build-compat-tree.sh "${CONFIGURATION}" "${PAIRS}/newer/src" "${PAIRS}/newer"
# The conformance check the release runs, to read what the new host serves.
(cd "${PAIRS}/newer/src" && swift build -c "${CONFIGURATION}" --product KoineConformance >&2)

# later_fixture <case> <framework revision> <swiftc flags> <python over the manifest `m`>:
# a later revision of the fixture, from the newer tree's source, compiled against
# the named revision's staged framework as a plugin author's SDK. FIXTURE_ADDITIONAL
# (in the environment) also puts the additional-capability field in its schema.
later_fixture() {
    (
        cd "${PAIRS}/newer/src"
        ROOT="${PAIRS}/later/$1"
        rm -rf "${ROOT}"
        BUNDLE="$(FIXTURE_UNSEALED=1 FIXTURE_SWIFTC="$3" Fixtures/FixtureProvider/build.sh \
            "${PAIRS}/$2/products/PackageFrameworks" "${ROOT}")"
        python3 - "${BUNDLE}/manifest.json" "$4" <<'PY'
import json, sys
with open(sys.argv[1]) as file:
    m = json.load(file)
exec(sys.argv[2])
with open(sys.argv[1], "w") as file:
    json.dump(m, file, indent=2)
PY
        Fixtures/FixtureProvider/seal.sh "${BUNDLE}"
    )
}

FEATURE='additional-capabilities-v1'

# Newer source for the baseline: compiled against framework 1.0, it uses no newer
# declaration and declares no newer requirement.
later_fixture revision2 baseline "-D FIXTURE_REVISION_2" 'm["version"] = "1.1.0"'
# The same source and the same claim, compiled against framework 1.2. Minor 2 adds a
# requirement to `Provider`, `grantEnded(_:)`, with a default. The conformance records
# that default and the requirement's descriptor, which only 1.2 has, so the claim of
# minor 0 is false and an older host's dynamic loader refuses the binary
# (docs/specs/machine.md: compile against the oldest minor a plugin declares).
later_fixture revision2-built-against-newer newer "-D FIXTURE_REVISION_2" \
    'm["version"] = "1.1.0"'
# The same source using the feature, which it declares in the manifest and the
# descriptor, with the minimum minor that carries it.
export FIXTURE_ADDITIONAL=1
later_fixture additional newer "-D FIXTURE_ADDITIONAL" \
    "m['version'] = '1.1.0'; m['framework']['minimumMinor'] = 1; m['requiredFeatures'] = ['${FEATURE}']"
# The feature declared but the minimum minor left at 0: an old host is refused by
# the feature alone, which is the refusal the minor check would otherwise pre-empt.
later_fixture additional-feature-only newer "-D FIXTURE_ADDITIONAL" \
    "m['version'] = '1.1.0'; m['requiredFeatures'] = ['${FEATURE}']"
# The use with no declaration in the descriptor or the manifest: a host that has
# the feature must refuse it, because ignoring the set would be a silent fallback.
later_fixture additional-undeclared newer "-D FIXTURE_ADDITIONAL -D FIXTURE_UNDECLARED" \
    "m['version'] = '1.1.0'; m['framework']['minimumMinor'] = 1"
# A descriptor that declares the feature under a manifest that does not.
later_fixture additional-manifest-omits newer "-D FIXTURE_ADDITIONAL" \
    "m['version'] = '1.1.0'; m['framework']['minimumMinor'] = 1"
# A provider of minor 1 as a plugin author built it for Koine 0.7.0: the same source
# using additional capabilities, compiled against the released framework 1.1. The
# newer host must run it unchanged.
later_fixture additional-built-against-1.1 released-0.7.0 "-D FIXTURE_ADDITIONAL" \
    "m['version'] = '1.1.0'; m['framework']['minimumMinor'] = 1; m['requiredFeatures'] = ['${FEATURE}']"
unset FIXTURE_ADDITIONAL

# Framework minor 2: the source relying on the notice of a grant end, which declares
# the feature and the minimum minor that carries it. Then the feature under minimum
# minor 1, which a host of minor 1 refuses by the feature alone and the newer host
# refuses as an inconsistent manifest.
GRANT_BOUND='grant-bound-lifetimes-v1'
export FIXTURE_GRANT_BOUND=1
later_fixture grant-bound newer "-D FIXTURE_GRANT_BOUND" \
    "m['version'] = '1.2.0'; m['framework']['minimumMinor'] = 2; m['requiredFeatures'] = ['${GRANT_BOUND}']"
later_fixture grant-bound-feature-only newer "-D FIXTURE_GRANT_BOUND" \
    "m['version'] = '1.2.0'; m['framework']['minimumMinor'] = 1; m['requiredFeatures'] = ['${GRANT_BOUND}']"
unset FIXTURE_GRANT_BOUND

# The workspace provider of the newer tree, by its own build definition against that tree's
# framework, sealed and approved as the application seals it; then the same source with the
# feature a per-user update must state. Nothing here is the retained bundle or built from it.
(
    cd "${PAIRS}/newer/src"
    WORK="$(mktemp -d)"
    trap 'rm -rf "${WORK}"' EXIT
    # shellcheck source=scripts/first-party-update-lib.sh
    source scripts/first-party-update-lib.sh
    PRODUCTS="$(cd "${PAIRS}/newer/products" && pwd -P)"
    rm -rf "${PRODUCTS}/WorkspaceProviders" "${PAIRS}/newer/workspace-per-user"
    BUNDLE="$(Providers/WorkspaceProvider/build.sh "${PRODUCTS}/PackageFrameworks" "${PRODUCTS}/WorkspaceProviders")"
    Fixtures/FixtureProvider/seal.sh "${BUNDLE}" >&2
    VARIANT_TREE="$(tree variant)"
    state_feature_in_workspace "${VARIANT_TREE}"
    VARIANT="$("${VARIANT_TREE}/Providers/WorkspaceProvider/build.sh" "${PRODUCTS}/PackageFrameworks" "${WORK}/variant")"
    edit "${VARIANT}" "m['requiredFeatures'] = m['requiredFeatures'] + ['${FEATURE}']"
    mkdir -p "${PAIRS}/newer/workspace-per-user"
    cp -R "${VARIANT}" "${PAIRS}/newer/workspace-per-user/"
    Fixtures/FixtureProvider/seal.sh "${PAIRS}/newer/workspace-per-user/Workspace.koineprovider" >&2
)

# The released Koine 0.3.0's workspace 1.0.1 stating the feature, as a per-user update of it: the released
# tree's own source, helpers and build definition (its first-party-update-lib.sh names its own descriptor
# line), so nothing of this tree's 1.0.2 is in it. The released tree is only ever read for this, never edited.
(
    cd "${PAIRS}/workspace-1.0.1/src"
    WORK="$(mktemp -d)"
    trap 'rm -rf "${WORK}"' EXIT
    # shellcheck source=scripts/first-party-update-lib.sh
    source scripts/first-party-update-lib.sh
    PRODUCTS="$(cd "${PAIRS}/workspace-1.0.1/products" && pwd -P)"
    rm -rf "${PAIRS}/workspace-1.0.1/workspace-per-user"
    VARIANT_TREE="$(tree variant)"
    state_feature_in_workspace "${VARIANT_TREE}"
    VARIANT="$("${VARIANT_TREE}/Providers/WorkspaceProvider/build.sh" "${PRODUCTS}/PackageFrameworks" "${WORK}/variant")"
    edit "${VARIANT}" "m['requiredFeatures'] = m['requiredFeatures'] + ['${FEATURE}']"
    mkdir -p "${PAIRS}/workspace-1.0.1/workspace-per-user"
    cp -R "${VARIANT}" "${PAIRS}/workspace-1.0.1/workspace-per-user/"
    Fixtures/FixtureProvider/seal.sh "${PAIRS}/workspace-1.0.1/workspace-per-user/Workspace.koineprovider" >&2
)

# This tree's desktop 1.0.2 stating first-party-selection-v1, as a per-user update of the bundled
# desktop 1.0.0 that the released Koine 0.4.1 ships, and of the bundled desktop 1.0.1 that the released
# Koine 0.5.0 ships. Only the copy's descriptor and manifest change.
(
    cd "${PAIRS}/newer/src"
    WORK="$(mktemp -d)"
    trap 'rm -rf "${WORK}"' EXIT
    # shellcheck source=scripts/first-party-update-lib.sh
    source scripts/first-party-update-lib.sh
    PRODUCTS="$(cd "${PAIRS}/newer/products" && pwd -P)"
    rm -rf "${PAIRS}/newer/desktop-per-user"
    VARIANT_TREE="$(tree variant)"
    state_feature_in_desktop "${VARIANT_TREE}"
    VARIANT="$("${VARIANT_TREE}/Providers/DesktopProvider/build.sh" "${PRODUCTS}/PackageFrameworks" "${WORK}/variant")"
    edit "${VARIANT}" "m['requiredFeatures'] = m['requiredFeatures'] + ['${FEATURE}']"
    mkdir -p "${PAIRS}/newer/desktop-per-user"
    cp -R "${VARIANT}" "${PAIRS}/newer/desktop-per-user/"
    Fixtures/FixtureProvider/seal.sh "${PAIRS}/newer/desktop-per-user/Desktop.koineprovider" >&2
)

# The input provider of the newer tree, by its own build definition against that tree's framework, sealed and
# approved as the application seals it.
(
    cd "${PAIRS}/newer/src"
    PRODUCTS="$(cd "${PAIRS}/newer/products" && pwd -P)"
    rm -rf "${PRODUCTS}/InputProviders"
    BUNDLE="$(Providers/InputProvider/build.sh "${PRODUCTS}/PackageFrameworks" "${PRODUCTS}/InputProviders")"
    Fixtures/FixtureProvider/seal.sh "${BUNDLE}" >&2
)

# This tree's input 1.1.0 stating first-party-selection-v1, as a per-user update of the bundled input 1.0.0
# that the released Koine 0.8.0 ships. Only the copy's descriptor and manifest change.
(
    cd "${PAIRS}/newer/src"
    WORK="$(mktemp -d)"
    trap 'rm -rf "${WORK}"' EXIT
    # shellcheck source=scripts/first-party-update-lib.sh
    source scripts/first-party-update-lib.sh
    PRODUCTS="$(cd "${PAIRS}/newer/products" && pwd -P)"
    rm -rf "${PAIRS}/newer/input-per-user"
    VARIANT_TREE="$(tree variant)"
    state_feature_in_input "${VARIANT_TREE}"
    VARIANT="$("${VARIANT_TREE}/Providers/InputProvider/build.sh" "${PRODUCTS}/PackageFrameworks" "${WORK}/variant")"
    edit "${VARIANT}" "m['requiredFeatures'] = m['requiredFeatures'] + ['${FEATURE}']"
    mkdir -p "${PAIRS}/newer/input-per-user"
    cp -R "${VARIANT}" "${PAIRS}/newer/input-per-user/"
    Fixtures/FixtureProvider/seal.sh "${PAIRS}/newer/input-per-user/Input.koineprovider" >&2
)

# The menus provider of the newer tree, in the same way.
(
    cd "${PAIRS}/newer/src"
    PRODUCTS="$(cd "${PAIRS}/newer/products" && pwd -P)"
    rm -rf "${PRODUCTS}/MenusProviders"
    BUNDLE="$(Providers/MenusProvider/build.sh "${PRODUCTS}/PackageFrameworks" "${PRODUCTS}/MenusProviders")"
    Fixtures/FixtureProvider/seal.sh "${BUNDLE}" >&2
)

# The released Koine 0.6.0 as its signed application selects: the released tree's own selection host, assembled
# and signed by that tree's own scripts/build-selection-hosts.py as its "production" host. That host carries the
# released App/ProviderCatalogue.json verbatim, which keeps input reserved-only, around the released Desktop 1.0.2
# and Workspace 1.0.2 that build-retained-workspace.sh sealed. The two cases it reads are those bundles alone.
(
    cd "${PAIRS}/released-0.6.0/src"
    CASES="$(mktemp -d)"
    trap 'rm -rf "${CASES}"' EXIT
    mkdir -p "${CASES}/current-desktop" "${CASES}/current-workspace"
    /usr/bin/ditto "${PAIRS}/released-0.6.0/bundled/Desktop.koineprovider" "${CASES}/current-desktop/Desktop.koineprovider"
    /usr/bin/ditto "${PAIRS}/released-0.6.0/bundled/Workspace.koineprovider" \
        "${CASES}/current-workspace/Workspace.koineprovider"
    swift build -c "${CONFIGURATION}" --product KoineSelectionHost >&2
    FRAMEWORK="$(scripts/stage-provider-framework.sh "${CONFIGURATION}")"
    rm -rf "${PAIRS}/released-0.6.0/selection-hosts"
    scripts/build-selection-hosts.py "$(swift build -c "${CONFIGURATION}" --show-bin-path)" "${FRAMEWORK}" \
        "${CASES}" "${PAIRS}/released-0.6.0/selection-hosts" production >&2
)

# The input provider of the released Koine 0.7.0, by that tree's own build definition against its own framework,
# sealed and approved as its application seals it. With the Desktop 1.0.2 and Workspace 1.0.2 of
# build-retained-workspace.sh, the sealed root then holds the three bundles of the 0.7.0 application.
(
    cd "${PAIRS}/released-0.7.0/src"
    PRODUCTS="$(cd "${PAIRS}/released-0.7.0/products" && pwd -P)"
    rm -rf "${PAIRS}/released-0.7.0/InputProviders"
    BUNDLE="$(Providers/InputProvider/build.sh "${PRODUCTS}/PackageFrameworks" "${PAIRS}/released-0.7.0/InputProviders")"
    Fixtures/FixtureProvider/seal.sh "${BUNDLE}" >&2
)

# The released Koine 0.7.0 selection host, assembled and signed by that tree's own scripts/build-selection-hosts.py
# as its "production" host. Its catalogue is the released App/ProviderCatalogue.json with input reserved-only, as
# the 0.7.0 tree defines that host. The menus entry is the shipped one, reserved-only. Its two cases are the
# released Desktop 1.0.2 and Workspace 1.0.2 alone.
(
    cd "${PAIRS}/released-0.7.0/src"
    CASES="$(mktemp -d)"
    trap 'rm -rf "${CASES}"' EXIT
    mkdir -p "${CASES}/current-desktop" "${CASES}/current-workspace"
    /usr/bin/ditto "${PAIRS}/released-0.7.0/bundled/Desktop.koineprovider" "${CASES}/current-desktop/Desktop.koineprovider"
    /usr/bin/ditto "${PAIRS}/released-0.7.0/bundled/Workspace.koineprovider" \
        "${CASES}/current-workspace/Workspace.koineprovider"
    swift build -c "${CONFIGURATION}" --product KoineSelectionHost >&2
    FRAMEWORK="$(scripts/stage-provider-framework.sh "${CONFIGURATION}")"
    rm -rf "${PAIRS}/released-0.7.0/selection-hosts"
    scripts/build-selection-hosts.py "$(swift build -c "${CONFIGURATION}" --show-bin-path)" "${FRAMEWORK}" \
        "${CASES}" "${PAIRS}/released-0.7.0/selection-hosts" production >&2
)

# The input and menus providers of the released Koine 0.8.0, by that tree's own build definitions against its own
# framework, sealed and approved as its application seals them. With the Desktop 1.0.2 and Workspace 1.0.2 of
# build-retained-workspace.sh, the sealed root then holds the four bundles of the 0.8.0 application.
(
    cd "${PAIRS}/released-0.8.0/src"
    PRODUCTS="$(cd "${PAIRS}/released-0.8.0/products" && pwd -P)"
    rm -rf "${PAIRS}/released-0.8.0/InputProviders" "${PAIRS}/released-0.8.0/MenusProviders"
    BUNDLE="$(Providers/InputProvider/build.sh "${PRODUCTS}/PackageFrameworks" "${PAIRS}/released-0.8.0/InputProviders")"
    Fixtures/FixtureProvider/seal.sh "${BUNDLE}" >&2
    BUNDLE="$(Providers/MenusProvider/build.sh "${PRODUCTS}/PackageFrameworks" "${PAIRS}/released-0.8.0/MenusProviders")"
    Fixtures/FixtureProvider/seal.sh "${BUNDLE}" >&2
)

echo "${PAIRS}"

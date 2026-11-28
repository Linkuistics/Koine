#!/bin/bash
# Builds and signs the app menu probe: test material for
# docs/verification/app-menus-vm.md, run only inside a VM. The TestAnyware agent
# starts the executable, which inherits the Accessibility consent of the agent.
#
# usage: build.sh <output directory>   (prints the executable)
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=../../scripts/signing-env.sh
source "${HERE}/../../scripts/signing-env.sh"
mkdir -p "$1"
OUT="$(cd "$1" && pwd)/AppMenuProbe"
swiftc -O -swift-version 5 -target "$(uname -m)-apple-macos${MINIMUM_OS}" -o "${OUT}" "${HERE}/main.swift"
codesign --force --options runtime --timestamp=none --sign "${SIGNING_IDENTITY}" "${OUT}" 2>/dev/null
echo "${OUT}"

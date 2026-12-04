#!/bin/bash
# Builds and signs the hold witness: test material for
# docs/verification/hold-probe.md. It runs in the VM, and on Antony's Mac only
# at the time that he set.
#
# usage: build.sh <output directory>   (prints the executable)
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=../../scripts/signing-env.sh
source "${HERE}/../../scripts/signing-env.sh"
mkdir -p "$1"
OUT="$(cd "$1" && pwd)/HoldWitness"
swiftc -O -swift-version 5 -target "$(uname -m)-apple-macos${MINIMUM_OS}" -o "${OUT}" "${HERE}/main.swift"
codesign --force --options runtime --timestamp=none --sign "${SIGNING_IDENTITY}" "${OUT}" 2>/dev/null
echo "${OUT}"

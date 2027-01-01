#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Never write to the installed screen saver’s preferences during this test.
work=$(mktemp -d "${TMPDIR:-/tmp}/flight-check.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
testSaver="$work/Test.saver"
ditto --norsrc "Output/Slipstream.saver" "$testSaver"
plutil -replace CFBundleIdentifier -string "codes.v1be.slipstream.saver.cadence-test" "$testSaver/Contents/Info.plist"
codesign --force --sign - --timestamp=none "$testSaver"
./build/HostCheck "$testSaver" --options

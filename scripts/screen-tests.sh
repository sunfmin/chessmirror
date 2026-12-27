#!/bin/sh
# Run the app-hosted ScreenTests bundle on a simulator leased from simhangar.
# The tests write PNGs to App/out/. Run one copy at a time in this directory because
# runs share the pictures, DerivedData, package checkout and result bundle.
#
# Usage: scripts/screen-tests.sh [xcodebuild test options...]
#   e.g. scripts/screen-tests.sh -only-testing:ScreenTests/ScreenImageTests
# The options are added after the gate's own. An -only-testing among them replaces the gate's
# -only-testing:ScreenTests (xcodebuild runs the union of every -only-testing it is given).
# On a failure it prints the failing tests' messages from the result bundle; the full log is
# kept at .build/screen-tests/xcodebuild.log.
#
# The run is bounded: SCREEN_TESTS_LIMIT seconds (default 660, about twice a cold run's 316s,
# chessmirror#21). A simulator that never launches the test host leaves xcodebuild waiting in
# XCTest's simulator control at ~2% CPU for as long as it is let (60 min, chessmirror#21's warm
# run); past the bound the run is ended and fails saying so, rather than holding a gate.
set -eu
cd "$(dirname "$0")/.."

out=.build/screen-tests
mkdir -p "$out"
log=$out/xcodebuild.log
results=$out/ScreenTests.xcresult
rm -rf "$results"

# A simulator leased from simhangar's pool (`simhangar lease --help`): the pool's default kind
# (the newest iOS runtime, the first iPhone it lists), trimmed of the system services no test
# needs, booted once for this host's gates and kept booted between them, so a run that finds it
# idle boots nothing. It names no `--needs` (`simhangar help needs`): the screen tests render the
# app's own screens and reach no photos, contacts, push or other system feature. A lease is this
# run's alone: on one shared simulator a second run kills the first's ("Test crashed with signal
# kill before establishing connection", chessmirror#24). The lease answers once the device has
# booted, within the pool's bound, so a device that never boots fails here, not in XCTest. The
# trap releases it on a pass, a failure, a timeout or a signal, which resets it to what a fresh
# device has; a run killed past its trap (SIGKILL) leaves a lease whose holder is gone, which the
# pool resets and leases again. At the pool limit, simhangar waits for a free slot.
udid=
child=
cleanup() {
    [ -n "$child" ] && kill "$child" 2>/dev/null
    [ -z "$udid" ] || simhangar release "$udid" > /dev/null || true
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP
leased_at=$(date +%s)
lease=$(simhangar lease --json --holder $$) || true
udid=$(printf '%s' "$lease" | sed -n 's/.*"udid":"\([^"]*\)".*/\1/p')
if [ -z "$udid" ]; then
    echo "screen-tests: simhangar lease leased no simulator: $lease" >&2
    exit 1
fi
echo "screen-tests: leased $udid from simhangar's pool in $(($(date +%s) - leased_at))s"

only=-only-testing:ScreenTests
for arg in "$@"; do
    case $arg in -only-testing:*) only= ;; esac
done

(cd App && xcodegen generate --quiet)

limit=${SCREEN_TESTS_LIMIT:-660}

set +e
timeout -k 30 "$limit" xcodebuild test \
    -project App/Chessmirror.xcodeproj -scheme Chessmirror \
    -destination "id=$udid" \
    -derivedDataPath "$out/DerivedData" \
    -clonedSourcePackagesDirPath "$out/SourcePackages" \
    -resultBundlePath "$results" \
    ${only:+"$only"} \
    CODE_SIGNING_ALLOWED=NO ARCHS=arm64 \
    "$@" > "$log" 2>&1 &
# In the background and waited for, so a signal to this script runs its trap at once (sh holds a
# trap until a foreground child ends): the trap ends the run and releases its simulator.
child=$!
wait "$child"
rc=$?
child=
set -e
if [ "$rc" -eq 124 ] || [ "$rc" -eq 137 ]; then
    echo "screen-tests: xcodebuild ran past ${limit}s and was ended; its last lines:" >&2
    tail -5 "$log" >&2
    echo "screen-tests: a hang after the build is the leased simulator ($udid) not launching the tests" >&2
    exit 1
fi

# The summary goes through a file: sh's echo would turn the \n inside its strings into newlines.
summary=$out/summary.json
rm -f "$summary"
if [ -d "$results" ]; then
    xcrun xcresulttool get test-results summary --path "$results" --compact > "$summary"
    jq -r '"screen-tests: \(.result): \(.passedTests) passed, \(.failedTests) failed, \(.skippedTests) skipped, \(.expectedFailures) known issues, on \(.devicesAndConfigurations[0].device.deviceName // "?") (\(.devicesAndConfigurations[0].device.osVersion // "?"))"' "$summary"
    jq -r '.testFailures[]? | "  \(.testIdentifierString): \(.failureText)"' "$summary"
fi
if [ "$rc" -ne 0 ]; then
    # A build that failed leaves no tests to name: the compiler's errors are in the log.
    if [ ! -s "$summary" ] || [ "$(jq '.failedTests' "$summary")" = 0 ]; then
        grep -E 'error:|BUILD FAILED|TEST FAILED|Testing failed' "$log" | head -40 >&2
    fi
    echo "screen-tests: failed (exit $rc); full log: $log" >&2
fi
exit "$rc"

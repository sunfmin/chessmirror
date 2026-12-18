#!/bin/sh
# The app's screen tests (App/ScreenTests, README.md's "Screen snapshots"), the way the gate runs
# them: the project generated from App/project.yml, the app-hosted ScreenTests bundle on a
# simulator leased from simhangar's pool and released after it, with this worktree's own
# DerivedData, package checkout and result bundle, so two worktrees never build or test over each
# other.
#
# Usage: scripts/screen-tests.sh [xcodebuild test options...]
#   e.g. scripts/screen-tests.sh -only-testing:ScreenTests/GameScreenTests
# By hand, hold a slot of the host's simulators as the gate does:
#   factorium worker exclusive --resource host --resource simhangar -- scripts/screen-tests.sh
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
# pool resets and leases again. How many runs lease at once is factorium's host resource
# simhangar (factorium.toml's [gate]), its slots simhangar's pool limit; by hand, run this through
# `factorium worker exclusive --resource host --resource simhangar -- scripts/screen-tests.sh`.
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
lease=$(simhangar lease --holder $$ 2>&1) || true
udid=$(printf '%s' "$lease" | sed -n 's/.*"udid":"\([^"]*\)".*/\1/p')
if [ -z "$udid" ]; then
    echo "screen-tests: simhangar lease leased no simulator: $lease" >&2
    exit 1
fi
echo "screen-tests: leased $udid from simhangar's pool in $(($(date +%s) - leased_at))s"

# The run's pictures, passed or not, go to lightbox, where the owner looks them over: one batch
# of App/out/, with the manifest ScreenImage writes beside them (App/out/lightbox.json: each
# picture's screen, state and variants), so the batch's page groups them by screen and state
# (`lightbox add --help`). Without lightbox on the PATH, or when it refuses, one line says so and
# the run goes on, its exit code unchanged. Its whole answer is kept in $out/lightbox.json.
# The screen states it names as changed with no commit saying how are left in $undescribed, which
# fails the run at its end; an older lightbox's answer names none.
undescribed=
keep_pictures() {
    [ -d App/out ] || return 0
    if ! command -v lightbox > /dev/null 2>&1; then
        echo "screen-tests: lightbox is not on the PATH, so the pictures are only in App/out/"
        return 0
    fi
    if lightbox add --submitter "chessmirror gate" App/out > "$out/lightbox.json" 2> "$out/lightbox.err"; then
        jq -r '"screen-tests: lightbox batch \(.batch) of App/out/: "
            + ([.images[].outcome] | group_by(.) | map("\(length) \(.[0])") | join(", "))' \
            "$out/lightbox.json" 2>/dev/null ||
            echo "screen-tests: lightbox added App/out/; its answer is in $out/lightbox.json"
        undescribed=$(jq -r '.undescribed[]?' "$out/lightbox.json" 2>/dev/null) || undescribed=
    else
        echo "screen-tests: lightbox did not keep App/out/: $(cat "$out/lightbox.err" "$out/lightbox.json" | tr '\n' ' ' | head -c 300)"
    fi
    return 0
}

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
keep_pictures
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
if [ -n "$undescribed" ]; then
    {
        echo "screen-tests: failed: these screens changed, and no commit says what a person sees differ:"
        printf '%s\n' "$undescribed" | sed 's/^/  /'
        echo "screen-tests: the pictures are in lightbox. Commit a trailer for each, then run again"
        echo "  (git commit --allow-empty when the change is committed already):"
        echo "    Screen-Change: <screen>/<state>: <text>"
        echo "  How a text is written: lightbox add --help. A change you did not mean: undo it."
    } >&2
    [ "$rc" -ne 0 ] || rc=1
fi
exit "$rc"

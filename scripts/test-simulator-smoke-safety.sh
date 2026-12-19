#!/usr/bin/env bash
set -euo pipefail
dir="$(mktemp -d)"
trap 'rm -rf "$dir"' EXIT
export HOME="$dir/test-home" GITHUB_ACTIONS=false
default="$HOME/Library/Developer/CoreSimulator/Devices"
mkdir -p "$default" "$dir/disposable"
ln -s "$default" "$dir/default-alias"
unset CAMPUS_SMOKE_DEVICE_SET CAMPUS_SMOKE_UDID
assert_rejected() {
    local phrase="$1" status=0
    shift
    "$@" bash scripts/simulator-smoke.sh "$dir/not-an-app" "$dir/output" >"$dir/log" 2>&1 || status="$?"
    test "$status" -eq 2
    grep -F "$phrase" "$dir/log" >/dev/null
    test ! -e "$dir/output"
}
assert_rejected 'require an absolute disposable simulator set' env
assert_rejected 'require an absolute disposable simulator set' env CAMPUS_SMOKE_DEVICE_SET="$dir/disposable" CAMPUS_SMOKE_UDID=invalid
assert_rejected 'standard simulator device set is not allowed' env CAMPUS_SMOKE_DEVICE_SET="$default" CAMPUS_SMOKE_UDID=12345678-1234-1234-1234-123456789abc
assert_rejected 'standard simulator device set is not allowed' env CAMPUS_SMOKE_DEVICE_SET="$dir/default-alias" CAMPUS_SMOKE_UDID=12345678-1234-1234-1234-123456789abc
echo 'Four local simulator safety checks passed.'
scripts/run-with-deadline.sh 2 /bin/sh -c 'exit 0'
status=0
scripts/run-with-deadline.sh 1 /bin/sh -c 'exec sleep 4' || status="$?"
test "$status" -eq 142
echo 'Simulator command deadline check passed.'

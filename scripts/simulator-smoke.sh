#!/usr/bin/env bash
# Run after an unsigned simulator build. Local use requires a disposable set.
set -euo pipefail

simulator_set=""
requested_udid=""
if [[ "${GITHUB_ACTIONS:-}" != true || -n "${CAMPUS_SMOKE_DEVICE_SET:-}" || -n "${CAMPUS_SMOKE_UDID:-}" ]]; then
    candidate_set="${CAMPUS_SMOKE_DEVICE_SET:-}"
    requested_udid="${CAMPUS_SMOKE_UDID:-}"
    if [[ "$candidate_set" != /* || ! -d "$candidate_set" ||
          ! "$requested_udid" =~ ^[[:xdigit:]]{8}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{12}$ ]]; then
        echo "Local smoke tests require an absolute disposable simulator set and its device UUID." >&2
        exit 2
    fi
    simulator_set="$(cd "$candidate_set" && pwd -P)"
    default_set="$HOME/Library/Developer/CoreSimulator/Devices"
    if [[ -d "$default_set" ]]; then default_set="$(cd "$default_set" && pwd -P)"; fi
    if [[ "$simulator_set" == "$default_set" ]]; then
        echo "The standard simulator device set is not allowed for a local smoke test." >&2
        exit 2
    fi
fi

script_dir="$(cd "$(dirname "$0")" && pwd -P)"
simctl() {
    local seconds=45 status=0
    case "$1" in
        list|listapps) seconds=25 ;;
        bootstatus)
            seconds=150
            # Hosted Intel cold boots can exceed 150s before the app is installed.
            # Keep a bounded wait and never relax the disposable local-device limit.
            if [[ "${GITHUB_ACTIONS:-}" == true && "${RUNNER_ARCH:-}" == X64 && -z "$simulator_set" ]]; then
                seconds=420
            fi
            ;;
        install)
            # A freshly booted hosted simulator can be slow to install its first app.
            if [[ "${GITHUB_ACTIONS:-}" == true && -z "$simulator_set" ]]; then
                seconds=150
            fi
            ;;
    esac
    if [[ -n "$simulator_set" ]]; then
        "$script_dir/run-with-deadline.sh" "$seconds" xcrun simctl --set "$simulator_set" "$@" || status=$?
    else
        "$script_dir/run-with-deadline.sh" "$seconds" xcrun simctl "$@" || status=$?
    fi
    if (( status == 142 )); then
        printf 'Simulator %s did not respond within %ss; check the installed runtime or try again later.\n' "$1" "$seconds" >&2
    fi
    return "$status"
}

app="${1:?Usage: simulator-smoke.sh APP_PATH OUTPUT_DIRECTORY}"
out="${2:?Output directory required}"
mkdir -p "$out"
test -d "$app"
bundle="$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Info.plist")"
simctl list devices available -j > "$out/simulator-devices.json"
udid="$(python3 - "$out/simulator-devices.json" "$requested_udid" <<'PY'
import json, sys
with open(sys.argv[1]) as f:
    runtimes = json.load(f)["devices"]
if sys.argv[2]:
    devices = [(runtime, device) for runtime, items in runtimes.items() for device in items]
    if len(devices) != 1:
        sys.exit("The disposable set must contain exactly one device.")
    runtime, device = devices[0]
    if (".iOS-" not in runtime or not device.get("isAvailable", False) or
        not device.get("name", "").startswith("iPhone") or device.get("state") != "Shutdown" or
        device.get("udid", "").lower() != sys.argv[2].lower()):
        sys.exit("The explicitly selected device must be an available, shut-down iPhone in the disposable set.")
    print(device["udid"])
    sys.exit(0)

def version(key):
    return tuple(int(x) for x in key.rsplit(".iOS-", 1)[-1].split("-") if x.isdigit())
for runtime in sorted((k for k in runtimes if ".iOS-" in k), key=version, reverse=True):
    phones = [d for d in runtimes[runtime] if d.get("isAvailable", False) and d.get("name", "").startswith("iPhone")]
    if phones:
        print(phones[0]["udid"])
        break
else:
    sys.exit("No available iPhone simulator; launch test cannot run.")
PY
)"
echo "Simulator: $udid; app: $bundle"
allow_cleanup=false
cleanup() {
    if [[ "$allow_cleanup" == true ]]; then
        simctl terminate "$udid" "$bundle" >/dev/null 2>&1 || true
    fi
    if [[ -n "$simulator_set" ]]; then
        simctl shutdown "$udid" >/dev/null 2>&1 || true
    fi
}
report_failure() {
    local status="$?"
    if (( status != 0 )); then
        printf 'Simulator smoke exited with status %s during %s\n' "$status" "${stage:-setup}" >&2
        printf 'Simulator smoke exited with status %s during %s\n' "$status" "${stage:-setup}" >> "$out/simulator-launch.log"
    fi
    cleanup
    return "$status"
}
trap report_failure EXIT
stage="simulator boot"
simctl bootstatus "$udid" -b
if [[ -n "$simulator_set" ]]; then
    stage="checking installed apps in the disposable simulator"
    # An unresponsive service cannot be treated as evidence the app is absent.
    installed_apps="$(simctl listapps "$udid" | /usr/bin/plutil -convert json -o - -)"
    existing="$(printf '%s' "$installed_apps" | python3 -c 'import json, sys; apps = json.load(sys.stdin); assert isinstance(apps, dict); print("yes" if sys.argv[1] in apps else "no")' "$bundle")"
    if [[ "$existing" == yes ]]; then
        echo "Campus Kings is already installed in the selected simulator. Use a fresh disposable device." >&2
        exit 2
    fi
fi
allow_cleanup=true
# Decorative status-bar and appearance changes are not needed for gameplay proof.
stage="app installation"
simctl install "$udid" "$app"
stage="initial launch"
launch="$(simctl launch --terminate-running-process "$udid" "$bundle")"
printf '%s\n' "$launch" | tee "$out/simulator-launch.log"
pid="$(printf '%s\n' "$launch" | awk -F ': ' 'END {print $NF}')"
if ! [[ "$pid" =~ ^[0-9]+$ ]]; then
    echo "Could not identify launched process." >&2
    exit 1
fi
# Ensure the process survives initial loading; screenshot records the real simulator.
sleep 10
kill -0 "$pid"
simctl io "$udid" screenshot "$out/iphone-launch.png"
kill -0 "$pid"
echo "Initial simulator launch survived 10 seconds." | tee -a "$out/simulator-launch.log"

# Launch a new process in a simulator-only exhibition mode, and prove the game
# clock advances rather than merely checking that the app process exists.
stage="exhibition launch"
simctl terminate "$udid" "$bundle"
data_dir="$(simctl get_app_container "$udid" "$bundle" data)"
marker="$data_dir/tmp/ci-gameplay-running"
continued="$data_dir/tmp/ci-gameplay-continued"
rm -f "$marker" "$continued"
launch="$(simctl launch --terminate-running-process "$udid" "$bundle" --ci-gameplay-smoke)"
printf '%s\n' "$launch" | tee -a "$out/simulator-launch.log"
pid="$(printf '%s\n' "$launch" | awk -F ': ' 'END {print $NF}')"
[[ "$pid" =~ ^[0-9]+$ ]]
wait_for_marker() {
    local file="$1" label="$2" seconds="$3"
    local end=$((SECONDS + seconds))
    while (( SECONDS < end )); do
        if ! kill -0 "$pid" 2>/dev/null; then
            echo "Exhibition process exited while waiting for $label." >&2
            return 1
        fi
        if [[ -s "$file" ]]; then return 0; fi
        sleep 1
    done
    echo "Exhibition process still alive, but did not mark $label within ${seconds}s." >&2
    return 1
}
stage="first exhibition clock advance"
wait_for_marker "$marker" "first clock advance" 120
cat "$marker" | tee -a "$out/simulator-launch.log"
echo
simctl io "$udid" screenshot "$out/iphone-gameplay.png"
kill -0 "$pid"
echo "Exhibition game clock advanced and gameplay screenshot captured." | tee -a "$out/simulator-launch.log"

# A second screenshot proves the game continues rendering after the first capture.
stage="continued exhibition play"
wait_for_marker "$continued" "continued play" 120
cat "$continued" | tee -a "$out/simulator-launch.log"
echo
simctl io "$udid" screenshot "$out/iphone-gameplay-later.png"
kill -0 "$pid"
stage="portrait capture verification"
# Check portrait image dimensions and reject identical gameplay captures.
for image in "$out/iphone-launch.png" "$out/iphone-gameplay.png" "$out/iphone-gameplay-later.png"; do
    width="$(sips -g pixelWidth "$image" | awk '/pixelWidth:/{print $2}')"
    height="$(sips -g pixelHeight "$image" | awk '/pixelHeight:/{print $2}')"
    [[ "$width" =~ ^[0-9]+$ && "$height" =~ ^[0-9]+$ ]]
    (( width >= 600 && height > width ))
    printf '%s: %sx%s\n' "$image" "$width" "$height" | tee -a "$out/simulator-launch.log"
done
if cmp -s "$out/iphone-gameplay.png" "$out/iphone-gameplay-later.png"; then
    echo "Gameplay captures are identical." >&2
    exit 1
fi
echo "Continued gameplay and portrait screenshot checks passed." | tee -a "$out/simulator-launch.log"

#!/usr/bin/env bash
# Run only on a macOS runner after the simulator build succeeds.
set -euo pipefail
app="${1:?Usage: simulator-smoke.sh APP_PATH OUTPUT_DIRECTORY}"
out="${2:?Output directory required}"
mkdir -p "$out"
test -d "$app"
bundle="$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Info.plist")"
xcrun simctl list devices available -j > "$out/simulator-devices.json"
udid="$(python3 - "$out/simulator-devices.json" <<'PY'
import json, sys
with open(sys.argv[1]) as f:
    runtimes = json.load(f)["devices"]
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
cleanup() {
    xcrun simctl terminate "$udid" "$bundle" >/dev/null 2>&1 || true
}
trap cleanup EXIT
xcrun simctl bootstatus "$udid" -b
xcrun simctl status_bar "$udid" override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 --cellularMode active --cellularBars 4 --batteryState discharging --batteryLevel 100 || true
xcrun simctl install "$udid" "$app"
xcrun simctl ui "$udid" appearance dark
launch="$(xcrun simctl launch --terminate-running-process "$udid" "$bundle")"
printf '%s\n' "$launch" | tee "$out/simulator-launch.log"
pid="$(printf '%s\n' "$launch" | awk -F ': ' 'END {print $NF}')"
if ! [[ "$pid" =~ ^[0-9]+$ ]]; then
    echo "Could not identify launched process." >&2
    exit 1
fi
# Ensure the process survives initial loading; screenshot records the real simulator.
sleep 10
kill -0 "$pid"
xcrun simctl io "$udid" screenshot "$out/iphone-launch.png"
kill -0 "$pid"
echo "Initial simulator launch survived 10 seconds." | tee -a "$out/simulator-launch.log"

# Launch a new process in a simulator-only exhibition mode, and prove the game
# clock advances rather than merely checking that the app process exists.
xcrun simctl terminate "$udid" "$bundle"
data_dir="$(xcrun simctl get_app_container "$udid" "$bundle" data)"
marker="$data_dir/tmp/ci-gameplay-running"
continued="$data_dir/tmp/ci-gameplay-continued"
rm -f "$marker" "$continued"
launch="$(xcrun simctl launch --terminate-running-process "$udid" "$bundle" --ci-gameplay-smoke)"
printf '%s\n' "$launch" | tee -a "$out/simulator-launch.log"
pid="$(printf '%s\n' "$launch" | awk -F ': ' 'END {print $NF}')"
[[ "$pid" =~ ^[0-9]+$ ]]
for attempt in {1..30}; do
    kill -0 "$pid"
    if [[ -f "$marker" ]]; then break; fi
    sleep 1
done
test -f "$marker"
cat "$marker" | tee -a "$out/simulator-launch.log"
echo
xcrun simctl io "$udid" screenshot "$out/iphone-gameplay.png"
kill -0 "$pid"
echo "Exhibition game clock advanced and gameplay screenshot captured." | tee -a "$out/simulator-launch.log"

# A second screenshot proves the game continues rendering after the first capture.
for attempt in {1..40}; do
    kill -0 "$pid"
    if [[ -f "$continued" ]]; then break; fi
    sleep 1
done
test -f "$continued"
cat "$continued" | tee -a "$out/simulator-launch.log"
echo
xcrun simctl io "$udid" screenshot "$out/iphone-gameplay-later.png"
kill -0 "$pid"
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

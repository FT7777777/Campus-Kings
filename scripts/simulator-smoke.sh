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
xcrun simctl status_bar "$udid" override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 --cellularMode active --cellularBars 4 --batteryState unplugged --batteryLevel 100 || true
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

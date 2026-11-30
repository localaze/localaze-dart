#!/usr/bin/env bash
# Runs integration_test/ on a simulator or device against the stub server.
#
#   tool/e2e.sh                 the booted iOS simulator, or an iPhone it boots
#   tool/e2e.sh -d <device id>  any device `flutter devices` lists
#
# Starts ../../contract/stub-server on PORT (8787) unless one already answers
# there, and stops it again afterwards. An Android emulator reaches the host as
# 10.0.2.2, so pass BASE_URL=http://10.0.2.2:8787 for one.
set -euo pipefail
cd "$(dirname "$0")/.."
PORT="${PORT:-8787}"
BASE_URL="${BASE_URL:-http://localhost:$PORT}"

device=""
if [ "${1:-}" = "-d" ]; then device="${2:?-d needs a device id}"; fi

if [ -z "$device" ]; then
  command -v xcrun >/dev/null || { echo "No device given and no Xcode here: pass -d <device id>." >&2; exit 64; }
  device="$(xcrun simctl list devices booted -j | python3 -c '
import json, sys
devices = [d for r, ds in json.load(sys.stdin)["devices"].items() if "iOS" in r for d in ds]
print(devices[0]["udid"] if devices else "")')"
  if [ -z "$device" ]; then
    device="$(xcrun simctl list devices available -j | python3 -c '
import json, sys
devices = [d for r, ds in json.load(sys.stdin)["devices"].items() if "iOS" in r for d in ds if d["name"].startswith("iPhone")]
print(devices[-1]["udid"] if devices else "")')"
    [ -n "$device" ] || { echo "No iPhone simulator is installed." >&2; exit 1; }
    echo "Booting simulator $device"
    xcrun simctl boot "$device"
    open -a Simulator
  fi
fi

stub=""
if curl -sf "http://localhost:$PORT/control/scenarios" >/dev/null; then
  echo "Using the stub server already on :$PORT"
else
  dart run ../../contract/stub-server/serve.dart --port "$PORT" >/dev/null &
  stub=$!
  trap 'kill "$stub" 2>/dev/null' EXIT
  for _ in $(seq 1 50); do curl -sf "http://localhost:$PORT/control/scenarios" >/dev/null && break; sleep 0.2; done
  curl -sf "http://localhost:$PORT/control/scenarios" >/dev/null || { echo "The stub server did not start on :$PORT" >&2; exit 1; }
fi

flutter test integration_test -d "$device" --dart-define=LOCALAZE_BASE_URL="$BASE_URL"

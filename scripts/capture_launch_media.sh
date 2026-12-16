#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="${ROOT_DIR}/launch_assets"
PORT="${CAPTURE_BRIDGE_PORT:-48999}"
DEVICE_NAME="${SIMULATOR_DEVICE_NAME:-iPhone 17 Pro}"

# Resolve simulator UDID for DEVICE_NAME
UDID="$(xcrun simctl list devices available | grep -F "${DEVICE_NAME} (" | head -n 1 | sed -E 's/.*\(([0-9A-F-]+)\).*/\1/')"
if [[ -z "${UDID}" ]]; then
  echo "ERROR: Could not find available iOS Simulator matching '${DEVICE_NAME}'" >&2
  exit 1
fi

echo "==> Target Simulator: ${DEVICE_NAME} (${UDID})"
echo "==> Output Directory: ${OUT_DIR}"

# Boot simulator if shutdown
if xcrun simctl list devices | grep -F "${UDID}" | grep -q "(Shutdown)"; then
  echo "==> Booting simulator..."
  xcrun simctl boot "${UDID}"
fi
open -a Simulator --args -CurrentDeviceUDID "${UDID}" || true
xcrun simctl bootstatus "${UDID}" -b

# Clean Apple-style marketing status bar (9:41, 100% battery, full Wi-Fi & 5G)
echo "==> Applying clean marketing status bar (9:41, 100% battery, full signal)..."
xcrun simctl status_bar "${UDID}" override \
  --time "9:41" \
  --dataNetwork 5g \
  --wifiMode active \
  --wifiBars 3 \
  --cellularMode active \
  --cellularBars 4 \
  --batteryState charged \
  --batteryLevel 100

xcrun simctl ui "${UDID}" appearance light

# Start local capture bridge
python3 "${ROOT_DIR}/scripts/capture_bridge.py" --udid "${UDID}" --out "${OUT_DIR}" --port "${PORT}" &
BRIDGE_PID=$!

cleanup() {
  echo "==> Cleaning up capture bridge & status bar..."
  if kill -0 "${BRIDGE_PID}" 2>/dev/null; then
    kill "${BRIDGE_PID}" || true
    wait "${BRIDGE_PID}" 2>/dev/null || true
  fi
  xcrun simctl status_bar "${UDID}" clear || true
}
trap cleanup EXIT

# Wait for bridge health
for _ in $(seq 1 20); do
  if curl -sf "http://127.0.0.1:${PORT}/health" >/dev/null 2>&1; then
    break
  fi
  sleep 0.25
done

echo "==> Running Flutter showcase integration test on ${DEVICE_NAME}..."
cd "${ROOT_DIR}"
flutter test integration_test/launch_showcase_test.dart -d "${UDID}" --reporter expanded

echo ""
echo "==> Capture Complete! Verifying media files..."
echo "--- Screenshots ---"
ls -lh "${OUT_DIR}/screenshots" || true

echo ""
echo "--- Videos (with ffprobe duration & resolution) ---"
for f in "${OUT_DIR}/videos"/*.mp4; do
  [[ -e "$f" ]] || continue
  info="$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height,r_frame_rate -show_entries format=duration -of csv=p=0 "$f" | tr '\n' ' ')"
  size="$(ls -lh "$f" | awk '{print $5}')"
  echo "  $(basename "$f")  [${size}]  ${info}"
done

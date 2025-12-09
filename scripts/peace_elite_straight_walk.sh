#!/usr/bin/env bash

set -euo pipefail

ADB_BIN=${ADB_BIN:-adb}
DEVICE_ID=${DEVICE_ID:-}
PACKAGE_NAME=${PACKAGE_NAME:-com.tencent.tmgp.pubgmhd}
LAUNCH_ACTIVITY=${LAUNCH_ACTIVITY:-com.tencent.tmgp.pubgmhd.SplashActivity}
LAUNCH_DELAY=${LAUNCH_DELAY:-25}            # seconds to wait after launching the app
JOYSTICK_X=${JOYSTICK_X:-240}               # update to the center of the on-screen joystick
JOYSTICK_Y=${JOYSTICK_Y:-1320}
WALK_DURATION_MS=${WALK_DURATION_MS:-8000}  # how long to hold "forward" per cycle
REST_DURATION=${REST_DURATION:-2}           # seconds between walk cycles
WALK_CYCLES=${WALK_CYCLES:-4}               # number of repetitions
SKIP_LAUNCH=${SKIP_LAUNCH:-0}

usage() {
  cat <<'EOF'
Usage: peace_elite_straight_walk.sh [options]

Automates a simple straight-line walking test in Peace Elite/PUBG (Android) using ADB.
Make sure the device is connected, unlocked, and already inside the desired scene
before starting. You may need to tune the joystick coordinates for your device's
resolution and control layout.

Options:
  -d, --device <serial>     Target device serial from `adb devices`
  --package <name>          Override package name (default: com.tencent.tmgp.pubgmhd)
  --activity <name>         Override fully-qualified launch activity
  --skip-launch             Do not start the app (assumes it is already running)
  --launch-delay <seconds>  Seconds to wait after launching (default: 25)
  --joystick-x <px>         X coordinate of the movement joystick center
  --joystick-y <px>         Y coordinate of the movement joystick center
  --walk-ms <ms>            Milliseconds to hold the joystick forward per cycle
  --rest <seconds>          Pause between cycles (default: 2)
  --cycles <count>          Number of walk cycles (default: 4)
  -h, --help                Show this help and exit

Environment overrides:
  ADB_BIN, DEVICE_ID, PACKAGE_NAME, LAUNCH_ACTIVITY, SKIP_LAUNCH, JOYSTICK_X, JOYSTICK_Y,
  WALK_DURATION_MS, REST_DURATION, WALK_CYCLES, LAUNCH_DELAY
EOF
}

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      -d|--device) DEVICE_ID="$2"; shift 2 ;;
      --package) PACKAGE_NAME="$2"; shift 2 ;;
      --activity) LAUNCH_ACTIVITY="$2"; shift 2 ;;
      --skip-launch) SKIP_LAUNCH=1; shift ;;
      --launch-delay) LAUNCH_DELAY="$2"; shift 2 ;;
      --joystick-x) JOYSTICK_X="$2"; shift 2 ;;
      --joystick-y) JOYSTICK_Y="$2"; shift 2 ;;
      --walk-ms) WALK_DURATION_MS="$2"; shift 2 ;;
      --rest) REST_DURATION="$2"; shift 2 ;;
      --cycles) WALK_CYCLES="$2"; shift 2 ;;
      -h|--help) usage; exit 0 ;;
      *) echo "Unknown option: $1" >&2; usage; exit 1 ;;
    esac
  done
}

require_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "Missing required command: $1" >&2
    exit 1
  fi
}

adb_cmd() {
  if [[ -n "$DEVICE_ID" ]]; then
    "$ADB_BIN" -s "$DEVICE_ID" "$@"
  else
    "$ADB_BIN" "$@"
  fi
}

adb_shell() {
  adb_cmd shell "$@"
}

check_device() {
  if ! adb_cmd get-state >/dev/null 2>&1; then
    echo "Device is not reachable via adb. Check USB/Wi-Fi debugging." >&2
    exit 1
  fi
}

launch_game() {
  local component="${PACKAGE_NAME}/${LAUNCH_ACTIVITY}"
  echo "Launching ${component} ..."
  adb_shell am start -n "${component}" -a android.intent.action.MAIN -c android.intent.category.LAUNCHER >/dev/null
  echo "Waiting ${LAUNCH_DELAY}s for the game to finish loading..."
  sleep "$LAUNCH_DELAY"
}

hold_joystick_forward() {
  local duration_ms=$1
  # swipe from and to the same coordinate to simulate a long press in the joystick's forward direction.
  adb_shell input touchscreen swipe "$JOYSTICK_X" "$JOYSTICK_Y" "$JOYSTICK_X" "$((JOYSTICK_Y - 200))" "$duration_ms"
}

perform_walk_test() {
  echo "Starting straight-line walk test (${WALK_CYCLES} cycles)..."
  for ((i=1; i<=WALK_CYCLES; i++)); do
    echo "Cycle ${i}/${WALK_CYCLES}: walking forward for ${WALK_DURATION_MS}ms"
    hold_joystick_forward "$WALK_DURATION_MS"
    if [[ "$i" -lt "$WALK_CYCLES" ]]; then
      echo "Resting ${REST_DURATION}s before next cycle..."
      sleep "$REST_DURATION"
    fi
  done
  echo "Walk test complete."
}

main() {
  parse_args "$@"
  require_cmd "$ADB_BIN"
  check_device

  if [[ "$SKIP_LAUNCH" -eq 0 ]]; then
    launch_game
  else
    echo "Skipping app launch as requested."
  fi

  echo "Ensure your character is in the desired map and ready to move straight ahead."
  sleep 2
  perform_walk_test
}

main "$@"

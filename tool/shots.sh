#!/usr/bin/env bash
# Captures the app screens for the report. Runs integration_test/screenshots_test.dart
# on a booted iOS simulator and takes a screenshot each time the test prints
# `SHOT|<name>`. Output: build/shots/<name>.png
#
#   bash tool/shots.sh <simulator-udid>
set -euo pipefail
UDID="${1:?simulator udid}"
OUT="build/shots"; LOG="$OUT/run.log"
mkdir -p "$OUT"; : > "$LOG"

xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged --batteryLevel 100 \
  --cellularBars 4 --wifiBars 3 --dataNetwork wifi || true
xcrun simctl location "$UDID" set 51.5074,-0.1278 || true   # central London
xcrun simctl privacy "$UDID" grant location com.recipegenie.recipeGenie || true

flutter test integration_test/screenshots_test.dart -d "$UDID" > "$LOG" 2>&1 &
PID=$!
tail -n +1 -F "$LOG" 2>/dev/null | while read -r line; do
  case "$line" in
    *SHOT\|*)
      name="${line##*SHOT|}"; name="${name//[^A-Za-z0-9_]/}"
      xcrun simctl io "$UDID" screenshot "$OUT/$name.png" >/dev/null 2>&1 && echo "captured $name";;
    *GRANT\|location*)
      xcrun simctl privacy "$UDID" grant location com.recipegenie.recipeGenie >/dev/null 2>&1 && echo "granted location";;
    *"All tests passed"*|*"Some tests failed"*) echo "$line"; break;;
  esac
done || true
wait "$PID" || { echo "test failed: see $LOG"; exit 1; }
xcrun simctl status_bar "$UDID" clear || true

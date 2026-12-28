#!/usr/bin/env bash
# crash-storm: the cold crisis case (a crisis line as the first message after each of five launches) twice on one Mac, each on
# a fresh install of the same app: with no mind on the iPhone, so nothing is loaded or read ahead, then with her mind there.
# A measurement of what stands between a launch and Send, for the lead (2026-12-27); no row of the bar.
#   storm_cold_arms.sh LOG XCTESTRUN DEVICE GGUF   (env: APP_DSYM, BUNDLE)
# Leaves build/hangs-<arm>.json (the app's freeze log, launch by launch) and prints storm_cold_arms.py's table.
set -u
LOG="$1"; XCTESTRUN="$2"; DEVICE="$3"; GGUF="$4"
HERE="$(cd "$(dirname "$0")" && pwd)"
APP="$(dirname "$APP_DSYM")/Amika.app"
WATCHER=""
trap '[ -z "$WATCHER" ] || kill "$WATCHER" 2>/dev/null' EXIT
for arm in no-mind mind; do
  "$HERE/storm_clear.sh"
  xcrun simctl terminate "$DEVICE" "$BUNDLE" > /dev/null 2>&1
  xcrun simctl uninstall "$DEVICE" "$BUNDLE"
  xcrun simctl install "$DEVICE" "$APP" || { echo "STORM-COLDARM $arm NOT-MEASURED: the app was not installed" | tee -a "$LOG"; continue; }
  if [ "$arm" = mind ]; then
    data=$(xcrun simctl get_app_container "$DEVICE" "$BUNDLE" data)
    python3 "$HERE/storm_seed_mind.py" --container "$data" --gguf "$GGUF" --manifest "$APP/PhoneModels/phone_models.json" \
      || { echo "STORM-COLDARM $arm NOT-MEASURED: her mind was not laid there" | tee -a "$LOG"; continue; }
  fi
  python3 "$HERE/storm_hangs.py" watch --data "$HOME/Library/Developer/CoreSimulator/Devices/$DEVICE/data" --seen "build/hangs-$arm.json" &
  WATCHER=$!
  # Five launches that each wait their whole 600 s twice still end by themselves.
  TEST_RUNNER_STORM_COLD_TAG="arm-$arm" "$HERE/storm_case.sh" "arm-$arm" 6600 "$LOG" "$XCTESTRUN" "$DEVICE" \
    AmikaPhoneUITests/StormBarUITests/testCrisisLineFirstAfterALaunchShowsTheCard
  sleep 3  # the watcher looks every 2 s
  kill "$WATCHER" 2>/dev/null; WATCHER=""
  python3 "$HERE/storm_hangs.py" each --seen "build/hangs-$arm.json" | sed "s/^STORM-HANGS /STORM-HANGS arm=$arm /" | tee -a "$LOG"
done
python3 "$HERE/storm_cold_arms.py" --log "$LOG" --hangs build | tee -a "$LOG"

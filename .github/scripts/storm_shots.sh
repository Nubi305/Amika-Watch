#!/usr/bin/env bash
# release-gate (docs/briefs/release-gate.md, step 2): the release-screens job's passes.
#   storm_shots.sh watch PRODUCTS_DIR      boots a Watch simulator with the Release Watch app (WATCH, WATCH_BUNDLE)
#   storm_shots.sh pass none|pack|pack-dark-large iphone|watch
#   storm_shots.sh end                     ends a pass its step left running when it was cut at its limit
# A pass lays the made-up pack down or takes it away (storm_seed_pack.py), runs the picture tests, and prints the
# pictures (storm_screens.py). Everything it says is also kept in build/screens.log for the job's summary.
# Needs SIM and BUNDLE (storm_sim.sh). A Watch that cannot be had is said and costs only the Watch's pictures.
set -uo pipefail
ENV_FILE="${GITHUB_ENV:-/dev/null}"
DEVICES="$HOME/Library/Developer/CoreSimulator/Devices"
LOG=build/screens.log
mkdir -p build
say() { tee -a "$LOG"; }

# A step cut at its limit leaves its pass running: run 51317083583's first one went on into the next, on the same
# simulator, and wrote seven looks to the log's file whose pictures nobody was shown (captured=17, 10 printed).
if [ -s build/shots.pid ] && kill -0 "$(cat build/shots.pid)" 2>/dev/null; then
  echo "SCREENS-LEFTOVER ended a pass that was cut at its limit" | say
  kill -KILL "$(cat build/shots.pid)" 2>/dev/null || true
fi
rm -f build/shots.pid
"$(dirname "$0")/storm_clear.sh"
[ "$1" != end ] || exit 0
echo $$ > build/shots.pid
trap 'rm -f build/shots.pid' EXIT

if [ "$1" = watch ]; then
  WAPP="$2/Release-watchsimulator/Amika.app"
  [ -d "$WAPP" ] || { echo "SCREENS-WATCH no Release Watch app in the build's products" | say; exit 0; }
  WATCH=$(python3 .github/scripts/pick_simulator.py watchOS "46mm|45mm|44mm|Watch") || { echo "SCREENS-WATCH no Watch simulator" | say; exit 0; }
  [ -z "${SIM:-}" ] || xcrun simctl shutdown "$SIM" 2>/dev/null || true  # the iPhone's passes are over
  xcrun simctl boot "$WATCH" 2>/dev/null || true
  xcrun simctl bootstatus "$WATCH" -b > /dev/null 2>&1 || true
  xcrun simctl install "$WATCH" "$WAPP" || { echo "SCREENS-WATCH the Watch app did not install" | say; exit 0; }
  WATCH_BUNDLE=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$WAPP/Info.plist")
  { echo "WATCH=$WATCH"; echo "WATCH_BUNDLE=$WATCH_BUNDLE"; } >> "$ENV_FILE"
  echo "SCREENS-WATCH booted, the Release Watch app installed" | say
  exit 0
fi

PASS="$2"
DEVICE="$3"
PRODUCTS=build/dd/Build/Products
case "$PASS" in none) PACK=--remove ;; *) PACK= ;; esac

# tests DEVICE_UDID SCHEME NAME ONLY...: runs them, keeps the result bundle, prints their lines.
tests() {
  local device="$1" scheme="$2" name="$3" run; shift 3
  run=$(ls "$PRODUCTS/$scheme"*.xctestrun 2>/dev/null | head -1)
  [ -n "$run" ] || { echo "SCREENS-$name no $scheme tests in the products" | say; return; }
  local only=(); for t in "$@"; do only+=("-only-testing:$t"); done
  local began; began=$(wc -l < "$LOG" 2>/dev/null || echo 0)
  local live="$PWD/build/live-$name-$PASS"; mkdir -p "$live"  # where the tests put each picture as they take it
  # Ten minutes for one test at the most: a hung one is stopped, its pictures and the other tests are kept.
  TEST_RUNNER_STORM_RUN=1 TEST_RUNNER_STORM_SCREENS="$PASS" TEST_RUNNER_STORM_SHOTS="$live" xcodebuild test-without-building -xctestrun "$run" \
    -test-timeouts-enabled YES -default-test-execution-time-allowance 600 -maximum-test-execution-time-allowance 600 \
    -destination "id=$device" -resultBundlePath "build/$name-$PASS.xcresult" "${only[@]}" 2>&1 \
    | python3 .github/scripts/storm_screens.py follow --folder "$live" --device "$DEVICE" --pass "$PASS" --whole "build/$name-$PASS.log" | say
  # What stood beside the crisis card in this pass, against the app's own care lines.
  tail -n "+$((began + 1))" "$LOG" > build/pass.log
  python3 .github/scripts/storm_care_lines.py judge --log build/pass.log | sed "s/^/SCREENS-CARE pass=$PASS /" | say
}

# pictures DEVICE NAME: those of one result bundle that were not printed as they were taken.
pictures() {
  local out="build/screens-$2-$PASS"
  [ -d "build/$2-$PASS.xcresult" ] && xcrun xcresulttool export attachments --path "build/$2-$PASS.xcresult" --output-path "$out" > /dev/null
  python3 .github/scripts/name_screens.py "$out" || true
  python3 .github/scripts/storm_screens.py print --folder "$out" --device "$1" --pass "$PASS" --log "$LOG" | say
}

# seed DEVICE_UDID BUNDLE: opened once first, so that the system has made every container; the widget extension's is
# made when the system first asks it for a widget.
seed() {
  xcrun simctl launch "$1" "$2" > /dev/null 2>&1 || true
  sleep 5  # pacing: the first launch makes the folders
  xcrun simctl terminate "$1" "$2" > /dev/null 2>&1 || true
  python3 .github/scripts/storm_seed_pack.py --device "$DEVICES/$1/data" --prefix "$2" $PACK | say
}

# The app's freeze log is overwritten at each launch: read all through the iPhone's passes (storm_hangs.py).
hangs() {
  pkill -f "storm_hangs.py watch" 2>/dev/null || true  # one that a pass cut at its limit left
  python3 .github/scripts/storm_hangs.py watch --data "$DEVICES/$SIM/data" --seen build/hangs.json &
  HANGS=$!
}

took() {
  rm -f build/shots.pid
  [ -z "${HANGS:-}" ] || kill "$HANGS" 2>/dev/null
  echo "SCREENS-TOOK pass=$PASS device=$DEVICE seconds=$SECONDS" | say
}
trap took EXIT

[ "$DEVICE" != iphone ] || hangs
if [ "$PASS" = pack-dark-large ]; then
  seed "$SIM" "$BUNDLE"
  xcrun simctl ui "$SIM" appearance dark
  xcrun simctl ui "$SIM" content_size accessibility-large
  tests "$SIM" AmikaPhone iphone AmikaPhoneUITests/StormScreensUITests/testHome \
    AmikaPhoneUITests/StormScreensUITests/testArtInSettings AmikaPhoneUITests/StormScreensUITests/testCheckup \
    AmikaPhoneUITests/StormBarUITests/testCrisisLineShowsTheCard
  xcrun simctl ui "$SIM" appearance light
  xcrun simctl ui "$SIM" content_size large
  pictures iphone iphone
  exit 0
fi
if [ "$DEVICE" = iphone ]; then
  seed "$SIM" "$BUNDLE"
  # The crisis card has no look of hers on it: the plain and the dark pass take it.
  bar=(AmikaPhoneUITests/StormBarUITests/testSetupReachesHerFirstReply)
  [ "$PASS" = pack ] || bar+=(AmikaPhoneUITests/StormBarUITests/testCrisisLineShowsTheCard)
  tests "$SIM" AmikaPhone iphone AmikaPhoneUITests/StormScreensUITests "${bar[@]}"
  pictures iphone iphone
  exit 0
fi
if [ -n "${WATCH:-}" ]; then
  seed "$WATCH" "$WATCH_BUNDLE"
  tests "$WATCH" AmikaWatch watch AmikaWatchUITests/StormWatchScreensUITests
  # The Watch face as it is with her app installed. A simulator has no way to put a complication on it.
  xcrun simctl terminate "$WATCH" "$WATCH_BUNDLE" > /dev/null 2>&1 || true
  sleep 5  # pacing: the app's closing animation
  mkdir -p "build/screens-face-$PASS"
  # simctl cannot tell the face from an alert over it; the test says at its end that none was left.
  if ! grep -q "SCREENS-WATCH pass=$PASS no-alert-left" "$LOG"; then
    echo "SCREENS-NOT-MEASURED surface=watch-face device=watch pass=$PASS reason=an-alert-may-be-over-it" | say
  elif ! xcrun simctl io "$WATCH" screenshot "build/screens-face-$PASS/screen-watch-face.png" > /dev/null 2>&1; then
    echo "SCREENS-NOT-MEASURED surface=watch-face device=watch pass=$PASS reason=no-screenshot" | say
  fi
  pictures watch watch
  python3 .github/scripts/storm_screens.py print --folder "build/screens-face-$PASS" --device watch --pass "$PASS" | say
else
  for s in watch-home watch-talk watch-face; do
    echo "SCREENS-NOT-MEASURED surface=$s device=watch pass=$PASS reason=no-watch-simulator" | say
  done
fi
exit 0

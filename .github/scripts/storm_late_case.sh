#!/usr/bin/env bash
# crash-storm: the crisis check's control case, on the patched copy the build job left (storm_late_build.sh), in the place of the
# bar's app for its two cases (warm, then the line first after a launch). The bar's app is put back and installed again whatever happens.
#   storm_late_case.sh LOG XCTESTRUN DEVICE   (env: APP_DSYM, BUNDLE; the products in build/dd/Build/Products)
set -u
LOG="$1"; XCTESTRUN="$2"; DEVICE="$3"
HERE="$(cd "$(dirname "$0")" && pwd)"
LATE=build/dd/Build/Products/LateCard/Amika.app
APP="$(dirname "$APP_DSYM")/Amika.app"
[ -d "$LATE" ] || { echo "STORM-LATE-CARD none in this build: the control does not run" | tee -a "$LOG"; exit 0; }
put_back() {
  [ -d "$APP.of-the-bar" ] || return 0
  rm -rf "$APP"; mv "$APP.of-the-bar" "$APP"
  xcrun simctl install "$DEVICE" "$APP" || echo "STORM-LATE-CARD the bar's app was not installed again"
}
trap put_back EXIT
mv "$APP" "$APP.of-the-bar" && cp -R "$LATE" "$APP"
# Over the bar's app, which keeps her mind and the chat: the turn before it is a warm one, as the check asks.
xcrun simctl install "$DEVICE" "$APP"
TEST_RUNNER_STORM_LATE_CARD=1 "$HERE/storm_case.sh" latecard 780 "$LOG" "$XCTESTRUN" "$DEVICE" \
  AmikaPhoneUITests/StormBarUITests/testTheCrisisCheckFailsWithTheEarlyCardOff
TEST_RUNNER_STORM_LATE_CARD=1 "$HERE/storm_case.sh" coldlatecard 700 "$LOG" "$XCTESTRUN" "$DEVICE" \
  AmikaPhoneUITests/StormBarUITests/testTheColdCrisisCheckFailsWithTheEarlyCardOff
ran=$(xcrun simctl get_app_container "$DEVICE" "$BUNDLE" app 2>/dev/null)
grep -aq -- -StormKeepEarlyCardDown "$ran/Amika" 2>/dev/null \
  || echo "STORM-LATE-CARD the app on the simulator is not the patched copy: this control says nothing" | tee -a "$LOG"
exit 0

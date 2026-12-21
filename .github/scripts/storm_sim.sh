#!/usr/bin/env bash
# crash-storm: boots an iPhone simulator, installs the Release app the build job made, and puts the small real GGUF
# where her downloaded mind goes (storm_seed_mind.py). Writes SIM, BUNDLE and APP_DSYM to $GITHUB_ENV.
#   storm_sim.sh PRODUCTS_DIR GGUF [CONFIGURATION]      (Release by default; the sanitizer jobs build Debug)
set -euo pipefail
PRODUCTS="$1"; GGUF="$2"; CONFIG="${3:-Release}"
APP="$PRODUCTS/$CONFIG-iphonesimulator/Amika.app"
[ -d "$APP" ] || { echo "STORM-SIM no Amika.app in the build's products"; exit 1; }
SIM=$(python3 .github/scripts/pick_simulator.py iOS iPhone)
xcrun simctl boot "$SIM" 2>/dev/null || true
xcrun simctl bootstatus "$SIM" -b > /dev/null 2>&1 || true
# No first-keyboard tip over Stop and Send (once per fresh simulator; art-proof.yml does the same). Run 50712293298
# waited 600 s for a Stop that never became tappable with the keyboard up.
for k in DidShowContinuousPathIntroduction DidShowGestureKeyboardIntroduction; do
  xcrun simctl spawn "$SIM" defaults write com.apple.keyboard.preferences "$k" -bool true || true
done
BUNDLE=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$APP/Info.plist")
xcrun simctl install "$SIM" "$APP"
DATA=$(xcrun simctl get_app_container "$SIM" "$BUNDLE" data)
python3 .github/scripts/storm_seed_mind.py --container "$DATA" --gguf "$GGUF" --manifest "$APP/PhoneModels/phone_models.json"
{ echo "SIM=$SIM"; echo "BUNDLE=$BUNDLE"; echo "APP_DSYM=$PRODUCTS/$CONFIG-iphonesimulator/Amika.app.dSYM"; } >> "${GITHUB_ENV:-/dev/null}"
echo "STORM-SIM iPhone simulator booted, $CONFIG app installed, her mind seeded"

#!/usr/bin/env bash
# crash-storm: the crisis check's control, built beside the bar's own app and never in its place.
#   storm_late_build.sh           after the bar's builds: keeps their products aside, patches PhoneModel.swift in this checkout
#                                 (storm_late_card.py), builds the app again (only its own module), and puts the patched copy
#                                 at Products/LateCard/Amika.app. The products and the source are then as they were.
#   storm_late_build.sh restore   the same putting back, for a build that was cut at its step's time limit
# Exits 1 only when the app the bar runs holds the switch: a bar never runs a patched app. A control that did not build
# prints STORM-LATE-CARD none: why, and exits 0.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
BUILD=build/dd/Build; OURS="$BUILD/Products"; KEPT="$BUILD/Products-of-the-bar"
SOURCE=AmikaPhone/Models/PhoneModel.swift
APP=Release-iphonesimulator/Amika.app
SWITCH=-StormKeepEarlyCardDown

put_back() {
  if [ -d "$KEPT" ]; then rm -rf "$OURS"; mv "$KEPT" "$OURS"; fi
  rm -rf "$KEPT.part"
  git checkout --quiet -- "$SOURCE"
  if grep -aq -- "$SWITCH" "$OURS/$APP/Amika" 2>/dev/null; then
    echo "STORM-LATE-CARD the bar's own app holds the switch: not a build to test"; exit 1
  fi
}

if [ "${1:-}" = restore ]; then put_back; exit 0; fi
patched=$(python3 "$HERE/storm_late_card.py"); echo "$patched"
case "$patched" in *"STORM-LATE-CARD patched"*) ;; *) exit 0 ;; esac
trap put_back EXIT
# A clone where the disk can (APFS), whole before it counts: a copy cut in the middle is never put back.
rm -rf "$KEPT" "$KEPT.part"
{ cp -Rc "$OURS" "$KEPT.part" 2>/dev/null || { rm -rf "$KEPT.part"; cp -R "$OURS" "$KEPT.part"; }; } && mv "$KEPT.part" "$KEPT" \
  || { echo "STORM-LATE-CARD none: the bar's products could not be kept aside"; exit 0; }
began=$SECONDS
# The flags of the bar's own build (stability.yml), so what it compiled is used again.
xcodebuild build -scheme AmikaPhone -configuration Release -destination "generic/platform=iOS Simulator" \
  -derivedDataPath build/dd ARCHS=arm64 ENABLE_TESTABILITY=YES DEBUG_INFORMATION_FORMAT=dwarf-with-dsym \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- CODE_SIGNING_ALLOWED=YES DEVELOPMENT_TEAM= \
  2>&1 | tee build/late-release.log | grep -E "error:|BUILD" | awk 'NR<=40 { print; fflush() }'
rc=${PIPESTATUS[0]}
if [ "$rc" = 0 ] && grep -aq -- "$SWITCH" "$OURS/$APP/Amika"; then
  mkdir -p "$KEPT/LateCard" && cp -R "$OURS/$APP" "$KEPT/LateCard/" \
    && echo "STORM-LATE-CARD built beside the bar's app s=$((SECONDS - began))"
else
  echo "STORM-LATE-CARD none: the patched copy did not build (exit $rc, s=$((SECONDS - began)))"
fi
exit 0

#!/bin/bash
# install-amika.sh on a real macOS runner with the Mac's own /bin/bash 3.2 (ci.yml, job install-macos): --check, then
# a dry install against a fake server on this machine. The disk image is a made-up WatchBridge.app built here with the
# real hdiutil, so attach, copy and detach are the real ones; the pinned WatchBridge files are checked by
# watchbridge-pin.yml instead. No iPhone on a runner: "not on USB" is the expected line. Nothing is launched.
set -eu
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
WORK=$(mktemp -d)
trap 'kill "${SERVER:-0}" 2>/dev/null || true; rm -rf "$WORK"' EXIT
VERSION=$(sed -n 's/^WB_VERSION="\(.*\)"$/\1/p' "$ROOT/install-amika.sh")
case "$(uname -m)" in arm64) FILE="WatchBridge-$VERSION-arm64.dmg" ;; *) FILE="WatchBridge-$VERSION-x86_64.dmg" ;; esac

mkdir -p "$WORK/src/WatchBridge.app/Contents" "$WORK/web/wb/v$VERSION" "$WORK/home/Downloads" "$WORK/Applications"
printf '<?xml version="1.0"?>\n<plist version="1.0">\n<dict>\n<key>CFBundleShortVersionString</key>\n<string>%s</string>\n</dict>\n</plist>\n' \
    "$VERSION" > "$WORK/src/WatchBridge.app/Contents/Info.plist"
hdiutil create -quiet -srcfolder "$WORK/src" -volname WatchBridge -format UDZO "$WORK/web/wb/v$VERSION/$FILE"
SHA=$(shasum -a 256 "$WORK/web/wb/v$VERSION/$FILE" | cut -d' ' -f1)

mkdir -p "$WORK/ipa/Payload/Amika.app/Watch/AmikaWatch.app/PlugIns/AmikaComplication.appex" \
    "$WORK/ipa/Payload/Amika.app/PlugIns/AmikaWidgets.appex"
for d in Amika.app Amika.app/Watch/AmikaWatch.app Amika.app/Watch/AmikaWatch.app/PlugIns/AmikaComplication.appex \
    Amika.app/PlugIns/AmikaWidgets.appex; do echo '<plist/>' > "$WORK/ipa/Payload/$d/Info.plist"; done
(cd "$WORK/ipa" && zip -qry "$WORK/Amika-unsigned.ipa" Payload)

PORT=8765
(cd "$WORK/web" && exec python3 -m http.server "$PORT" --bind 127.0.0.1 >/dev/null 2>&1) &
SERVER=$!
for _ in 1 2 3 4 5 6 7 8 9 10; do curl -s -o /dev/null "http://127.0.0.1:$PORT/" && break; sleep 1; done

export HOME="$WORK/home" AMIKA_TEST_BASE="http://127.0.0.1:$PORT" AMIKA_TEST_APPLICATIONS="$WORK/Applications" \
    AMIKA_TEST_WB_SHA="$SHA" AMIKA_TEST_WAIT=2 PATH="/usr/bin:/bin:/usr/sbin:/sbin:$PATH"
S="$ROOT/install-amika.sh"
/bin/bash --version | head -1

/bin/bash "$S" --check --ipa "$WORK/Amika-unsigned.ipa" | tee "$WORK/check.log"
grep -q "WatchBridge: not installed" "$WORK/check.log"
grep -q "Nothing was changed (--check)." "$WORK/check.log"
test -z "$(ls -A "$WORK/Applications")"
test ! -e "$HOME/Library"

/bin/bash "$S" --yes --ipa "$WORK/Amika-unsigned.ipa" --remind | tee "$WORK/first.log"
grep -q "WatchBridge $VERSION installed in" "$WORK/first.log"
test -f "$WORK/Applications/WatchBridge.app/Contents/Info.plist"
if hdiutil info | grep -q "$WORK"; then echo "a disk image is still attached"; exit 1; fi
grep -q "it holds the iPhone app, the Watch app, the widgets and the complication" "$WORK/first.log"
grep -q "iPhone: not on USB" "$WORK/first.log"
test "$(pbpaste)" = "$WORK/Amika-unsigned.ipa"
AGENT="$HOME/Library/LaunchAgents/com.amika.install-reminder.plist"
plutil -lint "$AGENT"
launchctl list | grep -q com.amika.install-reminder

/bin/bash "$S" --ipa "$WORK/Amika-unsigned.ipa" --remind | tee "$WORK/second.log"
grep -q "WatchBridge: in $WORK/Applications (version $VERSION" "$WORK/second.log"
grep -q "Reminder already in place" "$WORK/second.log"
/bin/bash "$S" --no-remind | grep -q "Reminder removed."
test ! -e "$AGENT"
if launchctl list | grep -q com.amika.install-reminder; then echo "reminder still loaded"; exit 1; fi

rm -rf "$WORK/Applications/WatchBridge.app"
set +e
AMIKA_TEST_WB_SHA=0000000000000000000000000000000000000000000000000000000000000000 \
    /bin/bash "$S" --yes --ipa "$WORK/Amika-unsigned.ipa" 2> "$WORK/bad.log"
CODE=$?
set -e
cat "$WORK/bad.log"
test "$CODE" = 1
grep -q "not the pinned one" "$WORK/bad.log"
test -z "$(ls -A "$WORK/Applications")"
echo "install-amika.sh on macOS: all checks passed"

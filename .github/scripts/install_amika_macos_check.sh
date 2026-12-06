#!/bin/bash
# install-amika.sh on a real macOS runner with the Mac's own /bin/bash 3.2 (ci.yml, job install-macos): --check, then
# a dry install against a fake server on this machine. The disk image is a made-up WatchBridge.app built here with the
# real hdiutil, so attach, copy and detach are the real ones; the pinned WatchBridge files are checked by
# watchbridge-pin.yml instead. No iPhone on a runner: "not on USB" is the expected line. Nothing is launched:
# AMIKA_TEST_NO_OPEN=1 makes the script print what it would open (WatchBridge, Finder, the build page) instead.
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
for d in Amika.app/Watch/AmikaWatch.app Amika.app/Watch/AmikaWatch.app/PlugIns/AmikaComplication.appex \
    Amika.app/PlugIns/AmikaWidgets.appex; do echo '<plist/>' > "$WORK/ipa/Payload/$d/Info.plist"; done
# The iPhone app's Info.plist carries a bundle ID, read back with the Mac's own PlistBuddy; a second build keeps the
# placeholder prefix a build without one has (Config/Base.xcconfig), which the script must refuse.
for id in com.example.amikawatch com.yourname.amikawatch; do
    printf '<?xml version="1.0"?>\n<plist version="1.0">\n<dict>\n<key>CFBundleIdentifier</key>\n<string>%s</string>\n</dict>\n</plist>\n' \
        "$id" > "$WORK/ipa/Payload/Amika.app/Info.plist"
    out="$WORK/Amika-unsigned.ipa"; [ "$id" = com.example.amikawatch ] || out="$WORK/placeholder.ipa"
    (cd "$WORK/ipa" && zip -qry "$out" Payload)
done
(cd "$WORK" && zip -q artifact.zip Amika-unsigned.ipa)

PORT=8765
(cd "$WORK/web" && exec python3 -m http.server "$PORT" --bind 127.0.0.1 >/dev/null 2>&1) &
SERVER=$!
disown "$SERVER" 2>/dev/null || true  # killed by the EXIT trap: no "Terminated" job line after the pass line
# Wait for the server, bounded at 600 s (F-ci-113); it usually answers within a second.
up=0
for _ in $(seq 600); do curl -s -o /dev/null "http://127.0.0.1:$PORT/" && { up=1; break; }; sleep 1; done
test "$up" = 1

export HOME="$WORK/home" AMIKA_TEST_BASE="http://127.0.0.1:$PORT" AMIKA_TEST_APPLICATIONS="$WORK/Applications" \
    AMIKA_TEST_WB_SHA="$SHA" AMIKA_TEST_WAIT=600 AMIKA_TEST_NO_OPEN=1 PATH="/usr/bin:/bin:/usr/sbin:/sbin:$PATH"
S="$ROOT/install-amika.sh"
/bin/bash --version | head -1

# --help from the pasted form ($0 is not a file there).
/bin/bash -c "/bin/bash <(cat \"$S\") --help" | grep -q -- "--mac-brain-only"

/bin/bash "$S" --check --ipa "$WORK/Amika-unsigned.ipa" | tee "$WORK/check.log"
grep -q "WatchBridge: not installed" "$WORK/check.log"
grep -q "Nothing was changed (--check)." "$WORK/check.log"
test -z "$(ls -A "$WORK/Applications")"
test ! -e "$HOME/Library"

# A standard account: /Applications not writable. One plain line, before any download.
chmod a-w "$WORK/Applications"
set +e
/bin/bash "$S" --yes --ipa "$WORK/Amika-unsigned.ipa" 2> "$WORK/ro.log"
CODE=$?
set -e
chmod u+w "$WORK/Applications"
cat "$WORK/ro.log"
test "$CODE" = 1
grep -q "Log in to an administrator account" "$WORK/ro.log"
test -z "$(ls -A "$WORK/Applications")"

# A copy that failed earlier left WatchBridge.app.partial: it is removed, not copied into.
mkdir -p "$WORK/Applications/WatchBridge.app.partial/Contents"
echo junk > "$WORK/Applications/WatchBridge.app.partial/Contents/junk"
/bin/bash "$S" --yes --ipa "$WORK/Amika-unsigned.ipa" --remind | tee "$WORK/first.log"
grep -q "WatchBridge $VERSION installed in" "$WORK/first.log"
test -f "$WORK/Applications/WatchBridge.app/Contents/Info.plist"
test ! -e "$WORK/Applications/WatchBridge.app.partial"
test ! -e "$WORK/Applications/WatchBridge.app/WatchBridge.app.partial"
test ! -e "$WORK/Applications/WatchBridge.app/Contents/junk"
if hdiutil info | grep -q "$WORK"; then echo "a disk image is still attached"; exit 1; fi
grep -q "it holds the iPhone app, the Watch app, the widgets and the complication (bundle ID com.example.amikawatch)" "$WORK/first.log"
grep -q "iPhone: not on USB" "$WORK/first.log"
test "$(pbpaste)" = "$WORK/Amika-unsigned.ipa"
grep -q "(test) would open: $WORK/Applications/WatchBridge.app" "$WORK/first.log"
grep -q "(test) would open: -R $WORK/Amika-unsigned.ipa" "$WORK/first.log"
grep -q "turn on Developer Mode when asked" "$WORK/first.log"
tail -n 1 "$WORK/first.log" | grep -q "^Step by step: https://github.com/.*/docs/QUICKSTART.md$"
AGENT="$HOME/Library/LaunchAgents/com.amika.install-reminder.plist"
plutil -lint "$AGENT"
launchctl list | grep -q com.amika.install-reminder

/bin/bash "$S" --ipa "$WORK/Amika-unsigned.ipa" --remind | tee "$WORK/second.log"
grep -q "WatchBridge: in $WORK/Applications (version $VERSION" "$WORK/second.log"
grep -q "Reminder already in place" "$WORK/second.log"
/bin/bash "$S" --no-remind | grep -q "Reminder removed."
test ! -e "$AGENT"
if launchctl list | grep -q com.amika.install-reminder; then echo "reminder still loaded"; exit 1; fi

# The placeholder bundle prefix is refused, with one line.
set +e
/bin/bash "$S" --ipa "$WORK/placeholder.ipa" 2> "$WORK/placeholder.log"
CODE=$?
set -e
cat "$WORK/placeholder.log"
test "$CODE" = 1
grep -q "placeholder bundle ID com.yourname.amikawatch" "$WORK/placeholder.log"

# The browser path with an empty Downloads folder (the before-listing is empty): the zip arrives.
(sleep 4; cp "$WORK/artifact.zip" "$WORK/home/Downloads/Amika-unsigned-ipa.zip") &
GH_TOKEN="" GITHUB_TOKEN="" /bin/bash "$S" | tee "$WORK/empty.log"
grep -q "Found in Downloads: Amika-unsigned-ipa.zip" "$WORK/empty.log"
rm -f "$WORK/home/Downloads/Amika-unsigned-ipa.zip"

# The browser path, as Safari leaves it: an older zip is already there; the new download arrives unzipped (the .ipa
# alone, with the build's old date). No gh sign-in and no public download on the fake server, so the browser is next.
cp "$WORK/Amika-unsigned.ipa" "$WORK/home/Downloads/Amika-unsigned-ipa.zip"
mkdir -p "$WORK/home/Library/Application Support/Amika/ipa/run-1"
(sleep 4; cp -p "$WORK/Amika-unsigned.ipa" "$WORK/home/Downloads/Amika-unsigned.ipa") &
GH_TOKEN="" GITHUB_TOKEN="" /bin/bash "$S" | tee "$WORK/browser.log"
grep -q "Found in Downloads: Amika-unsigned.ipa" "$WORK/browser.log"
grep -q "(test) would open: .*actions/workflows/ipa.yml" "$WORK/browser.log"
grep -q "Removed 1 older build(s)" "$WORK/browser.log"
test "$(ls "$WORK/home/Library/Application Support/Amika/ipa")" = browser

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

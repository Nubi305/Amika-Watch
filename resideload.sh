#!/bin/sh
# Re-sideload Amika on your iPhone (and with it the Watch app) with a free Apple ID: every 7 days (spec 21.2, 24.2).
#
#   AMIKA_TEAM_ID=ABCDE12345 AMIKA_BUNDLE_PREFIX=com.yourname ./resideload.sh
#   ./resideload.sh --dry-run      check and print every command without building or installing anything
#
# Needs: a Mac with Xcode (signed in to your Apple ID: Xcode > Settings > Accounts), xcodegen (brew install xcodegen),
# the iPhone connected by cable (or on the same Wi-Fi after "Connect via network" in Xcode), unlocked, trusted.
#   AMIKA_TEAM_ID        your team ID (Xcode > Settings > Accounts > your Apple ID > Team ID). Never committed.
#   AMIKA_BUNDLE_PREFIX  a reverse-DNS prefix that is yours, e.g. com.yourname (defaults to Config/Base.xcconfig's,
#                        which must not be the placeholder com.yourname). Keep it the same every week: a new prefix
#                        makes a new app, and the old one's settings stay behind.
#   AMIKA_DEVICE_ID      optional: which iPhone, when more than one is connected (xcrun devicectl list devices).
# It builds AmikaPhone (the Watch app is inside it), installs it with devicectl, and prints the new expiry date.
# Settings and the Bridge key survive a re-sideload (same bundle ID: UserDefaults and Keychain stay).
set -eu

ROOT=$(cd "$(dirname "$0")" && pwd)
DRY=0
for arg in "$@"; do
    case "$arg" in
        --dry-run|-n) DRY=1 ;;
        -h|--help) sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $arg (see ./resideload.sh --help)" >&2; exit 1 ;;
    esac
done
OS=${AMIKA_RESIDELOAD_OS:-$(uname -s)}
DERIVED="$ROOT/build/resideload"
PROBLEMS=0

say() { printf '%s\n' "$*"; }
problem() { printf 'PROBLEM  %s\n' "$*" >&2; PROBLEMS=$((PROBLEMS + 1)); }
run() {
    # Prints the command; runs it unless this is a dry run.
    say "+ $*"
    [ "$DRY" = 1 ] || "$@"
}
altstore() {
    cat <<'EOF'

Not using Xcode every week? AltStore (or SideStore) re-signs the app for you:
  1. Install AltServer on this Mac (altstore.io) and AltStore on the iPhone from it.
  2. Build an .ipa once: docs/INSTALL.md, "AltStore", has the xcodebuild archive / -exportArchive commands.
  3. Open the .ipa in AltStore on the iPhone. AltServer refreshes it every 7 days while the Mac and iPhone are on
     the same Wi-Fi and AltServer is running. It still uses your free Apple ID (same 7-day limit, same 3-app limit).
A paid Apple Developer account ($99/year) makes a sideload last 1 year instead of 7 days.
EOF
}

# ------------------------------------------------------------------ checks (all of them, then stop if any failed)
if [ "$OS" != Darwin ]; then
    problem "This needs a Mac with Xcode (this is $OS). The apps cannot be built or installed from Windows or Linux."
fi
if ! command -v xcodebuild >/dev/null 2>&1 || ! xcodebuild -version >/dev/null 2>&1; then
    problem "Xcode is missing. Install Xcode from the App Store, open it once, then: sudo xcode-select -s /Applications/Xcode.app"
fi
if [ ! -d "$ROOT/AmikaWatch.xcodeproj" ] && ! command -v xcodegen >/dev/null 2>&1; then
    problem "xcodegen is missing (it makes the Xcode project from project.yml): brew install xcodegen"
fi

TEAM=${AMIKA_TEAM_ID:-}
if [ -z "$TEAM" ]; then
    problem "No team: set AMIKA_TEAM_ID to your Team ID (Xcode > Settings > Accounts > your Apple ID). Example: AMIKA_TEAM_ID=ABCDE12345 ./resideload.sh"
elif ! printf '%s' "$TEAM" | grep -Eq '^[A-Z0-9]{10}$'; then
    problem "AMIKA_TEAM_ID must be 10 capital letters or digits (it is the Team ID, not your email)."
fi

PREFIX=${AMIKA_BUNDLE_PREFIX:-}
if [ -z "$PREFIX" ] && [ -f "$ROOT/Config/Base.xcconfig" ]; then
    PREFIX=$(sed -n 's/^[[:space:]]*AMIKA_BUNDLE_PREFIX[[:space:]]*=[[:space:]]*//p' "$ROOT/Config/Base.xcconfig" | tail -n 1 | tr -d ' \r')
fi
if [ -z "$PREFIX" ] || [ "$PREFIX" = com.yourname ]; then
    problem "Set AMIKA_BUNDLE_PREFIX to a prefix of your own, e.g. AMIKA_BUNDLE_PREFIX=com.$(id -un 2>/dev/null | tr -cd 'a-z0-9' || echo me). A free Apple ID cannot use the placeholder com.yourname."
elif ! printf '%s' "$PREFIX" | grep -Eq '^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$'; then
    problem "AMIKA_BUNDLE_PREFIX must look like com.yourname (letters, digits, dashes, dots)."
fi

# The iPhone: AMIKA_DEVICE_ID, else the one connected iPhone devicectl lists.
DEVICE=${AMIKA_DEVICE_ID:-}
DEVICE_NAME=""
MANY=0
if [ -z "$DEVICE" ] && command -v xcrun >/dev/null 2>&1 && [ "$OS" = Darwin ]; then
    list=$(mktemp)
    if xcrun devicectl list devices --quiet --json-output "$list" >/dev/null 2>&1; then
        found=$(python3 - "$list" <<'EOF'
import json, sys
data = json.load(open(sys.argv[1]))
phones = []
for d in data.get("result", {}).get("devices", []):
    hw, conn, props = d.get("hardwareProperties", {}), d.get("connectionProperties", {}), d.get("deviceProperties", {})
    if hw.get("platform") != "iOS" or hw.get("deviceType", "iPhone") != "iPhone":
        continue
    if conn.get("pairingState") != "paired" or conn.get("tunnelState") == "unavailable":
        continue
    phones.append((hw.get("udid") or d.get("identifier", ""), props.get("name", "iPhone")))
print(len(phones))
for udid, name in phones:
    print(udid + "\t" + name)
EOF
) || found=0
        count=$(printf '%s\n' "$found" | head -n 1)
        if [ "$count" = 1 ]; then
            DEVICE=$(printf '%s\n' "$found" | sed -n 2p | cut -f1)
            DEVICE_NAME=$(printf '%s\n' "$found" | sed -n 2p | cut -f2)
        elif [ "${count:-0}" -gt 1 ] 2>/dev/null; then
            MANY=1
            problem "More than one iPhone is connected. Pick one: AMIKA_DEVICE_ID=<udid> ./resideload.sh"
            printf '%s\n' "$found" | sed -n '2,$p' | sed 's/^/         /' >&2
        fi
    fi
    rm -f "$list"
fi
if [ -z "$DEVICE" ] && [ "$MANY" = 0 ] && [ "$OS" = Darwin ]; then
    problem "No iPhone found. Connect it by cable, unlock it, tap Trust, and turn on Developer Mode (Settings > Privacy & Security). Then run this again."
fi

if [ "$PROBLEMS" -gt 0 ]; then
    if [ "$DRY" = 1 ]; then
        say "Dry run: $PROBLEMS problem(s) above; a real run would stop here. The commands it would run:"
        TEAM=${TEAM:-<AMIKA_TEAM_ID>}
        DEVICE=${DEVICE:-<iPhone udid>}
        if [ -z "$PREFIX" ] || [ "$PREFIX" = com.yourname ]; then PREFIX="<AMIKA_BUNDLE_PREFIX>"; fi
    else
        altstore >&2
        exit 1
    fi
fi

# ------------------------------------------------------------------ build + install
say "Building Amika for ${DEVICE_NAME:-$DEVICE} (team $TEAM, bundle prefix $PREFIX)"
cd "$ROOT"
# Always regenerate when xcodegen is there (a few seconds), so the project matches project.yml after a git pull.
if command -v xcodegen >/dev/null 2>&1 || [ ! -d "$ROOT/AmikaWatch.xcodeproj" ]; then
    run xcodegen generate --spec "$ROOT/project.yml"
fi
run xcodebuild build -project "$ROOT/AmikaWatch.xcodeproj" -scheme AmikaPhone -configuration Debug \
    -destination "id=$DEVICE" -derivedDataPath "$DERIVED" \
    -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
    DEVELOPMENT_TEAM="$TEAM" AMIKA_BUNDLE_PREFIX="$PREFIX" CODE_SIGN_STYLE=Automatic
APP="$DERIVED/Build/Products/Debug-iphoneos/Amika.app"
run xcrun devicectl device install app --device "$DEVICE" "$APP"

if [ "$DRY" = 1 ]; then
    say "Dry run: nothing was built or installed."
    altstore
    exit 0
fi

# ------------------------------------------------------------------ expiry
expiry() {
    # ExpirationDate of an embedded provisioning profile, printed as "YYYY-mm-dd HH:MM UTC (in N days)".
    [ -f "$1" ] || return 1
    security cms -D -i "$1" 2>/dev/null | python3 -c '
import datetime, plistlib, sys
end = plistlib.loads(sys.stdin.buffer.read())["ExpirationDate"].replace(tzinfo=datetime.timezone.utc)
days = (end - datetime.datetime.now(datetime.timezone.utc)).total_seconds() / 86400
print(end.strftime("%Y-%m-%d %H:%M UTC") + " (in %.1f days)" % days)'
}
say ""
say "Installed."
if phone_end=$(expiry "$APP/embedded.mobileprovision"); then
    say "iPhone app expires: $phone_end"
else
    say "iPhone app expiry: could not read the profile (not measured). Xcode > Window > Devices shows it."
fi
for watch_app in "$APP"/Watch/*.app; do
    [ -d "$watch_app" ] || continue
    if watch_end=$(expiry "$watch_app/embedded.mobileprovision"); then say "Watch app expires:  $watch_end"; fi
done
say "Run ./resideload.sh again before then (a day early is safest). Your settings and Bridge key stay."
say "The Watch app installs from the iPhone: if it does not appear, open the Watch app on the iPhone > Available Apps > Amika > Install."
altstore

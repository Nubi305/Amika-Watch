#!/bin/sh
# Re-sideload Amika on your iPhone (and with it the Watch app) with a free Apple ID: every 7 days (spec 21.2, 24.2).
#
#   AMIKA_TEAM_ID=ABCDE12345 AMIKA_BUNDLE_PREFIX=com.yourname ./resideload.sh
#   ./resideload.sh --check        only the cheap checks: the iPhone's and Watch's versions and whether this Xcode
#                                  has developer services for that iOS ("way 1 should work" or not). Changes nothing.
#   ./resideload.sh --dry-run      check and print every command without building or installing anything
#   ./resideload.sh --way-1b       when Xcode has no developer services for the iPhone's iOS: build and sign here,
#                                  make Amika.ipa, install it with pymobiledevice3 or ideviceinstaller (no developer
#                                  disk image needed), else say how with Apple Configurator. docs/INSTALL.md, way 1b.
#   ./resideload.sh --auto-way     way 1 or 1b by the --check verdict (1b only when this Xcode has no developer
#                                  services for the iPhone's iOS), and only when the installed app has 48 hours or
#                                  less left (or no install is on record); the daily agent runs it this way.
#   ./resideload.sh --register-watch   once: builds the Watch app for the Watch itself, so Xcode registers the Watch
#                                  with your free team and the signing profile lists it (docs/INSTALL.md, "The Watch").
#   AMIKA_TEAM_ID=... AMIKA_BUNDLE_PREFIX=... ./resideload.sh --install-agent
#                                  run it by itself: a launchd agent checks daily and at login, and re-installs when
#                                  48 hours or less are left (your values go in its plist in
#                                  ~/Library/LaunchAgents, never in git). ./resideload.sh --remove-agent stops that.
#
# Needs: a Mac with Xcode (signed in to your Apple ID: Xcode > Settings > Accounts), xcodegen (brew install xcodegen),
# the iPhone connected by cable (or on the same Wi-Fi after "Connect via network" in Xcode), unlocked, trusted.
#   AMIKA_TEAM_ID        your team ID (Xcode > Settings > Accounts > your Apple ID > Team ID). Never committed.
#   AMIKA_BUNDLE_PREFIX  a reverse-DNS prefix that is yours, e.g. com.yourname (defaults to Config/Base.xcconfig's,
#                        which must not be the placeholder com.yourname). Keep it the same every week: a new prefix
#                        makes a new app, and the old one's settings stay behind.
#   AMIKA_DEVICE_ID      optional: which iPhone, when more than one is connected (xcrun devicectl list devices).
#   AMIKA_WATCH_ID       optional: the Watch's UDID, when Xcode does not list the Watch (Devices and Simulators).
# It builds AmikaPhone (the Watch app is inside it), installs it with devicectl, and prints the new expiry date.
# Settings and the Bridge key survive a re-sideload (same bundle ID: UserDefaults and Keychain stay).
set -eu

ROOT=$(cd "$(dirname "$0")" && pwd)
DRY=0 AGENT="" CHECK=0 REGISTER=0 WAY=1 WAY_WHY="the default"
for arg in "$@"; do
    case "$arg" in
        --dry-run|-n) DRY=1 ;;
        --check) CHECK=1 ;;
        --register-watch) REGISTER=1 ;;
        --way-1b) WAY=1b WAY_WHY="asked for" ;;
        --auto-way) WAY=auto ;;
        --install-agent) AGENT=install ;;
        --remove-agent) AGENT=remove ;;
        -h|--help) sed -n '2,/^# Settings and the Bridge key/p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $arg (see ./resideload.sh --help)" >&2; exit 1 ;;
    esac
done
OS=${AMIKA_RESIDELOAD_OS:-$(uname -s)}
DERIVED="$ROOT/build/resideload"
PROBLEMS=0
tab=$(printf '\t')

say() { printf '%s\n' "$*"; }
problem() { printf 'PROBLEM  %s\n' "$*" >&2; PROBLEMS=$((PROBLEMS + 1)); }
run() {
    # Prints the command; runs it unless this is a dry run.
    say "+ $*"
    [ "$DRY" = 1 ] || "$@"
}

# ------------------------------------------------------------------ the daily launchd agent
AGENT_LABEL=com.amika.resideload
AGENT_PLIST="$HOME/Library/LaunchAgents/$AGENT_LABEL.plist"
AGENT_LOG="$HOME/Library/Logs/AmikaResideload/resideload.log"
# When the last good install's profile expires (seconds since 1970): --auto-way does nothing while more than 48 h are left.
STATE="$HOME/Library/Application Support/AmikaResideload/installed-until"
RENEW_BELOW=$((48 * 3600))
xml() { printf '%s' "$1" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g'; }
if [ "$AGENT" = remove ]; then
    if [ -f "$AGENT_PLIST" ]; then
        launchctl unload -w "$AGENT_PLIST" >/dev/null 2>&1 || true
        rm -f "$AGENT_PLIST"
        say "removed  $AGENT_PLIST: resideload.sh no longer runs by itself"
    else
        say "ok       no resideload agent installed"
    fi
    exit 0
fi

if [ "$WAY" = auto ] && [ "$CHECK" = 0 ] && [ "$REGISTER" = 0 ] && [ -z "$AGENT" ]; then
    until_s=$(tr -cd '0-9' 2>/dev/null <"$STATE") || until_s=""
    now_s=$(date +%s)
    if [ -n "$until_s" ] && [ $((until_s - now_s)) -gt "$RENEW_BELOW" ]; then
        say "$(date '+%Y-%m-%d %H:%M')  Renewal  not needed: the installed app has $(((until_s - now_s) / 3600)) h left; it re-installs at 48 h or less."
        exit 0
    fi
    if [ -n "$until_s" ]; then
        say "$(date '+%Y-%m-%d %H:%M')  Renewal  due: $(((until_s - now_s) / 3600)) h left (48 h or less)."
    else
        say "$(date '+%Y-%m-%d %H:%M')  Renewal  due: no install on record."
    fi
fi

# ------------------------------------------------------------------ checks (all of them, then stop if any failed)
if [ "$OS" != Darwin ]; then
    problem "This needs a Mac with Xcode (this is $OS). The apps cannot be built or installed from Windows or Linux."
fi
TOOL_PROBLEMS=$PROBLEMS
if ! command -v xcodebuild >/dev/null 2>&1 || ! xcodebuild -version >/dev/null 2>&1; then
    problem "Xcode is missing (or only Apple's command-line tools are selected). ./setup-mac.sh --check says which Xcode this Mac can run and where to get it; open it once, then: sudo xcode-select -s /Applications/Xcode.app"
fi
if [ ! -d "$ROOT/AmikaWatch.xcodeproj" ] && ! command -v xcodegen >/dev/null 2>&1; then
    problem "xcodegen is missing (it makes the Xcode project from project.yml): brew install xcodegen"
fi
TOOL_PROBLEMS=$((PROBLEMS - TOOL_PROBLEMS))  # Xcode / xcodegen only: the agent can be set up before they are installed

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

if [ "$AGENT" = install ]; then
    [ "$((PROBLEMS - TOOL_PROBLEMS))" -eq 0 ] || exit 1
    if [ "$TOOL_PROBLEMS" -gt 0 ]; then
        say "note     the agent is set up, but each run will stop at the problem(s) above until they are fixed."
    fi
    mkdir -p "$(dirname "$AGENT_PLIST")" "$(dirname "$AGENT_LOG")"
    device_env=""
    if [ -n "${AMIKA_DEVICE_ID:-}" ]; then
        device_env="<key>AMIKA_DEVICE_ID</key><string>$(xml "$AMIKA_DEVICE_ID")</string>"
    fi
    if [ -n "${AMIKA_WATCH_ID:-}" ]; then
        device_env="$device_env<key>AMIKA_WATCH_ID</key><string>$(xml "$AMIKA_WATCH_ID")</string>"
    fi
    # launchd's PATH is bare: add the folders where this Mac has xcodegen (or the project is stale after a git pull)
    # and the installers (pip --user puts pymobiledevice3 in ~/Library/Python/3.x/bin).
    agent_path=""
    add_path() { case ":$agent_path:" in *":$1:"*) ;; *) agent_path="${agent_path:+$agent_path:}$1" ;; esac; }
    for tool in xcodegen pymobiledevice3 ideviceinstaller; do
        where=$(command -v "$tool" 2>/dev/null) && case "$where" in /*) add_path "$(dirname "$where")" ;; esac
    done
    for dir in "$HOME/.local/xcodegen/bin" "$HOME"/Library/Python/*/bin; do [ -d "$dir" ] && add_path "$dir"; done
    for dir in /opt/homebrew/bin /usr/local/bin /usr/bin /bin /usr/sbin /sbin; do add_path "$dir"; done
    if ! command -v xcodegen >/dev/null 2>&1 && [ ! -d "$HOME/.local/xcodegen/bin" ]; then
        say "note     xcodegen is not found: install it (docs/INSTALL.md step 4) and run --install-agent again, or each run builds the existing project, which can be older than project.yml."
    fi
    old_umask=$(umask)
    umask 077  # the plist holds your team ID: only you read it
    cat > "$AGENT_PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$AGENT_LABEL</string>
  <key>ProgramArguments</key><array><string>/bin/sh</string><string>$(xml "$ROOT/resideload.sh")</string><string>--auto-way</string></array>
  <key>EnvironmentVariables</key><dict>
    <key>AMIKA_TEAM_ID</key><string>$(xml "$TEAM")</string>
    <key>AMIKA_BUNDLE_PREFIX</key><string>$(xml "$PREFIX")</string>
    $device_env
    <key>PATH</key><string>$(xml "$agent_path")</string>
  </dict>
  <key>StartCalendarInterval</key><dict><key>Hour</key><integer>12</integer><key>Minute</key><integer>17</integer></dict>
  <key>RunAtLoad</key><true/>
  <key>StandardOutPath</key><string>$(xml "$AGENT_LOG")</string>
  <key>StandardErrorPath</key><string>$(xml "$AGENT_LOG")</string>
</dict>
</plist>
EOF
    umask "$old_umask"
    launchctl unload -w "$AGENT_PLIST" >/dev/null 2>&1 || true
    launchctl load -w "$AGENT_PLIST" || { problem "launchctl could not load $AGENT_PLIST"; exit 1; }
    say "ok       resideload.sh --auto-way now runs by itself every day at 12:17, at each login and once now. A Mac asleep"
    say "         at 12:17 runs it when it wakes. It re-installs only when the app has 48 hours or less left (or no install"
    say "         is on record), so the 7 days never run out unnoticed; the iPhone must be reachable then (same Wi-Fi,"
    say "         \"Connect via network\" on in Xcode, unlocked). Each run picks way 1 or 1b and its log says which (\"Way      ...\")."
    say "         Its log: $AGENT_LOG. Check the expiry date there after the first run. Stop: ./resideload.sh --remove-agent"
    exit 0
fi

# The iPhone: AMIKA_DEVICE_ID, else the one connected iPhone devicectl lists.
DEVICE=${AMIKA_DEVICE_ID:-}
DEVICE_NAME=""
DEVICE_OS=""
DEVICE_STATE=""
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
    state = conn.get("pairingState")
    # "unsupported": paired, but this Xcode cannot serve its iOS. Way 1b still installs to it (no devicectl needed).
    if state not in ("paired", "unsupported") or (state == "paired" and conn.get("tunnelState") == "unavailable"):
        continue
    phones.append((hw.get("udid") or d.get("identifier", ""), props.get("name", "iPhone"),
                   str(props.get("osVersionNumber") or ""), state))
print(len(phones))
for udid, name, version, state in phones:
    print(udid + "\t" + name + "\t" + version + "\t" + state)
EOF
) || found=0
        count=$(printf '%s\n' "$found" | head -n 1)
        if [ "$count" = 1 ]; then
            DEVICE=$(printf '%s\n' "$found" | sed -n 2p | cut -f1)
            DEVICE_NAME=$(printf '%s\n' "$found" | sed -n 2p | cut -f2)
            DEVICE_OS=$(printf '%s\n' "$found" | sed -n 2p | cut -f3)
            DEVICE_STATE=$(printf '%s\n' "$found" | sed -n 2p | cut -f4)
        elif [ "${count:-0}" -gt 1 ] 2>/dev/null; then
            MANY=1
            problem "More than one iPhone is connected. Pick one: AMIKA_DEVICE_ID=<udid> ./resideload.sh"
            printf '%s\n' "$found" | sed -n '2,$p' | sed 's/^/         /' >&2
        fi
    fi
    rm -f "$list"
fi
if [ "$DEVICE_STATE" = unsupported ]; then
    say "iPhone   Xcode lists it as \"unsupported\" (this Xcode cannot serve its iOS): way 1b can still install"
fi
if [ -z "$DEVICE" ] && [ "$MANY" = 0 ] && [ "$OS" = Darwin ]; then
    problem "No iPhone found. Connect it by cable, unlock it, tap Trust, and turn on Developer Mode (Settings > Privacy & Security). Then run this again."
fi

# ------------------------------------------------------------------ the cheap checks: can this Xcode serve this iOS?
# Three read-only devicectl calls, seconds each (tools/device_ready.py reads them): the device list (the Watch's
# version too), the Mac's preferred developer disk image (DDI) and the iPhone's DDI services. The failure strings it
# looks for are the ones Apple's forums show (docs/INSTALL.md, "Which way"); a run on the user's devices: not measured.
XCODE_VERSION=$(xcodebuild -version 2>/dev/null | sed -n 's/^Xcode \([0-9.]*\).*/\1/p' | head -n 1) || XCODE_VERSION=""
VERDICT="" VERDICT_LINE="" WATCH_UDID=""
if [ -n "$DEVICE" ] && [ "$OS" = Darwin ] && command -v xcrun >/dev/null 2>&1 && command -v python3 >/dev/null 2>&1; then
    pre=$(mktemp -d)
    xcrun devicectl list devices --quiet --json-output "$pre/devices.json" >/dev/null 2>&1 || true
    xcrun devicectl list preferredDDI --json-output "$pre/preferred.json" >"$pre/preferred.txt" 2>&1 || true
    ddi_status=0
    xcrun devicectl device info ddiServices --device "$DEVICE" --json-output "$pre/ddi.json" >"$pre/ddi.txt" 2>&1 || ddi_status=$?
    ready=$(python3 "$ROOT/tools/device_ready.py" --xcode "$XCODE_VERSION" --devices "$pre/devices.json" \
        --device "$DEVICE" --ddi-services "$pre/ddi.json" --ddi-status "$ddi_status" --ddi-stderr "$pre/ddi.txt" \
        --preferred-ddi "$pre/preferred.json" --preferred-text "$pre/preferred.txt" 2>/dev/null) || ready=""
    rm -rf "$pre"
    while IFS="$tab" read -r kind a b c; do
        case "$kind" in
            iphone) say "iPhone   $b, iOS $c" ;;
            watch) WATCH_UDID=$a; say "Watch    $b, watchOS $c" ;;
            verdict) VERDICT=$a; VERDICT_LINE=$b ;;
        esac
    done <<READY
$ready
READY
    [ -n "$WATCH_UDID" ] || [ -n "${AMIKA_WATCH_ID:-}" ] || say "Watch    not seen by Xcode: its watchOS version not read (it shows up with the iPhone once paired and unlocked)"
    case "$VERDICT" in
        works) say "Verdict  $VERDICT_LINE." ;;
        no-services)
            say "Verdict  $VERDICT_LINE."
            say "         Way 1 (Xcode installs) will likely be refused. Next, in this order (docs/INSTALL.md, \"The order to try\"):"
            say "         1. xcrun devicectl manage ddis update   (fetches the newest developer disk images this Xcode can use;"
            say "            then ./resideload.sh --check again, and follow its new verdict)"
            say "         2. still no developer services: ./resideload.sh --way-1b" ;;
        *) say "Verdict  ${VERDICT_LINE:-devicectl said nothing readable: not known whether way 1 works; try it}." ;;
    esac
fi
WATCH_UDID=${AMIKA_WATCH_ID:-$WATCH_UDID}
if [ "$CHECK" = 1 ]; then
    [ "$PROBLEMS" -eq 0 ] || exit 1
    exit 0
fi

# ------------------------------------------------------------------ once: register the Watch with the free team
if [ "$REGISTER" = 1 ]; then
    if [ -z "$WATCH_UDID" ] && [ "$OS" = Darwin ]; then
        problem "The Watch is not seen by Xcode: wear it, unlock it, keep it near the iPhone, open Xcode > Window > Devices and Simulators until it stops preparing, then run this again. Or name it: AMIKA_WATCH_ID=<the Watch's Identifier there> ./resideload.sh --register-watch"
    fi
    if [ "$PROBLEMS" -gt 0 ] && [ "$DRY" = 0 ]; then exit 1; fi
    cd "$ROOT"
    if command -v xcodegen >/dev/null 2>&1 || [ ! -d "$ROOT/AmikaWatch.xcodeproj" ]; then
        run xcodegen generate --spec "$ROOT/project.yml"
    fi
    # A build with the Watch itself as the run destination is what makes Xcode register a device with the team.
    if ! run xcodebuild build -project "$ROOT/AmikaWatch.xcodeproj" -scheme AmikaWatch -configuration Debug \
            -destination "id=${WATCH_UDID:-<Watch udid>}" -derivedDataPath "$DERIVED" \
            -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
            DEVELOPMENT_TEAM="${TEAM:-<AMIKA_TEAM_ID>}" AMIKA_BUNDLE_PREFIX="${PREFIX:-<AMIKA_BUNDLE_PREFIX>}" CODE_SIGN_STYLE=Automatic; then
        {
            printf 'PROBLEM  Xcode did not build for the Watch, so it may not have registered it. Its own lines are above.\n'
            printf '         Turn on Developer Mode on the Watch (docs/INSTALL.md, "The Watch"), keep it unlocked, and run this again.\n'
            printf '         Still refused (this Xcode may not serve its watchOS: not measured): register it in Xcode by hand, docs/INSTALL.md.\n'
        } >&2
        exit 1
    fi
    say "ok       the Watch build ran with -allowProvisioningDeviceRegistration. Now run ./resideload.sh (or --way-1b):"
    say "         its line \"Profile  lists this Watch\" confirms the Watch is in the signing profile."
    exit 0
fi
if [ "$WAY" = auto ]; then
    case "$VERDICT" in
        no-services) WAY=1b WAY_WHY="chosen: this Xcode has no developer services for this iOS" ;;
        works) WAY=1 WAY_WHY="chosen: way 1 should work" ;;
        *) WAY=1 WAY_WHY="chosen: the verdict was not read, so way 1 is tried" ;;
    esac
fi
say "Way      $WAY ($WAY_WHY)"

if [ "$PROBLEMS" -gt 0 ]; then
    if [ "$DRY" = 1 ]; then
        say "Dry run: $PROBLEMS problem(s) above; a real run would stop here. The commands it would run:"
        TEAM=${TEAM:-<AMIKA_TEAM_ID>}
        DEVICE=${DEVICE:-<iPhone udid>}
        if [ -z "$PREFIX" ] || [ "$PREFIX" = com.yourname ]; then PREFIX="<AMIKA_BUNDLE_PREFIX>"; fi
    else
        exit 1
    fi
fi

# ------------------------------------------------------------------ build + install
say "Building Amika for ${DEVICE_NAME:-$DEVICE} (team $TEAM, bundle prefix $PREFIX)"
say "Xcode ${XCODE_VERSION:-version not read}; the iPhone runs iOS ${DEVICE_OS:-version not read}"
refused() {
    # A build or install that Xcode refused: never silent. $1 is "build" or "install".
    {
        printf 'PROBLEM  Xcode did not %s Amika for this iPhone. Its own lines are above; the last lines that begin "error:" say why.\n' "$1"
        printf '         Xcode %s, iPhone on iOS %s.\n' "${XCODE_VERSION:-version not read}" "${DEVICE_OS:-version not read}"
        printf '         If the error says this iOS or watchOS "is not supported", "may need to be updated", "developer disk\n'
        printf '         image could not be mounted" (12040) or names a missing "device support" or "platform": this Xcode is\n'
        printf '         older than the iPhone or Watch software (whether Xcode 26.3 installs onto iOS 27 is not measured).\n'
        printf '         Next: ./resideload.sh --way-1b (same AMIKA_TEAM_ID and prefix).\n'
        printf '         docs/INSTALL.md, "When Xcode refuses your iPhone or Watch", has each message. Anything else: "When something fails".\n'
    } >&2
    exit 1
}
cd "$ROOT"
# Always regenerate when xcodegen is there (a few seconds), so the project matches project.yml after a git pull.
if command -v xcodegen >/dev/null 2>&1 || [ ! -d "$ROOT/AmikaWatch.xcodeproj" ]; then
    run xcodegen generate --spec "$ROOT/project.yml"
fi
APP="$DERIVED/Build/Products/Debug-iphoneos/Amika.app"
check_profiles() {
    # The profile must list the iPhone (or it will not install) and the Watch (or the Watch app will not run there).
    # A missing device is a PROBLEM (the run ends with exit 1), but the iPhone app is still installed.
    watch_app=""
    for candidate in "$APP"/Watch/*.app; do [ -d "$candidate" ] && watch_app=$candidate; done
    for who in iPhone Watch; do
        if [ "$who" = iPhone ]; then prof="$APP/embedded.mobileprovision" udid=$DEVICE
        else prof="$watch_app/embedded.mobileprovision" udid=$WATCH_UDID; fi
        if [ -z "$udid" ] || [ ! -f "$prof" ]; then say "Profile  whether it lists this $who: not read"; continue; fi
        if security cms -D -i "$prof" 2>/dev/null | python3 -c '
import plistlib, sys
sys.exit(0 if sys.argv[1] in plistlib.loads(sys.stdin.buffer.read()).get("ProvisionedDevices", []) else 1)' "$udid"; then
            say "Profile  lists this $who"
        elif [ "$who" = Watch ]; then
            problem "The signing profile does not list this Watch, so the Watch app will not run there. Once: ./resideload.sh --register-watch (the Watch unlocked, Developer Mode on; docs/INSTALL.md, \"The Watch\"), then run this again."
        else
            problem "The signing profile does not list this iPhone, so Amika will not install there. Open Xcode > Window > Devices and Simulators with the iPhone connected and unlocked, wait until it stops preparing, then run this again."
        fi
    done
}
if [ "$WAY" = 1 ]; then
    run xcodebuild build -project "$ROOT/AmikaWatch.xcodeproj" -scheme AmikaPhone -configuration Debug \
        -destination "id=$DEVICE" -derivedDataPath "$DERIVED" \
        -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
        DEVELOPMENT_TEAM="$TEAM" AMIKA_BUNDLE_PREFIX="$PREFIX" CODE_SIGN_STYLE=Automatic || refused build
    [ "$DRY" = 1 ] || check_profiles
    run xcrun devicectl device install app --device "$DEVICE" "$APP" || refused install
else
    # Way 1b: no run destination (Xcode need not know this iOS), signed with the same free team: the profile lists the
    # devices the team has registered. Then an installer that talks to the iPhone without a developer disk image.
    refused_1b() {
        {
            printf 'PROBLEM  Way 1b stopped at: %s. Its own lines are above.\n' "$1"
            printf '         docs/INSTALL.md, way 1b, lists each message and the next step; past it: way 3 (TestFlight, paid).\n'
        } >&2
        exit 1
    }
    run xcodebuild build -project "$ROOT/AmikaWatch.xcodeproj" -scheme AmikaPhone -configuration Debug \
        -destination "generic/platform=iOS" -derivedDataPath "$DERIVED" \
        -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
        DEVELOPMENT_TEAM="$TEAM" AMIKA_BUNDLE_PREFIX="$PREFIX" CODE_SIGN_STYLE=Automatic || refused_1b "the build"
    IPA="$ROOT/build/Amika.ipa"
    say "+ package $APP into $IPA (Payload/Amika.app, the Watch app inside it)"
    if [ "$DRY" = 0 ]; then
        if ! { rm -rf "$DERIVED/ipa" "$IPA" && mkdir -p "$DERIVED/ipa/Payload" && cp -R "$APP" "$DERIVED/ipa/Payload/" \
                && (cd "$DERIVED/ipa" && zip -qry "$IPA" Payload); }; then
            refused_1b "making Amika.ipa"
        fi
        check_profiles
    fi
    # pymobiledevice3: the command on PATH, else where `pip install --user` puts it (not on PATH), else the module.
    pmd=""
    if command -v pymobiledevice3 >/dev/null 2>&1; then
        pmd=pymobiledevice3
    else
        for candidate in "$HOME"/Library/Python/*/bin/pymobiledevice3; do [ -x "$candidate" ] && pmd=$candidate; done
    fi
    if [ -n "$pmd" ]; then
        run "$pmd" apps install --udid "$DEVICE" "$IPA" || refused_1b "pymobiledevice3 apps install"
    elif python3 -c 'import importlib.util, sys; sys.exit(0 if importlib.util.find_spec("pymobiledevice3") else 1)' 2>/dev/null; then
        run python3 -m pymobiledevice3 apps install --udid "$DEVICE" "$IPA" || refused_1b "pymobiledevice3 apps install"
    elif command -v ideviceinstaller >/dev/null 2>&1; then
        run ideviceinstaller -u "$DEVICE" -i "$IPA" || refused_1b "ideviceinstaller"
    else
        say ""
        say "Amika.ipa is ready: $IPA"
        say "No installer on this Mac. Either:  python3 -m pip install --user pymobiledevice3  then ./resideload.sh --way-1b again,"
        say "or Apple Configurator (free, Mac App Store): select the iPhone > Add > Apps > Choose from my Mac > that file."
        say "Then the Watch app: on the iPhone, the Watch app > Available Apps > Amika > Install."
        [ "$WAY_WHY" = "asked for" ] || { problem "Way 1b made Amika.ipa but has no installer to put it on the iPhone (see above)."; exit 1; }
        [ "$PROBLEMS" -eq 0 ] || exit 1; exit 0
    fi
fi

if [ "$DRY" = 1 ]; then
    say "Dry run: nothing was built or installed."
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
print("%d\t" % end.timestamp() + end.strftime("%Y-%m-%d %H:%M UTC") + " (in %.1f days)" % days)'
}
say ""
say "Installed."
UNTIL=""
if phone_end=$(expiry "$APP/embedded.mobileprovision"); then
    UNTIL=${phone_end%%"$tab"*}
    say "iPhone app expires: ${phone_end#*"$tab"}"
else
    say "iPhone app expiry: could not read the profile (not measured). Xcode > Window > Devices shows it."
fi
for watch_app in "$APP"/Watch/*.app; do
    [ -d "$watch_app" ] || continue
    if watch_end=$(expiry "$watch_app/embedded.mobileprovision"); then
        say "Watch app expires:  ${watch_end#*"$tab"}"
        [ -n "$UNTIL" ] && [ "${watch_end%%"$tab"*}" -lt "$UNTIL" ] && UNTIL=${watch_end%%"$tab"*}
    fi
done
say "Run ./resideload.sh again before then (a day early is safest). Your settings and Bridge key stay."
say "The Watch app installs from the iPhone: if it does not appear, open the Watch app on the iPhone > Available Apps > Amika > Install."
if [ -n "$UNTIL" ] && [ "$PROBLEMS" -eq 0 ]; then
    # What the daily agent reads (--auto-way): not written after a run with problems, so it tries again tomorrow.
    mkdir -p "$(dirname "$STATE")" && printf '%s\n' "$UNTIL" > "$STATE"
fi
if [ ! -f "$AGENT_PLIST" ]; then
    say "To do this by itself (checked daily, re-installed with 48 h left): ./resideload.sh --install-agent (with the same AMIKA_TEAM_ID and AMIKA_BUNDLE_PREFIX)."
fi
if [ "$PROBLEMS" -gt 0 ]; then
    say ""
    say "Installed, but with $PROBLEMS problem(s) above (PROBLEM lines): fix them and run this again."
    exit 1
fi

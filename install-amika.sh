#!/bin/bash
# Amika on your iPhone and Apple Watch, from your Mac, with a free Apple ID (docs/QUICKSTART.md). The options: usage()
# below (--help prints it, also when this ran from the pasted line and there is no file to read).
#
# What it does: looks at the Mac; installs WatchBridge (a third-party tool, MIT, pinned version, SHA-256 checked)
# when it is not in /Applications; gets the newest green build of the app (Amika-unsigned.ipa) and checks it holds
# the iPhone app, the Watch app and the extensions; says whether an iPhone is on USB; opens WatchBridge and shows the
# .ipa in Finder. Your Apple ID and its password never pass through this script: you type them into WatchBridge.
# It stores no secret, sends nothing anywhere, refuses sudo, and downloads only WatchBridge's pinned release file
# and this repository's build. Safe to run again: each step says what it found and does only what is missing.
# Written for the Mac's own /bin/bash 3.2. Tested on Linux with fake Apple tools; on a real Mac: not measured.
set -eu

REPO="Nubi305/Amika-Watch"
# The branch the pasted line and the build come from (the lead flips it to main; docs/QUICKSTART.md must match).
AMIKA_BRANCH="claude/epic-brown-wgr4lg"
# WatchBridge (github.com/AdminZachary/WatchBridge, MIT). Pinned by downloading the release files and hashing them
# (trust on first download: the release publishes no checksums of its own). The one place the tag, sizes and hashes
# live; .github/scripts/test_install_amika.py and the watchbridge-pin workflow read them from here.
WB_VERSION="0.1.8"
WB_READ_ON="2026-12-06"
WB_SIZE_X86_64=14177008
WB_SIZE_ARM64=13127308
WB_SHA_X86_64="9b9701b04c259e74c0acbfc5218a10641abb3b5ec2ed57af1fa578db41fb71a6"
WB_SHA_ARM64="b54776a962fa5fba7afa28ea59a35c8333463600eb1e94a131ccd0d70e301eec"
WB_BASE="https://github.com/AdminZachary/WatchBridge/releases/download"
# The public download (ipa.yml, only when the repository variable AMIKA_PUBLISH_IPA is 1): one rolling prerelease.
PUBLIC_TAG="amika-latest"
GH_BASE="https://github.com"
ARTIFACT="Amika-unsigned-ipa"
IPA_NAME="Amika-unsigned.ipa"
QUICKSTART_URL="https://github.com/$REPO/blob/$AMIKA_BRANCH/docs/QUICKSTART.md"
HANDOVER="Open Amika on the iPhone: it walks you through the rest (her mind, the Watch, the Mac if you want it)."

# Tests only (a fake server and fake folders); never set on a real install.
if [ -n "${AMIKA_TEST_BASE:-}" ]; then
    WB_BASE="$AMIKA_TEST_BASE/wb"
    GH_BASE="$AMIKA_TEST_BASE/gh"
    WB_SHA_X86_64="${AMIKA_TEST_WB_SHA:-$WB_SHA_X86_64}"
    WB_SHA_ARM64="${AMIKA_TEST_WB_SHA:-$WB_SHA_ARM64}"
fi
# Only https, TLS 1.2 or newer (the tests' fake server is plain http on this machine).
SAFE="--proto =https --tlsv1.2"
[ -n "${AMIKA_TEST_BASE:-}" ] && SAFE=""
APPS="${AMIKA_TEST_APPLICATIONS:-/Applications}"
PLISTBUDDY="${AMIKA_TEST_PLISTBUDDY:-/usr/libexec/PlistBuddy}"
WAIT_SECONDS="${AMIKA_TEST_WAIT:-900}"
SUPPORT="$HOME/Library/Application Support/Amika"
AGENT_LABEL="com.amika.install-reminder"
AGENT_PLIST="$HOME/Library/LaunchAgents/$AGENT_LABEL.plist"
REMIND_DAYS=5

usage() {
    cat <<'USAGE'
Amika on your iPhone and Apple Watch, from your Mac, with a free Apple ID (docs/QUICKSTART.md).

  bash <(curl -fsSL https://raw.githubusercontent.com/Nubi305/Amika-Watch/claude/epic-brown-wgr4lg/install-amika.sh)
  ./install-amika.sh                 from a clone: the same
  ./install-amika.sh --check         print what is there and what is missing; changes nothing
  ./install-amika.sh --ipa FILE      use this Amika-unsigned.ipa instead of fetching one
  ./install-amika.sh --yes           answer yes to the one question (installing WatchBridge)
  ./install-amika.sh --remind        a reminder (daily and at login) once the last install is 5 days old
  ./install-amika.sh --no-remind     remove that reminder
  ./install-amika.sh --mac-brain     afterwards, set up this Mac as her bigger brain (./setup-mac.sh)
  ./install-amika.sh --mac-brain-only   only that: Amika is already on the iPhone (the app's "Add my Mac")

After the pasted line, an option goes after the closing bracket: bash <(curl ...) --check
USAGE
}

CHECK=0 YES=0 IPA="" REMIND="" BRAIN=0
while [ $# -gt 0 ]; do
    case "$1" in
        --check) CHECK=1 ;;
        --yes|-y) YES=1 ;;
        --ipa) shift; IPA="${1:-}"; [ -n "$IPA" ] || { echo "--ipa needs a file" >&2; exit 2; } ;;
        --remind) REMIND=on ;;
        --no-remind) REMIND=off ;;
        --mac-brain) BRAIN=1 ;;
        --mac-brain-only) BRAIN=only ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Unknown option: $1 (see --help)" >&2; exit 2 ;;
    esac
    shift
done

say() { printf '%s\n' "$*"; }
stop() { printf '%s\n' "$*" >&2; exit 1; }
sha_of() { shasum -a 256 "$1" | cut -d' ' -f1; }
# Opens a page, an app or a Finder window. AMIKA_TEST_NO_OPEN=1 (the macOS check) prints what it would open instead,
# so a test run launches nothing.
show() {
    if [ "${AMIKA_TEST_NO_OPEN:-}" = 1 ]; then say "(test) would open: $*"; else open "$@" || true; fi
}

if [ "$(id -u)" = 0 ]; then
    stop "Run this as yourself, not with sudo: it only writes to your own folders and /Applications."
fi
OS="${AMIKA_TEST_OS:-$(uname -s)}"
[ "$OS" = Darwin ] || stop "This is for a Mac (found $OS). On a Mac, open Terminal and paste the line again."

# --- the reminder alone ---------------------------------------------------------------------------------------------
remove_agent() {
    if [ -f "$AGENT_PLIST" ]; then
        launchctl unload "$AGENT_PLIST" 2>/dev/null || true
        rm -f "$AGENT_PLIST" "$SUPPORT/remind.sh"
        say "Reminder removed."
    else
        say "No reminder to remove."
    fi
}

install_agent() {
    mkdir -p "$SUPPORT" "$HOME/Library/LaunchAgents"
    # A small script of its own, so the agent works when this one ran from the pasted line (nothing on disk).
    cat > "$SUPPORT/remind.sh.new" <<EOF
#!/bin/bash
# Amika's install reminder (install-amika.sh --remind). Reads only the date of the last install.
last=\$(cat "$SUPPORT/last-install" 2>/dev/null || echo 0)
age=\$(( (\$(date +%s) - last) / 86400 ))
if [ "\$age" -ge $REMIND_DAYS ]; then
    osascript -e 'display notification "Open WatchBridge to renew Amika before 7 days are up." with title "Amika"' || true
    open -a WatchBridge || true
fi
EOF
    chmod 755 "$SUPPORT/remind.sh.new"
    cat > "$AGENT_PLIST.new" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key><string>$AGENT_LABEL</string>
    <key>ProgramArguments</key>
    <array><string>/bin/bash</string><string>$SUPPORT/remind.sh</string></array>
    <key>RunAtLoad</key><true/>
    <key>StartCalendarInterval</key>
    <dict><key>Hour</key><integer>10</integer><key>Minute</key><integer>17</integer></dict>
</dict>
</plist>
EOF
    if [ -f "$AGENT_PLIST" ] && cmp -s "$AGENT_PLIST" "$AGENT_PLIST.new" && cmp -s "$SUPPORT/remind.sh" "$SUPPORT/remind.sh.new"; then
        rm -f "$AGENT_PLIST.new" "$SUPPORT/remind.sh.new"
        say "Reminder already in place (daily and at login, once the install is $REMIND_DAYS days old)."
        return
    fi
    mv "$SUPPORT/remind.sh.new" "$SUPPORT/remind.sh"
    mv "$AGENT_PLIST.new" "$AGENT_PLIST"
    launchctl unload "$AGENT_PLIST" 2>/dev/null || true
    launchctl load "$AGENT_PLIST"
    say "Reminder set: daily and at login, once the install is $REMIND_DAYS days old it opens WatchBridge."
}

if [ "$REMIND" = off ]; then
    remove_agent
    exit 0
fi

mac_brain() {
    here=$(cd "$(dirname "$0")" 2>/dev/null && pwd) || here=""
    if [ -n "$here" ] && [ -x "$here/setup-mac.sh" ]; then
        clone="$here"
    else
        clone="$HOME/Amika-Watch"
        if [ -x "$clone/setup-mac.sh" ]; then
            say "Mac brain: using the clone in $clone."
        else
            git clone --quiet --branch "$AMIKA_BRANCH" "$GH_BASE/$REPO.git" "$clone"
            say "Mac brain: cloned the project into $clone."
        fi
    fi
    (cd "$clone" && ./setup-mac.sh)
}

if [ "$BRAIN" = only ]; then
    [ "$CHECK" = 1 ] && { say "Mac brain: --check changes nothing; setup-mac.sh would run."; exit 0; }
    mac_brain
    exit 0
fi

# --- the Mac --------------------------------------------------------------------------------------------------------
ARCH=$(uname -m)
case "$ARCH" in
    arm64) WB_FILE="WatchBridge-$WB_VERSION-arm64.dmg"; WB_SHA="$WB_SHA_ARM64"; WB_SIZE=$WB_SIZE_ARM64; KIND="Apple silicon" ;;
    x86_64) WB_FILE="WatchBridge-$WB_VERSION-x86_64.dmg"; WB_SHA="$WB_SHA_X86_64"; WB_SIZE=$WB_SIZE_X86_64; KIND="Intel" ;;
    *) stop "Unknown Mac processor: $ARCH." ;;
esac
MACOS=$(sw_vers -productVersion 2>/dev/null || echo unknown)
case "$MACOS" in
    10.*) stop "macOS $MACOS: WatchBridge needs macOS 11 or newer." ;;
esac
say "Mac: macOS $MACOS, $KIND; WatchBridge's file for it: $WB_FILE."

# --- WatchBridge ----------------------------------------------------------------------------------------------------
WB_APP="$APPS/WatchBridge.app"
wb_version() {
    sed -n '/<key>CFBundleShortVersionString<\/key>/{n;s/.*<string>\(.*\)<\/string>.*/\1/p;}' \
        "$WB_APP/Contents/Info.plist" 2>/dev/null | head -n 1
}

if [ -d "$WB_APP" ]; then
    have=$(wb_version)
    say "WatchBridge: in $APPS (version ${have:-unknown}; this script pins $WB_VERSION)."
elif [ ! -w "$APPS" ]; then
    # A standard (not administrator) account cannot add apps to /Applications: say so before anything is downloaded.
    if [ "$CHECK" = 1 ]; then
        say "WatchBridge: not installed, and this account can't add apps to $APPS: run from an administrator account."
    else
        stop "This account can't add apps to $APPS. Log in to an administrator account on this Mac and paste the line again."
    fi
elif [ "$CHECK" = 1 ]; then
    say "WatchBridge: not installed (a run without --check installs $WB_VERSION after asking)."
else
    say "WatchBridge is a third-party tool (MIT licence, version $WB_VERSION) that signs and installs apps with a free Apple ID."
    say "It is ad-hoc signed, with no developer identity, and not notarized by Apple; this script checks the file is the same one we read on $WB_READ_ON (SHA-256)."
    if [ "$YES" != 1 ]; then
        printf 'Install WatchBridge %s in %s? [y/N] ' "$WB_VERSION" "$APPS"
        answer=""
        read -r answer || true
        case "$answer" in y|Y|yes|YES) ;; *) stop "Not installed. Run again when you want it." ;; esac
    fi
    work=$(mktemp -d "${TMPDIR:-/tmp}/amika-wb.XXXXXX")
    MOUNTED=0
    # On any exit, a failed copy included: detach the image first (never rm -rf over a mounted image), then tidy up.
    cleanup_wb() {
        if [ "$MOUNTED" = 1 ]; then
            hdiutil detach "$work/mnt" >/dev/null 2>&1 || hdiutil detach -force "$work/mnt" >/dev/null 2>&1 || return 0
        fi
        rm -rf "$work" "$APPS/WatchBridge.app.partial"
    }
    trap cleanup_wb EXIT
    # shellcheck disable=SC2086
    curl -fsSL $SAFE -o "$work/$WB_FILE" "$WB_BASE/v$WB_VERSION/$WB_FILE" \
        || stop "Could not download WatchBridge. Check the internet connection and run again."
    got=$(sha_of "$work/$WB_FILE")
    size=$(wc -c < "$work/$WB_FILE" | tr -d ' ')
    [ -n "${AMIKA_TEST_BASE:-}" ] && WB_SIZE=$size  # the fake server's file
    if [ "$got" != "$WB_SHA" ] || [ "$size" != "$WB_SIZE" ]; then
        rm -rf "$work"
        stop "WatchBridge's file is not the pinned one ($size bytes, SHA-256 $got; expected $WB_SIZE bytes, $WB_SHA). Nothing was installed."
    fi
    hdiutil attach -nobrowse -readonly -mountpoint "$work/mnt" "$work/$WB_FILE" >/dev/null
    MOUNTED=1
    [ -d "$work/mnt/WatchBridge.app" ] || stop "The disk image has no WatchBridge.app. Nothing was installed."
    # A copy that failed on an earlier run leaves .partial behind; cp -R would then copy INTO it (a nested app).
    rm -rf "$APPS/WatchBridge.app.partial"
    cp -R "$work/mnt/WatchBridge.app" "$APPS/WatchBridge.app.partial"
    hdiutil detach "$work/mnt" >/dev/null
    MOUNTED=0
    mv "$APPS/WatchBridge.app.partial" "$WB_APP"
    say "WatchBridge $WB_VERSION installed in $APPS (SHA-256 checked)."
    say "If macOS says it can't open WatchBridge: System Settings > Privacy & Security > Open Anyway (macOS 11 and 12: System Preferences > Security & Privacy > General)."
fi

# --- the app (.ipa) -------------------------------------------------------------------------------------------------
check_ipa() {
    list=$(unzip -Z1 "$1" 2>/dev/null) || { say "  not a zip file"; return 1; }
    ok=0
    printf '%s\n' "$list" | grep -Eq '^Payload/[^/]+\.app/Info\.plist$' || { say "  no iPhone app (Payload/*.app)"; ok=1; }
    printf '%s\n' "$list" | grep -Eq '^Payload/[^/]+\.app/Watch/[^/]+\.app/Info\.plist$' || { say "  no Watch app (Watch/*.app)"; ok=1; }
    printf '%s\n' "$list" | grep -Eq '^Payload/[^/]+\.app/PlugIns/[^/]+\.appex/Info\.plist$' || { say "  no iPhone widgets (PlugIns/*.appex)"; ok=1; }
    printf '%s\n' "$list" | grep -Eq '^Payload/[^/]+\.app/Watch/[^/]+\.app/PlugIns/[^/]+\.appex/Info\.plist$' || { say "  no complication (Watch/*.app/PlugIns/*.appex)"; ok=1; }
    return $ok
}

# The iPhone app's bundle ID, read from Payload/*.app/Info.plist with PlistBuddy (any macOS); empty if unreadable.
bundle_id() {
    plist=$(unzip -Z1 "$1" 2>/dev/null | grep -E '^Payload/[^/]+\.app/Info\.plist$' | head -n 1 || true)
    [ -n "$plist" ] || return 0
    tmp=$(mktemp "${TMPDIR:-/tmp}/amika-info.XXXXXX")
    if unzip -p "$1" "$plist" > "$tmp" 2>/dev/null; then
        "$PLISTBUDDY" -c "Print :CFBundleIdentifier" "$tmp" 2>/dev/null || true
    fi
    rm -f "$tmp"
}

IPA_DIR="$SUPPORT/ipa"
SOURCE=""
fetch_with_gh() {
    command -v gh >/dev/null 2>&1 || return 1
    gh auth status >/dev/null 2>&1 || return 1
    runs=$(gh api "repos/$REPO/actions/workflows/ipa.yml/runs?status=success&branch=$AMIKA_BRANCH&per_page=20" \
        --jq '.workflow_runs[].id' 2>/dev/null) || return 1
    for run in $runs; do
        alive=$(gh api "repos/$REPO/actions/runs/$run/artifacts" \
            --jq ".artifacts[] | select(.name == \"$ARTIFACT\" and .expired == false) | .id" 2>/dev/null || true)
        [ -n "$alive" ] || continue
        if [ -f "$IPA_DIR/run-$run/$IPA_NAME" ]; then
            IPA="$IPA_DIR/run-$run/$IPA_NAME"; SOURCE="the newest green build, run $run (already downloaded)"
            return 0
        fi
        [ "$CHECK" = 1 ] && { SOURCE="gh: run $run would be downloaded"; return 0; }
        mkdir -p "$IPA_DIR"
        rm -rf "$IPA_DIR/run-$run.partial"
        gh run download "$run" -R "$REPO" -n "$ARTIFACT" -D "$IPA_DIR/run-$run.partial" >/dev/null || return 1
        mv "$IPA_DIR/run-$run.partial" "$IPA_DIR/run-$run"
        IPA="$IPA_DIR/run-$run/$IPA_NAME"; SOURCE="the newest green build, run $run, with gh"
        return 0
    done
    say "gh: no green IPA run on $AMIKA_BRANCH still has its build (builds are kept 30 days): ask for a new build."
    return 1
}

fetch_public() {
    url="$GH_BASE/$REPO/releases/download/$PUBLIC_TAG"
    # shellcheck disable=SC2086
    sums=$(curl -fsSL $SAFE "$url/$IPA_NAME.sha256" 2>/dev/null) || return 1
    want=$(printf '%s' "$sums" | cut -d' ' -f1)
    if [ -f "$IPA_DIR/public/$IPA_NAME" ] && [ "$(sha_of "$IPA_DIR/public/$IPA_NAME")" = "$want" ]; then
        IPA="$IPA_DIR/public/$IPA_NAME"; SOURCE="the public download (already downloaded, SHA-256 checked)"
        return 0
    fi
    [ "$CHECK" = 1 ] && { SOURCE="the public download would be downloaded"; return 0; }
    mkdir -p "$IPA_DIR/public"
    # shellcheck disable=SC2086
    curl -fsSL $SAFE -o "$IPA_DIR/public/$IPA_NAME.partial" "$url/$IPA_NAME" || { rm -f "$IPA_DIR/public/$IPA_NAME.partial"; return 1; }
    if [ "$(sha_of "$IPA_DIR/public/$IPA_NAME.partial")" != "$want" ]; then
        rm -f "$IPA_DIR/public/$IPA_NAME.partial"
        stop "The public download does not match its published SHA-256. Nothing was kept."
    fi
    mv "$IPA_DIR/public/$IPA_NAME.partial" "$IPA_DIR/public/$IPA_NAME"
    IPA="$IPA_DIR/public/$IPA_NAME"; SOURCE="the public download (SHA-256 checked)"
}

# What the browser may leave in Downloads: the artifact's zip (a second download is "Amika-unsigned-ipa (1).zip" or
# "-2.zip"), the .ipa itself (Safari's "Open safe files after downloading" unzips the zip and bins it; the .ipa then
# keeps the build's own date, so only "was not there before" finds it), or a folder holding it.
downloads() {
    for f in "$HOME/Downloads/$ARTIFACT"*.zip "$HOME/Downloads/Amika-unsigned"*.ipa "$HOME/Downloads/$ARTIFACT"*/"$IPA_NAME"; do
        [ -f "$f" ] && printf '%s\n' "$f"
    done
    return 0
}

fetch_in_browser() {
    page="$GH_BASE/$REPO/actions/workflows/ipa.yml?query=branch%3A$AMIKA_BRANCH+is%3Asuccess"
    if [ "$CHECK" = 1 ]; then SOURCE="the browser (no gh signed in, no public download)"; return 0; fi
    mkdir -p "$SUPPORT"
    before="$SUPPORT/.downloads-before"
    downloads > "$before"
    say "Opening the build page (needs your GitHub login): click the newest green run, then $ARTIFACT at the bottom."
    say "Waiting for it in Downloads..."
    show "$page"
    found="" waited=0
    while [ "$waited" -lt "$WAIT_SECONDS" ]; do
        # Nothing there before (the usual first time): every file is new. An empty pattern file is not asked of
        # grep, whose answer to it differs between versions.
        if [ -s "$before" ]; then
            found=$(downloads | grep -Fxv -f "$before" | head -n 1 || true)
        else
            found=$(downloads | head -n 1 || true)
        fi
        if [ -n "$found" ]; then
            # Still being written (or unzipped)? Take it once its size holds for one poll.
            size1=$(wc -c < "$found" | tr -d ' ')
            sleep 2; waited=$((waited + 2))
            if [ -f "$found" ] && [ "$(wc -c < "$found" | tr -d ' ')" = "$size1" ]; then break; fi
            found=""
            continue
        fi
        sleep 2; waited=$((waited + 2))
    done
    rm -f "$before"
    [ -n "$found" ] || stop "No new $ARTIFACT.zip or $IPA_NAME arrived in Downloads. Run again with --ipa <file> once you have it (none left: ask for a new build)."
    say "Found in Downloads: ${found#"$HOME/Downloads/"}"
    mkdir -p "$IPA_DIR/browser"
    rm -f "$IPA_DIR/browser/$IPA_NAME"
    case "$found" in
        *.zip) unzip -o -q "$found" "$IPA_NAME" -d "$IPA_DIR/browser" || stop "${found##*/} has no $IPA_NAME." ;;
        *) cp "$found" "$IPA_DIR/browser/$IPA_NAME" ;;
    esac
    IPA="$IPA_DIR/browser/$IPA_NAME"; SOURCE="your browser download"
}

if [ -n "$IPA" ]; then
    [ -f "$IPA" ] || stop "No file at $IPA."
    SOURCE="the file you gave (--ipa)"
else
    fetch_with_gh || fetch_public || fetch_in_browser
fi
if [ "$CHECK" = 1 ] && [ ! -f "${IPA:-/nonexistent}" ]; then
    say "The app: from $SOURCE."
else
    if ! check_ipa "$IPA"; then
        stop "This .ipa is not a whole Amika build (above). Use the IPA workflow's Amika-unsigned.ipa."
    fi
    # A build made without a bundle prefix keeps Config/Base.xcconfig's placeholder; it cannot install as Amika.
    BUNDLE=$(bundle_id "$IPA")
    case "$BUNDLE" in
        com.yourname.*) stop "This build has the placeholder bundle ID $BUNDLE (it was built without a bundle prefix), so it can't install. Use a newer build, or ask for one." ;;
    esac
    say "The app: $IPA_NAME from $SOURCE; it holds the iPhone app, the Watch app, the widgets and the complication${BUNDLE:+ (bundle ID $BUNDLE)}."
fi

# Builds kept by earlier runs: only the one in use stays. Only inside $IPA_DIR, and only when the one in use is there.
if [ "$CHECK" != 1 ] && [ -d "$IPA_DIR" ]; then
    case "$IPA" in
        "$IPA_DIR"/*/"$IPA_NAME")
            keep="${IPA%/"$IPA_NAME"}"
            removed=0
            for old in "$IPA_DIR"/*; do
                if [ -e "$old" ] && [ "$old" != "$keep" ]; then rm -rf "$old"; removed=$((removed + 1)); fi
            done
            [ "$removed" = 0 ] || say "Removed $removed older build(s) from $IPA_DIR."
            ;;
    esac
fi

# --- the devices ----------------------------------------------------------------------------------------------------
usb=$( (system_profiler SPUSBHostDataType 2>/dev/null; system_profiler SPUSBDataType 2>/dev/null) || true)
if printf '%s\n' "$usb" | grep -q "iPhone"; then
    say "iPhone: on USB."
else
    say "iPhone: not on USB. Plug it into this Mac with its cable, unlock it and tap Trust."
fi

if [ "$CHECK" = 1 ]; then
    if [ -f "$AGENT_PLIST" ]; then say "Reminder: on."; else say "Reminder: off (--remind turns it on)."; fi
    last=$(cat "$SUPPORT/last-install" 2>/dev/null || true)
    if [ -n "$last" ]; then say "Last hand-over: $(( ($(date +%s) - last) / 86400 )) days ago."; fi
    say "Nothing was changed (--check)."
    exit 0
fi

# --- hand over ------------------------------------------------------------------------------------------------------
mkdir -p "$SUPPORT"
date +%s > "$SUPPORT/last-install"
if [ "$REMIND" = on ]; then install_agent; fi
# WatchBridge $WB_VERSION takes no file on its command line and has no URL scheme (its source at that tag): it is
# opened, and the .ipa is shown in Finder for you to choose.
show "$WB_APP"
show -R "$IPA"
printf '%s' "$IPA" | pbcopy 2>/dev/null || true
say "Now, in WatchBridge and on the iPhone:"
say "  1. In WatchBridge, sign in with your spare Apple ID (never your main one)."
say "  2. Choose $IPA_NAME: in the file window press Cmd-Shift-G, then Cmd-V (its path is copied), then install."
say "  3. On the iPhone: turn on Developer Mode when asked, then Settings > General > VPN & Device Management > your spare Apple ID > Trust."
say "  4. $HANDOVER"

[ "$BRAIN" = 1 ] || say "Every 7 days: open WatchBridge to renew (--remind reminds you). Her bigger brain on this Mac: run again with --mac-brain."
say "Step by step: $QUICKSTART_URL"
if [ "$BRAIN" = 1 ]; then mac_brain; fi

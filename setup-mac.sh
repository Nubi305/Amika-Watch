#!/bin/bash
# Amika on your Mac, in one command. docs/INSTALL.md walks through it.
#
#   ./setup-mac.sh                  set everything up, or check an existing setup (a second run changes nothing)
#   ./setup-mac.sh --check          only look: print what works and the one next step; changes nothing
#   ./setup-mac.sh --tier NAME      choose what runs instead of letting the script pick: a, b-hybrid or b-lite
#   ./setup-mac.sh --keep-awake on  keep the Mac awake while it is on the charger (off unless you ask; "off" undoes it)
#   ./setup-mac.sh --yes            ask nothing: downloads the language model and starts a Homebrew Ollama, but never
#                                   accepts her voice license for you, never turns keep-awake on and never opens an app
#   ./setup-mac.sh --skip-model     do not download a language model     --skip-voice   do not install her voice
#   ./setup-mac.sh --art-pack ZIP   give Amika her own look: unpack the private art pack you were given (a .zip) into
#                                   your Library, owner-only, and point the Bridge at it; never into this folder
#   ./setup-mac.sh --uninstall      remove the login items this script added (your data and downloads stay)
#   ./setup-mac.sh --web-search on  her own private web search: SearXNG on this Mac only, at a pinned commit, as a
#                                   login item (off unless you ask; "off" removes it; DuckDuckGo is her fallback)
#   ./setup-mac.sh --browser on     her own browser for your sites (Playwright's Chromium, pinned): you sign in once
#                                   in its window; read-only and rare (docs/WEB_EYES.md). "off" removes its sign-ins
#
# What it does, in order: looks at this Mac (chip, memory, macOS) and says what it can run; installs the Bridge with
# amika-watch-bridge/install.sh (a login item); checks for Ollama and tells you how to install it if it is missing
# (it never installs an app); downloads the free local language model for this Mac with "ollama pull"; installs her
# voice with OpenAmika's own scripts/setup_tts.py at a pinned commit (you type yes to her personal-use license
# yourself); installs her brain as a login item; then prints, line by line, what works (with the Xcode this Mac
# needs for the iPhone and Watch apps, and the iPhone and Watch that Xcode sees) and the one next step.
# Never run it with sudo. Written and tested on Linux against fakes of the Mac's tools: a run on a real Mac is
# not measured yet.
set -eu
umask 077

ROOT=$(cd "$(dirname "$0")" && pwd)
BRIDGE_DIR="$ROOT/amika-watch-bridge"
BRAIN_DIR="$ROOT/amika-brain"

# ------------------------------------------------------------------ what is pinned
# OpenAmika, read at this commit (docs/OPENAMIKA_API.md, docs/OPENAMIKA_ON_MAC.md). Never a floating "main".
OA_URL="https://github.com/zeekk0/OpenAmika"
OA_COMMIT="eaf2a641ca4e324a7617e4ee5f0f3e134b306402"
# Free local models only (rule R-001): no cloud model, no key. Download sizes are Ollama's to state: not measured here.
# The small brain's models follow amika-brain/amika_brain/hardware.py (by memory); setup-mac.sh hands the brain its
# pick in config.json, so the two cannot disagree.
MODEL_A="gemma3:27b"        # real OpenAmika needs 27B or more (its README, "Fully Local")
MODEL_8GB="gemma3:4b"       # under 12 GB of memory
MODEL_16GB="qwen3:8b"       # 12 to 19 GB
MODEL_24GB="gemma3:12b"     # 20 GB or more
MODEL_INTEL="gemma3:4b"     # an Intel Mac, whatever its memory: Ollama runs it on the processor only (D-61)
# The apps (docs/DECISIONS.md D-61): built with Xcode 26.3, which needs macOS Sequoia 15.6 or newer; Xcode 26.4 and
# later need macOS Tahoe 26.2, and the App Store offers only the newest Xcode. They need iOS and watchOS 26.0.
XCODE_BUILT_WITH="26.3"
XCODE_NEEDS_MACOS="15.6"
XCODE_NEWEST_NEEDS_MACOS="26.2"
APPS_NEED_OS="26.0"
XCODE_DOWNLOADS="https://developer.apple.com/download/all/?q=Xcode%2026.3"
OLLAMA_URL="http://127.0.0.1:11434"
OLLAMA_DOWNLOAD="https://ollama.com/download/mac"
BRAIN_URL="http://127.0.0.1:5202"
VOICE_URL="http://127.0.0.1:8002"
BRIDGE_EXAMPLE_TRIAGE_MODEL="qwen2.5:7b"   # OLLAMA_MODEL in the Bridge's .env.example
BRIDGE_EXAMPLE_VISION_MODEL="qwen2.5vl:7b" # VISION_MODEL in the Bridge's .env.example
BRIDGE_EXAMPLE_TALK_TIMEOUT="10"           # TALK_TIMEOUT_S in the Bridge's .env.example (seconds the Bridge waits for her reply)
VISION_TIMEOUT_INTEL="120"                  # Look on an Intel Mac (docs/LOOK.md): from the Intel runner's Look numbers, not measured on yours
BRIDGE_EXAMPLE_VISION_TIMEOUT="10"         # VISION_TIMEOUT_S in the Bridge's .env.example (seconds a Look may take there)
TALK_TIMEOUT_INTEL="30"                    # on an Intel Mac: replies took 15.6-17.9 s on GitHub's 4-core Intel runner (run 47023882878), not measured on yours
# Ollama's own server settings on an Intel Mac (docs/DECISIONS.md D-71, D-72): her model stays loaded, with her
# context window, in one slot (a second slot cost 737 MB for no measured gain, run 47012242010).
OLLAMA_SETTINGS="OLLAMA_KEEP_ALIVE=-1 OLLAMA_CONTEXT_LENGTH=4096 OLLAMA_NUM_PARALLEL=1"
# Where the Ollama app writes its log; its "server config" line says which settings the running Ollama started with.
OLLAMA_LOG=${AMIKA_OLLAMA_LOG:-$HOME/.ollama/logs/server.log}

# ------------------------------------------------------------------ where things go (all of it is listed to you)
AGENTS_DIR="$HOME/Library/LaunchAgents"
SUPPORT_DIR="$HOME/Library/Application Support/Amika"
BRAIN_HOME="$HOME/Library/Application Support/AmikaBrain"   # amika-brain's own data folder (its default)
LOG_DIR="$HOME/Library/Logs/Amika"
OA_DIR="$SUPPORT_DIR/openamika"
ENGINE_DIR="$OA_DIR/vendor/tts-engine"
TIER_FILE="$SUPPORT_DIR/tier"
# Her private art (D-009: never in git, never uploaded). Outside this checkout, so "git clean" and a fresh clone keep
# it; the Bridge's Delete All does not touch it either (it is her look, not your data).
ART_DIR="$SUPPORT_DIR/art"
ART_MARK="$SUPPORT_DIR/art-pack.sha256"
ART_ZIP_DEFAULT="$HOME/Downloads/amika-art-pack.zip"
L_BRIDGE=com.amika.bridge
L_BRAIN=com.amika.brain
L_VOICE=com.amika.voice
L_OPENAMIKA=com.amika.openamika
L_AWAKE=com.amika.awake
L_OLLAMA_ENV=com.amika.ollama-env
L_SEARXNG=com.amika.searxng
# web-eyes (docs/WEB_EYES.md): SearXNG (AGPL-3.0, its own process, never linked into Amika) at this commit, on
# 127.0.0.1 only; Playwright (Apache-2.0) at this version, its Chromium fetched by Playwright itself.
SEARXNG_COMMIT=8394d4f5bd83c6ef9487d03c2eace3f5b71047f7
SEARXNG_PORT=8888
SEARXNG_DIR="$HOME/Library/Application Support/Amika/searxng"
PLAYWRIGHT_PIN=playwright==1.66.0

CHECK=0 YES=0 SKIP_MODEL=0 SKIP_VOICE=0 UNINSTALL=0 WANT_TIER="" AWAKE="" ART_ZIP="" WEB_SEARCH="" BROWSER=""
while [ $# -gt 0 ]; do
    case "$1" in
        --check) CHECK=1 ;;
        --yes|-y) YES=1 ;;
        --skip-model) SKIP_MODEL=1 ;;
        --skip-voice) SKIP_VOICE=1 ;;
        --uninstall) UNINSTALL=1 ;;
        --tier) [ $# -ge 2 ] || { echo "--tier needs a value: a, b-hybrid or b-lite" >&2; exit 1; }; shift; WANT_TIER=$1 ;;
        --tier=*) WANT_TIER=${1#--tier=} ;;
        --keep-awake) [ $# -ge 2 ] || { echo "--keep-awake needs a value: on or off" >&2; exit 1; }; shift; AWAKE=$1 ;;
        --keep-awake=*) AWAKE=${1#--keep-awake=} ;;
        --art-pack) [ $# -ge 2 ] || { echo "--art-pack needs a value: the path of amika-art-pack.zip" >&2; exit 1; }; shift; ART_ZIP=$1 ;;
        --art-pack=*) ART_ZIP=${1#--art-pack=} ;;
        --web-search) [ $# -ge 2 ] || { echo "--web-search needs a value: on or off" >&2; exit 1; }; shift; WEB_SEARCH=$1 ;;
        --web-search=*) WEB_SEARCH=${1#--web-search=} ;;
        --browser) [ $# -ge 2 ] || { echo "--browser needs a value: on or off" >&2; exit 1; }; shift; BROWSER=$1 ;;
        --browser=*) BROWSER=${1#--browser=} ;;
        -h|--help) sed -n '2,26p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $1 (see ./setup-mac.sh --help)" >&2; exit 1 ;;
    esac
    shift
done
case "$WANT_TIER" in ""|a|b-hybrid|b-lite) ;; *) echo "--tier takes a, b-hybrid or b-lite (not '$WANT_TIER')" >&2; exit 1 ;; esac
case "$AWAKE" in ""|on|off) ;; *) echo "--keep-awake takes on or off (not '$AWAKE')" >&2; exit 1 ;; esac
case "$WEB_SEARCH" in ""|on|off) ;; *) echo "--web-search takes on or off (not '$WEB_SEARCH')" >&2; exit 1 ;; esac
case "$BROWSER" in ""|on|off) ;; *) echo "--browser takes on or off (not '$BROWSER')" >&2; exit 1 ;; esac
if [ "$CHECK" = 1 ] && { [ "$UNINSTALL" = 1 ] || [ -n "$AWAKE" ] || [ -n "$ART_ZIP" ] || [ -n "$WEB_SEARCH" ] || [ -n "$BROWSER" ]; }; then
    echo "--check only looks and changes nothing: run it without --uninstall, --keep-awake, --art-pack, --web-search or --browser." >&2; exit 1
fi

say() { printf '%s\n' "$*"; }
step() { printf '\n== %s\n' "$*"; }
fail() { printf 'PROBLEM  %s\n' "$*" >&2; exit 1; }
xml() { printf '%s' "$1" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g'; }
http_ok() { curl -fsS -m 4 -o /dev/null "$1" 2>/dev/null; }
# After a Bridge restart: waits until it answers, at most AMIKA_SETUP_WAIT seconds (40). The Bridge reads its .env and
# loads its models when it starts, so a check made right after a restart finds nothing on the port. Never fails:
# "What works now" says what it finds.
wait_for_bridge() {
    waited=0
    while [ "$waited" -lt "${AMIKA_SETUP_WAIT:-40}" ] && ! http_ok "http://127.0.0.1:$BRIDGE_PORT/health"; do sleep 2; waited=$((waited + 2)); done
    return 0
}

# Questions go to you only in a Terminal window, and never with --yes.
INTERACTIVE=0
if [ "$YES" = 0 ] && [ -t 0 ]; then INTERACTIVE=1; fi
# ask "question" default(y|n): 0 for yes. Without a Terminal (or with --yes) the answer is $3, else the default.
ask() {
    if [ "$INTERACTIVE" = 0 ]; then [ "${3:-$2}" = y ]; return; fi
    hint="[y/N]"; [ "$2" = y ] && hint="[Y/n]"
    printf '%s %s ' "$1" "$hint"
    read -r answer || answer=""
    case "$answer" in y|Y|yes|YES|Yes) return 0 ;; n|N|no|NO|No) return 1 ;; *) [ "$2" = y ] ;; esac
}

# ------------------------------------------------------------------ 0. never as root, only on a Mac
if [ "$(id -u)" = 0 ]; then
    fail "Do not run this with sudo or as root: Amika belongs to your own account (her login items, her key and her memory would end up owned by root). Run:  ./setup-mac.sh"
fi
OS=$(uname -s)
if [ "$OS" != Darwin ]; then
    fail "This script is for a Mac (this is $OS). On Windows or Linux see the end of docs/INSTALL.md."
fi

# ------------------------------------------------------------------ 1. this Mac
ARCH=$(uname -m)
MEM_BYTES=$(sysctl -n hw.memsize 2>/dev/null || echo 0)
case "$MEM_BYTES" in ""|*[!0-9]*) MEM_BYTES=0 ;; esac
MEM_GB=$(( (MEM_BYTES + 536870912) / 1073741824 ))
MACOS=$(sw_vers -productVersion 2>/dev/null || echo "")
MACOS_MAJOR=${MACOS%%.*}
case "$MACOS_MAJOR" in ""|*[!0-9]*) MACOS_MAJOR=0 ;; esac
CHIP="Intel"
if [ "$ARCH" = arm64 ]; then
    CHIP="Apple Silicon"
elif [ "$(sysctl -n hw.optional.arm64 2>/dev/null || echo 0)" = 1 ]; then
    fail "This Terminal runs under Rosetta (it reports $ARCH on an Apple Silicon Mac), and her voice needs the Mac's own arm64 mode. In Finder: Applications > Utilities > Terminal > File > Get Info, untick 'Open using Rosetta', open a new Terminal window and run ./setup-mac.sh again."
fi

CAN_HYBRID=0 CAN_A=0
if [ "$CHIP" = "Apple Silicon" ] && [ "$MACOS_MAJOR" -ge 14 ]; then
    [ "$MEM_GB" -ge 16 ] && CAN_HYBRID=1
    [ "$MEM_GB" -ge 32 ] && CAN_A=1
fi
why_not() {
    # Why tier $1 is not offered on this Mac, in one sentence.
    need=16; [ "$1" = a ] && need=32
    if [ "$CHIP" != "Apple Silicon" ]; then echo "OpenAmika's voice engine has no build for Intel Macs"
    elif [ "$MACOS_MAJOR" -lt 14 ]; then echo "her voice engine needs macOS 14 or newer (this is ${MACOS:-unknown})"
    elif [ "$MEM_GB" = 0 ]; then echo "this Mac's memory could not be read"
    else echo "it needs $need GB of memory or more (this Mac has $MEM_GB GB)"; fi
}
AUTO_TIER=b-lite
[ "$CAN_HYBRID" = 1 ] && AUTO_TIER=b-hybrid
SAVED_TIER=""
[ -f "$TIER_FILE" ] && SAVED_TIER=$(head -n 1 "$TIER_FILE" | tr -d ' \r\n')
TIER=${WANT_TIER:-${SAVED_TIER:-$AUTO_TIER}}
case "$TIER" in
    a) [ "$CAN_A" = 1 ] || { [ -n "$WANT_TIER" ] && fail "Option A (real OpenAmika) cannot run here: $(why_not a). Run ./setup-mac.sh without --tier."; TIER=$AUTO_TIER; } ;;
    b-hybrid) [ "$CAN_HYBRID" = 1 ] || { [ -n "$WANT_TIER" ] && fail "B-hybrid cannot run here: $(why_not b-hybrid). Run ./setup-mac.sh without --tier."; TIER=$AUTO_TIER; } ;;
    b-lite) ;;
    *) TIER=$AUTO_TIER ;;
esac
CLOUD_REFUSED=""
pick_model() {
    if [ "$TIER" = a ]; then MODEL=$MODEL_A
    elif [ "$CHIP" = Intel ]; then MODEL=$MODEL_INTEL
    elif [ "$MEM_GB" -lt 12 ]; then MODEL=$MODEL_8GB
    elif [ "$MEM_GB" -lt 20 ]; then MODEL=$MODEL_16GB
    else MODEL=$MODEL_24GB; fi
    # A model you put in her brain's config.json yourself wins over the pick.
    if [ "$TIER" != a ] && [ -f "$BRAIN_HOME/config.json" ]; then
        chosen=$(sed -n 's/.*"model"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$BRAIN_HOME/config.json" | head -n 1)
        # Free local models only: a "-cloud" or ":cloud" name is Ollama's paid cloud, which the Bridge refuses too.
        case "$(printf '%s' "$chosen" | tr '[:upper:]' '[:lower:]')" in
            "") ;;
            *-cloud|*:cloud|*-cloud:*) CLOUD_REFUSED=$chosen ;;
            *) MODEL=$chosen ;;
        esac
    fi
}
pick_model

tier_name() {
    case "$1" in
        a) echo "Option A: real OpenAmika (her full memory and character) with a 27B language model" ;;
        b-hybrid) echo "B-hybrid: her own voice, with this project's brain on a small language model" ;;
        *) echo "B-lite: this project's brain on a small language model, with a stock voice (not her own)" ;;
    esac
}

step "This Mac"
say "chip     $CHIP ($ARCH)"
if [ "$MEM_GB" = 0 ]; then say "memory   could not be read (sysctl hw.memsize gave nothing)"; else say "memory   $MEM_GB GB"; fi
say "macOS    ${MACOS:-could not be read}"
say ""
say "What it can run:"
if [ "$CAN_A" = 1 ]; then say "  yes  $(tier_name a)   [./setup-mac.sh --tier a; its authors call macOS untested]"
else say "  no   Option A, real OpenAmika: $(why_not a)"; fi
if [ "$CAN_HYBRID" = 1 ]; then say "  yes  $(tier_name b-hybrid)"
else say "  no   B-hybrid, her own voice: $(why_not b-hybrid)"; fi
say "  yes  $(tier_name b-lite)"
say ""
say "Setting up: $(tier_name "$TIER")"
say "Language model: $MODEL (free, runs on this Mac with Ollama; nothing is sent to a cloud)"
if [ -n "$CLOUD_REFUSED" ]; then
    say "note     her brain's config.json names $CLOUD_REFUSED: that is a cloud model, not one that runs on this Mac. This"
    say "         project uses free local models only, so it is not downloaded or used; change it in $BRAIN_HOME/config.json."
fi
if [ "$MACOS_MAJOR" -gt 0 ] && [ "$MACOS_MAJOR" -lt 14 ]; then
    say "note     Ollama's own requirements name macOS 14 or newer; whether it runs on macOS $MACOS is not checked here."
fi
if [ "$CHIP" = Intel ]; then
    say "note     Intel Mac: Ollama runs the model on the processor only (no graphics chip), so the pick is a small"
    say "         model whatever the memory. How fast she answers on this Mac: not measured."
fi
if [ "$MEM_GB" -gt 0 ] && [ "$MEM_GB" -lt 8 ]; then
    say "note     under 8 GB of memory: even B-lite will be slow here (not measured)."
fi

step "What this script touches"
say "  $ROOT   (this folder: the Bridge's and the brain's own Python, their .env files)"
say "  $AGENTS_DIR   (login items named com.amika.*: they start Amika when you log in)"
say "  $SUPPORT_DIR   (OpenAmika's code and her voice, her art if you give it, this script's notes)"
say "  $BRAIN_HOME   (her memory and her brain's settings)"
say "  $LOG_DIR and $HOME/Library/Logs/AmikaBridge   (logs)"
say "  $HOME/.local/share/uv and $HOME/.cache/uv   (the Python that the uv tool downloads; shared with other uv projects)"
say "  $HOME/.ollama   (the language model, written by Ollama itself when you agree to the download)"
say "  $HOME/.cache/huggingface   (her brain's own speech models, under 1 GB, downloaded the first time it starts)"
if [ "$CHIP" = Intel ]; then
    say "  your login session's settings for apps (launchctl setenv): $OLLAMA_SETTINGS"
    say "     (Ollama reads them when it starts; the login item com.amika.ollama-env sets them again at each login)"
fi
say "Nothing else, nothing with sudo, no system setting, no firewall rule."

# ------------------------------------------------------------------ launchd helpers
plist_path() { printf '%s/%s.plist' "$AGENTS_DIR" "$1"; }

# agent_plist LABEL WORKDIR LOGNAME ARG...  prints a launchd agent that runs ARG... at login and restarts it.
# AGENT_ENV (lines of NAME=value, usually empty) becomes its environment.
AGENT_ENV=""
AGENT_ONCE=0   # 1: the agent runs once at login and is not started again when it ends
agent_plist() {
    label=$1 workdir=$2 logname=$3
    shift 3
    printf '%s\n' '<?xml version="1.0" encoding="UTF-8"?>' \
        '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">' \
        '<plist version="1.0">' '<dict>' \
        "  <key>Label</key><string>$label</string>" \
        '  <key>ProgramArguments</key>' '  <array>'
    for arg in "$@"; do printf '    <string>%s</string>\n' "$(xml "$arg")"; done
    printf '%s\n' '  </array>'
    [ -z "$workdir" ] || printf '  <key>WorkingDirectory</key><string>%s</string>\n' "$(xml "$workdir")"
    if [ -n "$AGENT_ENV" ]; then
        printf '%s\n' '  <key>EnvironmentVariables</key>' '  <dict>'
        printf '%s\n' "$AGENT_ENV" | while IFS= read -r pair; do
            printf '    <key>%s</key><string>%s</string>\n' "$(xml "${pair%%=*}")" "$(xml "${pair#*=}")"
        done
        printf '%s\n' '  </dict>'
    fi
    if [ "$AGENT_ONCE" = 1 ]; then
        printf '%s\n' '  <key>RunAtLoad</key><true/>'
    else
        printf '%s\n' '  <key>RunAtLoad</key><true/>' '  <key>KeepAlive</key><true/>' \
            '  <key>ThrottleInterval</key><integer>30</integer>'
    fi
    printf '%s\n' \
        "  <key>StandardOutPath</key><string>$(xml "$LOG_DIR/$logname.log")</string>" \
        "  <key>StandardErrorPath</key><string>$(xml "$LOG_DIR/$logname.log")</string>" \
        '</dict>' '</plist>'
}

# install_agent LABEL WORKDIR LOGNAME ARG...: writes that agent only when it differs, then (re)loads it.
# Sets STARTED=1 when the login item is new or was rewritten (so the health check waits a moment for it).
STARTED=0
install_agent() {
    plist=$(plist_path "$1")
    mkdir -p "$AGENTS_DIR" "$LOG_DIR"
    tmp="$plist.tmp.$$"
    agent_plist "$@" > "$tmp"
    if [ -f "$plist" ] && cmp -s "$tmp" "$plist"; then
        rm -f "$tmp"
        launchctl list "$1" >/dev/null 2>&1 || launchctl load -w "$plist" 2>/dev/null || true
        return 0
    fi
    mv "$tmp" "$plist"
    chmod 644 "$plist"
    launchctl unload "$plist" >/dev/null 2>&1 || true
    launchctl load -w "$plist" || fail "launchctl could not load $plist. Check it with:  plutil -lint \"$plist\""
    STARTED=1
}

# remove_agent LABEL WHAT: stops and deletes a login item this script wrote. Quiet when there is none.
remove_agent() {
    plist=$(plist_path "$1")
    [ -f "$plist" ] || return 0
    launchctl unload -w "$plist" >/dev/null 2>&1 || true
    rm -f "$plist"
    say "removed  $2: $plist"
}

# ------------------------------------------------------------------ keep awake on the charger (opt-in, reversible)
awake_on() {
    install_agent "$L_AWAKE" "" awake /usr/bin/caffeinate -s
    say "ok       keep-awake is on: the Mac stays awake while it is on the charger and you are logged in"
    say "         (macOS's own caffeinate -s; nothing in System Settings is changed). Closing the lid still sleeps it."
    say "         Turn it off:  ./setup-mac.sh --keep-awake off"
}
awake_off() {
    if [ -f "$(plist_path "$L_AWAKE")" ]; then remove_agent "$L_AWAKE" "keep-awake (the Mac sleeps as it did before)"
    else say "ok       keep-awake is off (nothing to remove)"; fi
}
if [ -n "$AWAKE" ] && [ "$CHECK" = 0 ] && [ "$UNINSTALL" = 0 ]; then
    step "Keep awake on the charger"
    if [ "$AWAKE" = on ]; then awake_on; else awake_off; fi
    exit 0
fi

# ------------------------------------------------------------------ small helpers for .env files
# env_get FILE NAME: the value of NAME= in FILE (empty when absent).
env_get() { [ -f "$1" ] && sed -n "s/^[[:space:]]*$2[[:space:]]*=[[:space:]]*//p" "$1" | tail -n 1 | tr -d '\r'; }
# env_swap FILE NAME FROM TO: sets NAME=TO only while it still holds FROM (a value you chose is never replaced).
env_swap() {
    [ -f "$1" ] || return 1
    [ "$(env_get "$1" "$2")" = "$3" ] || return 1
    tmp="$1.tmp.$$"
    awk -v name="$2" -v value="$4" '
        !done && $0 ~ "^[ \t]*" name "[ \t]*=" { print name "=" value; done = 1; next } { print }' "$1" > "$tmp"
    cat "$tmp" > "$1"   # keeps the file's owner-only permissions
    rm -f "$tmp"
}

# ------------------------------------------------------------------ --uninstall
if [ "$UNINSTALL" = 1 ]; then
    step "Removing the login items this script added"
    remove_agent "$L_BRAIN" "her brain"
    remove_agent "$L_VOICE" "her voice server"
    remove_agent "$L_OPENAMIKA" "OpenAmika"
    remove_agent "$L_AWAKE" "keep-awake"
    remove_agent "$L_SEARXNG" "her web search (SearXNG)"
    if [ -f "$(plist_path "$L_OLLAMA_ENV")" ]; then
        remove_agent "$L_OLLAMA_ENV" "Ollama's settings at login"
        for pair in $OLLAMA_SETTINGS; do   # only a value this script set: one you set yourself stays
            [ "$(launchctl getenv "${pair%%=*}" 2>/dev/null || true)" != "${pair#*=}" ] || launchctl unsetenv "${pair%%=*}" 2>/dev/null || true
        done
        say "removed  Ollama's settings for this login session ($OLLAMA_SETTINGS): Ollama uses its own defaults after its next start"
    fi
    say "Kept: $SUPPORT_DIR (her voice, her memory), the language model in Ollama, and the Bridge."
    say "Remove the Bridge's login item:  ./amika-watch-bridge/uninstall.sh"
    say "Remove her files:  delete the folder  $SUPPORT_DIR"
    say "Remove the model:  ollama rm $MODEL        Remove Ollama: drag it from Applications to the Trash."
    if [ -d "$ART_DIR" ]; then
        if ask "Also remove her art from this Mac ($ART_DIR)? Her look comes back only from the art pack file." n n; then
            rm -rf "$ART_DIR" "$ART_MARK"
            env_swap "$BRIDGE_DIR/.env" ART_PACK_DIR "$ART_DIR" "" || true
            say "removed  her art: $ART_DIR (the apps show the drawn face again once the Bridge restarts)"
        else
            say "Kept: her art in $ART_DIR (remove it: delete that folder)."
        fi
    fi
    exit 0
fi

find_uv() {
    if [ -n "${AMIKA_UV:-}" ]; then UV=$AMIKA_UV; return 0; fi
    UV=""
    for candidate in "$BRIDGE_DIR"/.tools/uv-*/uv; do [ -x "$candidate" ] && UV=$candidate; done
    [ -n "$UV" ]
}

# ------------------------------------------------------------------ 2. the Bridge
BRIDGE_PORT=8000
bridge_port() { p=$(env_get "$BRIDGE_DIR/.env" BRIDGE_PORT || true); BRIDGE_PORT=${p:-8000}; }
if [ "$CHECK" = 0 ]; then
    step "The Bridge (what the iPhone and Watch talk to)"
    [ -f "$BRIDGE_DIR/install.sh" ] || fail "There is no amika-watch-bridge/install.sh next to this script. Run it from a full copy of the Amika-Watch folder."
    mkdir -p "$LOG_DIR" "$SUPPORT_DIR"
    say "Installing it (the first time this downloads Python and its packages: a few minutes) ..."
    bridge_installed=0
    sh "$BRIDGE_DIR/install.sh" --yes --skip-checks > "$LOG_DIR/bridge-install.log" 2>&1 && bridge_installed=1
    # The installer can print the Bridge's key when its pairing page does not answer: the key never stays in a log.
    key=$(env_get "$BRIDGE_DIR/.env" BRIDGE_API_KEY || true)
    key=${key#[\"\']}; key=${key%[\"\']}   # a key written in quotes is the same key
    if [ -n "$key" ] && grep -Fq "$key" "$LOG_DIR/bridge-install.log"; then
        scrubbed=$(mktemp)
        awk -v k="$key" '{ while ((i = index($0, k)) > 0) $0 = substr($0, 1, i - 1) "[the key: it is in amika-watch-bridge/.env]" substr($0, i + length(k)); print }' \
            "$LOG_DIR/bridge-install.log" > "$scrubbed"
        cat "$scrubbed" > "$LOG_DIR/bridge-install.log"
        rm -f "$scrubbed"
    fi
    if [ "$bridge_installed" = 1 ]; then
        say "ok       the Bridge is installed, runs now and starts when you log in"
    else
        tail -n 15 "$LOG_DIR/bridge-install.log" >&2 || true
        fail "The Bridge installer stopped (its last lines are above; all of it: $LOG_DIR/bridge-install.log). docs/INSTALL.md, 'When something fails', lists each message. Then run ./setup-mac.sh again."
    fi
    # Option A is written down only once it is installed (below): until then this Mac stays what it was.
    [ "$TIER" = a ] || printf '%s\n' "$TIER" > "$TIER_FILE"
fi
bridge_port

# ------------------------------------------------------------------ 2a. an Intel Mac: one model, kept loaded (D-71, D-72)
# The Bridge's own calls to her model (mail sorting, journal, Look, the crisis guard) keep it loaded with her context
# window when its .env says MAC_TIER=b-lite (amika-watch-bridge/bridge/ollama_options.py). An Intel Mac always runs
# B-lite. Written when the line is missing or empty; a value you chose stays.
BRIDGE_RESTART=0
if [ "$CHECK" = 0 ] && [ "$CHIP" = Intel ] && [ -f "$BRIDGE_DIR/.env" ]; then
    tier_set=0
    if ! grep -Eq '^[[:space:]]*MAC_TIER[[:space:]]*=' "$BRIDGE_DIR/.env"; then
        printf 'MAC_TIER=b-lite\n' >> "$BRIDGE_DIR/.env"; tier_set=1
    elif env_swap "$BRIDGE_DIR/.env" MAC_TIER "" b-lite; then
        tier_set=1
    fi
    if [ "$tier_set" = 1 ]; then
        say "ok       Bridge .env: MAC_TIER=b-lite (its calls to her model keep it loaded, with her context window)"
        BRIDGE_RESTART=1
    elif [ "$(env_get "$BRIDGE_DIR/.env" MAC_TIER || true)" != b-lite ]; then
        say "note     the Bridge's .env says MAC_TIER=$(env_get "$BRIDGE_DIR/.env" MAC_TIER || true), which you chose: it is kept. On an"
        say "         Intel Mac  MAC_TIER=b-lite  keeps her model loaded between the Bridge's own calls (D-72)."
    fi
fi

# ------------------------------------------------------------------ 2b. her look (the private art pack)
# The apps are built without her art (D-009), so they draw a stand-in face until the Bridge on this Mac serves the
# pack you were given. It is unpacked as an untrusted file (amika-watch-bridge/art_unpack.py), outside this folder.
zip_sum() { { shasum -a 256 "$1" 2>/dev/null || sha256sum "$1" 2>/dev/null || true; } | awk '{ print $1; exit }'; }
art_here() { [ -d "$ART_DIR/layers" ] || [ -d "$ART_DIR/pose" ]; }
install_art_pack() {
    if [ ! -f "$1" ]; then
        say "PROBLEM  there is no file at the art pack path you gave. Drag the zip into the Terminal window to get its path."
        return 1
    fi
    sum=$(zip_sum "$1")
    if [ -n "$sum" ] && art_here && [ "$(cat "$ART_MARK" 2>/dev/null || true)" = "$sum" ]; then
        say "ok       her art is on this Mac already (the same pack): $ART_DIR"
        return 0
    fi
    if out=$("$BRIDGE_DIR/.venv/bin/python" -I "$BRIDGE_DIR/art_unpack.py" "$1" "$ART_DIR" 2>> "$LOG_DIR/setup.log"); then
        # shellcheck disable=SC2086
        set -- $out
        printf '%s\n' "$sum" > "$ART_MARK"
        say "ok       her art is on this Mac: $2 sizes ($3 files) in $ART_DIR"
        say "         Only your account can read it. It is never copied into this folder and never uploaded: the Bridge"
        say "         hands it to your own paired iPhone and Watch, on your own network. Keep the zip somewhere safe."
    else
        say "PROBLEM  the art pack was not used: ${out#refused: }."
        say "         Nothing was changed. Ask for the pack again if the file is damaged; docs/INSTALL.md, 'Her look'."
        return 1
    fi
}
point_bridge_at_art() {
    current=$(env_get "$BRIDGE_DIR/.env" ART_PACK_DIR || true)
    if [ "$current" = "$ART_DIR" ]; then return 0; fi
    if ! grep -Eq '^[[:space:]]*ART_PACK_DIR[[:space:]]*=' "$BRIDGE_DIR/.env" 2>/dev/null; then
        printf 'ART_PACK_DIR=%s\n' "$ART_DIR" >> "$BRIDGE_DIR/.env"
    elif ! env_swap "$BRIDGE_DIR/.env" ART_PACK_DIR "" "$ART_DIR"; then
        say "note     the Bridge's .env already names another art folder (ART_PACK_DIR), which you chose: it is not"
        say "         replaced. To use this pack, set  ART_PACK_DIR=$ART_DIR  in amika-watch-bridge/.env."
        return 0
    fi
    say "ok       Bridge .env: ART_PACK_DIR set to that folder"
    BRIDGE_RESTART=1
}
if [ "$CHECK" = 0 ]; then
    step "Her look (Amika's own art)"
    if [ -n "$ART_ZIP" ]; then
        install_art_pack "$ART_ZIP" || true
    elif [ -f "$ART_ZIP_DEFAULT" ]; then
        if art_here && [ "$(cat "$ART_MARK" 2>/dev/null || true)" = "$(zip_sum "$ART_ZIP_DEFAULT")" ]; then
            say "ok       her art is on this Mac already: $ART_DIR"
        elif ask "Found amika-art-pack.zip in your Downloads folder. Give Amika her own look from it?" y y; then
            install_art_pack "$ART_ZIP_DEFAULT" || true
        else
            say "skipped  the art pack was left alone. Later:  ./setup-mac.sh --art-pack \"$ART_ZIP_DEFAULT\""
        fi
    elif art_here; then
        say "ok       her art is on this Mac already: $ART_DIR"
    else
        say "none     no art pack yet, so the apps show the drawn stand-in face. When you have the file"
        say "         amika-art-pack.zip, put it in Downloads and run ./setup-mac.sh again, or:  ./setup-mac.sh --art-pack PATH_TO_ZIP"
    fi
    if art_here; then point_bridge_at_art; fi
    if [ "$BRIDGE_RESTART" = 1 ]; then   # the Bridge reads its .env when it starts
        launchctl kickstart -k "gui/$(id -u)/$L_BRIDGE" >/dev/null 2>&1 || true
        waited=0
        while [ "$waited" -lt "${AMIKA_SETUP_WAIT:-40}" ] && ! http_ok "http://127.0.0.1:$BRIDGE_PORT/health"; do sleep 2; waited=$((waited + 2)); done
    fi
fi

# ------------------------------------------------------------------ 3. Ollama and the language model
OLLAMA=""
find_ollama() {
    OLLAMA=$(command -v ollama 2>/dev/null || true)
    for app in "/Applications/Ollama.app" "$HOME/Applications/Ollama.app"; do
        [ -n "$OLLAMA" ] || { [ -x "$app/Contents/Resources/ollama" ] && OLLAMA="$app/Contents/Resources/ollama"; }
    done
    [ -n "$OLLAMA" ]
}
# Ollama installed with Homebrew ("brew install ollama") has no app to open: it runs as a Homebrew service, which
# "brew services start ollama" starts now and at each login. Prints that brew; 1 when Ollama is not Homebrew's or an
# Ollama app is there (the app is then what to open).
BREW_PREFIXES=${AMIKA_BREW_PREFIXES:-/opt/homebrew /usr/local}
brew_ollama() {
    for app in "/Applications/Ollama.app" "$HOME/Applications/Ollama.app"; do [ ! -d "$app" ] || return 1; done
    for prefix in $BREW_PREFIXES; do
        if [ -x "$prefix/bin/brew" ] && [ -d "$prefix/Cellar/ollama" ]; then printf '%s' "$prefix/bin/brew"; return 0; fi
    done
    return 1
}
# A name without a tag ("gemma3") is listed by Ollama as "gemma3:latest".
model_pulled() {
    wanted=$MODEL
    case "$wanted" in *:*) ;; *) wanted="$wanted:latest" ;; esac
    "$OLLAMA" list 2>/dev/null | awk 'NR > 1 { print $1 }' | grep -Fqx "$wanted"
}

# Ollama's server settings on an Intel Mac (D-71, D-72). The Ollama app (and "brew services") is started by macOS's
# launchd, so it reads settings from the login session: "launchctl setenv" puts them there for every app opened
# afterwards, and the login item com.amika.ollama-env does it again at each login (launchd forgets them at a restart).
# Ollama writes the settings it started with in its log, on its "server config" line: that is how this script (and
# you) can tell whether the Ollama now running has them.
ollama_setenv_now() {
    for pair in $OLLAMA_SETTINGS; do launchctl setenv "${pair%%=*}" "${pair#*=}" 2>/dev/null || return 1; done
}
ollama_settings_set() {   # 0 when the login session holds all three
    for pair in $OLLAMA_SETTINGS; do [ "$(launchctl getenv "${pair%%=*}" 2>/dev/null || true)" = "${pair#*=}" ] || return 1; done
}
# ollama_started_with: prints what the running Ollama's log says it started with that differs from the settings
# ("" when it has all three); returns 1 when its log has no "server config" line.
ollama_started_with() {
    config=$(grep -F 'msg="server config"' "$OLLAMA_LOG" 2>/dev/null | tail -n 1 || true)
    [ -n "$config" ] || return 1
    differs=""
    for pair in $OLLAMA_SETTINGS; do
        name=${pair%%=*} want=${pair#*=}
        have=$(printf '%s' "$config" | grep -o "$name:[^] \"]*" | head -n 1 | cut -d: -f2-)
        # Ollama prints a keep-alive of -1 (forever) as the longest Go duration
        [ "$want" != -1 ] || case "$have" in -1|2562047h*) have=-1 ;; esac
        [ "$have" = "$want" ] || differs="$differs $name=${have:-unset}"
    done
    printf '%s' "${differs# }"
}
ollama_settings_apply() {
    was_started=$STARTED
    cmd=""
    for pair in $OLLAMA_SETTINGS; do cmd="$cmd/bin/launchctl setenv ${pair%%=*} ${pair#*=}; "; done
    AGENT_ONCE=1
    install_agent "$L_OLLAMA_ENV" "" ollama-env /bin/sh -c "${cmd%; }"
    AGENT_ONCE=0
    STARTED=$was_started   # this login item starts nothing she needs to wait for
    if ollama_setenv_now; then
        say "ok       Ollama's settings for this Mac: $OLLAMA_SETTINGS"
        say "         (her model stays loaded, with her context window, in one slot). Set for the login session with"
        say "         launchctl setenv, and again at each login by the login item $L_OLLAMA_ENV."
    else
        say "PROBLEM  launchctl setenv did not take Ollama's settings ($OLLAMA_SETTINGS). Run ./setup-mac.sh again."
    fi
}

A_FAILED=""      # why Option A was asked for and is not installed
fall_back_from_a() {
    case "$SAVED_TIER" in b-hybrid|b-lite) TIER=$SAVED_TIER ;; *) TIER=$AUTO_TIER ;; esac
    [ "$TIER" != b-hybrid ] || [ "$CAN_HYBRID" = 1 ] || TIER=b-lite
    pick_model
}
# Option A's installer needs a Terminal window. Without one (and with OpenAmika not installed yet) it cannot
# install in this run, so its 27B model is not downloaded either: the run goes on as the smaller brain.
if [ "$CHECK" = 0 ] && [ "$TIER" = a ] && [ "$INTERACTIVE" = 0 ] \
    && { [ ! -x "$OA_DIR/envs/brain/bin/python" ] || [ ! -f "$OA_DIR/settings.json" ]; }; then
    A_FAILED="OpenAmika's installer is long and may ask questions, so it runs only in a Terminal window, without --yes"
    fall_back_from_a
fi

if [ "$CHECK" = 0 ]; then
    step "Ollama (the free program that runs the language model on this Mac)"
    # Before Ollama is opened (or opened again), so that it starts with them.
    [ "$CHIP" != Intel ] || ollama_settings_apply
    if ! find_ollama; then
        say "missing  Ollama is not installed. This script never installs an app for you. To install it:"
        say "           1. Open  $OLLAMA_DOWNLOAD  in Safari and click Download for macOS."
        say "           2. Open the downloaded file (in Downloads). Drag Ollama into the Applications folder."
        say "           3. Open Ollama from Applications once (a small llama appears in the menu bar)."
        say "           4. Run  ./setup-mac.sh  again: it continues from here."
    else
        say "ok       Ollama is installed ($OLLAMA)"
        BREW=""
        if ! http_ok "$OLLAMA_URL/api/version"; then
            if BREW=$(brew_ollama); then
                # Homebrew's Ollama: started as its service (no app to open), also with --yes, as her login items are.
                if ask "Ollama (installed with Homebrew) is not running. Start it now and at each login (brew services start ollama)?" y y; then
                    "$BREW" services start ollama >/dev/null 2>&1 \
                        || say "PROBLEM  'brew services start ollama' did not start Ollama. Run it yourself, then ./setup-mac.sh again."
                    tries=0
                    while [ "$tries" -lt "${AMIKA_OLLAMA_WAIT:-15}" ] && ! http_ok "$OLLAMA_URL/api/version"; do sleep 2; tries=$((tries + 1)); done
                    ! http_ok "$OLLAMA_URL/api/version" || say "ok       Ollama started with brew services; it starts again at each login"
                fi
            elif [ "$INTERACTIVE" = 1 ] && ask "Ollama is not running. Open the Ollama app now?" y; then
                open -a Ollama >/dev/null 2>&1 || true
                tries=0
                while [ "$tries" -lt "${AMIKA_OLLAMA_WAIT:-15}" ] && ! http_ok "$OLLAMA_URL/api/version"; do sleep 2; tries=$((tries + 1)); done
            fi
        fi
        if ! http_ok "$OLLAMA_URL/api/version" && [ -n "$BREW" ]; then
            say "waiting  Ollama is not running: run  brew services start ollama  then run ./setup-mac.sh again."
        elif ! http_ok "$OLLAMA_URL/api/version"; then
            say "waiting  Ollama is not running: open Ollama from Applications, then run ./setup-mac.sh again."
        elif model_pulled; then
            say "ok       the language model $MODEL is already downloaded"
        elif [ "$SKIP_MODEL" = 1 ]; then
            say "skipped  the language model (--skip-model). Later:  ollama pull $MODEL"
        elif ask "Download the language model $MODEL now? It is several GB (Ollama shows the size and progress)." y y; then
            "$OLLAMA" pull "$MODEL" || say "PROBLEM  'ollama pull $MODEL' did not finish (network, or disk full). Run ./setup-mac.sh again to continue it."
        else
            say "skipped  Later:  ollama pull $MODEL"
        fi
    fi
fi

# ------------------------------------------------------------------ 4. OpenAmika's code at the pinned commit
PY311=""
ensure_py311() {
    find_uv || fail "The uv tool was not found in amika-watch-bridge/.tools (the Bridge step puts it there). Run ./setup-mac.sh again."
    UV_PYTHON_PREFERENCE=only-managed "$UV" python install 3.11 >> "$LOG_DIR/setup.log" 2>&1 \
        || fail "uv could not download Python 3.11 (network?). See $LOG_DIR/setup.log, then run ./setup-mac.sh again."
    PY311=$(UV_PYTHON_PREFERENCE=only-managed "$UV" python find 3.11 2>> "$LOG_DIR/setup.log") || PY311=""
    [ -n "$PY311" ] || fail "uv installed Python 3.11 but cannot find it. See $LOG_DIR/setup.log."
}
ensure_openamika() {
    if [ -d "$OA_DIR/.git" ] && [ "$(git -C "$OA_DIR" rev-parse HEAD 2>/dev/null)" = "$OA_COMMIT" ]; then
        say "ok       OpenAmika's code is here at the pinned commit ${OA_COMMIT%"${OA_COMMIT#????????}"}"
        return 0
    fi
    command -v git >/dev/null 2>&1 || fail "git is missing. Run  xcode-select --install  (Apple's own command-line tools), then ./setup-mac.sh again."
    say "Downloading OpenAmika's code (pinned commit ${OA_COMMIT%"${OA_COMMIT#????????}"}) into $OA_DIR ..."
    mkdir -p "$OA_DIR"
    [ -d "$OA_DIR/.git" ] || git -C "$OA_DIR" init -q
    git -C "$OA_DIR" fetch -q --depth 1 "$OA_URL" "$OA_COMMIT" \
        || fail "Could not download OpenAmika from github.com (network?). Run ./setup-mac.sh again when online."
    git -C "$OA_DIR" checkout -q --detach FETCH_HEAD
    [ "$(git -C "$OA_DIR" rev-parse HEAD)" = "$OA_COMMIT" ] \
        || fail "The OpenAmika download is not the pinned commit. Delete $OA_DIR and run ./setup-mac.sh again."
    say "ok       OpenAmika's code downloaded"
}

# ------------------------------------------------------------------ 5. her voice (Option A and B-hybrid)
voice_installed() { [ -f "$ENGINE_DIR/Speakers/MekaHime_Amika/character.json" ] && [ -x "$ENGINE_DIR/.venv/bin/python" ]; }
voice_files_here() { [ -f "$ENGINE_DIR/Speakers/MekaHime_Amika/character.json" ]; }

if [ "$CHECK" = 0 ] && [ "$TIER" != b-lite ]; then
    step "Her voice (OpenAmika's own voice server and Amika's voice)"
    if [ "$SKIP_VOICE" = 1 ]; then
        say "skipped  (--skip-voice). Run ./setup-mac.sh again without it to install her voice."
    elif voice_installed; then
        say "ok       her voice is installed ($ENGINE_DIR)"
    elif [ "$INTERACTIVE" = 0 ]; then
        say "waiting  her voice needs you: its license (MekaHime, personal use) is yours to accept, and this script"
        say "         never accepts it for you. Run ./setup-mac.sh in a Terminal window and type yes when it is shown."
    else
        ensure_openamika
        ensure_py311
        # The avatar files belong to OpenAmika's own browser page: only Option A uses them.
        extra=""
        [ "$TIER" = a ] || extra="--skip-avatar --skip-paper-doll"
        say ""
        say "OpenAmika's own installer runs now. First it shows the license of Amika's voice (MekaHime: personal use"
        say "only) and asks you to type yes. That answer is yours: read it, then type yes, or anything else to skip."
        say ""
        # Her files first (a short download), so that saying no costs nothing; never --accept-voice-license.
        # shellcheck disable=SC2086  # $extra is two plain flags or nothing
        (cd "$OA_DIR" && "$PY311" scripts/setup_tts.py --python "$PY311" --assets-only $extra) || true
        if voice_files_here; then
            say ""
            say "Now the voice server itself (PyTorch and GPT-SoVITS: several GB, it can take a long while) ..."
            # shellcheck disable=SC2086
            (cd "$OA_DIR" && "$PY311" scripts/setup_tts.py --python "$PY311" $extra) \
                || say "PROBLEM  OpenAmika's voice installer reported a failed step (its summary is above). Running ./setup-mac.sh again repairs what is missing."
        else
            say "waiting  her voice was not downloaded (the license was not accepted, or the download failed)."
            say "         Amika still works, with the stock voice. Run ./setup-mac.sh again to be asked again."
        fi
    fi
fi

# ------------------------------------------------------------------ 6. her brain
BRAIN_STATE=""   # set below when the brain cannot be installed yet
bridge_goes_live() {
    # Once, when her brain is first installed (the note file bridge-live remembers it, so a "mock" you set later
    # stays): the Bridge stops giving canned replies and asks her brain instead,
    # and sorts your mail with the same model (one model in memory, not two).
    changed=0
    if env_swap "$BRIDGE_DIR/.env" OPENAMIKA_MODE mock live; then
        say "ok       Bridge .env: OPENAMIKA_MODE=live (it was mock: canned replies)"; changed=1
    fi
    if env_swap "$BRIDGE_DIR/.env" OLLAMA_MODEL "$BRIDGE_EXAMPLE_TRIAGE_MODEL" "$MODEL"; then
        say "ok       Bridge .env: OLLAMA_MODEL=$MODEL (mail sorting uses the same model as her brain)"; changed=1
    fi
    # Look (she says what the iPhone's camera sees). This project's brain has no eyes of its own, so the Bridge asks
    # the same Ollama model, when that model can see images (the gemma3 family). Never a second model: memory.
    if [ "$TIER" != a ]; then
        case "$MODEL" in
            gemma3:4b*|gemma3:12b*|gemma3:27b*)   # the gemma3 sizes that take images; 1b and 270m are text only
                if env_swap "$BRIDGE_DIR/.env" VISION_PROVIDER mock ollama; then
                    env_swap "$BRIDGE_DIR/.env" VISION_MODEL "$BRIDGE_EXAMPLE_VISION_MODEL" "$MODEL" || true
                    say "ok       Bridge .env: VISION_PROVIDER=ollama, VISION_MODEL=$MODEL (Look uses the same model: it can see images)"; changed=1
                fi ;;
            *)
                say "note     Look stays off: $MODEL cannot see images, and a second model for seeing would not fit in this"
                say "         Mac's memory beside it. (A gemma3 model can see; see docs/INSTALL.md, 'Look'.)" ;;
        esac
    fi
    # An Intel Mac answers on its processor alone: whole replies took 15.6-17.9 s on GitHub's 4-core Intel runner
    # (run 47023882878), so the Bridge's 10 s wait for Talk would cut her off. 30 s (D-73), unless you chose. The apps
    # wait 5 s longer than this (AmikaCore BridgeClient.longestBridgeTalkTimeout, tested in test_intel_waits.py).
    if [ "$CHIP" = Intel ]; then
        talk_set=0
        if ! grep -Eq '^[[:space:]]*TALK_TIMEOUT_S[[:space:]]*=' "$BRIDGE_DIR/.env" 2>/dev/null; then
            printf 'TALK_TIMEOUT_S=%s\n' "$TALK_TIMEOUT_INTEL" >> "$BRIDGE_DIR/.env"; talk_set=1
        elif env_swap "$BRIDGE_DIR/.env" TALK_TIMEOUT_S "$BRIDGE_EXAMPLE_TALK_TIMEOUT" "$TALK_TIMEOUT_INTEL"; then
            talk_set=1
        fi
        if [ "$talk_set" = 1 ]; then
            say "ok       Bridge .env: TALK_TIMEOUT_S=$TALK_TIMEOUT_INTEL (it was $BRIDGE_EXAMPLE_TALK_TIMEOUT): on an Intel Mac her reply can take longer than 10 s."
            say "         Measure this Mac:  cd amika-brain && .venv/bin/python -m amika_brain.measure   then set it to suit."
            changed=1
        fi
        # A Look on the processor alone: the photo is read before her first word (docs/LOOK.md). The Watch waits
        # longer than this by itself (AmikaCore LookTiming). Once, unless you chose.
        look_set=0
        if ! grep -Eq '^[[:space:]]*VISION_TIMEOUT_S[[:space:]]*=' "$BRIDGE_DIR/.env" 2>/dev/null; then
            printf 'VISION_TIMEOUT_S=%s\n' "$VISION_TIMEOUT_INTEL" >> "$BRIDGE_DIR/.env"; look_set=1
        elif env_swap "$BRIDGE_DIR/.env" VISION_TIMEOUT_S "$BRIDGE_EXAMPLE_VISION_TIMEOUT" "$VISION_TIMEOUT_INTEL"; then
            look_set=1
        fi
        if [ "$look_set" = 1 ]; then
            say "ok       Bridge .env: VISION_TIMEOUT_S=$VISION_TIMEOUT_INTEL: on an Intel Mac a Look can take longer than 10 s."
            say "         Measure this Mac:  cd amika-brain && .venv/bin/python tools/look_check.py   then set it to suit."
            changed=1
        fi
    fi
    if [ "$changed" = 1 ]; then
        launchctl kickstart -k "gui/$(id -u)/$L_BRIDGE" >/dev/null 2>&1 || true
        wait_for_bridge
    fi
}

install_project_brain() {
    # B-hybrid and B-lite: this project's brain (amika-brain/), speaking OpenAmika's protocol on the same ports.
    if [ ! -d "$BRAIN_DIR/amika_brain" ]; then
        BRAIN_STATE="not in this copy of the folder yet (amika-brain/ is missing: update with  git pull  and run ./setup-mac.sh again)"
        say "waiting  her brain is $BRAIN_STATE"
        return 0
    fi
    find_uv || fail "The uv tool was not found in amika-watch-bridge/.tools. Run ./setup-mac.sh again."
    if [ -f "$BRAIN_DIR/uv.lock" ]; then
        (cd "$BRAIN_DIR" && UV_PYTHON_PREFERENCE=only-managed "$UV" sync --locked --no-dev --quiet) >> "$LOG_DIR/setup.log" 2>&1 \
            || fail "Could not install her brain's Python packages (network?). See $LOG_DIR/setup.log, then run ./setup-mac.sh again."
    else
        # Python 3.12: her stock voice (Kokoro) needs a Python below 3.13. requirements-voice.txt holds her ears
        # and that voice; without it she would answer typed text only.
        voice_reqs=""
        [ ! -f "$BRAIN_DIR/requirements-voice.txt" ] || voice_reqs="-r requirements-voice.txt"
        # An Intel Mac has its own list (no PyTorch, which has no current Intel-Mac build), when this copy has it.
        if [ "$CHIP" = Intel ] && [ -f "$BRAIN_DIR/requirements-voice-intel.txt" ]; then voice_reqs="-r requirements-voice-intel.txt"; fi
        brain_pip() {
            (cd "$BRAIN_DIR" && { [ -x .venv/bin/python ] || UV_PYTHON_PREFERENCE=only-managed "$UV" venv --quiet --python 3.12 .venv; } \
                && "$UV" pip install --quiet --python .venv/bin/python "$@") >> "$LOG_DIR/setup.log" 2>&1
        }
        # shellcheck disable=SC2086  # $voice_reqs is two plain words or nothing
        if brain_pip -r requirements.txt $voice_reqs; then
            rm -f "$SUPPORT_DIR/brain-text-only"
        elif [ -n "$voice_reqs" ] && brain_pip -r requirements.txt; then
            # Her speech packages have no build for this Mac (on an Intel Mac: PyTorch, whose last Intel-Mac build
            # is 2.2). She is still installed, for typed chat; every later run tries the speech packages again.
            : > "$SUPPORT_DIR/brain-text-only"
            say "PROBLEM  her brain's ears and stock voice did not install on this Mac (pip's reason: $LOG_DIR/setup.log)."
            say "         She is installed without them: she answers typed messages, and does not hear or speak yet."
        else
            fail "Could not install her brain's Python packages (network?). See $LOG_DIR/setup.log, then run ./setup-mac.sh again."
        fi
    fi
    [ -x "$BRAIN_DIR/.venv/bin/python" ] || fail "uv finished but amika-brain/.venv/bin/python is missing. Delete amika-brain/.venv and run ./setup-mac.sh again."
    mkdir -p "$BRAIN_HOME"
    if [ ! -f "$BRAIN_HOME/config.json" ]; then
        printf '{\n  "model": "%s"\n}\n' "$MODEL" > "$BRAIN_HOME/config.json"
        say "ok       her brain's settings written once: $BRAIN_HOME/config.json (model $MODEL; yours to edit)"
    else
        say "ok       her brain's settings kept as they are ($BRAIN_HOME/config.json)"
    fi
    # Which voice she speaks with is a fact of what is installed, so it goes in the login item, not in your settings.
    if [ "$TIER" = b-hybrid ] && voice_installed; then
        install_agent "$L_VOICE" "$ENGINE_DIR" voice "$ENGINE_DIR/.venv/bin/python" main.py \
            --host 127.0.0.1 --port 8002 --device cpu --character MekaHime_Amika
        say "ok       her voice server starts when you log in (on the CPU, the setting the study lists)"
        AGENT_ENV=$(printf '%s\n' "AMIKA_BRAIN_VOICE=openamika" "AMIKA_BRAIN_OPENAMIKA_DIR=$OA_DIR")
    else
        remove_agent "$L_VOICE" "her voice server (not used by this setup)"
        AGENT_ENV="AMIKA_BRAIN_VOICE=kokoro"
    fi
    # Only now, with her brain installed: OpenAmika's login item (if this Mac ran Option A) gives up the port.
    remove_agent "$L_OPENAMIKA" "OpenAmika (this Mac now runs the smaller brain instead)"
    install_agent "$L_BRAIN" "$BRAIN_DIR" brain "$BRAIN_DIR/.venv/bin/python" -m amika_brain
    AGENT_ENV=""
    say "ok       her brain starts when you log in"
}

install_openamika() {
    # Option A: real OpenAmika, configured as docs/OPENAMIKA_ON_MAC.md lists. Its authors call macOS untested.
    # Returns 1, with the reason in A_FAILED and nothing removed, when OpenAmika is not installed at the end: the
    # smaller brain's login items are swapped out only after OpenAmika's own installer has finished.
    ensure_openamika
    if [ ! -x "$OA_DIR/envs/brain/bin/python" ] || [ ! -f "$OA_DIR/settings.json" ]; then
        if [ "$INTERACTIVE" = 0 ]; then
            A_FAILED="OpenAmika's installer is long and may ask questions, so it runs only in a Terminal window, without --yes"
            return 1
        fi
        ensure_py311
        say "Running OpenAmika's own installer (her brain, ears and memory; tens of GB, a long while) ..."
        # No --cpu: on a Mac that flag asks for CPU-only PyTorch builds that the Mac path does not use.
        (cd "$OA_DIR" && "$PY311" scripts/setup_core.py --python "$PY311" --vision off --no-token-prompt) \
            || say "PROBLEM  OpenAmika's installer reported a failed step (its summary is above). Running ./setup-mac.sh --tier a again repairs what is missing."
    fi
    if [ ! -x "$OA_DIR/envs/brain/bin/python" ] || [ ! -f "$OA_DIR/settings.json" ]; then
        A_FAILED="OpenAmika's installer did not finish (its summary is above)"
        return 1
    fi
    # The settings the study lists: speech and the memory embedder on the CPU at fp32, her voice server on the CPU,
    # her eyes off (the Bridge has its own vision route). Only these keys are touched; a second run changes nothing.
    "$OA_DIR/envs/brain/bin/python" - "$OA_DIR/settings.json" <<'EOF' || fail "Could not adjust OpenAmika's settings.json for a Mac."
import json, sys
path = sys.argv[1]
cfg = json.load(open(path, encoding="utf-8-sig"))
before = json.dumps(cfg, sort_keys=True)
cfg["speech_device"] = "cpu"
cfg.setdefault("embedder", {}).update(device="cpu", dtype="fp32")
cfg.setdefault("vision", {})["enabled"] = False
command = cfg.get("services", {}).get("tts", {}).get("command")
if isinstance(command, list) and "--device" not in command:
    command += ["--device", "cpu"]
if json.dumps(cfg, sort_keys=True) != before:
    json.dump(cfg, open(path, "w", encoding="utf-8"), indent=2, ensure_ascii=False)
    print("ok       OpenAmika settings.json: speech and memory on the CPU (fp32), voice server on the CPU, eyes off")
else:
    print("ok       OpenAmika settings.json already has the Mac settings")
EOF
    if [ -n "$(env_get "$OA_DIR/brain/.env" OPENROUTER_API_KEY || true)" ]; then
        say "note     OpenAmika's brain/.env holds an OpenRouter key: that is a paid cloud service. This project uses"
        say "         free local models only; remove the key and choose Ollama on OpenAmika's Setup page."
    fi
    remove_agent "$L_BRAIN" "the smaller brain (this Mac now runs real OpenAmika instead)"
    remove_agent "$L_VOICE" "the separate voice server (OpenAmika starts its own)"
    install_agent "$L_OPENAMIKA" "$OA_DIR" openamika "$OA_DIR/envs/brain/bin/python" launch.py --no-browser
    say "ok       OpenAmika starts when you log in (its first start loads several models: minutes)"
    say "         One step is yours, once: on OpenAmika's Setup page choose Brain > Ollama > Detect models >"
    say "         Use this model ($MODEL). No key is needed; do not enter an OpenRouter key."
    printf 'a\n' > "$TIER_FILE"
}

if [ "$CHECK" = 0 ]; then
    step "Her brain"
    if [ -z "$A_FAILED" ] && [ "$TIER" != a ]; then
        install_project_brain
    elif [ -n "$A_FAILED" ] || ! install_openamika; then
        # Option A did not install: this Mac keeps (or gets) the smaller brain, and the tier on file is not "a".
        [ "$TIER" != a ] || fall_back_from_a
        say "PROBLEM  Option A (real OpenAmika) is not installed: $A_FAILED."
        if [ -f "$(plist_path "$L_BRAIN")" ]; then
            say "         Her working brain was not touched. This Mac runs $(tier_name "$TIER") until Option A installs."
        else
            say "         This Mac runs $(tier_name "$TIER") until Option A installs."
        fi
        printf '%s\n' "$TIER" > "$TIER_FILE"
        install_project_brain
    fi
fi

# ------------------------------------------------------------------ 7. sleep
if [ "$CHECK" = 0 ]; then
    step "When the Mac sleeps"
    say "A sleeping Mac runs nothing: the Bridge, her brain and her voice stop. Your Watch and iPhone then fall back"
    say "to Lite Amika (short answers made on the iPhone itself) and the hourly clips already downloaded, and come"
    say "back to full Amika by themselves when the Mac wakes. Her first answer after a wake can be slow."
    if [ -f "$(plist_path "$L_AWAKE")" ]; then
        say "ok       keep-awake is on (off again:  ./setup-mac.sh --keep-awake off)"
    elif ask "Keep the Mac awake while it is on the charger? (You can undo it any time; closing the lid still sleeps it.)" n n; then
        awake_on
    else
        say "off      keep-awake is off. Turn it on any time:  ./setup-mac.sh --keep-awake on"
    fi
fi

# ------------------------------------------------------------------ 7b. the Bridge meets her brain
BRAIN_PROBE="$BRAIN_URL/socket.io/?EIO=4&transport=polling"
# Something was just started: give it a moment before judging it (AMIKA_SETUP_WAIT seconds, 40 unless set).
if [ "$STARTED" = 1 ]; then
    waited=0
    while [ "$waited" -lt "${AMIKA_SETUP_WAIT:-40}" ] && ! http_ok "$BRAIN_PROBE"; do sleep 4; waited=$((waited + 4)); done
fi
# Her brain says where she is (GET /api/evo/health, amika-brain/amika_brain/brain.py): "mind_state" is "ready" (a
# Talk goes to the model), "warming" (loading the model and reading her persona, "warming_s" so far) or "waiting"
# (Ollama or the model is not there yet), and "persona_read" holds the last warm-up's seconds. She loads the model
# by herself as soon as Ollama and the model are there (she looks every few seconds), so she is not restarted for it;
# only when she still says "waiting" with both there, looked at twice, is she started again.
BRAIN_HEALTH=""
brain_health() { BRAIN_HEALTH=$(curl -fsS -m 4 "$BRAIN_URL/api/evo/health" 2>/dev/null | tr -d '\n' || true); }
# health_field NAME: a plain value (string or number) from BRAIN_HEALTH; empty when it is not there.
health_field() {
    printf '%s' "$BRAIN_HEALTH" | sed -n "s/.*\"$1\"[[:space:]]*:[[:space:]]*\"\{0,1\}\([^\",}]*\)\"\{0,1\}.*/\1/p" | head -n 1
}
# whole seconds, from "101.3"
secs() { printf '%s' "${1%%.*}"; }
mind_waits() { brain_health; [ "$(health_field mind_state)" = waiting ]; }
if [ "$CHECK" = 0 ] && [ "$STARTED" = 0 ] && [ "$TIER" != a ] && [ -f "$(plist_path "$L_BRAIN")" ] \
    && find_ollama && http_ok "$OLLAMA_URL/api/version" && model_pulled && mind_waits \
    && { sleep "${AMIKA_BRAIN_RECHECK:-12}"; mind_waits; }; then
    step "Her brain loads the language model"
    launchctl kickstart -k "gui/$(id -u)/$L_BRAIN" >/dev/null 2>&1 || true
    say "ok       her brain still said \"waiting\" with Ollama and $MODEL both there, so it was started again: it loads"
    say "         $MODEL now and reads her persona (about two minutes on an Intel Mac). Until then she says she is waking up."
    waited=0
    while [ "$waited" -lt "${AMIKA_SETUP_WAIT:-40}" ] && ! http_ok "$BRAIN_PROBE"; do sleep 4; waited=$((waited + 4)); done
fi
# The Bridge leaves its canned replies only once her brain really answers, and only once (the note file bridge-live).
LIVE_PENDING=0
if [ "$CHECK" = 0 ] && [ ! -f "$SUPPORT_DIR/bridge-live" ] \
    && { [ -f "$(plist_path "$L_BRAIN")" ] || [ -f "$(plist_path "$L_OPENAMIKA")" ]; }; then
    step "The Bridge and her brain"
    if http_ok "$BRAIN_PROBE"; then
        bridge_goes_live
        : > "$SUPPORT_DIR/bridge-live"
        if [ "$changed" = 1 ]; then   # the Bridge restarted to read its .env: wait for it to answer again
            waited=0
            while [ "$waited" -lt "${AMIKA_SETUP_WAIT:-40}" ] && ! http_ok "http://127.0.0.1:$BRIDGE_PORT/health"; do sleep 2; waited=$((waited + 2)); done
        fi
    else
        LIVE_PENDING=1
        say "waiting  her brain does not answer yet, so the Bridge keeps its canned replies for now."
        say "         Run  ./setup-mac.sh  again in a minute: it connects them as soon as she answers."
    fi
fi

# ------------------------------------------------------------------ 7c. her mail (Gmail, Outlook)
# Made-up mail is never read to you (mail-truth): with no account connected the Bridge says to connect mail and the
# hourly says the time only (DIGEST_MODE=none). Once `python -m bridge.connect` has connected an account, the Bridge
# reads it (DIGEST_MODE=live). "mock" (the old .env.example's line) and "none" are switched; any other value is yours.
mail_step() {
    bpy="$BRIDGE_DIR/.venv/bin/python"
    if [ ! -x "$bpy" ] || [ ! -f "$BRIDGE_DIR/.env" ]; then return 0; fi
    step "Your mail"
    if ! mail=$(cd "$BRIDGE_DIR" && "$bpy" -m bridge.connect status 2>/dev/null); then mail=""; fi
    accounts=$(printf '%s\n' "$mail" | sed -nE 's/^(gmail|outlook): connected.*/\1/p' | tr '\n' ' ' | sed 's/ $//')
    mode=$(env_get "$BRIDGE_DIR/.env" DIGEST_MODE || true)
    mail_changed=0
    if [ -n "$accounts" ]; then
        if ! grep -Eq '^[[:space:]]*DIGEST_MODE[[:space:]]*=' "$BRIDGE_DIR/.env"; then
            printf 'DIGEST_MODE=live\n' >> "$BRIDGE_DIR/.env"; mail_changed=1
        else
            case "$mode" in ""|none|mock) env_swap "$BRIDGE_DIR/.env" DIGEST_MODE "$mode" live && mail_changed=1 ;; esac
        fi
        mode=$(env_get "$BRIDGE_DIR/.env" DIGEST_MODE || true)
        if [ "$mode" = live ]; then
            say "ok       mail connected: $accounts. The Bridge reads it on this Mac (DIGEST_MODE=live)"
        else
            say "note     mail connected: $accounts, but the Bridge's .env says DIGEST_MODE=$mode, which you chose: it is kept."
            say "         To hear your mail, set  DIGEST_MODE=live  in amika-watch-bridge/.env."
        fi
    else
        env_swap "$BRIDGE_DIR/.env" DIGEST_MODE mock none && mail_changed=1   # never made-up mail outside tests
        say "none     no mail account is connected, so the hourly says the time only. To hear Gmail or Outlook, follow"
        say "         'Connect your mail' in amika-watch-bridge/README.md, then run ./setup-mac.sh again."
    fi
    if [ "$mail_changed" = 1 ]; then   # the Bridge reads its .env when it starts
        launchctl kickstart -k "gui/$(id -u)/$L_BRIDGE" >/dev/null 2>&1 || true
        waited=0
        while [ "$waited" -lt "${AMIKA_SETUP_WAIT:-40}" ] && ! http_ok "http://127.0.0.1:$BRIDGE_PORT/health"; do sleep 2; waited=$((waited + 2)); done
    fi
    return 0
}
if [ "$CHECK" = 0 ]; then mail_step; fi

# ------------------------------------------------------------------ 7d. the crisis screen's model (docs/CRISIS.md)
# A small free model (bge-small-en-v1.5, MIT) that the Bridge runs itself, beside the phrase backstop, to catch crisis
# lines the phrases miss. tools/get_crisis_screen_model.py fetches it at a pinned revision and keeps only bytes whose
# SHA-256 is the pinned one. Never fatal: without it the Bridge screens with the phrase backstop only.
screen_step() {
    bpy="$BRIDGE_DIR/.venv/bin/python"
    if [ ! -x "$bpy" ] || [ ! -f "$BRIDGE_DIR/tools/get_crisis_screen_model.py" ]; then return 0; fi
    step "Crisis screen"
    mdir=$(env_get "$BRIDGE_DIR/.env" MODEL_DIR 2>/dev/null || true)
    set --
    [ -z "$mdir" ] || set -- --dir "$mdir"
    if (cd "$BRIDGE_DIR" && "$bpy" tools/get_crisis_screen_model.py --verify "$@") >> "$LOG_DIR/setup.log" 2>&1; then
        say "ok       crisis screen: its model files are here and verified"
    elif [ "$CHECK" = 0 ] && (cd "$BRIDGE_DIR" && "$bpy" tools/get_crisis_screen_model.py "$@") >> "$LOG_DIR/setup.log" 2>&1; then
        say "ok       crisis screen: its model files are fetched and verified; the Bridge restarts to load them"
        launchctl kickstart -k "gui/$(id -u)/$L_BRIDGE" >/dev/null 2>&1 || true
        wait_for_bridge   # "What works now" comes next: without this it read a Bridge still starting as a PROBLEM
    else
        say "note     crisis screen: its model files are not here, so crisis care on this Mac uses the phrase list only. Run ./setup-mac.sh again when online."
    fi
    return 0
}
screen_step

# ------------------------------------------------------------------ 7e. web-eyes: her search and her browser (opt-in)
# env_add FILE NAME VALUE: NAME=VALUE only when the file has no NAME line yet (a value you chose is never replaced).
env_add() { [ -f "$1" ] || return 1; [ -n "$(env_get "$1" "$2")" ] && return 0; printf '%s=%s\n' "$2" "$3" >> "$1"; }
searxng_on() {
    step "Her web search (SearXNG on this Mac)"
    command -v git >/dev/null 2>&1 || { say "note     web search: git is missing (xcode-select --install), so SearXNG is not set up. DuckDuckGo stays her search."; return 0; }
    mkdir -p "$SEARXNG_DIR" && chmod 700 "$SEARXNG_DIR"
    if [ ! -d "$SEARXNG_DIR/src/.git" ]; then
        git clone -q https://github.com/searxng/searxng.git "$SEARXNG_DIR/src" >> "$LOG_DIR/setup.log" 2>&1 || { say "note     web search: SearXNG could not be fetched (offline?). Run ./setup-mac.sh --web-search on again."; return 0; }
    fi
    (cd "$SEARXNG_DIR/src" && git fetch -q origin "$SEARXNG_COMMIT" && git checkout -q "$SEARXNG_COMMIT") >> "$LOG_DIR/setup.log" 2>&1 || { say "note     web search: SearXNG's pinned commit could not be checked out."; return 0; }
    [ -x "$SEARXNG_DIR/venv/bin/python" ] || python3 -m venv "$SEARXNG_DIR/venv" >> "$LOG_DIR/setup.log" 2>&1
    if ! (cd "$SEARXNG_DIR/src" && ../venv/bin/pip install -q -U pip setuptools wheel pyyaml msgspec typing_extensions \
          && ../venv/bin/pip install -q -r requirements.txt && ../venv/bin/pip install -q --no-build-isolation -e .) >> "$LOG_DIR/setup.log" 2>&1; then
        say "note     web search: SearXNG's packages did not install (see $LOG_DIR/setup.log). DuckDuckGo stays her search."; return 0
    fi
    if [ ! -f "$SEARXNG_DIR/settings.yml" ]; then   # its secret is made here, on this Mac; never in this folder or git
        umask 077
        printf 'use_default_settings: true\nserver:\n  bind_address: "127.0.0.1"\n  port: %s\n  secret_key: "%s"\n  limiter: false\n  image_proxy: false\nsearch:\n  safe_search: 1\n  formats: [html, json]\n' \
            "$SEARXNG_PORT" "$(LC_ALL=C tr -dc 'a-f0-9' < /dev/urandom | head -c 64)" > "$SEARXNG_DIR/settings.yml"
        umask 022
    fi
    AGENT_ENV="SEARXNG_SETTINGS_PATH=$SEARXNG_DIR/settings.yml"
    install_agent "$L_SEARXNG" "$SEARXNG_DIR/src" searxng "$SEARXNG_DIR/venv/bin/python" -m searx.webapp
    AGENT_ENV=""
    env_add "$BRIDGE_DIR/.env" SEARXNG on || true
    env_swap "$BRIDGE_DIR/.env" SEARXNG off on || true
    say "ok       web search: SearXNG runs on this Mac (127.0.0.1:$SEARXNG_PORT) at login; DuckDuckGo is the fallback"
    say "         Turn it off:  ./setup-mac.sh --web-search off"
}
searxng_off() {
    step "Her web search (SearXNG on this Mac)"
    remove_agent "$L_SEARXNG" "her web search (SearXNG): DuckDuckGo is her search now"
    env_swap "$BRIDGE_DIR/.env" SEARXNG on off || true
    say "         SearXNG's files stay in $SEARXNG_DIR (delete that folder to remove them)."
}
browser_on() {
    step "Her browser (Playwright, for your sites)"
    bpy="$BRIDGE_DIR/.venv/bin/python"
    [ -x "$bpy" ] || { say "note     her browser: the Bridge is not installed yet; run ./setup-mac.sh first."; return 0; }
    if "$bpy" -m pip install -q "$PLAYWRIGHT_PIN" >> "$LOG_DIR/setup.log" 2>&1 && "$bpy" -m playwright install chromium >> "$LOG_DIR/setup.log" 2>&1; then
        say "ok       her browser is installed. Sign in to your sites once, in its window (your passwords go to the sites, never to Amika):"
        say "           cd amika-watch-bridge && .venv/bin/python -m bridge.eyes login"
        say "         She reads them only when you ask, read-only; posting always asks you first with a preview."
    else
        say "note     her browser did not install (see $LOG_DIR/setup.log). Search, pages and the news still work."
    fi
}
browser_off() {
    step "Her browser (Playwright, for your sites)"
    bpy="$BRIDGE_DIR/.venv/bin/python"
    if [ -x "$bpy" ] && (cd "$BRIDGE_DIR" && "$bpy" -m bridge.eyes logout) >> "$LOG_DIR/setup.log" 2>&1; then
        say "ok       her browser's sign-ins are removed from this Mac"
    else
        say "warn     her browser's sign-ins were not removed (setup.log says why)"
    fi
}
if [ "$CHECK" = 0 ]; then
    case "$WEB_SEARCH" in on) searxng_on ;; off) searxng_off ;; esac
    case "$BROWSER" in on) browser_on ;; off) browser_off ;; esac
fi

# ------------------------------------------------------------------ 8. what works
step "What works now"
NEXT=""
next() { [ -n "$NEXT" ] || NEXT=$1; }   # the first thing that is not ready is the one next step
if [ -n "$A_FAILED" ]; then
    say "Option A      PROBLEM   not installed: $A_FAILED"
    next "Option A is not installed ($A_FAILED). Run  ./setup-mac.sh --tier a  in a Terminal window to try again; until then this Mac runs the smaller brain."
fi

if http_ok "http://127.0.0.1:$BRIDGE_PORT/health"; then
    BRIDGE_UP=1
    say "Bridge        ok        answers on this Mac, port $BRIDGE_PORT"
else
    BRIDGE_UP=0
    say "Bridge        PROBLEM   nothing answers on port $BRIDGE_PORT"
    if [ "$CHECK" = 1 ] && [ ! -f "$BRIDGE_DIR/.env" ]; then next "Run  ./setup-mac.sh  (without --check) to install Amika."
    else next "Look at $HOME/Library/Logs/AmikaBridge/launchd.log for why the Bridge does not start, then run ./setup-mac.sh again."; fi
fi

if ! find_ollama; then
    say "Ollama model  missing   Ollama is not installed"
    next "Install Ollama: open $OLLAMA_DOWNLOAD, download it, drag Ollama into Applications, open it once. Then run ./setup-mac.sh again."
elif ! http_ok "$OLLAMA_URL/api/version"; then
    say "Ollama model  waiting   Ollama is installed but not running"
    next "Open Ollama from Applications, then run ./setup-mac.sh again."
elif model_pulled; then
    say "Ollama model  ok        $MODEL"
else
    say "Ollama model  missing   $MODEL is not downloaded yet"
    next "Run  ./setup-mac.sh  again and say yes to the model download (or:  ollama pull $MODEL )."
fi
if [ "$CHIP" = Intel ]; then
    if ! ollama_settings_set; then
        say "Ollama setup  missing   $OLLAMA_SETTINGS are not set for this login session"
        next "Run  ./setup-mac.sh  (without --check): it sets Ollama's settings for this Mac."
    elif ! find_ollama || ! http_ok "$OLLAMA_URL/api/version"; then
        say "Ollama setup  set       $OLLAMA_SETTINGS, read by Ollama when it starts"
    elif differs=$(ollama_started_with); then
        if [ -z "$differs" ]; then
            say "Ollama setup  ok        Ollama started with $OLLAMA_SETTINGS (its log says so)"
        else
            say "Ollama setup  waiting   Ollama was started before its settings were set (its log says: $differs)"
            next "Quit Ollama (the llama in the menu bar > Quit Ollama) and open it again, so it starts with its settings; then run  ./setup-mac.sh --check ."
        fi
    else
        say "Ollama setup  set       $OLLAMA_SETTINGS; whether the Ollama now running started with them is not"
        say "              known here (no \"server config\" line in $OLLAMA_LOG). docs/INSTALL.md says how to check."
    fi
fi

[ "$TIER" = a ] || brain_health
MIND_STATE=$(health_field mind_state)
if [ "$TIER" != a ] && [ -n "$MIND_STATE" ]; then
    read_s=$(printf '%s' "$BRAIN_HEALTH" | sed -n 's/.*"persona_read"[^}]*"seconds"[[:space:]]*:[[:space:]]*\([0-9.]*\).*/\1/p')
    case "$MIND_STATE" in
        ready)
            if [ -n "$read_s" ]; then say "Her brain     ok        ready (read her persona in $(secs "$read_s") s; model $MODEL)"
            else say "Her brain     ok        ready (model $MODEL)"; fi ;;
        warming)
            so_far=$(health_field warming_s)
            case "$so_far" in ""|*[!0-9.]*) so_far=0 ;; esac
            say "Her brain     warming   reading her persona, $(secs "$so_far") s so far (model $MODEL)"
            next "Her brain is reading her persona (on an Intel Mac about two minutes; she says she is waking up until then). Then run  ./setup-mac.sh --check ." ;;
        waiting)
            say "Her brain     waiting   for Ollama and $MODEL: she loads it by herself as soon as both are there"
            next "Her brain waits for Ollama and $MODEL: open Ollama, and run  ollama pull $MODEL  if it is missing; then run  ./setup-mac.sh --check ." ;;
        *)
            say "Her brain     ok        answers on port 5202 (she says: $MIND_STATE)" ;;
    esac
elif http_ok "$BRAIN_PROBE"; then
    case "$TIER" in a) say "Her brain     ok        real OpenAmika answers on port 5202" ;;
                    *) say "Her brain     ok        answers on port 5202 (model $MODEL)" ;; esac
elif [ -n "$BRAIN_STATE" ]; then
    say "Her brain     waiting   $BRAIN_STATE"
    next "Her brain is $BRAIN_STATE."
elif [ -f "$(plist_path "$L_BRAIN")" ] || [ -f "$(plist_path "$L_OPENAMIKA")" ]; then
    say "Her brain     starting  installed, but not answering on port 5202 yet"
    if [ "$LIVE_PENDING" = 1 ] || [ ! -f "$SUPPORT_DIR/bridge-live" ]; then
        next "Give her brain a minute (it loads its models), then run  ./setup-mac.sh  again: it connects the Bridge to her. Still not answering: look in $LOG_DIR."
    else
        next "Give her brain a minute (it loads its models), then run  ./setup-mac.sh --check . Still not answering: look in $LOG_DIR."
    fi
else
    say "Her brain     missing   not installed"
    next "Run  ./setup-mac.sh  to install her brain."
fi

if [ "$TIER" != a ] && [ -f "$SUPPORT_DIR/brain-text-only" ]; then
    say "Her voice     PROBLEM   her brain's ears and stock voice are not installed: their packages have no build for this Mac yet"
    next "Her brain answers typed messages only on this Mac for now (pip's reason: $LOG_DIR/setup.log). Update this folder (git pull) and run ./setup-mac.sh again when a fix lands."
elif [ "$TIER" = b-lite ]; then
    # B-lite: her brain serves the stock voice itself. "ok" only when it really spoke one test line just now
    # (amika-watch-bridge/voice_check.py: a WAV with sound came back; it is not played and not kept).
    not_hers="the stock voice (Kokoro), not Amika's own: hers needs Apple Silicon, macOS 14+ and 16 GB"
    if [ ! -x "$BRAIN_DIR/.venv/bin/python" ] || [ ! -f "$BRIDGE_DIR/voice_check.py" ]; then
        say "Her voice     stock     B-lite speaks with $not_hers"
    elif ! http_ok "$VOICE_URL/ping"; then
        say "Her voice     starting  the stock voice does not answer on port 8002 yet"
        next "Give her voice a minute to load, then run  ./setup-mac.sh --check . Still not answering: look in $LOG_DIR/brain.log."
    else
        spoke=$("$BRAIN_DIR/.venv/bin/python" -I "$BRIDGE_DIR/voice_check.py" "$VOICE_URL" "${AMIKA_VOICE_WAIT:-60}" 2>/dev/null | head -n 1 || true)
        case "$spoke" in
            "ok "*)
                # shellcheck disable=SC2086
                set -- $spoke
                say "Her voice     ok        spoke a test line: $3 s of sound, made in $2 s. This is $not_hers" ;;
            "timeout "*)
                say "Her voice     PROBLEM   the stock voice answers but did not speak a test line within ${spoke#timeout } s"
                next "Her voice is too slow or stuck: run  ./setup-mac.sh --check  once more (the first line after a start is the slowest); still so: look in $LOG_DIR/brain.log." ;;
            *)
                say "Her voice     PROBLEM   the stock voice answers but could not speak a test line (${spoke:-the check did not run})"
                next "Her voice cannot speak: look in $LOG_DIR/brain.log for the reason, then run ./setup-mac.sh again." ;;
        esac
    fi
elif voice_installed && http_ok "$VOICE_URL/ping"; then   # without her voice installed, port 8002 is the stock voice
    say "Her voice     ok        Amika's own voice answers on port 8002"
elif voice_installed; then
    say "Her voice     starting  installed, but not answering on port 8002 yet"
    next "Give her voice a minute to load, then run  ./setup-mac.sh --check . Still not answering: look in $LOG_DIR/voice.log."
else
    say "Her voice     waiting   not installed: its license is yours to accept (Amika speaks with the stock voice until then)"
    next "Run  ./setup-mac.sh  in a Terminal window and type yes when her voice license is shown."
fi

case "$(env_get "$BRIDGE_DIR/.env" VISION_PROVIDER || true)" in
    ollama) say "Look          ok        she sees with $(env_get "$BRIDGE_DIR/.env" VISION_MODEL || true), on this Mac (the photo is not kept)" ;;
    openamika) say "Look          ok        she sees through OpenAmika's own eyes" ;;
    *) say "Look          off       no model that sees images is set (the Bridge answers Look with a stand-in sentence)" ;;
esac

# Her look: what the Bridge itself says it serves (GET /art/manifest). The key goes to curl on its standard input,
# never on a command line; only the number of sizes is read from the answer, never a file name.
art_sizes() {
    key=$(env_get "$BRIDGE_DIR/.env" BRIDGE_API_KEY || true)
    key=${key#[\"\']}; key=${key%[\"\']}
    [ -n "$key" ] || return 1
    printf 'header = "X-API-Key: %s"\n' "$key" \
        | curl -fsS -m 8 -K - "http://127.0.0.1:$BRIDGE_PORT/art/manifest" 2>/dev/null | grep -o '"method"' | wc -l | tr -d ' '
}
if [ "$BRIDGE_UP" = 0 ]; then
    say "Her look      waiting   needs the Bridge"
else
    sizes=$(art_sizes || true)
    case "$sizes" in ""|*[!0-9]*) sizes=0 ;; esac
    if [ "$sizes" -ge 8 ]; then
        say "Her look      ok        her own art ($sizes sizes)"
    elif [ "$sizes" -gt 0 ]; then
        say "Her look      ok        her own art ($sizes of 8 sizes; a Watch size that is missing shows the drawn face)"
    elif ! art_here; then
        say "Her look      drawn     the drawn face (no art pack found: give it with  ./setup-mac.sh --art-pack PATH_TO/amika-art-pack.zip )"
    elif [ "$(env_get "$BRIDGE_DIR/.env" ART_PACK_DIR || true)" != "$ART_DIR" ]; then
        say "Her look      drawn     the drawn face (no art pack found: the Bridge's ART_PACK_DIR names another folder than $ART_DIR)"
    else
        say "Her look      drawn     the drawn face (no art pack found: the Bridge serves none of the art in $ART_DIR)"
        say "              to do     run  ./setup-mac.sh  again; still the drawn face: the pack may be incomplete, ask for it again"
    fi
fi

if [ "$BRIDGE_UP" = 1 ] && [ "$CHECK" = 0 ] && [ -x "$BRIDGE_DIR/.venv/bin/python" ]; then
    say "Pairing QR    ok        below; scan it with the Amika app on the iPhone (Settings > Pair Bridge)"
    say ""
    "$BRIDGE_DIR/.venv/bin/python" "$BRIDGE_DIR/install_helper.py" pair "$BRIDGE_DIR" \
        || say "              (the code could not be printed here: open  http://localhost:$BRIDGE_PORT/pair  in Safari on this Mac)"
elif [ "$BRIDGE_UP" = 1 ]; then
    say "Pairing QR    ready     run  ./setup-mac.sh  to print it, or open  http://localhost:$BRIDGE_PORT/pair  in Safari on this Mac"
else
    say "Pairing QR    waiting   needs the Bridge"
fi

# ------------------------------------------------------------------ 9. Xcode, your iPhone and Watch (only looks)
# ver_lt A B: A is an older version than B (up to three numbers).
ver_lt() {
    awk -v a="$1" -v b="$2" 'BEGIN { split(a, x, "."); split(b, y, ".")
        for (i = 1; i <= 3; i++) { if ((x[i] + 0) < (y[i] + 0)) exit 0; if ((x[i] + 0) > (y[i] + 0)) exit 1 }
        exit 1 }'
}
APPS_DIR=${AMIKA_APPS_DIR:-/Applications}
XCODE_VERSION=$(xcodebuild -version 2>/dev/null | sed -n 's/^Xcode \([0-9.]*\).*/\1/p' | head -n 1) || XCODE_VERSION=""
XCODE_APP=""
for app in "$APPS_DIR"/Xcode*.app; do [ -d "$app" ] && XCODE_APP=$app; done
if [ "$MACOS_MAJOR" -gt 0 ] && ! ver_lt "$MACOS" "$XCODE_NEWEST_NEEDS_MACOS"; then
    GET_XCODE="Install Xcode from the App Store (free, several GB), then open it once and let it install the iOS and watchOS parts. If the App Store says this macOS is too old for its Xcode, either update macOS (Software Update) or open  https://developer.apple.com/download/all/?q=Xcode  and take the newest Xcode 26.4 or later whose page names macOS $MACOS."
else
    GET_XCODE="Get Xcode $XCODE_BUILT_WITH (free): open  $XCODE_DOWNLOADS  in Safari, sign in with your Apple ID, download 'Xcode $XCODE_BUILT_WITH' (a .xip file, several GB), double-click it (unpacking takes minutes), drag Xcode into Applications, open it once and let it install the iOS and watchOS parts. Not the App Store: it offers only the newest Xcode, which does not run on this macOS."
fi
XCODE_OK=0
# xcode_todo SHORT LONG: what to do is printed under the Xcode line whatever else is waiting; the short form can be the next step.
xcode_todo() { say "              to do     $2"; next "$1 (the Xcode line above has the steps)."; }
if [ -n "$XCODE_VERSION" ] && ! ver_lt "$XCODE_VERSION" 26.0; then
    XCODE_OK=1
    if ver_lt "$XCODE_VERSION" "$XCODE_BUILT_WITH"; then
        say "Xcode         ok        $XCODE_VERSION (older than $XCODE_BUILT_WITH, which the apps are built with: not measured)"
    else
        say "Xcode         ok        $XCODE_VERSION"
    fi
elif [ "$MACOS_MAJOR" -gt 0 ] && ver_lt "$MACOS" "$XCODE_NEEDS_MACOS"; then
    say "Xcode         PROBLEM   macOS $MACOS is too old for Xcode $XCODE_BUILT_WITH, which builds the apps (it needs macOS $XCODE_NEEDS_MACOS or newer)"
    xcode_todo "Update macOS so that Xcode $XCODE_BUILT_WITH can run" "Apple menu > System Settings > General > Software Update: install the newest macOS it offers (Sequoia $XCODE_NEEDS_MACOS or newer; free, about an hour). Then run  ./setup-mac.sh --check  again: it says which Xcode to get."
elif [ -n "$XCODE_VERSION" ]; then
    say "Xcode         PROBLEM   Xcode $XCODE_VERSION is too old: the apps need the iOS 26 tools (Xcode $XCODE_BUILT_WITH)"
    xcode_todo "Get Xcode $XCODE_BUILT_WITH" "$GET_XCODE"
elif [ -n "$XCODE_APP" ]; then
    say "Xcode         waiting   $XCODE_APP is there, but its tools are not the ones in use yet"
    xcode_todo "Point this Mac at Xcode" "Open Xcode once and let it install its parts. Then run:  sudo xcode-select -s \"$XCODE_APP\"  (it asks for your Mac's password; this one command needs sudo, nothing else here does). Then  ./setup-mac.sh --check ."
else
    say "Xcode         missing   it builds the iPhone and Watch apps"
    xcode_todo "Get Xcode $XCODE_BUILT_WITH" "$GET_XCODE"
fi

# The iPhone and Watch that Xcode can see, with their software versions. Their names are not printed (a name is
# often a person's); the model is. Nothing here was run against a real device: not measured.
if [ "$XCODE_OK" = 1 ]; then
    PYJSON=""
    if [ -x "$BRIDGE_DIR/.venv/bin/python" ]; then PYJSON="$BRIDGE_DIR/.venv/bin/python"; else PYJSON=$(command -v python3 2>/dev/null || true); fi
    devices_json=$(mktemp)
    devices=""
    if [ -n "$PYJSON" ] && xcrun devicectl list devices --quiet --json-output "$devices_json" >/dev/null 2>&1; then
        devices=$("$PYJSON" - "$devices_json" <<'EOF' || true
import json, sys
try:
    data = json.load(open(sys.argv[1], encoding="utf-8"))
except (OSError, ValueError):
    data = {}
def table(value):
    return value if isinstance(value, dict) else {}
devices = table(table(data).get("result")).get("devices")
for d in devices if isinstance(devices, list) else []:
    hw, props = table(table(d).get("hardwareProperties")), table(table(d).get("deviceProperties"))
    platform = hw.get("platform")
    # The apps go on an iPhone and its Watch: an iPad or Apple TV that Xcode also sees is not a target.
    if platform == "watchOS":
        kind = "Watch"
    elif platform == "iOS" and hw.get("deviceType", "iPhone") == "iPhone":
        kind = "iPhone"
    else:
        continue
    fields = [kind, platform, str(hw.get("marketingName") or kind), str(props.get("osVersionNumber") or "-"),
              str(props.get("developerModeStatus") or "-")]
    print("|".join(f.replace("|", " ") for f in fields))
EOF
)
    fi
    rm -f "$devices_json"
    if [ -z "$devices" ]; then
        say "iPhone        waiting   Xcode sees none: connect the iPhone by cable, unlock it and tap Trust (its Watch shows up with it)"
    else
        while IFS='|' read -r kind platform model version devmode; do
            label=$(printf '%-13s' "$kind")
            if [ "$version" = "-" ]; then
                say "$label not read  $model: Xcode sees it, but not its $platform version"
            elif ver_lt "$version" "$APPS_NEED_OS"; then
                say "$label PROBLEM   $model runs $platform $version: the apps need $platform $APPS_NEED_OS or newer"
                next "Update the $kind to $platform $APPS_NEED_OS or newer (on the iPhone: Settings > General > Software Update; for the Watch: the Watch app > General > Software Update)."
            elif ver_lt "$XCODE_VERSION" "$(printf '%s' "$version" | cut -d. -f1,2)"; then
                say "$label check     $model, $platform $version: newer than Xcode $XCODE_VERSION. Whether this Xcode installs onto it is not measured."
                say "                        If Xcode refuses, resideload.sh prints its reason; docs/INSTALL.md, 'When Xcode refuses your"
                say "                        iPhone or Watch', lists what to do. Until it has worked once, hold back further updates of this $kind."
            else
                say "$label ok        $model, $platform $version"
            fi
            if [ "$devmode" = disabled ]; then
                say "              note      Developer Mode is off on this $kind: Settings > Privacy & Security > Developer Mode, then restart it"
            fi
        done <<EOF
$devices
EOF
    fi
    # Way 1 (Xcode installs) or way 1b (docs/INSTALL.md, "Which way"): the read-only devicectl calls of resideload.sh --check.
    if [ -n "$devices" ] && [ -n "$PYJSON" ] && [ -f "$ROOT/tools/device_ready.py" ]; then
        pre=$(mktemp -d)
        xcrun devicectl list devices --quiet --json-output "$pre/devices.json" >/dev/null 2>&1 || true
        phone_udid=$("$PYJSON" -I "$ROOT/tools/device_ready.py" --devices "$pre/devices.json" 2>/dev/null | awk -F '\t' '$1 == "iphone" { print $2; exit }') || phone_udid=""
        xcrun devicectl list preferredDDI --json-output "$pre/preferred.json" >"$pre/preferred.txt" 2>&1 || true
        set -- --xcode "$XCODE_VERSION" --devices "$pre/devices.json" --preferred-ddi "$pre/preferred.json" --preferred-text "$pre/preferred.txt"
        if [ -n "$phone_udid" ]; then
            ddi_status=0
            xcrun devicectl device info ddiServices --device "$phone_udid" --json-output "$pre/ddi.json" >"$pre/ddi.txt" 2>&1 || ddi_status=$?
            set -- "$@" --device "$phone_udid" --ddi-status "$ddi_status" --ddi-services "$pre/ddi.json" --ddi-stderr "$pre/ddi.txt"
        fi
        way=$("$PYJSON" -I "$ROOT/tools/device_ready.py" "$@" 2>/dev/null | awk -F '\t' '$1 == "verdict" { print $2 "|" $3 }') || way=""
        rm -rf "$pre"
        case "${way%%|*}" in
            works) say "Install way   1         ${way#*|}: ./resideload.sh" ;;
            no-services) say "Install way   1b        ${way#*|}: ./resideload.sh --way-1b (docs/INSTALL.md, way 1b)" ;;
            *) say "Install way   not read  ${way#*|}" ;;
        esac
    fi
fi

say ""
say "If the Mac's firewall is on (System Settings > Network > Firewall), allow incoming connections for the Bridge's"
say "Python when macOS asks, or the iPhone cannot reach it. docs/INSTALL.md, 'Pairing', has the steps."
say ""
if [ -n "$NEXT" ]; then
    say "Next step: $NEXT"
else
    say "Next step: put the apps on your iPhone and Watch (docs/INSTALL.md, step 2), then scan the pairing QR."
fi

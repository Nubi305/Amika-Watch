#!/bin/sh
# Amika Bridge installer for a Mac (and Linux). docs/INSTALL.md walks through it.
#
#   ./install.sh                 install, or check an existing install (a second run changes nothing)
#   ./install.sh --upgrade       backup first (backup.sh), git pull, uv sync --locked, restart
#   ./install.sh --yes           no questions (CI); --no-autostart  skip the login item; --no-start  do not start it
#   ./install.sh --skip-checks   do not knock on OpenAmika's and Ollama's ports
#   ./install.sh --tailscale     away from home (optional): tailscale serve over HTTPS + TAILSCALE_URL (never installs it)
#   ./install.sh --guard         optional crisis guard model: 5.1 GB download, SHA-256 checked, into Ollama as amika-guard
#
# What it does: downloads uv (a pinned release, SHA-256 checked, into .tools/), lets uv install Python and build .venv
# exactly as uv.lock says (every package hash-checked), writes .env from .env.example
# with a fresh random BRIDGE_API_KEY (owner-only; an existing .env or key is never overwritten), checks BRIDGE_PORT
# is free, registers the launchd agent ~/Library/LaunchAgents/com.amika.bridge.plist (Linux: a systemd user unit),
# starts the Bridge, reports OpenAmika and Ollama as ok / missing / not checked, and prints the pairing code.
# It downloads no model unless you ask with --guard (the crisis card works without one, from a phrase list), and
# never changes the firewall: the Mac's one manual step is printed at the end.
# Remove everything with ./uninstall.sh (bridge.db and .env stay unless --purge).
set -eu
umask 077

HERE=$(cd "$(dirname "$0")" && pwd)
LABEL=com.amika.bridge
UNIT=amika-bridge.service
UPGRADE=0 AUTOSTART=1 START=1 SKIP_CHECKS="" TAILSCALE=0 GUARD=0
for arg in "$@"; do
    case "$arg" in
        --upgrade) UPGRADE=1 ;;
        --yes|-y) ;;  # accepted for symmetry with install.ps1 -Yes: nothing here asks a question
        --no-autostart) AUTOSTART=0 ;;
        --no-start) START=0 ;;
        --skip-checks) SKIP_CHECKS=--skip-checks ;;
        --tailscale) TAILSCALE=1 ;;
        --guard) GUARD=1 ;;
        -h|--help) sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $arg (see ./install.sh --help)" >&2; exit 1 ;;
    esac
done
# Tests and CI may pretend to be another system; normally this is uname's answer.
OS=${AMIKA_INSTALL_OS:-$(uname -s)}

say() { printf '%s\n' "$*"; }
step() { printf '\n== %s\n' "$*"; }
fail() { printf 'PROBLEM  %s\n' "$*" >&2; exit 1; }

# ------------------------------------------------------------------ uv (docs/REUSE.md section 1 item 9)
# uv installs Python itself and builds .venv from uv.lock. Pinned to one release; each archive's SHA-256 below was
# taken from that release and is checked before anything is unpacked. No "curl | sh".
UV_VERSION=0.13.10
UV_DIR="$HERE/.tools/uv-$UV_VERSION"
UV_BASE_URL="https://github.com/astral-sh/uv/releases/download/$UV_VERSION"

uv_asset() {
    arch=$(uname -m)
    case "$OS-$arch" in
        Darwin-arm64|Darwin-aarch64) echo "uv-aarch64-apple-darwin.tar.gz e419bf07533bdbf48795fc793601c834dd79db57a8c49ce8e25cfe3a8639958d" ;;
        Darwin-x86_64) echo "uv-x86_64-apple-darwin.tar.gz 153e03197588204c04fc4c81cc4bafbfa4280222a385e4ee36a87aeec0ae63b4" ;;
        Linux-x86_64) echo "uv-x86_64-unknown-linux-gnu.tar.gz bf65ac1a0af10f92c522d91ac096c7c0a39657647b155577e7836c2cbbb4526c" ;;
        Linux-aarch64|Linux-arm64) echo "uv-aarch64-unknown-linux-gnu.tar.gz 14590f644805a6234ffe071154340669e38137f38e60aa9629690119704107d2" ;;
        *) return 1 ;;
    esac
}

sha256_of() {
    if command -v shasum >/dev/null 2>&1; then shasum -a 256 "$1" | cut -d' ' -f1
    else sha256sum "$1" | cut -d' ' -f1; fi
}

ensure_uv() {
    if [ -n "${AMIKA_UV:-}" ]; then UV=$AMIKA_UV; return 0; fi  # tests and CI may bring their own
    UV="$UV_DIR/uv"
    if [ -x "$UV" ]; then say "ok       uv $UV_VERSION already in .tools/"; return 0; fi
    pick=$(uv_asset) || fail "No uv build for this system ($OS $(uname -m)). Install uv $UV_VERSION yourself and run: AMIKA_UV=/path/to/uv ./install.sh"
    asset=${pick%% *} want=${pick#* }
    tmp=$(mktemp -d)
    curl -fsSL --proto '=https' --tlsv1.2 -o "$tmp/$asset" "$UV_BASE_URL/$asset" \
        || { rm -rf "$tmp"; fail "Could not download uv from github.com (network?). Run ./install.sh again when online."; }
    got=$(sha256_of "$tmp/$asset")
    if [ "$got" != "$want" ]; then
        rm -rf "$tmp"
        fail "The downloaded uv does not match its pinned SHA-256 (got $got). Nothing was installed. Try again later; if it repeats, report it."
    fi
    tar -xzf "$tmp/$asset" -C "$tmp"
    mkdir -p "$UV_DIR"
    found=$(find "$tmp" -type f -name uv | head -n 1)
    [ -n "$found" ] || { rm -rf "$tmp"; fail "The uv archive had no uv program in it."; }
    mv "$found" "$UV"
    chmod 755 "$UV"
    rm -rf "$tmp"
    say "ok       uv $UV_VERSION downloaded to .tools/ (SHA-256 checked)"
}

VENV_PY="$HERE/.venv/bin/python"
HELPER="$HERE/install_helper.py"

# ------------------------------------------------------------------ autostart
launch_agent_path() { printf '%s/Library/LaunchAgents/%s.plist' "$HOME" "$LABEL"; }
systemd_unit_path() { printf '%s/systemd/user/%s' "${XDG_CONFIG_HOME:-$HOME/.config}" "$UNIT"; }

render_plist() {
    # The plist template M6 ships, with its two placeholders filled in. A "|" or "&" in a path would break sed.
    case "$HERE$HOME" in *'|'*|*'&'*) fail "The folder path contains a pipe or an ampersand character; move amika-watch-bridge to a simpler path." ;; esac
    sed -e "s|__BRIDGE_DIR__|$HERE|g" -e "s|__HOME__|$HOME|g" "$HERE/com.amika.bridge.plist"
}

render_unit() {
    cat <<EOF
[Unit]
Description=Amika Bridge
After=network-online.target

[Service]
WorkingDirectory=$HERE
ExecStart=$VENV_PY main.py
Restart=on-failure
RestartSec=30
# exit code 2 = a bad .env or a taken port: restarting cannot fix it
RestartPreventExitStatus=2

[Install]
WantedBy=default.target
EOF
}

# Writes $2 from stdin only when it differs; says whether it changed. Returns 0 if changed, 1 if the same.
write_if_changed() {
    tmp="$2.tmp.$$"
    cat > "$tmp"
    if [ -f "$2" ] && cmp -s "$tmp" "$2"; then rm -f "$tmp"; return 1; fi
    mv "$tmp" "$2"
    chmod 644 "$2"
    return 0
}

register_autostart() {
    case "$OS" in
        Darwin)
            mkdir -p "$HOME/Library/LaunchAgents" "$HOME/Library/Logs/AmikaBridge"
            plist=$(launch_agent_path)
            if render_plist | write_if_changed "$plist" "$plist"; then
                say "ok       login item written: $plist"
                launchctl unload "$plist" >/dev/null 2>&1 || true
                AUTOSTART_CHANGED=1
            else
                say "ok       login item already in place: $plist"
            fi
            ;;
        Linux)
            if ! command -v systemctl >/dev/null 2>&1 || ! systemctl --user show-environment >/dev/null 2>&1; then
                say "not set  no systemd user session here: start it yourself with  cd $HERE && .venv/bin/python main.py"
                AUTOSTART=0
                return 0
            fi
            unit=$(systemd_unit_path)
            mkdir -p "$(dirname "$unit")"
            if render_unit | write_if_changed "$unit" "$unit"; then
                systemctl --user daemon-reload
                systemctl --user enable "$UNIT" >/dev/null
                say "ok       systemd user unit written and enabled: $unit"
                AUTOSTART_CHANGED=1
            else
                say "ok       systemd user unit already in place: $unit"
            fi
            ;;
        *) say "not set  autostart is not supported on $OS by this script" ; AUTOSTART=0 ;;
    esac
}

bridge_running() { "$VENV_PY" "$HELPER" wait "$HERE" 0 >/dev/null 2>&1; }

start_bridge() {
    case "$OS" in
        Darwin)
            plist=$(launch_agent_path)
            if [ "$AUTOSTART" = 1 ] && [ -f "$plist" ]; then
                # load -w starts it (RunAtLoad); kickstart -k restarts one that is already loaded.
                if [ "${1:-}" = restart ]; then
                    launchctl kickstart -k "gui/$(id -u)/$LABEL" >/dev/null 2>&1 || {
                        launchctl unload "$plist" >/dev/null 2>&1 || true
                        launchctl load -w "$plist"
                    }
                else
                    launchctl load -w "$plist" 2>/dev/null || true
                fi
                return 0
            fi
            ;;
        Linux)
            if [ "$AUTOSTART" = 1 ] && [ -f "$(systemd_unit_path)" ]; then
                systemctl --user restart "$UNIT"
                return 0
            fi
            ;;
    esac
    # No login item: run it in the background for now, its output in logs/bridge-console.log.
    mkdir -p "$HERE/logs"
    (cd "$HERE" && nohup "$VENV_PY" main.py >> "$HERE/logs/bridge-console.log" 2>&1 &)
}

# ------------------------------------------------------------------ 1. upgrade: backup + pull
if [ "$UPGRADE" = 1 ]; then
    step "Upgrade: backup, then git pull"
    if [ -f "$HERE/.env" ] || [ -f "$HERE/bridge.db" ]; then
        sh "$HERE/backup.sh" || fail "The backup failed, so nothing was updated. Fix the backup (see above) first."
    else
        say "ok       nothing to back up yet (no .env, no bridge.db)"
    fi
    git -C "$HERE" pull --ff-only || fail "git pull failed (local changes or no network). Nothing else was changed; your backup is above."
fi

# ------------------------------------------------------------------ 2. uv, Python and packages
step "uv"
ensure_uv
step "Python and packages (uv sync --locked)"
# only-managed: uv's own Python (the version in .python-version), never whatever python3 is on this machine.
if ! (cd "$HERE" && UV_PYTHON_PREFERENCE=only-managed "$UV" sync --locked --no-dev --quiet); then
    fail "uv sync failed (network, or uv.lock does not match pyproject.toml: see the lines above). Run ./install.sh again when fixed."
fi
[ -x "$VENV_PY" ] || fail "uv sync finished but there is no .venv/bin/python. Delete the .venv folder and run ./install.sh again."
say "ok       .venv matches uv.lock ($("$VENV_PY" -c 'import sys; print("Python %d.%d.%d" % sys.version_info[:3])'))"

# ------------------------------------------------------------------ 3. .env
step ".env"
"$VENV_PY" "$HELPER" env "$HERE" || fail "Could not write .env (see above)."

# ------------------------------------------------------------------ 4. port
step "Port"
"$VENV_PY" "$HELPER" port "$HERE" || exit 2

# ------------------------------------------------------------------ 4b. Tailscale (optional, D-34; never installed by us)
step "Tailscale (optional: Amika away from home)"
ENV_BEFORE=$(cksum < "$HERE/.env")
if [ "$TAILSCALE" = 1 ]; then
    "$VENV_PY" "$HELPER" tailscale "$HERE" --setup \
        || fail "Tailscale was not set up (see above). The Bridge still works at home; run ./install.sh --tailscale again when fixed."
else
    "$VENV_PY" "$HELPER" tailscale "$HERE"
fi
ENV_CHANGED=0
[ "$(cksum < "$HERE/.env")" = "$ENV_BEFORE" ] || ENV_CHANGED=1

# ------------------------------------------------------------------ 5. autostart + start
AUTOSTART_CHANGED=0
step "Start at login"
if [ "$AUTOSTART" = 1 ]; then register_autostart; else say "skipped  (--no-autostart)"; fi

if [ "$START" = 1 ]; then
    step "Start"
    if [ "$UPGRADE" = 1 ] || [ "$AUTOSTART_CHANGED" = 1 ] || { [ "$ENV_CHANGED" = 1 ] && bridge_running; }; then
        start_bridge restart
        say "ok       Bridge (re)started"
    elif bridge_running; then
        say "ok       the Bridge is already running"
    else
        start_bridge
        say "ok       Bridge started"
    fi
    if ! "$VENV_PY" "$HELPER" wait "$HERE" "${AMIKA_INSTALL_WAIT:-40}"; then
        log_hint="$HERE/logs/bridge-console.log"
        [ "$OS" = Darwin ] && log_hint="$HOME/Library/Logs/AmikaBridge/launchd.log"
        [ "$OS" = Linux ] && [ "$AUTOSTART" = 1 ] && log_hint="journalctl --user -u $UNIT"
        fail "The Bridge did not answer on /health. Look at $log_hint for why (docs/INSTALL.md, 'When something fails')."
    fi
    say "ok       /health answers"
fi

# ------------------------------------------------------------------ 6. checks
step "OpenAmika and Ollama on this computer"
"$VENV_PY" "$HELPER" checks "$HERE" $SKIP_CHECKS

# ------------------------------------------------------------------ 6b. the crisis guard model (optional, docs/CRISIS.md)
# The crisis card works with no model: a list of explicit phrases adds it. The guard model also catches what a list
# cannot. It is only fetched on request, and a failure here never fails the install.
step "Crisis guard model (optional)"
OLLAMA_BIN=${AMIKA_OLLAMA:-ollama}
GUARD_TOOL=${AMIKA_GUARD_TOOL:-$HERE/tools/get_guard_model.py}
if [ "$GUARD" = 1 ]; then
    if ! command -v "$OLLAMA_BIN" >/dev/null 2>&1; then
        say "skipped  Ollama is not installed, and the guard model runs in it. Install Ollama (ollama.com), then: ./install.sh --guard"
    elif "$VENV_PY" "$GUARD_TOOL" --dir "$HERE/models" \
        && "$OLLAMA_BIN" create amika-guard -f "$HERE/models/Modelfile.amika-guard"; then
        say "ok       amika-guard is in Ollama (the pinned file, SHA-256 checked). Amika Lab > Crisis guard shows it working."
    else
        say "PROBLEM  The guard model was not set up (see above). The crisis card still works from the phrase list."
        say "         Try again later: ./install.sh --guard"
    fi
else
    say "The crisis card works now, from a list of explicit phrases (no model needed)."
    say "Optional: a guard model that also catches indirect lines. 5.1 GB download, runs in Ollama, wants about"
    say "  6 GB of free memory; on a Mac without much memory it can be too slow to help (docs/CRISIS.md)."
    say "  Add it any time:  ./install.sh --guard"
fi

# ------------------------------------------------------------------ 7. firewall, pairing, how to stop
step "Firewall (one manual step on a Mac)"
if [ "$OS" = Darwin ]; then
    say "If the Mac firewall is on: System Settings > Network > Firewall > Options > + > add"
    say "  $(readlink "$VENV_PY" 2>/dev/null || echo "$VENV_PY")  and set it to 'Allow incoming connections'."
else
    say "If a firewall runs here, allow BRIDGE_PORT (TCP, 8000 by default) from your home network only,"
    say "  e.g.  sudo ufw allow from 192.168.0.0/16 to any port 8000 proto tcp"
fi
say "Never forward this port on your router. Away from home, use Tailscale."

if [ "$START" = 1 ]; then
    step "Pair the iPhone"
    "$VENV_PY" "$HELPER" pair "$HERE"
fi

step "Stop or remove"
case "$OS" in
    Darwin) say "Stop until next login:  launchctl unload $(launch_agent_path)" ;;
    Linux) say "Stop:  systemctl --user stop $UNIT   (or kill the main.py process)" ;;
esac
say "Remove the login item:  ./uninstall.sh   (keeps .env and bridge.db; ./uninstall.sh --purge deletes them too)"
say "Update later:           ./install.sh --upgrade"
say ""
say "Done."

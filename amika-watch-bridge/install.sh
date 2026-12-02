#!/bin/sh
# Amika Bridge installer for a Mac (and Linux). docs/INSTALL.md walks through it.
#
#   ./install.sh                 install, or check an existing install (a second run changes nothing)
#   ./install.sh --upgrade       backup first (backup.sh), git pull, reinstall the requirements, restart
#   ./install.sh --yes           no questions (CI); --no-autostart  skip the login item; --no-start  do not start it
#   ./install.sh --skip-checks   do not knock on OpenAmika's and Ollama's ports
#
# What it does: checks Python 3.11+, makes .venv, installs the pinned requirements.txt, writes .env from .env.example
# with a fresh random BRIDGE_API_KEY (owner-only; an existing .env or key is never overwritten), checks BRIDGE_PORT
# is free, registers the launchd agent ~/Library/LaunchAgents/com.amika.bridge.plist (Linux: a systemd user unit),
# starts the Bridge, reports OpenAmika and Ollama as ok / missing / not checked, and prints the pairing code.
# It never downloads a model and never changes the firewall: the Mac's one manual step is printed at the end.
# Remove everything with ./uninstall.sh (bridge.db and .env stay unless --purge).
set -eu
umask 077

HERE=$(cd "$(dirname "$0")" && pwd)
LABEL=com.amika.bridge
UNIT=amika-bridge.service
UPGRADE=0 AUTOSTART=1 START=1 SKIP_CHECKS=""
for arg in "$@"; do
    case "$arg" in
        --upgrade) UPGRADE=1 ;;
        --yes|-y) ;;  # accepted for symmetry with install.ps1 -Yes: nothing here asks a question
        --no-autostart) AUTOSTART=0 ;;
        --no-start) START=0 ;;
        --skip-checks) SKIP_CHECKS=--skip-checks ;;
        -h|--help) sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $arg (see ./install.sh --help)" >&2; exit 1 ;;
    esac
done
# Tests and CI may pretend to be another system; normally this is uname's answer.
OS=${AMIKA_INSTALL_OS:-$(uname -s)}

say() { printf '%s\n' "$*"; }
step() { printf '\n== %s\n' "$*"; }
fail() { printf 'PROBLEM  %s\n' "$*" >&2; exit 1; }

# ------------------------------------------------------------------ Python 3.11+
find_python() {
    for candidate in ${AMIKA_PYTHON:-} python3.13 python3.12 python3.11 python3; do
        command -v "$candidate" >/dev/null 2>&1 || continue
        if "$candidate" -c 'import sys; raise SystemExit(0 if sys.version_info >= (3, 11) else 1)' 2>/dev/null; then
            command -v "$candidate"
            return 0
        fi
    done
    return 1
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

# ------------------------------------------------------------------ 1. Python
step "Python"
if [ -x "$VENV_PY" ] && "$VENV_PY" -c 'import sys; raise SystemExit(0 if sys.version_info >= (3, 11) else 1)' 2>/dev/null; then
    say "ok       .venv already has $("$VENV_PY" -c 'import sys; print("Python %d.%d.%d" % sys.version_info[:3])')"
else
    PY=$(find_python) || fail "Python 3.11 or newer is needed. Mac: install it from https://www.python.org/downloads/ (or: brew install python@3.13), then run ./install.sh again."
    say "ok       $("$PY" -c 'import sys; print("Python %d.%d.%d" % sys.version_info[:3])') at $PY"
    [ -e "$HERE/.venv" ] && fail "$HERE/.venv exists but is not a working Python 3.11+ venv. Remove it (rm -rf .venv) and run ./install.sh again."
    "$PY" -m venv "$HERE/.venv" || fail "Could not create .venv. Linux: install the venv package (e.g. sudo apt install python3-venv)."
    say "ok       .venv created"
fi

# ------------------------------------------------------------------ upgrade: backup + pull
if [ "$UPGRADE" = 1 ]; then
    step "Upgrade: backup, then git pull"
    if [ -f "$HERE/.env" ] || [ -f "$HERE/bridge.db" ]; then
        sh "$HERE/backup.sh" || fail "The backup failed, so nothing was updated. Fix the backup (see above) first."
    else
        say "ok       nothing to back up yet (no .env, no bridge.db)"
    fi
    git -C "$HERE" pull --ff-only || fail "git pull failed (local changes or no network). Nothing else was changed; your backup is above."
fi

# ------------------------------------------------------------------ 2. requirements
step "Requirements"
if [ "$UPGRADE" = 0 ] && "$VENV_PY" "$HELPER" stamp "$HERE" check; then
    say "ok       requirements.txt already installed in .venv"
else
    "$VENV_PY" -m pip install --disable-pip-version-check -q -r "$HERE/requirements.txt" \
        || fail "pip could not install requirements.txt (network? see the lines above). Run ./install.sh again when fixed."
    "$VENV_PY" "$HELPER" stamp "$HERE" write
    say "ok       requirements.txt installed"
fi

# ------------------------------------------------------------------ 3. .env
step ".env"
"$VENV_PY" "$HELPER" env "$HERE" || fail "Could not write .env (see above)."

# ------------------------------------------------------------------ 4. port
step "Port"
"$VENV_PY" "$HELPER" port "$HERE" || exit 2

# ------------------------------------------------------------------ 5. autostart + start
AUTOSTART_CHANGED=0
step "Start at login"
if [ "$AUTOSTART" = 1 ]; then register_autostart; else say "skipped  (--no-autostart)"; fi

if [ "$START" = 1 ]; then
    step "Start"
    if [ "$UPGRADE" = 1 ] || [ "$AUTOSTART_CHANGED" = 1 ]; then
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

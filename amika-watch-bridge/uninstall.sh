#!/bin/sh
# Removes what install.sh set up on a Mac (or Linux): stops the Bridge and removes its login item.
#
#   ./uninstall.sh            keeps .env (your key) and bridge.db (settings, chat history, mail tokens) and .venv
#   ./uninstall.sh --purge    also deletes .env, bridge.db (and its -wal/-shm files), .venv, .tools and logs/
#
# Backups in BACKUP_DIR (~/AmikaBackups by default) are never touched: delete them yourself if you want them gone.
# The Mac firewall entry, if you added one by hand, stays: remove python in System Settings > Network > Firewall.
set -eu

HERE=$(cd "$(dirname "$0")" && pwd)
LABEL=com.amika.bridge
UNIT=amika-bridge.service
PURGE=0
for arg in "$@"; do
    case "$arg" in
        --purge) PURGE=1 ;;
        -h|--help) sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $arg (see ./uninstall.sh --help)" >&2; exit 1 ;;
    esac
done
OS=${AMIKA_INSTALL_OS:-$(uname -s)}
say() { printf '%s\n' "$*"; }

case "$OS" in
    Darwin)
        plist="$HOME/Library/LaunchAgents/$LABEL.plist"
        if [ -f "$plist" ]; then
            launchctl unload -w "$plist" >/dev/null 2>&1 || true
            rm -f "$plist"
            say "removed  login item $plist (the Bridge is stopped)"
        else
            say "ok       no login item at $plist"
        fi
        ;;
    Linux)
        unit="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/$UNIT"
        if [ -f "$unit" ]; then
            if command -v systemctl >/dev/null 2>&1; then
                systemctl --user disable --now "$UNIT" >/dev/null 2>&1 || true
            fi
            rm -f "$unit"
            if command -v systemctl >/dev/null 2>&1; then systemctl --user daemon-reload >/dev/null 2>&1 || true; fi
            say "removed  systemd user unit $unit (the Bridge is stopped)"
        else
            say "ok       no systemd user unit at $unit"
        fi
        ;;
esac

# A Bridge started without a login item (install.sh --no-autostart, or by hand from this folder).
if command -v pkill >/dev/null 2>&1; then
    if pkill -f "$HERE/.venv/bin/python main.py" 2>/dev/null; then say "stopped  the Bridge started from $HERE"; fi
fi

# tailscale serve --bg keeps forwarding https://<pc>.ts.net to this port after the Bridge is gone. Turning it off is
# printed, not done: the same serve setting may be used for something else here.
if [ -f "$HERE/.env" ]; then
    ts_url=$(sed -n 's/^TAILSCALE_URL=//p' "$HERE/.env" | tail -n 1 | tr -d '\r')
    if [ -n "$ts_url" ]; then
        say "note     Tailscale still forwards $ts_url to the Bridge's port. Turn it off: tailscale serve --https=443 off"
    fi
fi

if [ "$PURGE" = 1 ]; then
    for item in .env bridge.db bridge.db-wal bridge.db-shm; do
        if [ -e "$HERE/$item" ]; then rm -f "$HERE/$item"; say "deleted  $item"; fi
    done
    for dir in .venv .tools logs; do
        if [ -d "$HERE/$dir" ]; then rm -rf "${HERE:?}/$dir"; say "deleted  $dir/"; fi
    done
    say "Backups in BACKUP_DIR (default ~/AmikaBackups) are kept: they hold your old key and snippets, delete them if needed."
    say "uv's Python and download cache stay (shared with other uv projects): uv python dir and uv cache dir show where."
else
    say "kept     .env and bridge.db (./uninstall.sh --purge deletes them)"
fi
say "Done. To install again: ./install.sh"

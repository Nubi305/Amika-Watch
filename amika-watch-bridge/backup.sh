#!/bin/sh
# Amika Bridge backup for Mac / Linux (spec 16.14, 21.2). Run it weekly and before every Bridge update.
#
#   ./backup.sh [DEST]
#
# Writes DEST/<YYYYmmdd-HHMMSS>/ with a copy of .env and of bridge.db (taken with SQLite's online backup, so it is
# consistent even while the Bridge runs). DEST: the argument, else BACKUP_DIR (environment or .env), else
# ~/AmikaBackups. The Bridge warns in its log when the newest backup there is older than 7 days.
#
# The backup holds the API key and recent message snippets: folders are 700 and files 600 (owner only, spec 20.1
# threat 6). Settings -> Delete All deletes these backup folders too (D-29: "This deletes everything Amika keeps,
# including backups. It cannot be undone."): only the stamped folders this script makes; anything else in DEST stays.
#
# Options (environment):
#   KEEP=8                 keep the newest 8 backup folders, remove older ones (they hold old snippets). 0 = keep all.
#   OPENAMIKA_DIR=/path    also copy OpenAmika's memory (memory_f/ and brain/memories/). Stop OpenAmika first,
#                          or the copy may catch a half-written file.
set -eu
umask 077

HERE=$(cd "$(dirname "$0")" && pwd)
ENV_FILE="$HERE/.env"

# The last value of KEY in .env, without surrounding quotes or a Windows line end.
env_value() {
    [ -f "$ENV_FILE" ] || return 0
    sed -n "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*//p" "$ENV_FILE" | tail -n 1 | tr -d '\r' | sed 's/^"\(.*\)"$/\1/; s/^'"'"'\(.*\)'"'"'$/\1/'
}

DEST_ROOT=${1:-${BACKUP_DIR:-$(env_value BACKUP_DIR)}}
DEST_ROOT=${DEST_ROOT:-$HOME/AmikaBackups}
case "$DEST_ROOT" in "~"/*) DEST_ROOT="$HOME/${DEST_ROOT#\~/}" ;; esac
DB=${BRIDGE_DB_PATH:-$(env_value BRIDGE_DB_PATH)}
DB=${DB:-$HERE/bridge.db}
KEEP=${KEEP:-8}
OPENAMIKA_DIR=${OPENAMIKA_DIR:-}

if [ ! -f "$ENV_FILE" ] && [ ! -f "$DB" ]; then
    echo "Nothing to back up: no .env and no bridge.db in $HERE" >&2
    exit 1
fi

if [ -x "$HERE/.venv/bin/python" ]; then PYTHON="$HERE/.venv/bin/python"; else PYTHON=python3; fi

STAMP=$(date +%Y%m%d-%H%M%S)
DEST="$DEST_ROOT/$STAMP"
n=1
while [ -e "$DEST" ]; do DEST="$DEST_ROOT/$STAMP-$n"; n=$((n + 1)); done
if [ ! -d "$DEST_ROOT" ]; then
    mkdir -p "$DEST_ROOT"
    chmod 700 "$DEST_ROOT"  # only a folder this script made: an existing one keeps its permissions
fi
mkdir "$DEST"
chmod 700 "$DEST"

copied=""
if [ -f "$ENV_FILE" ]; then
    cp "$ENV_FILE" "$DEST/.env"
    chmod 600 "$DEST/.env"
    copied="$copied .env"
fi
if [ -f "$DB" ]; then
    "$PYTHON" -c 'import sqlite3, sys
src, dst = sqlite3.connect(sys.argv[1]), sqlite3.connect(sys.argv[2])
with dst:
    src.backup(dst)
dst.close(); src.close()' "$DB" "$DEST/bridge.db"
    chmod 600 "$DEST/bridge.db"
    copied="$copied bridge.db"
fi
if [ -n "$OPENAMIKA_DIR" ]; then
    for part in memory_f brain/memories; do
        if [ -d "$OPENAMIKA_DIR/$part" ]; then
            mkdir -p "$DEST/openamika/$(dirname "$part")"
            cp -R "$OPENAMIKA_DIR/$part" "$DEST/openamika/$part"
            copied="$copied openamika/$part"
        else
            echo "Not found, skipped: $OPENAMIKA_DIR/$part" >&2
        fi
    done
fi

echo "Backed up to $DEST:$copied"

if [ "$KEEP" -gt 0 ] 2>/dev/null; then
    ls -1 "$DEST_ROOT" | grep -E '^[0-9]{8}-[0-9]{6}(-[0-9]+)?$' | sort -r | awk -v keep="$KEEP" 'NR > keep' |
        while IFS= read -r old; do
            rm -rf "${DEST_ROOT:?}/$old"
            echo "Removed old backup $old (KEEP=$KEEP)"
        done
fi

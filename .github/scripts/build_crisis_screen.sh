#!/usr/bin/env bash
# The crisis screen's file for the iPhone app (crisis-reach; docs/CRISIS.md "On the iPhone"), built from pinned inputs
# and never committed: BAAI/bge-small-en-v1.5 (MIT) at its pinned revision, downloaded and SHA-256 checked by
# tools/get_crisis_screen_model.py, with the adapter in git merged in by tools/export_crisis_screen.py (fp16). The
# result must be AmikaCore CrisisScreenModel's pin (file name, size, SHA-256), the same pin phone_models.json carries.
#
#   .github/scripts/build_crisis_screen.sh PhoneModels/voice     # writes PhoneModels/voice/crisis/<fileName>
#
# Does nothing when the file is already there with the pinned SHA-256 (a CI cache hit). Exits 1 on any mismatch and
# leaves no file: a wrong byte never reaches the .ipa, and an app without the file screens with the phrases alone.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
DEST="$(mkdir -p "$1" && cd "$1" && pwd)/crisis"
read -r NAME SIZE SHA < <(python3 - "$ROOT" <<'EOF'
import sys
sys.path.insert(0, sys.argv[1] + "/.github/scripts")
import phone_models
pin = phone_models.screen_pin()
print(pin["local"].split("/", 1)[1], pin["size"], pin["sha256"])
EOF
)
OUT="$DEST/$NAME"
sha() { if command -v shasum >/dev/null; then shasum -a 256 "$1"; else sha256sum "$1"; fi | cut -d' ' -f1; }

if [[ -f "$OUT" ]] && [[ "$(sha "$OUT")" == "$SHA" ]]; then
    echo "crisis screen is there: $NAME ($SIZE bytes, SHA-256 checked)"
    exit 0
fi

WORK="${RUNNER_TEMP:-$(mktemp -d)}"
VENV="$WORK/screen-venv"
python3 -m venv "$VENV"
"$VENV/bin/pip" install -q -r "$ROOT/amika-watch-bridge/requirements.txt"
mkdir -p "$DEST"
rm -f "$OUT"
(
    cd "$ROOT/amika-watch-bridge"
    "$VENV/bin/python" tools/get_crisis_screen_model.py --dir "$WORK/models"
    "$VENV/bin/python" tools/export_crisis_screen.py --base "$(ls -d "$WORK"/models/crisis-screen/*)" "$OUT.part"
)
if [[ "$(wc -c < "$OUT.part" | tr -d ' ')" != "$SIZE" ]] || [[ "$(sha "$OUT.part")" != "$SHA" ]]; then
    rm -f "$OUT.part"
    echo "crisis screen: not the pinned bytes ($SHA, $SIZE bytes); not bundled" >&2
    exit 1
fi
mv "$OUT.part" "$OUT"
echo "crisis screen built: $NAME ($SIZE bytes, SHA-256 checked)"

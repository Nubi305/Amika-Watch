#!/usr/bin/env bash
# The meaning factors for the iPhone app (phone-meaning; docs/MEANING.md), built from the crisis adapter in git and never
# committed: amika-watch-bridge/tools/export_meaning_factors.py (numpy only; no download). The result must be AmikaCore
# MeaningEncoder's pin (file name, size, SHA-256), the same pin phone_models.json carries.
#
#   .github/scripts/build_meaning_factors.sh PhoneModels/voice     # writes PhoneModels/voice/meaning/<fileName>
#
# Does nothing when the file is already there with the pinned SHA-256 (a CI cache hit). Exits 1 on any mismatch and
# leaves no file: a wrong byte never reaches the .ipa.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
DEST="$(mkdir -p "$1" && cd "$1" && pwd)/meaning"
read -r NAME SIZE SHA < <(python3 - "$ROOT" <<'PY'
import sys
sys.path.insert(0, sys.argv[1] + "/.github/scripts")
import phone_models
pin = phone_models.meaning_pin()
print(pin["local"].split("/", 1)[1], pin["size"], pin["sha256"])
PY
)
OUT="$DEST/$NAME"
sha() { if command -v shasum >/dev/null; then shasum -a 256 "$1"; else sha256sum "$1"; fi | cut -d' ' -f1; }

if [[ -f "$OUT" ]] && [[ "$(sha "$OUT")" == "$SHA" ]]; then
    echo "meaning factors are there: $NAME ($SIZE bytes, SHA-256 checked)"
    exit 0
fi

WORK="${RUNNER_TEMP:-$(mktemp -d)}"
VENV="$WORK/meaning-venv"
python3 -m venv "$VENV"
"$VENV/bin/pip" install -q -r "$ROOT/amika-watch-bridge/requirements.txt"
mkdir -p "$DEST"
rm -f "$OUT"
(cd "$ROOT/amika-watch-bridge" && "$VENV/bin/python" tools/export_meaning_factors.py "$OUT.part")
if [[ "$(wc -c < "$OUT.part" | tr -d ' ')" != "$SIZE" ]] || [[ "$(sha "$OUT.part")" != "$SHA" ]]; then
    rm -f "$OUT.part"
    echo "meaning factors: not the pinned bytes ($SHA, $SIZE bytes); not bundled" >&2
    exit 1
fi
mv "$OUT.part" "$OUT"
echo "meaning factors built: $NAME ($SIZE bytes, SHA-256 checked)"

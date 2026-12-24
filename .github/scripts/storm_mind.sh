#!/usr/bin/env bash
# crash-storm: her small real mind for the simulator, at its pinned commit. A copy restored from the cache is used when
# its SHA-256 is right; anything else is downloaded, and checked the same way. Run 51317085668 lost three Macs in one
# go to a model host that answered 504 for a minute.
#   storm_mind.sh FILE      (PROBE_MIND_URL and PROBE_MIND_SHA from the workflow)
set -euo pipefail
FILE="$1"
right() { [ -f "$FILE" ] && [ "$(shasum -a 256 "$FILE" | cut -d' ' -f1)" = "$PROBE_MIND_SHA" ]; }

if right; then echo "STORM-MIND from=cache sha256=ok"; exit 0; fi
[ ! -f "$FILE" ] || echo "STORM-MIND the cached file's SHA-256 is wrong; downloading it"
mkdir -p "$(dirname "$FILE")"
rm -f "$FILE"
curl -fsSL --retry-all-errors --retry 8 --retry-delay 15 -o "$FILE" "$PROBE_MIND_URL" \
  || { rm -f "$FILE"; echo "STORM-NOT-MEASURED mind: the model host did not give her mind in 9 tries"; exit 1; }
right || { rm -f "$FILE"; echo "STORM-SIM SHA-256 mismatch"; exit 1; }
echo "STORM-MIND from=download sha256=ok"

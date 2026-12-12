#!/usr/bin/env bash
# The parity fuzz's cheap check (lead, item E): a caller left on an old signature broke the fuzz on the lead and
# nothing in the gate saw it, because the fuzz builds its Swift side in a scratch package of its own. This runs the
# three generators on a few cases and typechecks the Swift side against AmikaCore's current module, so the gate
# breaks instead of the next worker. It is not the fuzz (run.sh compares the two sides).
#
#   tools/parity-fuzz/smoke.sh python   the generators, a few cases each (a few seconds)
#   tools/parity-fuzz/smoke.sh swift    swiftc -typecheck of swift/*.swift against AmikaCore/.build/debug's module
#                                       (AmikaCore built first: check_all's amika-phone-turn build step does it)
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$HERE/../.." && pwd)
PY=${PARITY_FUZZ_PYTHON:-$REPO/amika-watch-bridge/.venv/bin/python}
case "${1:-}" in
  python)
    OUT=$(mktemp -d)
    trap 'rm -rf "$OUT"' EXIT
    mkdir -p "$OUT/pytmp"
    "$PY" "$HERE/rules/gen_vectors.py" "$OUT/vectors.json" 7 3 > /dev/null
    "$PY" "$HERE/rules/gen_turns.py" "$OUT/turns.json" 11 5 > /dev/null
    (cd "$HERE/memory" && TZ=UTC "$PY" gen.py "$OUT/cases.json" > /dev/null)
    echo "parity-fuzz generators: ran" ;;
  swift)
    cd "$REPO/AmikaCore"
    swiftc -typecheck -I .build/debug/Modules "$HERE"/swift/*.swift
    echo "parity-fuzz Swift side: typechecks against AmikaCore" ;;
  *) echo "usage: smoke.sh python|swift" >&2; exit 2 ;;
esac

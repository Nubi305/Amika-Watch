#!/usr/bin/env bash
# The suites on another day, as far as the time zone can move it: every fixture check and test suite run under TZ set
# to zones whose local date differs from UTC's now (UTC+14 and UTC-12) and to America/Los_Angeles (the harness turns
# naive case times into timestamps with the local zone). The process clock is not moved: libfaketime was not used
# (see README.md). Prints one line per suite and zone; a suite that fails only under some zone depends on it.
#   tools/other-day/run_zones.sh [OUT_DIR]      (Linux; Swift on PATH; the Bridge venv at amika-watch-bridge/.venv)
set -u
REPO=$(cd "$(dirname "$0")/../.." && pwd)
OUT=${1:-/tmp/other-day}
PY=${OTHER_DAY_PYTHON:-$REPO/amika-watch-bridge/.venv/bin/python}
ZONES=${OTHER_DAY_ZONES:-"UTC Pacific/Kiritimati Etc/GMT+12 America/Los_Angeles"}
mkdir -p "$OUT"
run() {  # name zone command...
    local name=$1 zone=$2; shift 2
    local log="$OUT/${name}.$(echo "$zone" | tr '/+' '__').log"
    (cd "$REPO" && TZ=$zone "$@") > "$log" 2>&1
    local code=$?
    printf '%-22s %-22s exit %s  %s\n' "$name" "$zone" "$code" "$(grep -E 'passed|failed|current|behind|Test run with' "$log" | tail -1 | cut -c1-90)"
}
echo "UTC now: $(date -u '+%Y-%m-%d %H:%M %a')"
for zone in $ZONES; do
    echo "-- TZ=$zone: local now $(TZ=$zone date '+%Y-%m-%d %H:%M %a')"
    run gen_brain_swift  "$zone" "$PY" amika-brain/tools/gen_brain_swift.py --check
    run record_parity    "$zone" "$PY" amika-brain/tools/record_parity.py --check
    run record_turns     "$zone" "$PY" amika-brain/tools/record_turns.py --check
    run backstop_parity  "$zone" "$PY" amika-watch-bridge/tools/record_backstop_parity.py --check
    run amika_brain      "$zone" bash -c "cd amika-brain && '$PY' -m pytest -q -p no:cacheprovider tests"
    run phone_turn_build "$zone" bash -c "cd AmikaCore && swift build --product amika-phone-turn >/dev/null"
    run evals            "$zone" "$PY" -m pytest -q -p no:cacheprovider testkit/evals/tests .github/scripts/test_character_workflow.py
    run tools            "$zone" "$PY" -m pytest -q -p no:cacheprovider tools/test_device_day_report.py tools/test_memory_vectors.py
    run swift            "$zone" bash -c "cd AmikaCore && swift test 2>&1 | grep -E '^✘ Test|Test run with'"
done

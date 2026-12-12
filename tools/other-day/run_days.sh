#!/usr/bin/env bash
# The Python fixture checks and suites with Python's wall clock moved (clockshift/sitecustomize.py): +1 day, +7 days,
# +45 days (from early December this crosses a month and a year end), and to the next Friday 23:57 local (the
# weekday changes three minutes into that shift's run). Swift's clock is not moved (no shim for Foundation's Date()), so the swift test line and
# the evals' amika-phone-turn binary still run on today: a difference that needs both clocks to agree is "not measured".
# Shift 0 runs through the shim too (the control): a suite that fails under a shift and passes at 0 depends on the date.
#   tools/other-day/run_days.sh [OUT_DIR]       (TZ is kept from the environment; Swift on PATH for phone_turn_build)
set -u
REPO=$(cd "$(dirname "$0")/../.." && pwd)
OUT=${1:-/tmp/other-day-days}
PY=${OTHER_DAY_PYTHON:-$REPO/amika-watch-bridge/.venv/bin/python}
SHIM=$REPO/tools/other-day/clockshift
mkdir -p "$OUT"
friday() {  # seconds from now to the next Friday 23:57 local: worked out when that shift starts, so its run crosses midnight
    "$PY" -c "
import datetime as d, time
now = d.datetime.now().astimezone()
day = now + d.timedelta(days=(4 - now.weekday()) % 7 or 7)
t = day.replace(hour=23, minute=57, second=0, microsecond=0)
print(int(t.timestamp() - time.time()))"
}
SHIFTS=${OTHER_DAY_SHIFTS:-"0 86400 604800 3888000 friday"}
run() {  # name shift command...
    local name=$1 shift=$2; shift 2
    local log="$OUT/${name}.${shift}.log"
    (cd "$REPO" && AMIKA_CLOCK_SHIFT=$shift PYTHONPATH="$SHIM${PYTHONPATH:+:$PYTHONPATH}" "$@") > "$log" 2>&1
    local code=$?
    printf '%-18s %-9s exit %s  %s\n' "$name" "$shift" "$code" "$(grep -E 'passed|failed|current|behind|differ' "$log" | tail -1 | cut -c1-90)"
}
echo "now: $(date '+%Y-%m-%d %H:%M %a %Z')"
for s in $SHIFTS; do
    [ "$s" = friday ] && s=$(friday)
    echo "-- shift ${s}s: Python's now $(AMIKA_CLOCK_SHIFT=$s PYTHONPATH=$SHIM "$PY" -c "import datetime; print(datetime.datetime.now().astimezone().strftime('%Y-%m-%d %H:%M %a %Z'))")"
    run gen_brain_swift "$s" "$PY" amika-brain/tools/gen_brain_swift.py --check
    run record_parity   "$s" "$PY" amika-brain/tools/record_parity.py --check
    run record_turns    "$s" "$PY" amika-brain/tools/record_turns.py --check
    run backstop_parity "$s" "$PY" amika-watch-bridge/tools/record_backstop_parity.py --check
    run amika_brain     "$s" bash -c "cd amika-brain && '$PY' -m pytest -q -p no:cacheprovider tests"
    run evals           "$s" "$PY" -m pytest -q -p no:cacheprovider testkit/evals/tests .github/scripts/test_character_workflow.py
    run tools           "$s" "$PY" -m pytest -q -p no:cacheprovider tools/test_device_day_report.py tools/test_memory_vectors.py
    run scripts         "$s" "$PY" -m pytest -q -p no:cacheprovider .github/scripts
    run art             "$s" "$PY" -m pytest -q -p no:cacheprovider art
    run bridge          "$s" bash -c "cd amika-watch-bridge && .venv/bin/python -m pytest tests/ -q -p no:cacheprovider"
done

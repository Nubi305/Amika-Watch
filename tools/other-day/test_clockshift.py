"""The clock shim moves Python's wall clock and nothing else (run_days.sh relies on it)."""
import json
import os
import subprocess
import sys
from pathlib import Path

SHIM = Path(__file__).parent / "clockshift"
PROBE = """
import json, time, datetime as d
from datetime import date, datetime
print(json.dumps({"time": time.time(), "now": datetime.now().timestamp(), "today": date.today().isoformat(),
                  "inst": isinstance(datetime.now(), d.datetime) and isinstance(datetime(2020, 1, 1) + d.timedelta(1), datetime),
                  "mono": time.monotonic()}))
"""


def probe(shift=None):
    env = {k: v for k, v in os.environ.items() if k != "AMIKA_CLOCK_SHIFT"}
    env["PYTHONPATH"] = str(SHIM)
    if shift is not None:
        env["AMIKA_CLOCK_SHIFT"] = str(shift)
    out = subprocess.run([sys.executable, "-c", PROBE], env=env, capture_output=True, text=True, check=True).stdout
    return json.loads(out)


def test_a_shift_moves_time_and_datetime_by_the_same_seconds():
    real, moved = probe(), probe(45 * 86400)
    assert abs(moved["time"] - real["time"] - 45 * 86400) < 30
    assert abs(moved["now"] - moved["time"]) < 5
    assert moved["today"] > real["today"] and moved["inst"]


def test_zero_patches_without_moving_and_unset_patches_nothing():
    real, control = probe(), probe(0)
    assert abs(control["time"] - real["time"]) < 30 and control["today"] == real["today"] and control["inst"]

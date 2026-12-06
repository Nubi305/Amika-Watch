"""The eval's case times carry no zone; harness.in_utc reads them, and her Python memory's days, as UTC, as the Swift
brain does. A made-up dated memory recalls the same in every zone the machine may be set to (parity-guard's run_zones.sh
runs the whole suite in these zones)."""
from __future__ import annotations

import os
import subprocess
import sys
from pathlib import Path

import pytest

EVALS = Path(__file__).resolve().parents[1]
BRAIN = EVALS.parents[1] / "amika-brain"
ZONES = ["UTC", "Pacific/Kiritimati", "Etc/GMT+12", "America/Los_Angeles"]  # +14, -12, his own

RECALL = """
import sys, tempfile
from datetime import datetime
from pathlib import Path
from amika_evals.character import harness
from amika_brain.memory import MemoryStore
if sys.argv[1] == "utc":
    harness.in_utc()
now = datetime.fromisoformat("2026-11-20T23:10")  # late: in a zone ahead of UTC it is already the next day
store = MemoryStore(Path(tempfile.mkdtemp()) / "m.sqlite3", clock=now.timestamp)
case = {"memory": {"said": [["On Saturday I'm helping my friend Tom move to his new flat.", "Good luck.", 26]]}}
harness.seed_memory(store, case, now)
print(now.timestamp())  # her memory's clock as the pipe sends it to the Swift brain (clock.store), which reads days in UTC
print(store.recall("What did I say about Saturday?", 12).block())
"""


def recall_in(zone: str, mode: str) -> str:
    env = {**os.environ, "TZ": zone, "PYTHONPATH": os.pathsep.join([str(EVALS), str(BRAIN)])}
    run = subprocess.run([sys.executable, "-c", RECALL, mode], env=env, capture_output=True, text=True, timeout=60)
    assert run.returncode == 0, run.stderr[-2000:]
    return run.stdout


def test_a_dated_memory_recalls_the_same_in_every_zone_once_the_eval_is_in_utc():
    blocks = {zone: recall_in(zone, "utc") for zone in ZONES}
    assert "Sat" in blocks["UTC"]
    assert len(set(blocks.values())) == 1, blocks


def test_without_it_the_machines_zone_moves_the_clock_the_swift_brain_is_sent():  # the zone did matter
    # Python alone reads and writes days in the same local zone, so its own recall agrees with itself; the time sent
    # to the Swift brain, which reads it in UTC, moved by the machine's offset (14 h here: the next day)
    utc, ahead = recall_in("UTC", "local").split("\n", 1)[0], recall_in("Pacific/Kiritimati", "local").split("\n", 1)[0]
    assert float(utc) - float(ahead) == 14 * 3600


@pytest.mark.parametrize("module", ["amika_evals.character.__main__", "amika_evals.character.recall_check",
                                    "amika_evals.character.diet_check", "amika_evals.character.brains"])
def test_every_entry_point_puts_the_eval_in_utc_first(module):
    import importlib
    import inspect

    main = importlib.import_module(module).main
    assert inspect.getsource(main).split("\n")[1:4].__str__().count("harness.in_utc()") == 1

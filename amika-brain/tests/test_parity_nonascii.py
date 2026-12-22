"""Her turn on the iPhone against amika-brain on non-ASCII text (docs/briefs/parity-guard.md): AmikaCore's
NonASCIIParityTests replays Fixtures/parity_nonascii.json, which tools/record_parity.py writes from this Python. A
change here that leaves the file behind fails this test; rerun the tool, then AmikaCore's test says whether the Swift
still agrees."""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parents[1] / "tools"
FIXTURE = TOOLS.parents[1] / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures" / "parity_nonascii.json"


def test_parity_vectors_are_current():
    run = subprocess.run([sys.executable, str(TOOLS / "record_parity.py"), "--check"], capture_output=True, text=True, timeout=600)
    assert run.returncode == 0, run.stdout + run.stderr[-2000:]


def test_parity_vectors_cover_each_class_and_both_answers():
    data = json.loads(FIXTURE.read_text(encoding="utf-8"))
    assert set(data["classes"]) == {"zero-width", "soft-hyphen", "connector", "emoji-fe0f-zwj", "superscript", "combining",
                                    "spacing-mark", "py-space"}
    assert {bool(out) for _, out in data["fine"]} == {True, False}
    assert {v for _, v in data["gives_orders"]} == {True, False}
    assert {row[3] for row in data["honesty"]} == {True, False}
    help_line = "Please call or text a crisis line or someone you trust, right now."
    assert all(help_line in out[-1] for _, out in data["crisis_repair"])  # on every one since care-after
    assert {out[0] == "I'm here, and I'm staying." for _, out in data["crisis_repair"]} == {True, False}  # hers kept, or not


def test_parity_vectors_hold_no_real_person():
    text = FIXTURE.read_text(encoding="utf-8")
    assert "@gmail" not in text and ".wav" not in text and ".png" not in text

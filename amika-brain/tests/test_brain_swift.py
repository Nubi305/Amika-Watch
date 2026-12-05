"""Her turn on the phone (docs/briefs/phone-turn.md): AmikaCore's Swift port is checked against files written from
this Python (BrainRules.swift, Fixtures/brain_turns.json, Fixtures/context_lines.json). A change here that leaves
them behind fails this test; `amika-brain/tools/phone_turn_vectors.sh` rewrites them, and AmikaCore's
BrainParityTests and ContextLineParityTests then say whether the Swift still says the same."""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parents[1] / "tools"
FIXTURES = TOOLS.parents[1] / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures"


def check(tool: str) -> subprocess.CompletedProcess:
    return subprocess.run([sys.executable, str(TOOLS / tool), "--check"], capture_output=True, text=True, timeout=600)


def test_rules_are_current():
    run = check("gen_brain_swift.py")
    assert run.returncode == 0, run.stdout + run.stderr


def test_turn_vectors_are_current():
    run = check("record_turns.py")
    assert run.returncode == 0, run.stdout + run.stderr[-2000:]


def test_context_vectors_are_current():
    run = check("record_context.py")
    assert run.returncode == 0, run.stdout + run.stderr[-2000:]


def test_turn_vectors_cover_every_set_and_gate():
    data = json.loads((FIXTURES / "brain_turns.json").read_text(encoding="utf-8"))
    sets = {c["set"] for c in data["conversations"]}
    assert {"heldout", "crisis", "week", "follow-up", "memory-long", "gates"} <= sets
    assert all(data["fired_totals"][gate] > 0 for gate in ("honesty", "crisis", "recall", "story", "canon", "day", "name"))
    assert sum(len(c["turns"]) for c in data["conversations"]) >= 250


def test_vectors_hold_no_real_person():
    """Made-up eval text only (D-009, D-32): no voice files, no likeness, no one's real address."""
    for name in ("brain_turns.json", "context_lines.json"):
        text = (FIXTURES / name).read_text(encoding="utf-8")
        assert "@gmail" not in text and ".wav" not in text and ".png" not in text

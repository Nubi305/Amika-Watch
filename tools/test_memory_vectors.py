"""The memory-parity recorder (tools/memory_vectors.py): its row format, and that the vectors in the repository still
start where memory.py starts. Run: amika-watch-bridge/.venv/bin/python -m pytest -q tools/test_memory_vectors.py"""
from __future__ import annotations

import json
import sqlite3
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT / "tools"), str(ROOT / "amika-brain")]

import memory_vectors as mv  # noqa: E402
from amika_brain.memory import MemoryStore  # noqa: E402


def test_a_cell_is_typed_and_exact():
    assert mv.cell(None) == "N"
    assert mv.cell(True) == "i1" and mv.cell(-3) == "i-3"
    assert mv.cell(0.1) == "f3fb999999999999a"  # the float's bits, not its decimal
    assert mv.cell("é") == "sc3a9"
    assert mv.cell(b"\x00\xff") == "b00ff"


def test_a_new_memory_dumps_as_the_vectors_begin(tmp_path):
    store = MemoryStore(tmp_path / "memory.sqlite3", clock=lambda: 1794805200.0)
    try:
        mine = mv.digest(store.db)
        text = mv.canonical_dump(store.db)
    finally:
        store.close()
    assert text.startswith("#turns\n#facts\n#fact_history\n#threads\n#meta\n")
    vectors = json.loads((mv.OUT / "evals.json").read_text(encoding="utf-8"))
    first = vectors["scenarios"][0]["ops"][0]
    assert first["op"] == "open" and first.get("fresh") and first["dump"] == mine


def test_the_dump_reads_rows_in_id_order(tmp_path):
    db = sqlite3.connect(tmp_path / "x.sqlite3")
    store = MemoryStore(tmp_path / "memory.sqlite3")
    try:
        store.add_turn("b", "Second.", "Ok.", "Ok.", at=2.0)
        store.add_turn("a", "First?", "Ok.", "Ok.", at=1.0)
        turns = mv.canonical_dump(store.db).split("#facts")[0].splitlines()[1:]
    finally:
        store.close()
        db.close()
    assert [line.split("|")[0] for line in turns] == ["i1", "i2"]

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


def test_the_fixed_clock_starts_again_for_each_test_and_keeps_order():
    rec = mv.Recorder(Path("unused.json"))
    rec.begin("a")
    first = [rec.clock() for _ in range(3)]
    assert first == [mv.FIXED_START, mv.FIXED_START + mv.FIXED_STEP, mv.FIXED_START + 2 * mv.FIXED_STEP]
    rec.begin("b")
    assert rec.clock() == mv.FIXED_START


def test_turn_ids_are_the_same_on_every_run_of_a_test():
    one, two = mv.Recorder(Path("unused.json")), mv.Recorder(Path("unused.json"))
    one.begin("tests/test_week.py::test_a_made_up_week")
    two.begin("tests/test_week.py::test_a_made_up_week")
    ids = [one.uuid4() for _ in range(3)]
    assert ids == [two.uuid4() for _ in range(3)] and len(set(ids)) == 3 and all(i.version == 4 for i in ids)
    two.begin("tests/test_week.py::another_made_up_test")
    assert two.uuid4() != ids[0]


def test_a_store_opened_without_a_clock_gets_the_fixed_one(tmp_path, monkeypatch):
    from amika_brain import memory

    rec = mv.Recorder(tmp_path / "v.json")
    for name in ("MemoryStore", *mv.FUNCTIONS):
        monkeypatch.setattr(memory, name, getattr(memory, name))  # undone after the test
    mv.install(rec)
    rec.begin("made-up")
    store = memory.MemoryStore(tmp_path / "m.sqlite3")
    try:
        store.add_turn("t1", "My made-up cat is Pip.", "Pip!", "Pip!")
    finally:
        store.close()
    times = [op["now"] for op in rec.ops]
    assert times[0] == mv.FIXED_START and times == sorted(times)


def test_check_names_the_first_difference(tmp_path):
    fresh, kept = tmp_path / "fresh", tmp_path / "kept"
    fresh.mkdir()
    kept.mkdir()
    ops = [{"op": "open", "now": 1.0}, {"op": "call", "name": "recall", "now": 2.0, "ret": ["a"]}]
    (fresh / "brain.json").write_text(json.dumps({"scenarios": [{"id": "t::x", "ops": ops}]}))
    (kept / "brain.json").write_text(json.dumps({"scenarios": [{"id": "t::x", "ops": ops}]}))
    assert mv.differences(fresh, kept) == []
    changed = [ops[0], dict(ops[1], ret=["b"])]
    (fresh / "brain.json").write_text(json.dumps({"scenarios": [{"id": "t::x", "ops": changed}]}))
    (kept / "gone.json").write_text("{}")
    assert mv.differences(fresh, kept) == ["brain.json: differs, first at t::x op 1 (ret)", "gone.json: kept but no longer recorded"]

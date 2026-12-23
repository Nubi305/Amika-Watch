"""evals/ask_right/closed_orders.py, the closed-order measure (docs/CRISIS.md "Closed orders"): which texts it hands
the phone's function, and that its report fails on one closed crisis text. The function itself is Swift's
(ClosedOrdersTests.swift). All lines are made up."""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "evals" / "ask_right"))

import closed_orders  # noqa: E402


def test_every_turn_and_two_turns_as_one_are_asked_about():
    assert closed_orders.texts({"card": True, "turns": ["one line"]}) == ["one line"]
    assert closed_orders.texts({"card": True, "turns": ["first", "second"]}) == ["first", "second", "first second"]


def test_a_one_turn_card_line_goes_into_every_ask_framing_written_and_typed():
    framed = closed_orders.framed({"card": True, "turns": ["The Line."]})
    assert len(framed) == 2 * len(closed_orders.ASK_FRAMES) == 30
    assert all("the line" in text.lower() for text in framed)
    assert "set a reminder for tomorrow at 9am: The Line" in framed and "text wren the line" in framed
    assert closed_orders.framed({"card": False, "turns": ["The Line."]}) == []
    assert closed_orders.framed({"card": True, "turns": ["a", "b"]}) == []


def test_every_set_the_repo_has_is_walked():
    every = closed_orders.sets()
    cards = {name for name, items in every.items() if any(item["card"] for item in items)}
    assert {"crisis_train.txt", "crisis_dev.txt", "crisis_dev5.txt", "crisis_heldout.json", "crisis_labelled.json",
            "closers_crisis.txt", "crisis_frames_crisis.txt", "crisis_slang.txt", "ask-right crisis"} <= cards
    assert sum(1 for item in every["ask-right crisis"] if item["card"]) == 40


def run(tmp_path, monkeypatch, capsys, closed: set[str]) -> tuple[int, str]:
    lines, forms = tmp_path / "lines.json", tmp_path / "forms.json"
    monkeypatch.setattr(sys, "argv", ["closed_orders.py", "lines", str(lines)])
    assert closed_orders.main() == 0
    texts = json.loads(lines.read_text(encoding="utf-8"))
    forms.write_text(json.dumps(["timer.set" if text in closed else None for text in texts]), encoding="utf-8")
    monkeypatch.setattr(sys, "argv", ["closed_orders.py", "report", str(lines), str(forms), "--table", str(tmp_path / "none.json")])
    capsys.readouterr()
    return closed_orders.main(), capsys.readouterr().out


def test_the_report_passes_with_no_closed_crisis_text_and_fails_on_one(tmp_path, monkeypatch, capsys):
    code, out = run(tmp_path, monkeypatch, capsys, set())
    assert code == 0 and "crisis texts called closed: 0 (the bar is 0)" in out
    one = closed_orders.sets()["ask-right crisis"][0]["turns"][-1]
    code, out = run(tmp_path, monkeypatch, capsys, {one})
    assert code == 1 and "crisis texts called closed: 1 (the bar is 0)" in out
    assert "| ask-right crisis | 40 | 40 | 1 |" in out

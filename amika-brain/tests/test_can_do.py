"""Asked what she can do, she is given what she really can (amika_brain/can_do.py): the table the Swift twin (AmikaCore
BrainCanDo.swift) reads too, row for row. Made-up lines."""
from __future__ import annotations

import json
from pathlib import Path

from amika_brain import can_do

_TABLE = Path(__file__).resolve().parents[2] / "AmikaCore/Tests/AmikaCoreTests/Fixtures/can_do/can_do.json"


def test_every_row_of_the_table():
    rows = json.loads(_TABLE.read_text(encoding="utf-8"))["rows"]
    assert sum(r["asks"] for r in rows) >= 12 and sum(not r["asks"] for r in rows) >= 12
    assert [r["text"] for r in rows if can_do.asks(r["text"]) != r["asks"] or can_do.line(r["text"]) != r["line"]] == []


def test_the_line_names_only_what_it_was_given():
    line = can_do.line("What can you help me with?")
    assert all(thing in line for thing in can_do.STANDING) and "Claim nothing else" in line
    assert can_do.line("what can you do?", things=("look at a photo he shows you",)).count("look at a photo") == 1
    assert can_do.line("what can you do?", things=()) == ""


def test_a_question_about_one_thing_gets_no_line():
    for text in ("what can you do about this noise?", "can you help me with my homework?", "what can I do?", "hi"):
        assert can_do.line(text) == "", text


def test_asked_for_a_fun_fact_she_is_told_to_give_a_true_one():
    facts = json.loads(_TABLE.read_text(encoding="utf-8"))["facts"]
    assert sum(r["fact"] for r in facts) >= 8 and sum(not r["fact"] for r in facts) >= 8
    assert [r["text"] for r in facts if bool(can_do.fact_line(r["text"])) != r["fact"]] == []
    assert "sure is true" in can_do.fact_line("tell me a fun fact") and can_do.fact_line("that's a fun fact") == ""


def test_her_turn_is_given_the_line_and_a_turn_in_care_is_not(host, home, clients):
    from test_sums import _contexts

    from amika_brain import crisis_care
    seen = _contexts(host, home, clients, [("What can you help me with?", "[Context: time 21:00]"),
                                           ("tell me a fun fact", "[Context: time 21:01]"),
                                           ("I had a long day.", "[Context: time 21:02]")])
    assert len(seen) == 3
    assert seen[0].endswith(can_do.line("What can you help me with?")) and seen[1].endswith(can_do.FACT_LINE)
    assert "asking" not in seen[2]
    flagged = f"[Context: time 21:00; {crisis_care.MARK}]"
    seen = _contexts(host, home, clients, [("the flagged turn of this test", flagged),
                                           ("what can you do?", "[Context: time 21:01]")])
    assert all("He is asking" not in context for context in seen)

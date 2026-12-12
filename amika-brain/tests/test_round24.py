"""Round 24 (lead, item F): a thread settles when he tells how its thing went in a closed past form (memory.py
`told_outcome`), and stays open when he only mentions it. The cases are in tools/round24_sets.py, recorded into
AmikaCore/Tests/AmikaCoreTests/Fixtures/round24.json; MemoryRound24Tests.swift gives the same states in Swift. Bars
(lead): settled when not told at most 1 of 30; settled when told at least 24 of 30. Made-up text only."""
from __future__ import annotations

import importlib.util
import json
from pathlib import Path

import pytest

from amika_brain import memory as M

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("round24_sets", ROOT / "tools/round24_sets.py")
R = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(R)
SETS = json.loads(R.FIXTURE.read_text())


def test_the_fixture_is_current():
    fresh = R.record()
    assert {s: {c: [{k: v for k, v in i.items() if k != "got"} for i in items] for c, items in cl.items()} for s, cl in fresh.items()} == \
        {s: {c: [{k: v for k, v in i.items() if k != "got"} for i in items] for c, items in cl.items()} for s, cl in SETS.items()}


def test_each_case_gives_what_was_recorded():
    for side, classes in SETS.items():
        for cls, items in classes.items():
            for item in items:
                assert R.got(item) == item["got"], (side, cls, item["said"])


def test_the_bars():
    told = [i["got"] for items in SETS["told"].values() for i in items]
    not_told = [i["got"] for items in SETS["not_told"].values() for i in items]
    assert len(told) == len(not_told) == 30
    assert "no-thread" not in told + not_told  # every opening line opens its thread
    assert told.count("settled") >= 24  # 30 when recorded (2 before the rule)
    assert not_told.count("settled") <= 1  # 1 when recorded (3 before): "moved to January" retires the fact (_corrects)


@pytest.mark.parametrize("text, topic, named, told", [
    ("The interview was fine.", {"interview", "bakery"}, False, True),
    ("It went great, I got it!", {"interview"}, True, True),
    ("It went great, I got it!", {"interview"}, False, False),  # a pronoun only right after the thing was named
    ("Still nervous about the interview.", {"interview"}, False, False),  # no outcome form
    ("The interview got moved to next Tuesday.", {"interview"}, False, False),  # moved: not how it went
    ("Was the interview okay, do you think?", {"interview"}, False, False),  # a question
    ("I've got the interview at ten.", {"interview"}, False, False),  # "'ve got" is not a past form
])
def test_told_outcome(text, topic, named, told):
    assert M.told_outcome(text, frozenset(M.stems(" ".join(topic))), named) is told


@pytest.mark.parametrize("change", ["Actually the interview at the cannery is on Monday now.",
                                    "I'm not going to the interview at the cannery anymore."])
def test_a_change_after_the_day_is_his_word_on_the_thread_not_a_new_one(tmp_path, change):
    """ForgetThatTests.swift's dates (said on the Friday it names, changed the day after): his change is not a new
    thread, told how it went or not, so "Forget that" leaves nothing of it (round 24 keeps `_spoken_of` from before)."""
    start = 1794805200.0 + 9 * 3600 - 10 * 86400  # Fri 2026-11-06 09:00 in New York; a Friday in any zone within 9 h
    clock = {"now": start}
    store = M.MemoryStore(tmp_path / "memory.sqlite3", clock=lambda: clock["now"])
    for n, (day, text) in enumerate([(0, "I have an interview at the cannery on Friday."), (1, change), (2, "Forget that.")]):
        clock["now"] = start + day * 86400 + n
        store.add_turn(f"t{n}", text, "Mm.", "Mm.")
        store.learn_from(text)
    left = [f.text for f in store.facts()] + [t.text for t in store.threads()] + [h.text for h in store.history()]
    store.close()
    assert not [line for line in left if "cannery" in line], left

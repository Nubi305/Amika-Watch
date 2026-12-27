"""Round 18 (lead, 2026-12-06): the sets in AmikaCore/Tests/AmikaCoreTests/Fixtures/round18.json; tools/round18_sets.py
records what each gives ("got"), MemoryRound18Tests.swift gives the same in Swift. Made-up text only, but for the
"shapes" set: the facts gemma3:4b wrote on phone-eval's learn-shapes run 47677249332 for its made-up lines."""
from __future__ import annotations

import importlib.util
import json
import re
from pathlib import Path

import pytest

from amika_brain import memory as M
from amika_brain.ollama import learn_empty

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("round18_sets", ROOT / "tools/round18_sets.py")
R = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(R)
SETS = json.loads(R.FIXTURE.read_text())


@pytest.mark.parametrize("cls", sorted(SETS))
def test_each_line_gives_what_was_recorded(cls):
    for side, items in SETS[cls].items():
        for item in items:
            assert R.got(cls, item) == item["got"], (cls, side, item["said"])


def _count(cls, side, ok):
    items = SETS[cls][side]
    return sum(1 for i in items if ok(i)), len(items)


def test_the_given_names_list_is_read_and_holds_names_only():
    names = M._given_names()
    assert len(names) > 4000
    assert {"alex", "zoe", "sam", "james", "lawrence", "eugene", "sarah"} <= names
    # round 19: a name that is also a common English word is out (tools/given_names.py has the test)
    assert not names & {"crazy", "lucky", "june", "may", "monday", "frank", "honey", "angel", "baby", "maybe",
                        "grace", "bill", "love", "my", "see", "america", "china"}


def test_a_given_name_in_lower_case_after_call_me_is_his_name_and_talk_is_not():
    assert _count("callme", "true", lambda i: i["got"]["name"] == i["expect"])[0] >= 24  # 28 of 30 at round 18, 27 at round 19 (grace, bill: common words)
    assert _count("callme", "talk", lambda i: i["got"]["name"])[0] == 0


def test_round_15s_lower_case_lines_file_again():
    assert M.stated_name("Hi! call me alex") == "Alex"
    assert M.stated_name("call me zoë please") == "Zoë"
    assert M.stated_name("call me alex, please") == "Alex" and M.stated_name("call me alex for short.") == "Alex"


def test_a_name_followed_by_more_than_the_closed_tail_is_not_filed():
    for said in ("call me alex when you land", "call me alex and i will pick up", "call me sam tomorrow",
                 "call me jo at six", "call me crazy", "call me honey"):
        assert M.stated_name(said) == "", said


def test_a_line_that_only_echoes_the_learn_prompt_drops():
    assert _count("echo", "true", lambda i: i["got"])[0] == 0
    assert all(learn_empty(i["fact"]) for i in SETS["echo"]["true"])
    # the run's other facts file, but the month as his name or his place (the frame below; round 19's dated_place)
    assert [i["fact"] for i in SETS["echo"]["talk"] if not i["got"]] == ["He moved to March.", "His location is March.",
                                                                          "His name is March."]
    assert not learn_empty("He hates small talk.") and not learn_empty("He remembers every birthday.")


def test_a_learned_name_files_only_from_his_own_name_frame():
    assert _count("frame", "true", lambda i: i["got"])[0] == 0  # a place, month or weekday is never his name
    # "I'm named after my gran, Ola.": the frame is "named after", so Ola is not given as his name
    assert [i["said"] for i in SETS["frame"]["talk"] if not i["got"]] == ["I'm named after my gran, Ola."]


def _right(item):
    # the shapes' own patterns, with "is named X" read as "name is X" (phone-eval counted those right by hand)
    texts = [re.sub(r"\b(?:is|are) named\b", "name is", t) for t in item["got"]]
    return any(re.search(item["expect"], t, re.I) for t in texts)


def test_the_learn_shapes_still_file_a_right_fact():
    # 16 of 16 at round 18; round 19 files nothing for "I moved to March." (a month is never where he lives, lead)
    assert _count("shapes", "true", _right) == (15, 16)
    assert [i["got"] for i in SETS["shapes"]["true"] if i["said"] == "I moved to March."] == [[]]
    assert not any("would remember" in t or t in ("His name is March.", "Their name is March.") for i in SETS["shapes"]["true"] for t in i["got"])


def test_a_names_file_that_cannot_be_read_files_no_lower_case_name_and_does_not_crash(tmp_path):
    assert M._load_given_names(tmp_path / "missing.txt") == frozenset()
    bad = tmp_path / "bad.txt"
    bad.write_bytes(b"\xff\xfe alex")
    assert M._load_given_names(bad) == frozenset()
    none = frozenset()
    assert M._his_name("Hi! call me alex", names=none) == "" and M._his_name("call me zoë please", names=none) == ""
    assert M._his_name("Call me Alex.", names=none) == "Alex"  # a capital files as before

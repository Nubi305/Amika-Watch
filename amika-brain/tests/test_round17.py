"""Round 17 (lead, 2026-12-06): the sets in AmikaCore/Tests/AmikaCoreTests/Fixtures/round17.json, at least 30 true lines
and 30 of talk for each class; tools/round17_sets.py records what each gives ("got"), MemoryRound17Tests.swift gives
the same in Swift. Made-up text only."""
from __future__ import annotations

import importlib.util
import json
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("round17_sets", ROOT / "tools/round17_sets.py")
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


def test_every_set_has_thirty_lines_a_side():
    for cls, sides in SETS.items():
        assert all(len(items) >= 30 for items in sides.values()), cls


def test_a_fact_whose_one_word_is_a_name_is_learned_and_talk_is_not():
    assert _count("floor", "true", lambda i: i["got"]) == (30, 30)
    assert _count("floor", "talk", lambda i: i["got"])[0] == 0


def test_called_after_his_own_i_am_is_his_name():
    assert _count("called", "true", lambda i: i["got"] == i["expect"]) == (30, 30)
    assert _count("called", "talk", lambda i: i["got"] != i["expect"])[0] <= 1


def _home(i):
    return next((t for k, _kind, t in i["got"]["facts"] if k == "home"), None)


def test_compass_words_and_holiday_places_are_his_home_and_talk_is_not():
    assert _count("places", "true", lambda i: _home(i) == i["expect"]) == (30, 30)
    assert _count("places", "talk", lambda i: _home(i) is not None)[0] == 0


def test_o_names_after_a_relation():
    assert _count("onames", "true", lambda i: i["got"] == i["expect"]) == (44, 44)
    assert _count("onames", "talk", lambda i: i["got"])[0] <= 1


def test_a_person_typed_with_any_mark_is_keyed_straightened():
    assert _count("keys", "true", lambda i: i["got"] == i["expect"]) == (30, 30)


def test_what_he_quotes_is_not_his():
    kinds = lambda i: {k.partition(":")[0] for k, _kind, _t in i["got"]["facts"]}  # noqa: E731
    assert _count("quotes", "true", lambda i: i["expect"] in kinds(i))[0] >= 28  # a "?" inside the quote: not yet
    assert _count("quotes", "talk", lambda i: kinds(i) & {"home", "name", "work"})[0] == 0


def test_call_me_maybe_is_not_a_name():
    assert _count("callme", "true", lambda i: i["got"]["name"] == i["expect"]) == (30, 30)
    assert _count("callme", "talk", lambda i: i["got"]["name"])[0] == 0


def test_after_call_me_a_capital_or_a_given_name_is_his_name():
    """Review 17b-2 (D-431): "Call me <adjective>." is not a name. Round 18: a lower-case name files when it is in
    given_names.txt; "tobin" is not, so a lower-case "call me tobin" gives none; "my name is tobin" still does."""
    from amika_brain import memory as M
    assert M.stated_name("Call me surprised.") == "" and M.stated_name("call me tobin") == ""
    assert M.stated_name("Call me Tobin.") == "Tobin" and M.stated_name("my name is tobin") == "Tobin"


def test_the_recording_is_current():
    fresh = R.record(SETS)
    assert fresh == SETS

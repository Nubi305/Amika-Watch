"""Round 19 (lead, 2026-12-06): the two blind sets in AmikaCore/Tests/AmikaCoreTests/Fixtures/round19.json;
tools/round19_sets.py records what each line gives ("got"), MemoryRound19Tests.swift gives the same in Swift. Set "a"
was tuned on; set "b" was measured once, untuned. Made-up text only."""
from __future__ import annotations

import importlib.util
import json
from pathlib import Path

import pytest

from amika_brain import memory as M
from amika_brain.ollama import learn_empty

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("round19_sets", ROOT / "tools/round19_sets.py")
R = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(R)
SETS = json.loads(R.FIXTURE.read_text())


@pytest.mark.parametrize("cls", sorted(SETS))
def test_each_line_gives_what_was_recorded(cls):
    for side, items in SETS[cls].items():
        for item in items:
            assert R.got(cls, item) == item["got"], (cls, side, item["said"])


def _named(cls, side):
    return [i["said"] for i in SETS[cls][side] if i["got"]["name"]]


def _right(cls, side):
    return sum(1 for i in SETS[cls][side] if i["got"]["name"] == i["expect"])


@pytest.mark.parametrize("tag", ["a", "b"])
def test_talk_refusals_and_reported_names_file_no_name(tag):
    assert len(_named(f"name_{tag}", "talk")) <= 1  # 0 of 40 in both when recorded
    assert _named(f"name_{tag}", "refused_lower") == []
    assert _named(f"name_{tag}", "refused_cap") == []


def test_his_own_name_files():
    assert _right("name_a", "real_lower") >= 24  # 24 of 30 when recorded (tuned on)
    assert _right("name_b", "real_lower") >= 12  # 12 of 30 when recorded: the bar is 24; most misses are frames not read
    assert _right("name_a", "real_cap") >= 12 and _right("name_b", "real_cap") >= 9


@pytest.mark.parametrize("tag", ["a", "b"])
def test_the_learn_call_never_files_another_persons_name_as_his_and_echoes_drop(tag):
    his = [t for i in SETS[f"learn_{tag}"]["other_person"] for t in i["got"] if M._LEARNED_NAME.search(t)]
    assert his == []
    assert [i["got"] for i in SETS[f"learn_{tag}"]["echo"] if i["got"]] == []
    assert all(learn_empty(i["facts"][0]) for i in SETS[f"learn_{tag}"]["echo"])
    assert learn_empty("His lasting like is their origin.")  # phone-eval run 47692927184, line 10
    assert not learn_empty("He likes his job at the mill.")


def test_the_frames_his_own_words_give():
    st = M.stated_name
    assert st("My name is Robert but call me Bob.") == "Bob" and st("my name is robert but call me jake") == "Jake"
    assert st("I'm Thomas, call me Tom.") == "Tom" and st("Everyone calls me Tobin.") == "Tobin"
    assert st("They call me Ben, mostly.") == "Ben" and st("everyone calls me tony") == "Tony"
    for said in ("Don't call me Alex.", "Never call me Alex.", "They used to call me Alex.", "My boss said call me Alex.",
                 "tell her to call me alex", "please don't call me sam", "call me alex, would you", "Call me Sam, when you land",
                 "call me love", "call me my", "I'm called upon a lot", "i'm tired, call me later", "You said My name is Sam."):
        assert st(said) == "", said


def test_a_refusal_files_nothing_and_leaves_his_filed_name():
    store = R.R18.R17._store()
    try:
        store.learn_from("My name is Tobin.", at=R.R18.R17.AT)
        store.learn_from("Don't call me Toby.", at=R.R18.R17.AT)
        store.learn_from("my sister used to call me jojo", at=R.R18.R17.AT)
        assert [f.text for f in store.facts() if f.key == "name"] == ["Their name is Tobin."]
    finally:
        store.close()


def test_the_list_holds_no_common_word():
    names = M._given_names()
    assert 4900 < len(names) < 5100
    assert not names & {"my", "see", "else", "love", "queen", "page", "america", "china", "india", "summer", "winter",
                        "mark", "will", "grace", "bill", "honey", "frank", "rob", "grant", "ray"}
    assert {"mike", "jack", "nick", "john", "tom", "ben", "matt", "henry", "gary", "austin", "lawrence", "eugene"} <= names


def test_a_learned_line_carrying_the_prompts_own_wording_drops():
    for fact in ("His lasting like is their origin.", "His name will still be Tobin Vale next month.", "He likes his name.",
                 "He told me where he lives."):
        assert learn_empty(fact), fact
    for fact in ("He likes his job at the mill.", "He hates small talk.", "He is moving to Leeds on 2027-01-04."):
        assert not learn_empty(fact), fact


def test_a_month_or_weekday_is_never_where_he_lives():
    for text in ("He moved to March.", "His location is March.", "He lives in May.", "He is from Sunday.", "He's from June."):
        assert M.dated_place(text), text
    for text in ("He moved to Leeds.", "He lives in Leeds.", "He moved to Leeds in March.", "Their name is Sam.", "He likes March."):
        assert not M.dated_place(text), text

"""Round 20 (lead, 2026-12-06, ruling (B)): the liking sets in AmikaCore/Tests/AmikaCoreTests/Fixtures/round20.json;
tools/round20_sets.py records what each line gives ("got"), MemoryRound20Tests.swift gives the same in Swift. A learned
like or dislike does not file when his words only state a plain fact and carry no liking word. Made-up text only."""
from __future__ import annotations

import importlib.util
import json
from pathlib import Path

import pytest

from amika_brain import memory as M

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("round20_sets", ROOT / "tools/round20_sets.py")
R = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(R)
SETS = json.loads(R.FIXTURE.read_text())


@pytest.mark.parametrize("cls", sorted(SETS))
def test_each_line_gives_what_was_recorded(cls):
    for side, items in SETS[cls].items():
        for item in items:
            assert R.got(item) == item["got"], (cls, side, item["said"])


def _filed(cls, side):
    return sum(1 for i in SETS[cls][side] if i["got"])


@pytest.mark.parametrize("cls", ["blind_a", "blind_b"])
def test_real_likes_still_file(cls):
    assert _filed(cls, "file") >= 39  # 39 and 40 of 40 when recorded (round 19: 39 and 40)


def test_the_traps_like_said_all_file():
    assert _filed("traps", "file") == 12


@pytest.mark.parametrize("cls,most", [("traps", 3), ("blind_a", 28), ("blind_b", 22)])
def test_wrong_likes_filed_no_more_than_recorded(cls, most):
    # Recall of the drop is tracked, not gated (docs/KNOWN_ISSUES.md); round 19 filed 9, 39 and 39, round 20 3, 31, 34.
    assert _filed(cls, "drop") <= most


@pytest.mark.parametrize("said", ["I'm from Easter Island.", "I work at the mill.", "My dog is called Rex.",
                                  "I moved to Leeds last year.", "My sister is a nurse."])
def test_the_plain_fact_traps_file_no_like(said):
    assert [i["got"] for i in SETS["traps"]["drop"] if i["said"] == said] in ([[]], [[], []])


@pytest.mark.parametrize("text,said,expected", [
    ("He likes Easter Island.", "I'm from Easter Island.", True),
    ("He loves his dog Rex.", "My dog is called Rex.", True),
    ("He likes Easter Island.", "I\u2019m from Easter Island and I love it.", False),
    ("He loves fishing.", "Fishing's my thing.", False),  # no plain-fact frame: files
    ("He likes jazz.", "Do you like jazz? I live in Leeds.", True),  # a liking word to her is not his
    ("He lives in Leeds.", "I moved to Leeds.", False),  # not a like: other rules decide
    ("He likes Leeds.", None, False),
])
def test_unliked(text, said, expected):
    assert M.unliked(text, said) is expected


def test_the_learn_call_drops_an_unsaid_like_onto_a_fresh_store(tmp_path):
    store = M.MemoryStore(tmp_path / "m.json")
    store.learn_inferred(["He likes Easter Island.", "He is from Easter Island."], said="I'm from Easter Island.")
    assert not any("likes" in f.text.lower() for f in store.facts())

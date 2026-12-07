"""Round 21 (lead, 2026-12-07): the liking traps in AmikaCore/Tests/AmikaCoreTests/Fixtures/round21.json;
tools/round21_sets.py records what each line gives ("got"), MemoryRound21Tests.swift gives the same in Swift. A liking
word counts as his only in his own frame. Made-up text only."""
from __future__ import annotations

import importlib.util
import json
from pathlib import Path

import pytest

from amika_brain import memory as M

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("round21_sets", ROOT / "tools/round21_sets.py")
R = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(R)
SETS = json.loads(R.FIXTURE.read_text())
HIS = ("He ", "His favourite", "His favorite")


def test_each_line_gives_what_was_recorded():
    for side, items in SETS["traps"].items():
        for item in items:
            assert R.got(item) == item["got"], (side, item["said"])


@pytest.mark.parametrize("side", ["drop_other", "drop_not_his", "drop_we"])
def test_a_like_that_is_not_his_is_not_filed_as_his(side):
    assert [i["said"] for i in SETS["traps"][side] if any(f.startswith(HIS) for f in i["got"])] == []


@pytest.mark.parametrize("side", ["keep", "keep_we"])
def test_his_own_likes_still_file(side):
    assert [i["said"] for i in SETS["traps"][side] if i["got"] != i["facts"]] == []


def test_another_persons_like_is_not_moved_onto_her_either():
    # Round 21 deletes; it never moves "He loves gardening." to "His wife loves gardening." (the lead's condition).
    assert M.liked_by_another("He loves gardening.", "My wife loves gardening.")
    assert not M.unliked("His wife loves gardening.", "My wife loves gardening.")


@pytest.mark.parametrize("text,said,expected", [
    ("He loves gardening.", "My wife loves gardening.", True),
    ("He hates his boss.", "I don't hate my boss, he's just a lot.", True),
    ("He dislikes spicy food.", "I don't like spicy food.", False),
    ("He loves westerns.", "My dad always said 'I love a good western'.", True),
    ("He loves boats.", "Suppose I won, I'd love a boat.", True),
    ("He loves quiz nights.", "Me and the wife love a good quiz night.", False),
    ("He enjoys train journeys.", "I got the train into Harwick.", False),  # "into" is not a liking word there
    ("He is into woodworking.", "I’m really into woodworking.", False),
    ("He loves fishing.", "Fishing's my thing.", False),  # no liking word: round 20's path
    ("He prefers walking.", "I'd rather walk than drive.", False),
])
def test_liked_by_another(text, said, expected):
    assert M.liked_by_another(text, said) is expected

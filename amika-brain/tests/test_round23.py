"""Round 23 (lead, item 2): the denial traps in AmikaCore/Tests/AmikaCoreTests/Fixtures/round23.json;
tools/round23_sets.py records what each line gives ("got"), MemoryRound23Tests.swift gives the same in Swift. A like
he takes back in a closed form does not file; a dislike he states after it does. Made-up text only."""
from __future__ import annotations

import importlib.util
import json
from pathlib import Path

import pytest

from amika_brain import memory as M

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("round23_sets", ROOT / "tools/round23_sets.py")
R = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(R)
TRAPS = json.loads(R.FIXTURE.read_text())["traps"]


def test_each_line_gives_what_was_recorded():
    for side, items in TRAPS.items():
        for item in items:
            assert R.got(item) == item["got"], (side, item["said"])


def test_every_side_is_held():
    assert sorted(TRAPS) == ["drop_gone", "drop_joking", "drop_like_after_denial", "drop_not", "held_round21",
                             "keep_dislike_after", "keep_same_words"]
    assert sum(len(v) for v in TRAPS.values()) == 22


@pytest.mark.parametrize("side", sorted(s for s in TRAPS if s.startswith("drop")))
def test_a_like_he_takes_back_does_not_file(side):
    assert [i["said"] for i in TRAPS[side] if i["got"]] == []


@pytest.mark.parametrize("side", sorted(s for s in TRAPS if s.startswith("keep")))
def test_what_is_his_still_files(side):
    assert [i["said"] for i in TRAPS[side] if i["got"] != i["facts"]] == []


def test_round_21s_holds_stay_as_they_were():
    assert [i["got"] for i in TRAPS["held_round21"]] == [[], []]


@pytest.mark.parametrize("text,said,expected", [
    ("He enjoys queuing.", "Oh I just adore queuing, not.", True),
    ("He loves cleaning the oven.", "I love cleaning the oven. Kidding!", True),
    ("He adores drawing.", "Back in school I adored drawing, but that's long gone.", True),
    ("He is big on cricket.", "I used to be big on cricket, long gone now.", True),
    ("He loves stamps.", "I loved stamps, but not anymore.", True),
    ("He hates mowing the lawn.", "I love mowing the lawn, just kidding, I hate it.", False),
    ("He loves mowing the lawn.", "I love mowing the lawn, just kidding, I hate it.", True),
    ("He can't stand washing up.", "I adore washing up, joking, I can't stand it.", False),
    ("He hates the bus.", "I love the bus. Kidding.", True),  # no dislike stated after: nothing of his
    ("He loves sea fishing.", "Kidding aside, I really love sea fishing.", False),
    ("He loves a long bath.", "No kidding, I love a long bath.", False),
    ("He loves his new bike.", "My old bike is long gone, but I love the new one.", False),
    ("He loves joking around.", "I love joking around with my mates.", False),
])
def test_liked_by_another(text, said, expected):
    assert M.liked_by_another(text, said) is expected

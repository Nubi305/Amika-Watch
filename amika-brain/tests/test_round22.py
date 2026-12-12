"""Round 22 (lead, 2026-12-07): the groundedness traps and the free learn model's own facts in
AmikaCore/Tests/AmikaCoreTests/Fixtures/round22.json; tools/round22_sets.py records what each line gives ("got"),
MemoryRound22Tests.swift gives the same in Swift. A learned line is his only when it is grounded in his own words of
that exchange. Made-up text only."""
from __future__ import annotations

import importlib.util
import json
from pathlib import Path

import pytest

from amika_brain import memory as M
from amika_brain.ollama import learn_empty

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("round22_sets", ROOT / "tools/round22_sets.py")
R = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(R)
SETS = json.loads(R.FIXTURE.read_text())
TRAPS = SETS["traps"]


def test_each_line_gives_what_was_recorded():
    for cls, sides in SETS.items():
        for side, items in sides.items():
            for item in items:
                assert R.got(item) == item["got"], (cls, side, item["said"])


def test_every_side_is_held():
    assert sorted(TRAPS) == ["drop_echo_prompt", "drop_from_her", "drop_invented_noshare",
                             "drop_known_hole_shares_one_word", "keep_exact", "keep_morphology", "keep_names_marks",
                             "keep_pure_frame", "lost_count", "lost_paraphrase"]
    assert sum(len(v) for v in TRAPS.values()) == 34 and sum(len(v) for v in SETS["learn45"].values()) == 45


@pytest.mark.parametrize("side", sorted(s for s in TRAPS if not s.startswith("keep")))
def test_a_line_not_grounded_in_his_words_does_not_file(side):
    assert [i["said"] for i in TRAPS[side] if i["got"]] == []


@pytest.mark.parametrize("side", sorted(s for s in TRAPS if s.startswith("keep")))
def test_his_own_facts_still_file(side):
    assert [i["said"] for i in TRAPS[side] if i["got"] != i["facts"]] == []


MADE_UP = ["David", "software engineer", "Gus", "Buster", "classical music", "cilantro", "comedies", "craft beer",
           "significant person", "knees thank", "mentioned"]


def test_the_learn_models_made_up_facts_do_not_file():
    """What gemma-3-4b-it made up on the 45 lines (a name, a job, a dog, a taste she or the prompt gave): none files.
    Before round 22, 17 did."""
    filed = [f for side in SETS["learn45"].values() for i in side for f in i["got"]]
    assert [f for f in filed if any(w in f for w in MADE_UP)] == []
    assert len(filed) == 36  # round 23: two likes he took back go, the dislike he stated after one files


@pytest.mark.parametrize("text,said,expected", [
    ("He works as an accountant.", "I fixed the shed door this morning.", True),
    ("He loves risotto.", "Not sure what to cook tonight.", True),
    ("His sister lives in Canada.", "My sister rang.", True),
    ("He plays the piano in a jazz band.", "I play the piano a bit.", True),
    ("His favourite author is Tove Arnesen.", "What should I read?", True),  # her suggestion
    ("His brother Kofi lives in Bristol.", "My brother Kofi lives in Bristol.", False),
    ("He is flying to Oslo on 2026-12-14.", "I fly to Oslo on the 14th.", False),
    ("He has plans on 2026-12-12.", "Got plans on Saturday the 12th.", False),
    ("He is from Saint-Étienne.", "I'm from Saint-Étienne originally.", False),
    ("His friend O’Rourke is a builder.", "My mate O'Rourke is a builder.", False),
    ("He enjoys running.", "I love to run.", False),
    ("He hates hot weather.", "The heat kills me.", True),  # the rule's known cost: his, in other words
])
def test_ungrounded(text, said, expected):
    assert M.ungrounded(text, said) is expected


@pytest.mark.parametrize("fact", ["He has no pets mentioned.", "No plans with a date are mentioned.",
                                  "He has no job mentioned.", "He has no pets."])
def test_what_the_exchange_did_not_say_is_not_a_fact(fact):
    assert learn_empty(fact)

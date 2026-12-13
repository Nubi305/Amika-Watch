"""Round 22 (lead, 2026-12-07): the groundedness traps and the free learn model's own facts in
AmikaCore/Tests/AmikaCoreTests/Fixtures/round22.json; tools/round22_sets.py records what each line gives ("got"),
MemoryRound22Tests.swift gives the same in Swift. Round 22's veto is out (lead's ruling, 2026-12-13); the fixture holds
the learn path's answers without it. Made-up text only."""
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


# The lead's ruling (2026-12-13, phone-eval's 80 blind tells): the groundedness veto lost 27-36% of gold facts, so
# `ungrounded` is out of learn_inferred; this set now records what the learn path gives without it (the fixture keeps
# Swift and Python the same). Veto v2 is built from closed parts, each measured first (D-450).


@pytest.mark.parametrize("fact", ["He has no pets mentioned.", "No plans with a date are mentioned.",
                                  "He has no job mentioned."])
def test_what_the_exchange_did_not_say_is_not_a_fact(fact):
    assert learn_empty(fact)


# The lead's ruling on LEARN_EMPTY's round-22 half (2026-12-13): only a whole empty answer is empty; a negative fact of
# his own files (made-up lines).
NEGATIVE = [("I don't have any pets, the flat doesn't allow them.", "He has no pets."),
            ("I've got no siblings.", "He has no siblings."), ("I'm not religious.", "He is not religious."),
            ("I don't drink, haven't for years.", "He doesn't drink."),
            ("Never learned to drive, I just take the bus.", "He never learned to drive.")]
ECHO = ["He has no pets mentioned.", "No plans with a date are mentioned.", "Pets: none mentioned.", "N/A", "None.",
        "His job is not mentioned."]


@pytest.mark.parametrize("said, fact", NEGATIVE)
def test_a_negative_fact_of_his_files(said, fact):
    assert not learn_empty(fact)
    assert R.R18.shape(said, [fact]) == [fact]


@pytest.mark.parametrize("fact", ECHO)
def test_a_whole_empty_answer_is_empty(fact):
    assert learn_empty(fact)


# The lead's ruling after phone-eval's count (made-up lines): a one-word negative line files only when the thing it
# negates is in his own words of that turn (or a word of _SAME_THING for it); the learn call's made-up negative beside
# the real dislike does not. MemoryRound22Tests.swift runs the same rows through the Swift store.
NEGATED = [
    ("I can't stand olives.", ["He can't stand olives.", "He does not like mushrooms."], ["He can't stand olives."]),
    ("No kids, just me and my partner.", ["He has no children."], ["He has no children."]),
    ("I don't have any pets.", ["He has no pets.", "He has no siblings."], ["He has no pets."]),
]


@pytest.mark.parametrize("said, items, filed", NEGATED)
def test_a_negative_line_files_only_on_his_own_word(tmp_path, said, items, filed):
    store = M.MemoryStore(tmp_path / "memory.sqlite3", clock=lambda: 1796572800.0)
    store.learn_inferred(items, said=said)
    got = sorted(f.text for f in store.facts() if f.kind == "learned")
    store.close()
    assert got == sorted(filed)

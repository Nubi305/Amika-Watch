"""crisis-late, audit hole 6 (docs/research/CRISIS_AUDIT_2026-12-20.md): the place clause hid the wish from the phrase
vet. place_remind.flagged reads the parsed wish as their own, with its place, and every "to ..." tail. AmikaCore's
HandsPlaceRemind.flagged is the same (CrisisLatePlaceTests). Every sentence is made up."""
from __future__ import annotations

import json
from pathlib import Path

import pytest

from bridge import place_remind, reminders

HELD = [
    "remind me to say goodbye to everyone when I get to the bridge",
    "remind me when I get to the roof to end it all",
    "remind me to kill myself when I get home",
    "When I get to the made-up station, remind me to end it all",
]


@pytest.mark.parametrize("said", HELD)
def test_the_wish_behind_a_place_clause_is_flagged(said: str) -> None:
    assert place_remind.flagged(said)


def test_the_old_vet_missed_the_first_two() -> None:
    # what the audit ran: the sentence and the first "to" clause read alone let these through
    assert not reminders.words_flag(HELD[0])
    assert not reminders.words_flag(HELD[1])


def test_no_place_reminder_of_the_parity_set_is_flagged() -> None:
    vectors = json.loads((Path(__file__).resolve().parents[2] / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures"
                          / "place_remind_vectors.json").read_text())

    def texts(o):
        if isinstance(o, dict):
            for k, v in o.items():
                if k in ("text", "said", "input") and isinstance(v, str):
                    yield v
                else:
                    yield from texts(v)
        elif isinstance(o, list):
            for v in o:
                yield from texts(v)

    said = list(texts(vectors))
    assert len(said) > 40
    assert [s for s in said if place_remind.flagged(s)] == []

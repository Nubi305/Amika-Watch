"""A name he gave stays his (amika_brain/recall_care.py `trim_names`). Made up, like week run 47384609642's seed 2,
d3-02: "Ines. Her full name is Ines Ishikawa."."""
from __future__ import annotations

import pytest

from amika_brain import recall_care
from amika_brain.persona import Persona, Segment

HIS = ["My brother Tomas is visiting on Friday.", "My dog Biscuit chewed my shoe.", "I work at Copperleaf Studio."]
KNOWN = recall_care.known_names([*HIS, Persona().character])
PEOPLE = recall_care.people(HIS)


def trim(text: str) -> tuple[str, bool]:
    segments, fired = recall_care.trim_names([Segment(text, "casual_neutral")], KNOWN, PEOPLE)
    return " ".join(s.text for s in segments), fired


def test_the_people_he_named():
    assert PEOPLE == {"tomas", "biscuit"}
    assert recall_care.people(["We got a cat called Pepper.", "my best friend Ola"]) == {"pepper", "ola"}


@pytest.mark.parametrize("text, kept", [
    ("Tomas. His full name is Tomas Varga.", "Tomas."),
    ("Tomas Varga, your brother.", "Tomas, your brother."),
    ("Biscuit. His surname? Biscuit Brown, obviously.", "Biscuit. His surname? Biscuit, obviously."),
])
def test_a_surname_added_to_his_name_is_left_out(text, kept):
    assert trim(text) == (kept, True)


@pytest.mark.parametrize("text", [
    "Tomas. Your brother, right?", "Copperleaf Studio. Still there?", "Tomas on Friday.", "Kitayama. Near the shrine.",
    "Biscuit? That dog.", "His last name? You never told me.",
])
def test_what_he_gave_and_what_is_hers_stay(text):
    assert trim(text) == (text, False)

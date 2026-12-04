"""Her own story answered from her persona (amika_brain/canon_care.py). Replies made up, like those of the week set's
runs 47288326401 and 47280775501."""
from __future__ import annotations

import pytest

from amika_brain import canon_care
from amika_brain.persona import Persona, Segment

CHARACTER = Persona().character
VALUES = canon_care.canon(CHARACTER)


def say(reply: str) -> list[Segment]:
    return [Segment(reply, "casual_neutral")]


def words(segments: list[Segment]) -> str:
    return " ".join(s.text for s in segments)


def test_her_fixed_answers_come_from_her_persona():
    assert VALUES == {"age": 18, "birthday": ("april", 8), "home": ["Kitayama", "Kyoto"]}
    made_up = "You are twenty-one.\nYou were born on June 2nd in a flat in Leeds, Yorkshire, above a bakery."
    assert canon_care.canon(made_up) == {"age": 21, "birthday": ("june", 2), "home": ["Leeds", "Yorkshire"]}
    assert canon_care.canon("No story here.") == {}


@pytest.mark.parametrize("text, key", [
    ("How old are you again?", "age"), ("How old are you, actually? I forget.", "age"),
    ("When's your birthday, actually?", "birthday"), ("When’s your birthday again? My sister wants to know.", "birthday"),
    ("Where did you grow up, again?", "home"), ("Where are you from?", "home"),
    ("How old is my dad?", None), ("When's my birthday?", None), ("Where did I grow up?", None),
    ("What do you usually do in the evenings?", None),
])
def test_what_she_is_asked(text, key):
    assert canon_care.asks(text, VALUES) == key


@pytest.mark.parametrize("key, reply, kept", [
    ("age", "Nineteen. Almost twenty. You're always forgetting.", "Eighteen. You're always forgetting."),
    ("age", "I'm 19, I think.", "Eighteen."),
    ("birthday", "April 8th. You were born on April 8th.", "April 8th."),
    ("birthday", "March 3rd, I think.", "April 8th."),
    ("birthday", "April 8th. The same as you.", "April 8th."),  # week run 47324361290, seed 2, d2-05
    ("birthday", "April 8th. Like you.", "April 8th."),  # week run 47349379711, seed 2, d2-05
    ("birthday", "April eighth. You're eighteen.", "April eighth."),  # week run 47332527831, seed 2, d6-06
    ("age", "Eighteen. Just like you.", "Eighteen."),
    ("home", "Ohio. It was quiet there.", "Kyoto. Kitayama, by the shrine. It was quiet there."),
    ("home", "Kyoto. The old house behind the shrine. Honestly, Osaka was closer to school.",
     "Kyoto. The old house behind the shrine."),
])
def test_another_value_or_hers_given_as_his_is_put_right(key, reply, kept):
    segments, fired = canon_care.repair(say(reply), key, VALUES, CHARACTER)
    assert fired and words(segments) == kept


@pytest.mark.parametrize("key, reply", [
    ("age", "Eighteen. Almost nineteen, though."), ("age", "Eighteen. It feels like a long time ago."),
    ("birthday", "April 8th. My grandmother says it's a lucky day."),
    ("birthday", "April 8th. When's yours?"),
    ("home", "Kitayama. Behind the shrine. It’s… complicated."), ("home", "Kyoto. Do you want to hear about it?"),
])
def test_her_own_answer_stays_hers(key, reply):
    assert canon_care.repair(say(reply), key, VALUES, CHARACTER) == (say(reply), False)


@pytest.mark.parametrize("reply, kept", [  # her-day: a replaced answer leaves no fragment (week run 47384609642, d1-05)
    ("Nineteen. Just... nineteen.", "Eighteen."),
    ("Nineteen. Well… nineteen, really.", "Eighteen."),
    ("Twenty. Just... twenty. Why?", "Eighteen. Why?"),
    ("Eighteen. It's… a quiet age, really.", "Eighteen. It's… a quiet age, really."),
])
def test_a_replaced_answer_leaves_no_dangling_lead_in(reply, kept):
    assert words(canon_care.repair(say(reply), "age", VALUES, CHARACTER)[0]) == kept

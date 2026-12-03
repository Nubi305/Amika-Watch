"""mem-h5: what he can't or won't eat reaches her prompt whenever he asks about food (amika_brain/memory.py). Made up."""
from __future__ import annotations

import pytest

from amika_brain import memory
from amika_brain.memory import MemoryStore


@pytest.mark.parametrize("said", [
    "I'm allergic to mushrooms.", "I'm vegetarian.", "Milk wrecks my stomach.", "I don't eat pork.",
    "I can't stand cilantro, it tastes like soap.", "Prawns make me swell up.",
    "Cheese and me don't get along.", "Garlic doesn't agree with me.", "Chocolate is off limits for me now.",
    "Beef is a hard no for me.", "Lamb's not something I eat.", "Almonds put me in hospital last year.",
    "Coffee wrecks me.", "I steer clear of chilli.",
])
def test_what_he_cant_eat_is_a_diet_fact(said):
    assert any(key.startswith("diet:") for key, _kind, _text in memory.facts_from(said))


@pytest.mark.parametrize("said", ["I can't stand my boss.", "I hate Mondays.", "I don't like the rain.", "I'm allergic to Mondays?",
                                  "Mondays are a no for me.", "I avoid my ex at parties.", "My brother and me don't get along.",
                                  "The gym is off limits until my knee heals."])
def test_other_dislikes_are_not(said):
    assert not any(key.startswith("diet:") for key, _kind, _text in memory.facts_from(said))


def fill(store, n=15):
    for i in range(n):
        store.add_turn(f"f{i}", f"Ordinary thing number {i}.", "Okay.", '[casual_neutral]"Okay."')


def test_a_food_question_brings_it_whatever_the_words(tmp_path):
    store = MemoryStore(tmp_path / "m.sqlite3")
    store.add_turn("t0", "Remember that I'm allergic to mushrooms.", "Noted.", '[casual_neutral]"Noted."')
    store.learn_from("Remember that I'm allergic to mushrooms.")
    fill(store)
    assert "mushrooms" in store.recall("I'm ordering pizza. What should I not get?", 12).block()
    assert "mushrooms" not in store.recall("What time does the bank open?", 12).block()
    store.close()


@pytest.mark.parametrize("ask", ["Should I get the cheesecake?", "Grabbing a satay platter for the party?",
                                 "Which sausages for the barbecue?", "Noodles or dumplings tonight?"])
def test_food_questions_in_other_words(ask):
    assert memory.asks_about_food(ask)

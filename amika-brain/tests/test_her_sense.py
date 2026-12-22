"""docs/briefs/her-sense.md part 1 on this brain: a Forget that names the thing takes the sentence (ForgetTopicTests in
Swift is the same), and "what happened with <a thing of theirs>" is no news question. A fixed clock; made-up text."""

import pytest

from amika_brain.deed_care import about_theirs
from amika_brain.memory import MemoryStore, forget_topic_of, forget_topics

NOON = 1_804_075_200.0


@pytest.fixture
def store(tmp_path):
    s = MemoryStore(tmp_path / "memory.sqlite3", clock=lambda: NOON)
    yield s
    s.close()


def texts(s):
    return "\n".join([f.text for f in s.facts()] + [t.text for t in s.threads()]).lower()


def tell(s, *said):
    for i, text in enumerate(said):
        s.add_turn(f"t{i}", text, "Okay.", "Okay.", at=NOON - 3600 * (len(said) - i))
        s.learn_from(text, at=NOON - 3600 * (len(said) - i))


def test_the_sentence_is_gone_and_the_rest_stays(store):
    tell(store, "I want to learn to bake bread this spring.", "My sister Wren lives in Galway.")
    assert "bread" in texts(store) and "galway" in texts(store)
    store.learn_from("Forget what I said about wanting to bake bread.", at=NOON)
    assert "bread" not in texts(store) and "galway" in texts(store)


@pytest.mark.parametrize("ask", ["Forget that I told you about my flight.", "Forget I said anything about the flight",
                                 "Please forget everything I said about the flight.",
                                 "Can you forget what I told you about my flight?"])
def test_other_ways_to_ask_for_it(store, ask):
    tell(store, "I have a flight on Saturday at 6am.", "My sister Wren lives in Galway.")
    store.learn_from(ask, at=NOON)
    assert "flight" not in texts(store) and "galway" in texts(store)


def test_what_is_not_there_changes_nothing(store):
    tell(store, "My sister Wren lives in Galway.")
    before = texts(store)
    store.learn_from("Forget what I said about the sailing lessons.", at=NOON)
    assert texts(store) == before


@pytest.mark.parametrize("text", ["I can't forget what you said about bread", "Don't forget the bread",
                                  "I forgot what I said about bread", "Did you forget what I said?"])
def test_talk_that_is_no_forget_is_left_alone(text):
    assert forget_topic_of(text) is None and forget_topics(text) is None


def test_what_happened_with_theirs_is_theirs():
    said = "I finished the poster for the fair."
    assert about_theirs("What happened with the poster?", said)
    assert not about_theirs("What happened with the election?", said)
    assert not about_theirs("What happened with the poster?", "")

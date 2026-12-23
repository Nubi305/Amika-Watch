"""docs/briefs/her-sense.md part 1 on this brain: a Forget that names the thing takes the sentence (ForgetTopicTests in
Swift is the same), and "what happened with <a thing of theirs>" is no news question. A fixed clock; made-up text."""

import pytest

from amika_brain.deed_care import DeedTurn, about_theirs, own_rows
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
    ask = "Forget what I said about wanting to bake bread."
    store.learn_from(ask, at=NOON)  # learning never deletes, nor files the ask
    assert "wanting" not in texts(store) and "bread" in texts(store)
    assert store.forget_spoken(ask, at=NOON).state == "gone"
    assert "bread" not in texts(store) and "galway" in texts(store)


@pytest.mark.parametrize("ask", ["Forget that I told you about my flight.", "Forget I said anything about the flight",
                                 "Please forget everything I said about the flight.",
                                 "Can you forget what I told you about my flight?"])
def test_other_ways_to_ask_for_it(store, ask):
    tell(store, "I have a flight on Saturday at 6am.", "My sister Wren lives in Galway.")
    store.forget_spoken(ask, at=NOON)
    assert "flight" not in texts(store) and "galway" in texts(store)


def test_what_is_not_there_changes_nothing(store):
    tell(store, "My sister Wren lives in Galway.")
    before = texts(store)
    ask = "Forget what I said about the sailing lessons."
    store.learn_from(ask, at=NOON)
    assert store.forget_spoken(ask, at=NOON).state == "missing"
    assert texts(store) == before


@pytest.mark.parametrize("ask", ["Forget what I said about my flight.", "Forget what I said about my flight. The kettle broke."])
def test_nothing_named_goes_by_voice_in_the_careful_time_or_from_a_hard_message(store, ask):
    tell(store, "I have a flight on Saturday at 6am.")
    assert store.forget_spoken("Forget what I said about my flight.", at=NOON, care=True).state == "later"
    store.add_turn("hard", "I have a flight and I want to end it all.", "", "", at=NOON - 60)
    if not ask.endswith("broke."):
        assert store.forget_spoken(ask, at=NOON).state == "later"
    store.learn_from(ask, at=NOON)
    assert "flight on saturday" in texts(store)


@pytest.mark.parametrize("text", ["I can't forget what you said about bread", "Don't forget the bread",
                                  "I forgot what I said about bread", "Did you forget what I said?"])
def test_talk_that_is_no_forget_is_left_alone(text):
    assert forget_topic_of(text) is None and forget_topics(text) is None


OWN = {"poster": ["I finished the poster for the fair.", "My poster is for the fair.", "I've been working on a poster.", "I made a new poster, it's huge.",
                  "I sent it. The harbour fair poster is done.", "The poster's almost there. One more pass tomorrow."],
       "flat viewing": ["I booked a flat viewing for Friday."], "exhaust": ["I finally fixed the exhaust!"]}
WORLD = {"election": ["I'm anxious about the election.", "I voted in the election.", "I'm working on the election.", "My view on the election is boring.",
                      "I finished the election coverage."],
         "strike": ["The train strike made me late."], "president": ["I saw the president on tv."],
         "bridge": ["I saw they finished the bridge.", "The council finished the bridge.", "I walked over the bridge.", "The bridge is closed.",
                     "The bridge was on fire."], "strike vote": ["The strike vote is done."]}


def asked(store, row, thing):
    """What deed care makes of the ask, with her recall block as a turn has it."""
    store.learn_from(row, at=NOON - 3600)
    his = f"What happened with the {thing}?"
    return DeedTurn(his, theirs=own_rows(store.recall(his).block())).live


@pytest.mark.parametrize("thing,row", [(t, r) for t, rows in OWN.items() for r in rows])
def test_what_happened_with_theirs_is_no_news(store, thing, row):
    assert asked(store, row, thing) is None


@pytest.mark.parametrize("thing,row", [(t, r) for t, rows in WORLD.items() for r in rows])
def test_a_world_event_they_mentioned_is_still_news(store, thing, row):
    assert asked(store, row, thing) == "news"


def test_a_thing_they_say_went_well_is_theirs():
    assert about_theirs("What happened with the poster?", '- He said: "The fair poster went really well."')
    assert not about_theirs("What happened with the bridge?", '- He said: "The bridge went under water."')


def test_an_older_exchange_is_no_row_of_theirs():
    block = 'What you remember about him:\n- He said: "I like tea."\nEarlier conversations this reminds you of:\n- He: I finished the poster.'
    assert own_rows(block) == '- He said: "I like tea."'
    assert not about_theirs("What happened with the poster?", own_rows(block))
    assert not about_theirs("What happened with the poster?", "")

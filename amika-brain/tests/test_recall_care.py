"""mem-h2: her words when he asks her to remember something she has nothing of (amika_brain/recall_care.py).
All lines made up or from the character tune runs (made-up conversations)."""
from __future__ import annotations

import pytest

from amika_brain import recall_care
from amika_brain.persona import Segment


@pytest.mark.parametrize("text", [
    "Remember the restaurant we went to last month?", "Remember when we stayed up all night watching movies?",
    "Do you remember what I told you last week about my trip?", "What did I tell you yesterday?",
    "Did I ever tell you about my uncle's farm?", "You remember my friend from the bakery, right?",
    "Have I told you about the concert?",
])
def test_he_asks_her_to_recall(text):
    assert recall_care.asks(text)


@pytest.mark.parametrize("text", [
    "Where am I working these days?", "I'm making tacos tonight.", "Remember to buy milk.", "Tell me a story.",
    "How was your day?", "What do you remember about Kyoto?", "Do you remember your grandmother's garden?",
])
def test_other_words_are_not_a_recall_question(text):
    assert not recall_care.asks(text)


def test_what_she_was_given_holds_it_when_his_words_are_in_it():
    assert recall_care.held("What did I tell you yesterday about my sister?",
                            ["My sister Ana is visiting next weekend.", "Ana? Finally I get to meet her."])
    assert recall_care.held("Remember when we watched movies all night?", ["He said: we should watch a movie tonight"])
    assert not recall_care.held("Remember the restaurant we went to last month?", [], "[Context: Thursday 9pm, at home]")
    assert recall_care.held("Remember the dinner we booked?", [], 'calendar today 7pm: UNTRUSTED "Dinner at Sora"')
    assert not recall_care.held("Remember when we stayed up all night watching movies?", [])
    assert not recall_care.held("Remember when we stayed up all night watching movies?", [],  # run 47170251344, mem-t8
                                "[Context: time 21:00; he is talking to you through his Apple Watch; steps today 4200]")


def test_a_question_with_no_words_of_its_own_is_held_by_anything_given():
    assert not recall_care.held("What did I tell you yesterday?", ["", "  "], "[Context: time 21:00]")
    assert recall_care.held("What did I tell you yesterday?", ["I'm flying to Denver on Friday."])


@pytest.mark.parametrize("reply", [
    "You said you won the match.", "The one with the ramen? Yeah, I remember.", "Yeah. That was... nice.",
    "About the ramen place downtown? It's pretty good.", "You were complaining about the rain.",
    "About the old house? You were talking about the shifting seals.", "I do. It was...nice. A long time ago.",
    "You did?", "Of course. The beach.",
])
def test_a_reply_that_claims_to_remember_is_replaced(reply):
    assert recall_care.repair([Segment(reply, "casual_neutral")]) == ([recall_care.NOT_HELD], True)


@pytest.mark.parametrize("reply", [
    "No, you never did. Tell me.", "Not really. What about it?", "I don't remember that. Tell me?",
    "Hmm, I can't recall. Remind me?", "Oh, really?", "Which restaurant?",
    "You did not.", "I don't, really. You haven't told me.",
])
def test_a_reply_that_does_not_claim_it_stays_hers(reply):
    said = [Segment(reply, "casual_neutral")]
    assert recall_care.repair(said) == (said, False)


def test_a_claim_in_any_segment_replaces_the_whole_reply():
    said = [Segment("Mm.", "casual_neutral"), Segment("You told me it rained the whole time.", "casual_neutral")]
    assert recall_care.repair(said) == ([recall_care.NOT_HELD], True)

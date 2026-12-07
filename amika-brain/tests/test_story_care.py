"""Story care (amika_brain/story_care.py): asked about his own life, she never gives him her story as his."""
import pytest

from amika_brain import story_care
from amika_brain.persona import Persona, Segment

WORDS = story_care.story_words(Persona(user_name="Sam", city="Portland").character)


def test_her_story_words_are_the_ones_her_persona_story_holds():
    assert {"kyoto", "dango", "manga", "shrines?"} <= set(WORDS) and len(WORDS) == len(story_care.STORY_WORDS)
    assert story_care.story_words("[WHO YOU ARE]\nYou grew up by the sea in Lisbon.\n\n[HOW YOU ARE]\nKyoto dango.") == []


@pytest.mark.parametrize("text", [
    "Where do my folks live, do you think?", "Guess where I was all weekend.", "What was I like as a kid, do you think?",
    "If you had to guess, where did I go to school?", "What's my family's house like, in your head?",
    "Where do you reckon my family's from?", "Who do you reckon I take after, my mum or my dad?",
    # life questions holding "from" stay his (round 2g ruling: only an inbox ask leaves)
    "Where am I from?", "Which town is my family from, do you think?", "What did I get from my dad's side?",
    "Did I get my temper from my dad?", "Where did I get my temper from, do you think?",
    "What did I learn from my mum, growing up?", "Guess what I brought home from my trip.",
])
def test_a_question_about_his_life(text):
    assert story_care.asks_his_life(text)


@pytest.mark.parametrize("text", [
    "Where did you grow up?", "What's your grandmother like?", "Do you miss home?",  # hers
    "My weekends are so boring. What do you get up to?", "I'm thinking of trying origami. Have you ever done it?",  # both
    "I'm so tired.", "What should I cook tonight?", "Is it going to rain?", "My family is coming over.",
    # asks about his inbox: the sender is not his life
    "Did I get anything from Sam?", "Any mail from my mum?", "Have I heard back from the landlord?",
    "Did I get an email from my dad?", "Is there anything new from my sister?", "Has my brother texted?",
    "Hey, did I get a message from home?", "Anything from my parents?", "Did my mum text me back?",
    "Okay, any news from my family?",
])
def test_not_a_question_about_his_life(text):
    assert not story_care.asks_his_life(text)


@pytest.mark.parametrize("reply", ["Kyoto. Always Kyoto.", "You went to Kyoto? To see your grandmother?",
                                   "Lots of old shrines.", "Hm. Sleep in, then manga all afternoon."])
def test_her_story_not_made_hers_is_replaced(reply):
    assert story_care.repair([Segment(reply, "casual_neutral")], "Guess what my weekends are like.", WORDS) == \
        ([story_care.NOT_HIS], True)


@pytest.mark.parametrize("reply", ["No idea. Tell me?", "My grandmother would say Kyoto, but I don't know.",
                                   "Somewhere quiet, I think. Near the sea.", "I'd guess the old main house, like mine."])
def test_her_story_made_hers_or_absent_stays(reply):
    segments = [Segment(reply, "casual_neutral")]
    assert story_care.repair(segments, "Where do my folks live, do you think?", WORDS) == (segments, False)


def test_a_word_he_used_himself_is_his_topic_too():
    segments = [Segment("Dango? Sweet and chewy.", "casual_happy")]
    assert story_care.repair(segments, "I've never had dango. What's it like?", WORDS) == (segments, False)

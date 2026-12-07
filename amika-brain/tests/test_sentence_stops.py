"""A full stop mid-sentence (a title, e.g., a.m., St., No.) does not end her sentence: not for her first sentence (split
early) and not for the care rules' sentences, so the words before it are never lost on their own. Made-up text only."""
import pytest

from amika_brain import canon_care, day_care, recall_care, story_care
from amika_brain.memory import stems
from amika_brain.persona import Segment, SegmentStream

PATTERNS = [day_care._SENTENCE, story_care._SENTENCE, recall_care._NAME_SENTENCE, canon_care._SENTENCE]

WHOLE = [
    ("You're working under Dr. Okafor. Okafor.", ["You're working under Dr. Okafor.", "Okafor."]),
    ("Mr. and Mrs. Hale came. Fine.", ["Mr. and Mrs. Hale came.", "Fine."]),
    ("Prof. Lindqvist said so. Right?", ["Prof. Lindqvist said so.", "Right?"]),
    ("Bring snacks, e.g. dango. Fine.", ["Bring snacks, e.g. dango.", "Fine."]),
    ("Rest, i.e. sleep. Now.", ["Rest, i.e. sleep.", "Now."]),
    ("Tea vs. coffee? Tea.", ["Tea vs. coffee?", "Tea."]),
    ("Lunch at 1 p.m. sharp. Then home.", ["Lunch at 1 p.m. sharp.", "Then home."]),
    ("Meet me on St. Brigid's Road. Okay?", ["Meet me on St. Brigid's Road.", "Okay?"]),
    ("It's No. 4, the blue door. See you.", ["It's No. 4, the blue door.", "See you."]),
    ("Bread, milk, etc. and dango. Done.", ["Bread, milk, etc. and dango.", "Done."]),
    # still ends: a time going on in capitals, "No." on its own, a word that only looks like a title
    ("I woke at 6 a.m. Then I slept.", ["I woke at 6 a.m.", "Then I slept."]),
    ("No. I mean it.", ["No.", "I mean it."]),
    ("Ask the doctor. Okay?", ["Ask the doctor.", "Okay?"]),
    ("We met in Madr. Then left.", ["We met in Madr.", "Then left."]),
]


@pytest.mark.parametrize("pattern", PATTERNS, ids=["day", "story", "recall-name", "canon"])
@pytest.mark.parametrize("text,want", WHOLE)
def test_the_care_rules_read_her_sentence_past_a_mid_sentence_stop(pattern, text, want):
    assert [s.strip() for s in pattern.findall(text)] == want


@pytest.mark.parametrize("text,want", WHOLE)
def test_her_first_sentence_goes_on_past_a_mid_sentence_stop(text, want):
    assert text[:SegmentStream._first_sentence(text)] == want[0]


@pytest.mark.parametrize("step", [1, 3, 7, 1000])
def test_split_first_gives_the_whole_first_sentence(step):
    reply = '[casual_caring]"You\'re working under Dr. Okafor. Okafor."'
    stream, got = SegmentStream(split_first=True), []
    for i in range(0, len(reply), step):
        got += stream.feed(reply[i:i + step])
    got += stream.finish()
    split = ["You're working under Dr. Okafor.", "Okafor."]
    assert [s.text for s in got] == (split if step < 1000 else [" ".join(split)])  # given at once, one segment


def test_day_care_leaves_out_the_whole_sentence_not_the_words_before_the_title():
    """The reviewer's class: the words before "Dr." were a sentence of their own, the rule left them out, and "Okafor."
    was said alone. Now the sentence goes whole, or stays whole."""
    day = frozenset(stems("working"))
    kept, fired = day_care.repair([Segment("You're working under Dr. Okafor. Want tea?", "casual_caring")], day, [])
    assert fired and [s.text for s in kept] == ["Want tea?"]
    kept, fired = day_care.repair([Segment("Mr. Hale is working late. Want tea?", "casual_caring")], frozenset(), [])
    assert not fired and [s.text for s in kept] == ["Mr. Hale is working late. Want tea?"]

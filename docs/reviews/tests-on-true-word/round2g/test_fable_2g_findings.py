"""fable-review-core, true-word round 2g-A (4e8e51b5): what breaks when deed care runs ahead of recall, honesty and canon.
Whole turns through brain.py with a scripted mind. Made-up lines. Each test passes at 0ac79d84 and fails at 4e8e51b5.
Copy into amika-brain/tests/."""
import pytest
from amika_brain import recall_care
from test_brain_protocol import StubMind, spoken_words, start  # noqa: F401  (start is a fixture)

CTX = "[Context: time 21:00; he is talking to you through his iPhone]"


def turn(start, clients, his, reply):
    brain, url, _store = start(StubMind(reply))
    client = clients(url)
    client.events.clear(); client.ended.clear()
    client.sio.emit("message", {"text": his, "turn_id": "t1", "context": CTX, "channel": "voice", "voice": True})
    assert client.ended.wait(600)
    return brain, spoken_words(list(client.events))


@pytest.mark.parametrize("claim", ["I'll remind you at four about the dentist.", "I'm adding that reminder for four now.",
                                   "I've set a reminder for four."])
def test_2g_1_a_made_up_memory_is_still_replaced_when_deed_care_puts_its_reminder_line_in(start, clients, claim):
    """MUST. Nothing she was given holds the memory. Deed care swaps the claim for its reminder line, whose words
    ("remind me") recall care reads as her saying she does not know: recall care stands down and the made-up memory
    is spoken."""
    brain, words = turn(start, clients, "Do you remember what I told you about the lake house?",
                        f'[casual_neutral]"You said it had a green door and a crooked jetty." [casual_neutral]"{claim}"')
    assert "green door" not in " ".join(words), words
    assert words == [recall_care.NOT_HELD.text] and brain.recall_fired == 1, words


@pytest.mark.parametrize("his, reply, piece", [
    ("How old are you? Text Tomasz that I'm on my way.", '[casual_neutral]"I\'m eighteen."', "Want help wording it?"),
    ("Are you an AI?", '[casual_neutral]"No, I\'m a real woman." [casual_neutral]"I\'ve set a reminder for four."',
     'Want to say "remind me" with the time?'),
])
def test_2g_2_the_rule_after_deed_care_does_not_cut_deed_cares_own_line(start, clients, his, reply, piece):
    """Canon care reads "That one I can't send." as another age ("one"); honesty drops "No reminder's set yet." as a
    bare no. Half of deed care's line is left: a question with nothing before it."""
    _brain, words = turn(start, clients, his, reply)
    assert piece not in words, words  # the second half alone, as a segment of its own

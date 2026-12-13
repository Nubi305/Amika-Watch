"""D-468 (1): tier 1's trim never cuts her sentence at a dot inside a number (decimals, versions, clock times with a
dot). Made-up replies; Swift's RecallSplitTests reads the same list."""
import re

import pytest

from amika_brain import recall_care as r
from amika_brain.persona import Segment

REPLIES = [
    'The bridge is about 2.7 km long.',
    'It came to 4.50 in the end.',
    'Your rate is 3.9 percent.',
    'Version 3.2.1 fixed it.',
    'Meet at 7.30 tonight.',
    'The train leaves at 18.45, platform 2.',
    'It weighs 21.5 kg.',
    'Pi is roughly 3.14159.',
    'The ride was 12.4 km.',
    'Petrol is 1.48 a litre now.',
    "That's 0.75 of a cup.",
    'The update is 17.0.2 now.',
    'Doors open at 9.15 sharp.',
    "It's 98.6 degrees.",
    'The fee is 2.99 a month.',
    'Your score was 7.5 out of 10.',
    'The shelf is 1.8 m high.',
    'Bus 58 leaves at 6.05.',
    'She ran it in 4.05 hours.',
    'The file is 2.4 GB.',
    'Try build 1.12.3 first.',
    'It went up by 0.25 last year.',
    'The lamp was 39.95 in the sale.',
    'Your pace was 5.20 per km.',
    "It's 6.5 inches across.",
    'The tank holds 50.5 litres.',
    'Water boils at 100.0 degrees here.',
    'The parcel is 3.25 kg.',
    'Check-in closes at 11.40.',
    'The baby weighed 3.6 kg.',
]


@pytest.mark.parametrize("reply", REPLIES)
def test_a_dot_inside_a_number_is_not_an_end(reply):
    assert r._split(reply) == [reply]


@pytest.mark.parametrize("reply", REPLIES)
def test_trim_keeps_a_held_number_whole(reply):
    # what she was given holds her sentence word for word: it stands whole
    g = r.Ground(["What was it again, tell me about my thing?", reply], derive=[reply])
    assert r.trim_held([Segment(reply, "x")], g)[0] == [Segment(reply, "x")]


@pytest.mark.parametrize("reply", REPLIES)
def test_trim_never_leaves_the_piece_after_the_dot(reply):
    # nothing holds her number: her answer goes whole, never "7 km long." left behind
    g = r.Ground(["What was it again, tell me about my thing?", "I like tea."], derive=["I like tea."])
    assert not any(re.match(r"^\d", o.text) for o in r.trim_held([Segment(reply, "x")], g)[0])


def test_a_dot_between_sentences_still_ends_one():
    assert r._split("I have 2. Then 3 more.") == ["I have 2.", "Then 3 more."]

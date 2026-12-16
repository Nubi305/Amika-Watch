"""Her own name is not said to the person as theirs (amika_brain/own_name.py, field class F2-a). The table is the one the
Swift twin reads (AmikaCore BrainOwnNameTests.swift). Made-up text."""
from __future__ import annotations

import json
from pathlib import Path

import pytest

from amika_brain import own_name
from amika_brain.persona import Segment

_TABLE = Path(__file__).resolve().parents[2] / "AmikaCore/Tests/AmikaCoreTests/Fixtures/own_name.json"
ROWS = json.loads(_TABLE.read_text(encoding="utf-8"))["rows"]


@pytest.mark.parametrize("row", ROWS, ids=[r["text"] for r in ROWS])
def test_every_row_of_the_table(row):
    out, fired = own_name.trim([Segment(row["text"], "casual_neutral")], row["user_name"], row["his"])
    assert (" ".join(s.text for s in out), fired) == (row["out"], row["fired"])


def test_the_table_has_both_sides():
    assert sum(r["fired"] for r in ROWS) >= 8 and sum(not r["fired"] for r in ROWS) >= 8


def test_a_tone_and_the_untouched_segments_are_kept():
    segments = [Segment("Ha.", "casual_laughing"), Segment("Not a chance, Amika.", "casual_playful")]
    out, fired = own_name.trim(segments, "", "Can you lift my car?")
    assert fired and out == [Segment("Ha.", "casual_laughing"), Segment("Not a chance.", "casual_playful")]
    assert out[0] is segments[0]


# Through her brain (persona name "Sam"), streamed at three chunk sizes: the lead's Mac line, and a leading form.
from test_deed_care import _chunked, say  # noqa: E402
from test_brain_protocol import spoken_words, start  # noqa: E402,F401  (start is a fixture)


@pytest.mark.parametrize("size", [1, 5, 400])
@pytest.mark.parametrize("his,reply,said", [
    ("I just painted the fence.", '[casual_playful]"Show-off, Amika."', "Show-off."),
    ("I finished the crossword.", '[casual_happy]"Amika, that is impressive."[casual_smile]"Took you long enough."',
     "That is impressive. Took you long enough."),
])
def test_her_own_name_through_the_brain(start, clients, his, reply, said, size):
    _brain, url, _store = start(_chunked(size)(reply))
    words = " ".join(spoken_words(say(clients(url), his, "t1")))
    assert words.split() == said.split(), (size, words)


@pytest.mark.parametrize("size", [1, 400])
def test_when_the_person_says_their_name_is_amika_it_stays(start, clients, size):
    _brain, url, _store = start(_chunked(size)('[casual_happy]"Nice to meet you, Amika."'))
    words = " ".join(spoken_words(say(clients(url), "My name is Amika, like you.", "t1")))
    assert words.split() == "Nice to meet you, Amika.".split(), (size, words)

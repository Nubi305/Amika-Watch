"""tools/meaning_fill_turn.py: its made-up rows, the sentence end it times, and the gated fill giving way."""
import sys
import threading
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import meaning_fill_turn as mft  # noqa: E402


def test_made_up_rows_are_distinct():
    rows = mft.made_up_rows(2000)
    assert len(rows) == 2000 == len(set(rows))


def test_the_first_sentence_ends_at_a_stop_followed_by_space_or_the_end():
    assert mft.SENTENCE_END.search("Oh no, that sounds awful. ")
    assert mft.SENTENCE_END.search("Really?")
    assert not mft.SENTENCE_END.search("It was 3.5 hours")


class FakeModel:
    def __init__(self):
        self.encoder = lambda batch: time.sleep(0.001)

    def windows(self, text):
        return [[1, 2, 3]]


def test_a_gated_fill_reads_nothing_while_a_turn_is_marked():
    turn = threading.Event()
    turn.set()
    fill = mft.Fill(FakeModel(), ["a", "b"], gated=True, turn=turn)
    fill.start()
    time.sleep(0.2)
    assert fill.windows == 0
    turn.clear()
    deadline = time.time() + 600
    while fill.windows == 0 and time.time() < deadline:
        time.sleep(0.01)
    fill.stop.set()
    fill.join()
    assert fill.windows > 0

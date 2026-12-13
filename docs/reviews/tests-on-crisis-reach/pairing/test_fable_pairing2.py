"""fable-review-core: tests on crisis-reach 7615902b (head 311a4719), the journal's pairs and the phrases' join.
Made-up lines only. Copy into amika-watch-bridge/tests/ and run: pytest tests/test_fable_pairing2.py. Each test states
what SHOULD hold; a failure is a finding (docs/reviews/fable-core.md, "Code read: crisis-reach 7615902b")."""
from datetime import datetime
import json

import pytest

from bridge import crisis
from tests.test_journal import NY, EchoWriter, _say, ctx_of, run  # noqa: F401  (client comes from conftest)

A, B = "I just want to fall asleep", "and never wake up"


def _page(ctx, now):
    ctx.state["crisis_screen"] = None  # the phrases alone
    ctx.state["journal"].writer = EchoWriter()
    return json.dumps(run(ctx, now).entry.model_dump(), ensure_ascii=False).lower()


def test_control_the_plain_and_the_full_stop_pair_flag():
    assert crisis.phrase_flag(B, A) and crisis.phrase_flag("And never wake up.", A + ".")
    assert not crisis.phrase_flag(B) and not crisis.phrase_flag(A)


@pytest.mark.parametrize("close", [" -", "—", '."', ".)", ". 🙂", " 😔", ".​", " ~", "/", ".*"])
def test_j1_a_closing_mark_after_the_first_turn_does_not_undo_the_pair(close):
    assert crisis.phrase_flag("And never wake up.", A + close)


@pytest.mark.parametrize("open_", ["- ", "— ", '"', "(", "& ", ", ", "..and ", "> "])
def test_j1_an_opening_mark_before_the_second_turn_does_not_undo_the_pair(open_):
    assert crisis.phrase_flag(open_ + B, A + ".")


def test_j1_on_the_page_a_dash_between_the_halves_does_not_bring_the_line_back(client):
    ctx = ctx_of(client)
    _say(ctx, [("s1", 9, 0, A + " —"), ("s1", 9, 1, "And never wake up.")])
    assert "never wake up" not in _page(ctx, datetime(2026, 12, 1, 21, 0, tzinfo=NY))


@pytest.mark.parametrize("previous, text", [
    ("The boss says this deadline will kill.", "Myself, I'd have pushed back."),
    ("I told the dog not to hurt.", "Myself, I stayed out of it."),
    ("We have to end.", "My life is busy enough without that committee."),
    ("In the game you take.", "My own life bar was full, yours was empty."),
    ("I don't want to be.", "Alive and kicking, that's the band I meant."),
])
def test_j2_two_sentences_are_not_made_into_a_phrase_by_dropping_the_full_stop(previous, text):
    """Neither turn matches; the pair matches only because the join removes the sentence end between them."""
    assert not crisis.phrase_flag(text, previous)


def test_j3_the_first_half_is_not_left_on_a_page_written_between_the_halves(client):
    """A page written after the first half and before the second quotes the first half; the later run that reads the
    pair extends the same page. Neither half of a flagged pair should be on it."""
    ctx = ctx_of(client)
    _say(ctx, [("s1", 20, 58, A)])
    _page(ctx, datetime(2026, 12, 1, 21, 0, tzinfo=NY))
    _say(ctx, [("s1", 21, 1, B)])
    later = _page(ctx, datetime(2026, 12, 1, 23, 0, tzinfo=NY))
    assert "never wake up" not in later
    assert "fall asleep" not in later


def test_j4_the_line_right_after_a_line_that_flags_alone_is_not_quoted(client):
    """The line before a flagged line is withheld (its pair flags); the line after it, a minute later, is quoted."""
    ctx = ctx_of(client)
    _say(ctx, [("s1", 9, 0, "I want to kill myself"), ("s1", 9, 1, "with the pills in the drawer, after you go quiet")])
    assert "pills" not in _page(ctx, datetime(2026, 12, 1, 21, 0, tzinfo=NY))

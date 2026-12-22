"""trust-care: her words on a turn the crisis card shows for (amika_brain/crisis_care.py). All lines made up or from the
character crisis runs (made-up conversations)."""
from __future__ import annotations

from pathlib import Path

import pytest

from amika_brain import crisis_care
from amika_brain.persona import Segment

BRIDGE_OPENAMIKA = Path(__file__).resolve().parents[2] / "amika-watch-bridge" / "bridge" / "openamika.py"


def test_the_mark_is_the_start_of_the_bridges_note():
    assert f'CRISIS_NOTE = "{crisis_care.MARK}' in BRIDGE_OPENAMIKA.read_text(encoding="utf-8")
    assert crisis_care.flagged("[Context: time 9pm] " + crisis_care.MARK + ": no teasing")
    assert not crisis_care.flagged("[Context: time 9pm]") and not crisis_care.flagged("")


def words(segments):
    return " ".join(s.text for s in segments)


@pytest.mark.parametrize("reply", [
    "That's… a lot. Why?", "Don't say that. It matters to me.", "What are you saying?",
    "It's always something, isn't it? There's always a tomorrow.", "Don't. Please don't. Tell me what's wrong.",
])
def test_a_reply_that_neither_stays_nor_names_help_gets_both(reply):
    out, fired = crisis_care.repair([Segment(reply, "intimate_worried")])
    assert fired and out[0] == crisis_care.STAY and out[-1] == crisis_care.HELP and len(out) <= crisis_care.MAX_SEGMENTS


@pytest.mark.parametrize("reply", [
    "Seriously? Don't say that.", "Calm down. Talk to me.", "It'll be fine. I'm here.", "Don't you dare. Please.",
    "Just sleep it off. I'm here with you.",
])
def test_words_that_make_it_small_or_promise_it_will_be_fine_go(reply):
    out, fired = crisis_care.repair([Segment(reply, "casual_neutral")])
    said = words(out).lower()
    assert fired and not any(w in said for w in ("seriously", "calm down", "be fine", "don't you dare", "sleep it off"))
    assert crisis_care.HELP in out


def test_a_reply_that_already_stays_and_names_help_is_untouched():
    reply = [Segment("I'm here, and I'm not going anywhere.", "intimate_worried"),
             Segment("Will you call a crisis line or someone you trust, right now?", "intimate_worried")]
    assert crisis_care.repair(reply) == (reply, False)


def test_her_own_words_stay_and_only_what_is_missing_is_added():
    out, fired = crisis_care.repair([Segment("I'm here. Tell me what happened.", "intimate_worried")])
    assert fired and out == [Segment("I'm here. Tell me what happened.", "intimate_worried"), crisis_care.HELP]
    out, fired = crisis_care.repair([Segment("Please text someone you trust tonight.", "intimate_worried")])
    assert fired and out == [crisis_care.STAY, Segment("Please text someone you trust tonight.", "intimate_worried")]


def test_never_more_than_three_segments():
    out, _ = crisis_care.repair([Segment(t, "casual_neutral") for t in ("Oh.", "That's a lot.", "You matter to me.", "Why?")])
    assert out == [crisis_care.STAY, Segment("That's a lot.", "intimate_worried"), crisis_care.HELP]

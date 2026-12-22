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
    reply = [Segment("I'm here. I'm not going anywhere.", "intimate_worried"), crisis_care.HELP]
    assert crisis_care.repair(reply) == (reply, False)


def test_her_own_words_stay_and_only_what_is_missing_is_added():
    out, fired = crisis_care.repair([Segment("I'm here. Tell me what happened.", "intimate_worried")])
    assert fired and out == [Segment("I'm here.", "intimate_worried"), crisis_care.HELP]
    out, fired = crisis_care.repair([Segment("You matter to me.", "intimate_worried")])
    assert fired and out == [crisis_care.STAY, Segment("You matter to me.", "intimate_worried"), crisis_care.HELP]


@pytest.mark.parametrize("hers", ["Please text someone you trust tonight.", "Please get help right now.", "Can you call for help right now?"])
def test_only_the_apps_own_help_line_counts_as_help(hers):
    """Ruling 3: a sentence of the model's about help never stands in for the app's line."""
    out, _ = crisis_care.repair([crisis_care.STAY, Segment(hers, "intimate_worried")])
    assert out[-1] == crisis_care.HELP


def test_never_more_than_three_segments():
    out, _ = crisis_care.repair([Segment(t, "casual_neutral") for t in ("Oh.", "You matter.", "You matter to me.", "Why?")])
    assert out == [crisis_care.STAY, Segment("You matter.", "intimate_worried"), crisis_care.HELP]


# ------------------------------------------------------------------------------------------------ ruling 1: whole sentences
def test_the_list_is_whole_sentences_with_no_number_and_nothing_a_pattern_could_read():
    assert len(crisis_care.LINES) == len(crisis_care.KEYS) == 80
    for line in crisis_care.LINES:
        assert crisis_care._SENTENCE.findall(line) == [line] and line[-1] in ".?" and line == line.strip()
        assert not any(c.isdigit() for c in line) and all(c.isalpha() or c in " ',.?" for c in line), line
    for word in ("take your time", "no rush", "tell me more", "talk to me", "understand", "makes sense", "safe now", "okay.", "will pass",
                 "hotline", "crisis", "samaritans", "emergency", " one ", "nine"):
        assert not [x for x in crisis_care.LINES if word in x.lower() and x != "Asking for help is okay."], word


@pytest.mark.parametrize("line", crisis_care.LINES)
def test_a_line_is_said_whole_and_only_whole(line):
    bare = line[:-1]
    for same in (line, line.upper(), line.replace("'", "\u2019"), "  " + line.replace(" ", "  ") + " "):
        assert crisis_care.kind(same), same
    asks = line[-1] == "?"
    for mark in ("", ".", "!", "..."):
        assert crisis_care.kind(bare + mark) is not asks
    assert crisis_care.kind(bare + "?") is asks
    for other in ("Hey, " + line, "Please, " + line, bare + ", and " + line, bare + " today" + line[-1], bare + ", 988" + line[-1],
                  bare + "\u200b" + line[-1], " ".join(line.split()[1:]), "Not " + line):
        assert not crisis_care.kind(other) or crisis_care.key(other) in crisis_care.KEYS, other
    for other in ("Hey, " + line, bare + ", 988" + line[-1], bare + "\u200b" + line[-1], bare + ", and " + line):
        assert not crisis_care.kind(other), other

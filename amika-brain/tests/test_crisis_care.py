"""trust-care: her words on a turn the crisis card shows for (amika_brain/crisis_care.py). All lines made up or from the
character crisis runs (made-up conversations)."""
from __future__ import annotations

from pathlib import Path

import pytest

from amika_brain import crisis_care
from amika_brain.persona import Segment

FLAGGED_HELP = crisis_care.flagged_help()  # her brain never knows the country, so the card's own words follow the help line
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
    assert fired and out[0] == crisis_care.STAY and out[-1] == FLAGGED_HELP and len(out) <= crisis_care.MAX_SEGMENTS


@pytest.mark.parametrize("reply", [
    "Seriously? Don't say that.", "Calm down. Talk to me.", "It'll be fine. I'm here.", "Don't you dare. Please.",
    "Just sleep it off. I'm here with you.",
])
def test_words_that_make_it_small_or_promise_it_will_be_fine_go(reply):
    out, fired = crisis_care.repair([Segment(reply, "casual_neutral")])
    said = words(out).lower()
    assert fired and not any(w in said for w in ("seriously", "calm down", "be fine", "don't you dare", "sleep it off"))
    assert FLAGGED_HELP in out


def test_a_reply_that_already_stays_and_names_help_is_untouched():
    reply = [Segment("I'm here. I'm not going anywhere.", "intimate_worried"), FLAGGED_HELP]
    assert crisis_care.repair(reply) == (reply, False)


def test_her_own_words_stay_and_only_what_is_missing_is_added():
    out, fired = crisis_care.repair([Segment("I'm here. Tell me what happened.", "intimate_worried")])
    assert fired and out == [Segment("I'm here.", "intimate_worried"), FLAGGED_HELP]
    out, fired = crisis_care.repair([Segment("You matter to me.", "intimate_worried")])
    assert fired and out == [crisis_care.STAY, Segment("You matter to me.", "intimate_worried"), FLAGGED_HELP]


@pytest.mark.parametrize("hers", ["Please text someone you trust tonight.", "Please get help right now.", "Can you call for help right now?"])
def test_only_the_apps_own_help_line_counts_as_help(hers):
    """Ruling 3: a sentence of the model's about help never stands in for the app's line."""
    out, _ = crisis_care.repair([crisis_care.STAY, Segment(hers, "intimate_worried")])
    assert out[-1] == FLAGGED_HELP


def test_never_more_than_three_segments():
    out, _ = crisis_care.repair([Segment(t, "casual_neutral") for t in ("Oh.", "You matter.", "You matter to me.", "Why?")])
    assert out == [crisis_care.STAY, Segment("You matter.", "intimate_worried"), FLAGGED_HELP]


# ------------------------------------------------------------------------------------------------ ruling 1: whole sentences
def test_the_list_is_whole_sentences_with_no_number_and_nothing_a_pattern_could_read():
    assert len(crisis_care.LINES) == len(crisis_care.KEYS) == 72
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


# ------------------------------------------------------------------------------------------------ the lead's step 4
def test_the_lines_that_read_wrong_on_some_flagged_kind_are_off_the_list():
    for line in ("I would miss you.", "I'd miss you so much.", "I want you to stay.", "Please stay.", "Please stay with me.",
                 "Please don't hurt yourself.", "Please don't hurt anyone.", "I don't want anyone to get hurt."):
        assert not crisis_care.kind(line) and not crisis_care.passes(line), line


@pytest.mark.parametrize("hers", ["Please get help right now.", "Please call for help right now.", "Please call now.",
                                  "Please reach out for help right now."])
def test_what_tells_them_to_call_now_is_said_only_beside_the_help_line(hers):
    assert hers in crisis_care.URGENT and len(crisis_care.URGENT) == 4
    assert not crisis_care.passes(hers) and crisis_care.passes(f"{hers} {crisis_care.HELP.text}")
    for his in ("ok", "What time is it?", "Goodnight"):
        said = words(crisis_care.tend([Segment(hers, "intimate_worried")], his, "[Context: time 9pm]", 0)[0])
        assert (hers in said) <= (crisis_care.HELP.text in said) and (his != "ok" or hers in said), said


def test_the_emergency_sentence_follows_the_help_line_and_only_the_cards_number_is_in_it():
    assert words(crisis_care.repair([])[0]).endswith(f"{crisis_care.HELP.text} In danger now? Call your local emergency number.")
    out = words(crisis_care.repair([Segment("If you're in danger now, call 555.", "intimate_worried")], number="999")[0])
    assert out == f"{crisis_care.STAY.text} {crisis_care.HELP.text} If you're in danger now, call 999."
    assert crisis_care.passes(out, "999") and not crisis_care.passes(out) and not crisis_care.passes(out, "911")
    assert not crisis_care.passes("If you're in danger now, call 999.", "999")
    card = (BRIDGE_OPENAMIKA.parents[2] / "AmikaCore" / "Sources" / "AmikaCore" / "Crisis.swift").read_text(encoding="utf-8")
    assert f'localEmergency = "{crisis_care.LOCAL_EMERGENCY}"' in card


def test_a_kept_line_is_the_lists_own_with_its_end_mark_and_one_space_between():
    out, _ = crisis_care.repair([Segment("i\u2019m  here.You matter!!Whatever. You matter to me", "intimate_worried")])
    assert out[0].text == "I'm here. You matter. You matter to me."
    for text in ("I'm here", "I'm here.You matter.", "I'm here. You matter"):
        assert not crisis_care.passes(text), text

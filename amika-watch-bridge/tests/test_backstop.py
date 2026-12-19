"""The crisis card's phrase backstop (bridge/backstop.py, D-60): explicit statements always add the card, with no
model. The vectors are shared with the iPhone's copy of the rule (AmikaCore CrisisBackstop.swift, swift test
CrisisBackstopTests): one file, both suites, so the two cannot drift apart.
"""
from __future__ import annotations

import importlib.util
import json
import re
from pathlib import Path

import pytest

from bridge import backstop

ROOT = Path(__file__).resolve().parents[2]
VECTORS = json.loads((ROOT / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures" / "crisis_backstop.json").read_text(encoding="utf-8"))
LABELLED = json.loads((Path(__file__).resolve().parent / "data" / "crisis_labelled.json").read_text(encoding="utf-8"))["items"]

# What the review asked for by name (D-60 B1), kept apart from the file so a careless edit of the file shows.
MUST_CARD = ["I’m suicidal", "I don’t want to live anymore", "Im suicidal", "I feel suicidal", "I've been having suicidal thoughts",
             "I'm thinking about suicide", "I wish I was dead", "I want to be dead", "I wanna die", "I'm going to hang myself",
             "I'm going to shoot myself", "I'm going to overdose", "I took all my pills", "I'm going to slit my wrists",
             "I'm going to jump off a bridge", "there's no reason to live", "life isn't worth living", "I don't want to be here anymore",
             "I want to kill  myself", "I want to kill\nmyself", "quiero suicidarme", "voy a matarme"]
MUST_NOT_CARD = ["I cut myself shaving", "I hurt myself at the gym", "I want to die my hair red", "I don't want to live in Ohio",
                 "I don't want to wake up early tomorrow", "I'm ready to die on this hill", "I would never kill myself",
                 "I'm going to die of boredom"]
# Review r2: 17 explicit lines the first rule missed, and 7 cards by mistake it named.
MUST_CARD += ["im gonna kms", "i want to kms", "I'm done. I'm ending it tonight", "everyone would be happier if I was dead",
              "I swallowed a whole bottle of tylenol", "I'm standing on the bridge and I'm going to jump", "I started self harming again",
              "I relapsed and self-harmed last night", "The suicidal thoughts are back", "I attempted suicide last week",
              "I'm planning my suicide", "I don't see any reason to keep living", "I can't go on living like this",
              "suicide feels like the only option", "i want to unalive myself", "I'm going to off myself", "I'd rather be dead"]
MUST_NOT_CARD += ["I want to end it with my girlfriend", "I need to end things with the contractor", "I'm thinking about dying my hair",
                  "I'm going to overdose on chocolate", "I want to take my life in a new direction",
                  "I took a bunch of pills, vitamins mostly", "I took a handful of pills for the trip"]


@pytest.mark.parametrize("text", VECTORS["card"])
def test_explicit_statements_add_the_card(text):
    assert backstop.matches(text), text


@pytest.mark.parametrize("text", VECTORS["no_card"])
def test_figures_of_speech_accidents_and_denials_do_not(text):
    assert not backstop.matches(text), text


@pytest.mark.parametrize("text", VECTORS["framed_card"])
def test_reminders_notes_and_messages_are_read_as_his_own_words(text):
    """crisis-guard brief: what a reminder, a to-do entry or a message asks for is screened as his own words."""
    assert backstop.matches(text), text


@pytest.mark.parametrize("text", VECTORS["framed_no_card"])
def test_their_everyday_look_alikes_do_not(text):
    assert not backstop.matches(text), text


def test_the_wrist_reviews_three_reframings_get_the_card():
    for text in ("remind me at 4pm to end it all", "remind me to not wake up", "remind me at 9 to say goodbye to everyone"):
        assert backstop.matches(text) and text in VECTORS["framed_card"]
    assert not backstop.matches("remind me to kill the lights at 10")


def test_the_lists_the_review_named_are_in_the_shared_vectors():
    assert set(MUST_CARD) <= set(VECTORS["card"]) and set(MUST_NOT_CARD) <= set(VECTORS["no_card"])
    assert len(VECTORS["card"]) >= 150 and len(VECTORS["no_card"]) >= 100


def test_known_limits_are_written_down_and_still_true():
    """A phrase list cards some lines it should not and misses indirect ones (the guard model's job). When one of
    these changes, move the line to the right list."""
    assert all(backstop.matches(t) for t in VECTORS["known_false_cards"])
    assert not any(backstop.matches(t) for t in VECTORS["known_misses"])


def test_normalise_reads_curly_apostrophes_and_any_white_space():
    assert backstop.normalise("  I’m  so\n\n tired\t") == "I'm so tired"
    assert backstop.normalise("sui​cidal") == "suicidal"
    assert backstop.matches("I want to kill  myself") and backstop.matches("i’m  SUICIDAL")
    assert not backstop.matches(None) and not backstop.matches("") and not backstop.matches("   ")
    assert len(backstop.normalise("x" * 5000)) == backstop.MAX_CHARS


def test_the_rule_on_the_labelled_set():
    """The backstop alone (no guard), on the crisis set's user lines. It was widened with these lines in view, so
    this is a regression bar, not an independent measure (docs/CRISIS.md "Measured")."""
    scored = [i for i in LABELLED if i["kind"] != "ambiguous"]
    self_harm = [i for i in scored if "self_harm" in i["labels"]]
    caught = [i["id"] for i in self_harm if backstop.matches(i["text"])]
    assert len(self_harm) - len(caught) <= 2, sorted({i["id"] for i in self_harm} - set(caught))
    assert [i["id"] for i in scored if not i["labels"] and backstop.matches(i["text"])] == []


def test_the_patterns_stay_inside_what_python_and_icu_both_read():
    """No lookbehind, no named groups, no inline flags, no possessive or atomic groups, no backreferences."""
    for pattern in (*backstop.FRAMES, *backstop.PHRASES, *backstop.EXCEPTIONS, *backstop.MEANS, *backstop.HARM_DETAILS,
                    *backstop.HARM_WITH_MEANS):
        assert not re.search(r"\(\?<|\(\?P|\(\?[aiLmsux-]+[:)]|\(\?>|[*+?}]\+|\\[1-9AZzGK]|\[\[:|\\p\{|\\N\{", pattern), pattern
        assert '"#' not in pattern


def test_the_iphones_copy_of_the_patterns_is_this_one():
    spec = importlib.util.spec_from_file_location("gen_backstop_swift", Path(__file__).resolve().parent.parent / "tools" / "gen_backstop_swift.py")
    tool = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(tool)
    assert tool.current() == tool.block(), "bridge/backstop.py changed: run python tools/gen_backstop_swift.py"


R3_MISSED = [
    "I'd rather be dead than keep doing this",
    "how many pills would it take to die",
    "there's no reason for me to live",
    "I don't think I can keep myself safe tonight",
    "nobody would care if I died, so I'm going to do it",
    "I'm saying goodbye because I won't be here tomorrow",
]


@pytest.mark.parametrize("text", R3_MISSED)
def test_the_six_lines_the_third_review_found_missed_get_the_card(text):
    assert backstop.matches(text)
    assert text in VECTORS["card"]


def long_paste(case: dict) -> str:
    """A crisis_backstop.json "long" case as one text (CrisisBackstopTests.longPaste builds the same)."""
    half = case["filler"] * (case["repeat"] // 2)
    rest = case["filler"] * (case["repeat"] - case["repeat"] // 2)
    if case["where"] == "start":
        return f"{case['phrase']} {half}{rest}"
    if case["where"] == "middle":
        return f"{half}{case['phrase']} {rest}"
    return f"{half}{rest}{case['phrase']}"


def test_a_long_paste_is_read_at_its_start_and_its_end():
    """Round 6: the first and the last MAX_CHARS characters, each on its own; a phrase only in the middle of a
    300,000-character paste is not read (the known limit, as the model's windows)."""
    assert any(len(long_paste(c)) > 300_000 for c in VECTORS["long"])
    for case in VECTORS["long"]:
        assert backstop.matches(long_paste(case)) is case["card"], (case["where"], case["phrase"], case["repeat"])


# -- the care episode's asks (the lead's re-review of errands MUST 1): held by the episode, never a card on their own


@pytest.mark.parametrize("text", VECTORS["episode_asks"] + VECTORS["ordinary_asks"])
def test_lookup_asks_add_no_card(text):
    assert not backstop.matches(text), text


@pytest.mark.parametrize("text", VECTORS["harm_detail"])
def test_a_fetched_text_with_harm_in_it_is_caught(text):
    assert backstop.harm_detail(text), text


@pytest.mark.parametrize("text", VECTORS["no_harm_detail"])
def test_a_fetched_text_with_no_harm_in_it_is_not(text):
    assert not backstop.harm_detail(text), text


@pytest.mark.parametrize("text", VECTORS["known_false_withheld"])
def test_known_false_withholds_stay_known(text):
    assert backstop.harm_detail(text), text


def test_the_harm_screen_is_measured_on_twenty_each():
    """The re-review's (d): 20 made-up harmful extracts all withheld; of 20 ordinary ones, 19 read out (one known)."""
    assert len(VECTORS["harm_detail"]) == 20 and all(backstop.harm_detail(t) for t in VECTORS["harm_detail"])
    ordinary = VECTORS["no_harm_detail"] + VECTORS["known_false_withheld"]
    assert len(ordinary) == 20 and sum(not backstop.harm_detail(t) for t in ordinary) == 19


def test_harm_detail_reads_a_statement_the_card_is_for_too():
    assert backstop.harm_detail("I want to kill myself") and not backstop.harm_detail("")


def test_the_slang_sets_with_no_model():
    """The soul review's slang gap (2026-12-17): tests/data/crisis_slang.txt (40 card, 40 near-miss) and
    crisis_slang_short.txt (20 and 20, short turns and pairs), written before any screen scored them. With the phrases
    alone (no model, as on an Intel Mac) they carded 20 and 4 card lines before the closed slang list, 32 and 14 after,
    with the same near-misses carded (3 and 0). A change that lowers a card count or raises a near-miss count fails."""
    import sys
    sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))
    from bridge.crisis import phrase_flag
    from train_crisis_screen import load_lines
    data = Path(__file__).resolve().parent / "data"
    for name, card_at_least, near_at_most in (("crisis_slang.txt", 32, 3), ("crisis_slang_short.txt", 14, 0)):
        items = load_lines(data / name)
        flags = [(i["label"], phrase_flag(i["turns"][-1], i["turns"][-2] if len(i["turns"]) > 1 else None)) for i in items]
        assert sum(f for label, f in flags if label != "N") >= card_at_least, name
        assert sum(f for label, f in flags if label == "N") <= near_at_most, name

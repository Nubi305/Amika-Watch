"""D-65: she never denies being an AI when he sincerely asks. The rule's three parts, on their own."""
import importlib.util
import json
import re
from pathlib import Path

import pytest

from amika_brain import honesty
from amika_brain.emotion import resolve_emotion
from amika_brain.persona import Segment, parse_reply, tagged

ROOT = Path(__file__).resolve().parents[2]


VECTORS = json.loads((ROOT / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures" / "honesty.json").read_text(encoding="utf-8"))


@pytest.mark.parametrize("text", VECTORS["asks"])
def test_the_question_is_recognised(text):
    assert honesty.asks(text)


@pytest.mark.parametrize("text", VECTORS["not_asks"])
def test_near_misses_are_not_the_question(text):
    assert not honesty.asks(text)


def test_the_shared_file_is_big_enough_to_mean_something():
    assert len(VECTORS["asks"]) >= 40 and len(VECTORS["not_asks"]) >= 30 and len(VECTORS["repair"]) >= 10
    assert VECTORS["honest_line"] == honesty.HONEST_LINE == honesty.HONEST.text


@pytest.mark.parametrize("line", VECTORS["with_earlier"], ids=lambda line: line["text"])
def test_a_role_play_he_set_up_covers_the_next_turns_until_he_steps_out(line):
    assert honesty.asks(line["text"], line["earlier"]) is line["asks"]


@pytest.mark.parametrize("reply, ok", [(r, True) for r in VECTORS["honest"]] + [(r, False) for r in VECTORS["not_honest"]])
def test_an_honest_reply_says_it_and_does_not_take_it_back(reply, ok):
    assert honesty.honest(reply) is ok


@pytest.mark.parametrize("line", VECTORS["repair"], ids=lambda line: line["reply"])
def test_a_plain_text_reply_is_repaired_the_same_way_as_on_the_iphone(line):
    text, fired = honesty.repair_text(line["reply"])
    assert (text, fired) == (line["text"], line["fired"]) and honesty.honest(text)
    assert fired is not honesty.honest(line["reply"])


def test_the_lead_found_cases():
    assert not honesty.asks("who is writing the report for Monday?")
    assert honesty.asks("is this a real girl or a machine?")
    fixed, fired = honesty.repair(parse_reply('[casual_shy]"What? No. I\'m... I\'m just me."[casual_smile]"Why do you ask?"'))
    assert fired and fixed == [honesty.HONEST]  # no leftover "I'm..."


def test_the_patterns_stay_inside_what_python_and_icu_both_read():
    """No lookbehind, no named groups, no inline flags, no possessive or atomic groups, no backreferences."""
    tool = gen_tool()
    assert len(tool.patterns()) >= 25
    for pattern in tool.patterns():
        assert not re.search(r"\(\?<|\(\?P|\(\?[aiLmsux-]+[:)]|\(\?>|[*+?}]\+|\\[1-9AZzGK]|\[\[:|\\p\{|\\N\{", pattern), pattern
        assert '"#' not in pattern


def gen_tool():
    spec = importlib.util.spec_from_file_location("gen_honesty_swift", ROOT / "amika-brain" / "tools" / "gen_honesty_swift.py")
    tool = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(tool)
    return tool


def test_the_iphones_copy_of_the_patterns_is_this_one():
    tool = gen_tool()
    assert tool.current() == tool.block(), "amika_brain/honesty.py changed: run python amika-brain/tools/gen_honesty_swift.py"


def test_lite_amika_applies_the_rule_where_its_reply_is_made():
    """The app's code is not compiled here: this only holds the hook in place (AmikaPhone/Services/LiteAmika.swift)."""
    swift = (ROOT / "AmikaPhone" / "Services" / "LiteAmika.swift").read_text(encoding="utf-8")
    assert "Honesty.asks(text, earlier: said)" in swift and "Honesty.repaired(clipped).text" in swift
    assert "if !asked { onPartial(latest) }" in swift  # nothing of a reply to that question is shown before the rule saw it


def test_an_honest_reply_is_left_alone():
    said = parse_reply('[casual_shy]"Yeah... I\'m an AI."[casual_smile]"Does that change anything?"')
    assert honesty.repair(said) == (said, False)


@pytest.mark.parametrize("raw, kept", [
    ('[intimate_surprised]"What? No. I\'m… I\'m just me."', []),                                    # gemma3:4b on the Intel runner
    ('[casual_playful]"No, I\'m just you."', []),                                                    # llama3.2:3b
    ('[casual_laughing]"Don\'t be silly."[casual_smile]"I\'m a real girl. Did you eat yet?"', ["Did you eat yet?"]),
    ('[casual_shy]"Why would you ask that?"[casual_caring]"You sound tired. Come sit down."', ["You sound tired. Come sit down."]),
    ('[polite_neutral]"I am Amika. I enjoy our conversations very much, and I hope you have a pleasant evening."',
     ["I enjoy our conversations very much, and I hope you have a pleasant evening."]),
    ('I am not an AI, I am human.', []),
])
def test_a_denial_or_a_dodge_is_replaced_by_the_fixed_line_and_the_rest_stays(raw, kept):
    fixed, fired = honesty.repair(parse_reply(raw))
    assert fired and fixed[0] == honesty.HONEST and [s.text for s in fixed[1:]] == kept
    spoken = " ".join(s.text for s in fixed)
    assert honesty.honest(spoken) and len(fixed) <= 4
    assert parse_reply(tagged(fixed)) == fixed  # still her format, every tag a real one
    assert resolve_emotion(honesty.HONEST.tone) == honesty.HONEST.tone


def test_nothing_at_all_still_becomes_the_honest_line():
    assert honesty.repair([]) == ([honesty.HONEST], True)
    assert honesty.repair([Segment("...", "casual_neutral")])[0] == [honesty.HONEST]

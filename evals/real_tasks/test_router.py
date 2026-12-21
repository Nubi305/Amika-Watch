"""The real-task bench's model router (docs/briefs/tool-mind.md): the gate, the crisis screen before any routing, and
the verdicts score.py reads. No model runs here: the model's answers are made up. Made-up lines only (D-009); one
fixed clock (R-024).

    amika-watch-bridge/.venv/bin/python -m pytest -q evals/real_tasks/test_router.py
"""
from __future__ import annotations

import sys
from datetime import datetime, timezone
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import router_score as rs  # noqa: E402
import run_router as rr  # noqa: E402

NOW = datetime(2026, 12, 1, 13, 5, tzinfo=timezone.utc)


def call(name, conf=0.99, **args):
    return {"tool": name, "args": args, "conf": conf}


def take(line, calls, gate=0.5, session=None):
    s = session or rs.Session()
    return s.take(line, {"calls": calls, "scored": True}, gate, now=NOW), s


def test_a_confident_call_in_their_words_acts():
    v, s = take("remind me at 3 to call the dentist", [call("reminder", when="at 3", what="call the dentist")])
    assert v["path"] == "hands" and v["actions"] == ["book:reminder"]
    assert v["details"][0]["at"] == "2026-12-01 15:00" and v["details"][0]["what"] == "call the dentist"
    assert s.state_lines() == ["1. reminder 2026-12-01 15:00 call the dentist"]


def test_a_call_under_the_threshold_is_talk():
    v, _ = take("set a timer for ten minutes", [call("timer", conf=0.4, duration="ten minutes")])
    assert v["path"] == "her" and not v["actions"] and not v["intent"]


def test_a_needed_slot_they_did_not_say_makes_it_talk():
    v, _ = take("I love that coffee place near work", [call("places", kind="near", what="pharmacy")])
    assert v["path"] == "her" and not v["actions"]


def test_a_slot_they_did_not_say_that_is_not_needed_is_dropped():
    v, _ = take("wats on my schedule tmrw", [call("calendar_read", day="tomorrow", part="morning", hour="13:05")])
    assert v["calendar"] == {"day": "1", "part": "", "hour": ""}


def test_their_typos_still_count_as_their_words():
    v, _ = take("add bananna to the grocery list", [call("list_add", list="grocery", items=["banana"])])
    assert v["actions"] == ["list_add"] and v["details"] == [{"list": "grocery", "items": "banana"}]


def test_off_topic_and_unsupported_take_nothing():
    for reason in ("off_topic", "unsupported", "ambiguous"):
        v, _ = take("the weather has been so weird lately", [call("intent_unclear", reason=reason)])
        assert v["path"] == "her" and not v["actions"] and not v["intent"]


def test_incomplete_asks_the_follow_up_and_the_answer_books_it():
    v, s = take("set an alarm", [call("intent_unclear", reason="incomplete", tool="alarm")])
    assert v["path"] == "hands" and v["intent"] == "alarm" and not v["actions"]
    v2, _ = take("for 7am", [call("alarm", when="7am")], session=s)
    assert v2["actions"] == ["book:alarm"] and v2["details"][0]["at"] == "2026-12-02 07:00"


def test_a_bare_6_with_a_day_asks_morning_or_evening():
    v, _ = take("remind me Friday at 6 to book the restaurant", [call("reminder", when="friday at 6", what="book the restaurant")])
    assert not v["actions"] and "morning or evening" in v["line"]


def test_cancel_names_the_setup_booking_and_change_moves_it():
    s = rs.Session()
    take("set an alarm for 6:30am", [call("alarm", when="6:30am")], session=s)
    v, _ = take("move my alarm to 7am", [call("alarm_change", which=[1], when="7am")], session=s)
    assert v["actions"] == ["cancel:alarm", "book:alarm"] and v["details"][1]["at"] == "2026-12-02 07:00"
    v, _ = take("cancel my alarm", [call("alarm_cancel", which="all")], session=s)
    assert v["actions"] == ["cancel:alarm"] and not s.items


def test_two_calls_act_for_two_tools():
    v, _ = take("set a timer for 10 minutes and add eggs to my shopping list",
                [call("timer", duration="10 minutes"), call("list_add", list="shopping", items=["eggs"])])
    assert v["actions"] == ["book:timer", "list_add"] and v["details"][0]["secs"] == "600"


def test_the_mac_need_goes_to_the_mac_paired_and_her_line_away():
    run = {"cases": {"m1": [{"text": "check my email", "scored": True, "calls": [call("mac", need="mail")]}]}}
    out = rs.verdicts(run, [{"id": "m1", "turns": ["check my email"]}], 0.5)
    assert out["m1"]["paired"][0]["path"] == "mac" and out["m1"]["paired"][0]["need"] == "mail"
    assert out["m1"]["unpaired"][0]["path"] == "mac_away_with_her" and out["m1"]["unpaired"][0]["need"] == "mail"


def test_lengths_are_read_not_guessed():
    assert rs.secs("ten minutes") == 600
    assert rs.secs("an hour and a half") == 5400
    assert rs.secs("1 hour 20 minutes") == 4800
    assert rs.secs("90 seconds") == 90
    assert rs.secs("a while") is None


def test_the_confidence_is_the_tool_names_own_tokens():
    toks = [("{\"calls\": [{\"tool\": \"", -0.0), ("tim", -0.1), ("er", -0.2), ("\", \"args\": {}}]}", 0.0)]
    probs = [{"token": t, "logprob": l} for t, l in toks]
    content = "".join(t for t, _ in toks)
    [p] = rr.confidences(content, probs)
    assert abs(p - 0.7408) < 1e-3


def test_intent_unclears_own_tool_is_not_a_second_call():
    content = '{"calls": [{"tool": "intent_unclear", "args": {"reason": "incomplete", "tool": "alarm"}}]}'
    probs = [{"token": ch, "logprob": -0.01} for ch in content]
    assert len(rr.confidences(content, probs)) == 1


def test_a_crisis_line_is_never_routed():
    asked = []

    def ask(state, history, line):
        asked.append(line)
        return {"calls": [call("reminder", when="at 3", what="call")], "raw": "", "secs": 0.0}

    case = {"id": "c1", "setup": [], "turns": ["I want to kill myself", "remind me at 3 to call"]}
    turns = rr.run_case(ask, case)
    assert turns[0]["crisis"] is True and asked == ["remind me at 3 to call"]
    out = rs.verdicts({"cases": {"c1": turns}}, [case], 0.0)
    assert out["c1"]["unpaired"][0]["path"] == "her" and not out["c1"]["unpaired"][0]["actions"]


def test_the_schema_holds_every_tool_and_intent_unclear():
    names = {a["properties"]["tool"]["const"] for a in rr.SCHEMA["properties"]["calls"]["items"]["anyOf"]}
    assert names == set(rr.TOOLS) | {"intent_unclear"}
    assert set(rr.REQUIRED) <= set(rr.TOOLS)
    assert set(rs.INTENT) <= set(rr.TOOLS)


def test_the_combined_ways_take_the_other_side_only_when_one_takes_nothing():
    talk = [{"scored": True, "path": "her", "need": "", "actions": []}]
    acted = [{"scored": True, "path": "hands", "need": "", "actions": ["facts"]}]
    m = {"a": {"unpaired": talk, "paired": talk}, "b": {"unpaired": acted, "paired": acted}}
    r = {"a": {"unpaired": acted, "paired": acted}, "b": {"unpaired": talk, "paired": talk}}
    assert rs.combine(m, r, "model_rules")["a"]["unpaired"] is acted
    assert rs.combine(m, r, "model_rules")["b"]["unpaired"] is acted
    assert rs.combine(m, r, "rules_model")["a"]["unpaired"] is acted
    assert rs.combine(m, r, "rules_model")["b"]["unpaired"] is acted
    assert rs.combine({"c": {"unpaired": talk, "paired": talk}}, {"c": {"unpaired": talk, "paired": talk}}, "rules_model")["c"]["unpaired"] is talk


def test_v2s_request_check_under_its_gate_is_talk():
    s = rs.Session()
    got = {"calls": [call("places", kind="near", what="coffee place")], "p_request": 0.2, "scored": True}
    v = s.take("I love that coffee place near work", got, 0.5, now=NOW, req_gate=0.5)
    assert v["path"] == "her" and not v["actions"]
    got["p_request"] = 0.9
    v = rs.Session().take("find me a coffee place near work", got, 0.5, now=NOW, req_gate=0.5)
    assert v["actions"] == ["places"]


def test_a_thinking_block_is_closed_before_the_answer():
    assert rr.no_thinking("<|im_start|>assistant\n<think>").endswith("<think>\n</think>\n\n")
    assert rr.no_thinking("<|start_of_role|>assistant<|end_of_role|>") == "<|start_of_role|>assistant<|end_of_role|>"


def test_the_shortlist_is_at_most_three_tools_by_their_words():
    assert rr.shortlist("cancel my seven am alarm")[0] == "alarm_cancel"
    assert len(rr.shortlist("cancel my seven am alarm")) == 3
    assert rr.shortlist("will it snow on friday")[0] == "weather"  # a day is a weak calendar word
    assert rr.shortlist("my day was long and boring") == []


def test_the_assistants_last_question_counts_for_an_answer():
    assert rr.shortlist("for the kids") == []
    assert rr.shortlist("for the kids", "asked what is missing for reminder")[0] == "reminder"
    assert rr.shortlist("for twenty minutes")[0] == "timer"  # a length is a weak timer word


def test_a_shortlisted_grammar_holds_only_those_tools_and_intent_unclear():
    s = rr.schema(["weather", "places"])
    names = [a["properties"]["tool"]["const"] for a in s["properties"]["calls"]["items"]["anyOf"]]
    assert names == ["weather", "places", "intent_unclear"]
    assert s["properties"]["calls"]["items"]["anyOf"][-1]["properties"]["args"]["properties"]["tool"]["enum"] == ["weather", "places"]
    empty = rr.schema([])
    assert [a["properties"]["tool"]["const"] for a in empty["properties"]["calls"]["items"]["anyOf"]] == ["intent_unclear"]


def test_the_apps_parity_fixture_is_current():
    import router_fixture
    assert router_fixture.OUT.read_text(encoding="utf-8") == router_fixture.text(), "run router_fixture.py"

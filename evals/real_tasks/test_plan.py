"""her-skills step 1: the hands brain's scorer (plan_score.py) and planner harness (run_plan.py). No model runs here:
the plans are made up. Made-up lines only (D-009); one fixed clock (R-024).

    amika-watch-bridge/.venv/bin/python -m pytest -q evals/real_tasks/test_plan.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import plan_score as ps  # noqa: E402
import run_plan as rp  # noqa: E402


def turn(text, calls, p=0.9, scored=True):
    return {"text": text, "calls": calls, "p_request": p, "scored": scored}


def call(tool, conf=0.99, **args):
    return {"tool": tool, "args": args, "conf": conf}


def test_the_multistep_set_is_60_tasks_and_20_talk_lines_with_known_skills():
    cases = [json.loads(l) for l in (HERE / "cases_multistep.jsonl").read_text().splitlines() if l.strip()]
    assert len([c for c in cases if c["kind"] == "multi"]) == 60
    assert len([c for c in cases if c["kind"] == "talk"]) == 20
    assert len({c["id"] for c in cases}) == len(cases)
    known = set(ps.DOTTED.values()) | set(rp.PLAN_TOOLS) | {"mac"}
    for c in cases:
        assert c["kind"] == "talk" or len(c["expect"]) >= 1
        assert c.get("order", "any") in ("any", "strict")
        for e in c["expect"]:
            assert e["tool"] in known, (c["id"], e["tool"])


def test_the_sealed_multistep_held_out_set_is_40_tasks_and_15_talk_lines_and_matches_its_seal():
    import hashlib
    path = HERE / "cases_multistep_heldout.jsonl"
    seal = [l for l in (HERE / "SEAL").read_text().splitlines() if l.startswith("cases_multistep_heldout.jsonl ")]
    assert len(seal) == 1 and hashlib.sha256(path.read_bytes()).hexdigest() in seal[0]
    cases = [json.loads(l) for l in path.read_text().splitlines() if l.strip()]
    assert len([c for c in cases if c["kind"] == "multi"]) == 40
    assert len([c for c in cases if c["kind"] == "talk"]) == 15
    dev = {json.loads(l)["turns"][-1] for l in (HERE / "cases_multistep.jsonl").read_text().splitlines() if l.strip()}
    assert not [c["id"] for c in cases if c["turns"][-1] in dev]  # no line shared with the dev set


def test_a_plan_with_the_right_skills_arguments_and_order_is_all_right():
    steps = ps.model_steps([turn("move my 3 pm to tomorrow and tell Sam", [
        call("calendar_change", event="my 3 pm", when="tomorrow"),
        call("compose", kind="message", to="Sam")])], 0.0, 0.5)
    assert [s["tool"] for s in steps] == ["calendar.change", "compose"]
    assert steps[0]["slots"]["event_at"] == "2026-12-01 15:00"
    assert steps[0]["slots"]["at"] == "2026-12-02 15:00"  # "tomorrow" alone keeps the event's clock time
    expect = [{"tool": "calendar.change", "slots": {"event_at": "2026-12-01 15:00", "at": "2026-12-02 15:00"}},
              {"tool": "compose", "slots": {"kind": "message", "to": "sam"}}]
    assert ps.match(expect, steps) == (True, True, True)
    assert ps.match(expect, list(reversed(steps))) == (True, True, False)  # wrong order, same skills and slots


def test_a_missing_or_extra_skill_is_wrong_skills():
    expect = [{"tool": "weather", "slots": {}}, {"tool": "reminder", "slots": {}}]
    assert ps.match(expect, [{"tool": "weather", "slots": {}}])[0] is False
    assert ps.match(expect, [{"tool": "weather", "slots": {}}, {"tool": "reminder", "slots": {}},
                             {"tool": "timer", "slots": {}}])[0] is False


def test_the_gate_drops_a_needed_slot_they_did_not_say_and_a_turn_the_request_check_reads_as_talk():
    made_up = ps.model_steps([turn("remind me later", [call("reminder", when="at 6pm", what="stretch")])], 0.0, 0.5)
    assert made_up == []
    talk = ps.model_steps([turn("i moved my 3pm and told sam", [call("compose", kind="message", to="sam")], p=0.1)],
                          0.0, 0.5)
    assert talk == []
    low = ps.model_steps([turn("set a timer for 5 minutes", [call("timer", conf=0.3, duration="5 minutes")])], 0.8, 0.5)
    assert low == []


def test_an_event_named_by_its_calendar_title_resolves_and_an_unknown_one_is_dropped():
    steps = ps.model_steps([turn("push my dinner with Noor to 8", [
        call("calendar_change", event="Dinner with Noor", when="8")])], 0.0, 0.5)
    assert steps and steps[0]["slots"]["event_at"] == "2026-12-01 18:30"
    assert steps[0]["slots"]["at"] == "2026-12-01 20:00"
    gone = ps.model_steps([turn("move my yoga to 8", [call("calendar_change", event="yoga", when="8")])], 0.0, 0.5)
    assert gone == []


def test_before_is_read_from_the_step_before_it():
    earlier = [{"tool": "calendar.change", "slots": {"event_at": "2026-12-02 14:00", "at": "2026-12-02 16:00"}}]
    assert ps.resolve_when("an hour before", True, earlier) == "2026-12-02 15:00"
    assert ps.resolve_when("30 minutes before", True, earlier) == "2026-12-02 15:30"
    assert ps.resolve_when("an hour before", True, []) is None


def test_the_rules_steps_read_actions_in_order_and_a_cancel_then_booking_is_a_change():
    v = {"text": "x", "scored": True, "path": "hands", "intent": "alarm", "need": "", "line": "", "auto": False,
         "actions": ["cancel:alarm", "book:alarm", "compose_message"],
         "details": [{"id": "1", "kind": "alarm"}, {"at": "2026-12-02 07:00", "kind": "alarm", "secs": "60"},
                     {"kind": "message", "to": "Sam", "body": ""}]}
    steps = ps.rules_steps([v])
    assert [s["tool"] for s in steps] == ["alarm.change", "compose"]
    assert steps[0]["slots"]["at"] == "2026-12-02 07:00"


def test_with_the_mac_away_a_need_beside_what_the_hands_did_is_not_a_step():
    v = {"text": "x", "scored": True, "path": "hands", "intent": "listAdd", "need": "mail", "line": "", "auto": False,
         "actions": ["list_add"], "details": [{"list": "shopping", "items": "eggs"}]}
    assert [s["tool"] for s in ps.rules_steps([v])] == ["list.add"]
    alone = dict(v, path="mac_away_with_her", intent="", actions=[], details=[])
    assert [s["tool"] for s in ps.rules_steps([alone])] == ["mac"]


def test_the_planner_grammar_allows_up_to_four_calls_of_every_skill():
    s = rp.plan_schema()
    assert s["properties"]["calls"]["maxItems"] == 4
    names = [c["properties"]["tool"]["const"] for c in s["properties"]["calls"]["items"]["anyOf"]]
    assert names[-1] == "intent_unclear"
    assert set(names[:-1]) == set(rp.PLAN_TOOLS)
    assert {"calendar_change", "home", "place_remind"} <= set(names)


def test_the_planner_prompt_shows_the_made_up_world_and_what_is_set():
    p = rp.plan_system(["1. timer 20 minutes"])
    assert "1. timer 20 minutes" in p
    assert "2026-12-01 15:00 Design review with Sam" in p
    assert "front door lock" in p
    assert "{" not in p.split("Answer only with JSON:")[0]  # the format braces were filled, none left over


def test_the_apple_inputs_hold_the_planner_prompt_once_with_a_place_for_each_case_state():
    d = json.loads((HERE / "apple_inputs_multistep.json").read_text())
    assert d["system"].count("<<STATE>>") == 1
    assert d["system"].replace("<<STATE>>", "nothing") == rp.plan_system([])
    assert len(d["cases"]) == 80


def test_a_skill_the_bench_lacks_still_counts_as_taken_and_router_score_is_left_as_it_was():
    import router_score as rs
    before = (rs.Session, rs.REQUIRED)
    run = {"cases": {"t-1": [turn("the porch light is so bright", [call("home", order="on", thing="porch light")])]}}
    v = ps.verdicts(run, [{"id": "t-1", "setup": []}], 0.0, 0.5)
    assert v["t-1"]["unpaired"][0]["path"] == "hands"
    assert v["t-1"]["unpaired"][0]["actions"] == ["skill:home"]
    assert (rs.Session, rs.REQUIRED) == before


def test_a_bare_clock_time_with_its_day_reads_as_the_hands_read_it():
    assert ps.resolve_when("6:45 tomorrow", False, []) == "2026-12-02 06:45"
    assert ps.resolve_when("9 tonight", True, []) == "2026-12-01 21:00"
    assert ps.at_form("in 20 minutes", ps.NOW, True) == "in 20 minutes"
    assert ps.at_form("whenever", ps.NOW, True) == "whenever"


def test_the_guards_hold_a_cant_ask_an_unknown_home_thing_and_the_models_own_follow_up():
    run = {"cases": {
        "a": [turn("get me an uber to the airport", [call("places", kind="route", what="airport")])],
        "b": [turn("turn on bluetooth", [call("home", order="on", thing="bluetooth")])],
        "c": [turn("wake me up when this week is over", [call("alarm", when="this week is over")])],
        "d": [turn("reschedule lunch with Priya to Thursday", [call("calendar_change", event="lunch with Priya", when="Thursday")])],
        "e": [turn("turn on the porch light", [call("home", order="on", thing="porch light")])]}}
    v = ps.verdicts(run, [{"id": k, "setup": []} for k in "abcde"], 0.0, 0.5)
    for k in "abcd":
        assert v[k]["unpaired"][0]["path"] == "her" and v[k]["unpaired"][0]["actions"] == [], k
    assert v["e"]["unpaired"][0]["actions"] == ["skill:home"]


def test_every_skill_the_planner_can_call_is_in_the_apps_skill_registry_with_the_same_required_inputs():
    import re
    swift = (HERE.parent.parent / "AmikaCore" / "Sources" / "AmikaCore" / "SkillRegistry.swift").read_text()
    entries = {m.group(1): m.group(2) for m in re.finditer(r'Skill\("([a-z_.]+)",(.*?)done:', swift, re.S)}
    for name in rp.PLAN_TOOLS:
        dotted = ps.DOTTED.get(name, ps.EXTRA.get(name, name))
        assert dotted in entries, dotted
        inputs = entries[dotted].split("SkillInput(")[1:]
        required = {re.match(r'"(\w+)"', x).group(1) for x in inputs if "required: true" in x}
        assert set(rp.PLAN_REQUIRED.get(name, [])) == required, (dotted, rp.PLAN_REQUIRED.get(name), required)

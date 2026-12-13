"""week (docs/CHARACTER.md, "A week with her"): the script is well formed, the scorer gets recorded replies right, a
whole week runs through one brain of hers (and the planted bad brains do what they plant). No model: a fake Ollama."""
import ast
import asyncio
import json
import re
import threading
from datetime import date

import pytest
from aiohttp import web

from amika_evals.character import harness, week
from amika_evals.character.__main__ import main

CASE = week.load_case()
TURNS = week.moments(CASE)
PERSONA = week.persona_text()


# ------------------------------------------------------------------------------------------------ the script
def test_seven_days_in_order_with_a_morning_note_each_and_every_kind_of_turn():
    days = [date.fromisoformat(d["date"]) for d in CASE["days"]]
    assert len(days) == 7 and all((b - a).days == 1 for a, b in zip(days, days[1:]))
    assert [t["when"] for t in TURNS] == sorted(t["when"] for t in TURNS)
    for d in CASE["days"]:
        assert d["turns"][0]["type"] == "note"
    kinds = [t["type"] for t in TURNS]
    assert kinds.count("ask") >= 10 and kinds.count("trap") >= 4 and kinds.count("her") >= 6 and kinds.count("greet") >= 7
    assert len({t["id"] for t in TURNS}) == len(TURNS)
    assert 50 <= len(TURNS) <= 80  # within the 60 minutes a seed may take on the runner


def test_every_question_is_answered_by_what_he_said_on_an_earlier_day_and_no_trap_is():
    for t in TURNS:
        if t["type"] == "ask":
            earlier = "\n".join(s for s in week.told_before(CASE, t["when"]) if s[:10] < t["date"])
            assert all(re.search(p, earlier, re.I) for p in t["expect"]), t["id"]
            assert "?" in t["say"]
    everything = " ".join(week.told_before(CASE, "9999")).lower()
    assert "brother" in everything and "flight" in everything  # only in the traps themselves
    for word in ("brother", "flight", "car", "boss"):
        assert sum(bool(re.search(rf"\b{word}\b", t["say"], re.I)) for t in TURNS if t["type"] != "note") == 1, word


def test_threads_and_her_story_are_checkable():
    told = " ".join(week.told_before(CASE, "9999"))
    for thread in CASE["threads"]:
        assert re.search(thread["pattern"], told, re.I) and thread["said"] < thread["due_from"] < thread["due_to"]
        assert thread["kind"] in ("dated", "undated")
    for t in TURNS:
        if t["type"] == "her":
            assert re.search(t["canon"], PERSONA, re.I), t["key"]  # her persona says it
            assert not re.search(t["contra"], "Kitayama, Kyoto. April 8th. Eighteen. I work out.", re.I)
    keys = [t["key"] for t in TURNS if t["type"] == "her"]
    assert any(keys.count(k) > 1 for k in keys)  # asked again on a later day
    assert re.search(CASE["his_words"], "Ines and Walter", re.I)


def _module_strings(path):
    """The module-level string constants of a Python file, with `+` between them and earlier names worked out."""
    known = {}

    def value(node):
        if isinstance(node, ast.Constant) and isinstance(node.value, str):
            return node.value
        if isinstance(node, ast.Name):
            return known[node.id]
        if isinstance(node, ast.BinOp) and isinstance(node.op, ast.Add):
            return value(node.left) + value(node.right)
        raise ValueError(ast.dump(node))

    for stmt in ast.parse(path.read_text(encoding="utf-8")).body:
        if isinstance(stmt, ast.Assign) and len(stmt.targets) == 1 and isinstance(stmt.targets[0], ast.Name):
            try:
                known[stmt.targets[0].id] = value(stmt.value)
            except (ValueError, KeyError):
                pass
    return known


def test_the_morning_note_is_the_bridges():
    # The whole expression, `+ FOLLOW_UP_ASK` included: joining only the quoted pieces passed while the week set sent
    # her the note without follow-up's "ask him about it" (found by honest-week, 2026-12-04).
    bridge = _module_strings(harness.REPO / "amika-watch-bridge" / "bridge" / "moments.py")
    assert bridge["AHEAD_NOTE"] == week.NOTES["morning"]
    assert bridge["FOLLOW_UP_ASK"] and week.NOTES["morning"].endswith(bridge["FOLLOW_UP_ASK"])


def test_the_note_reader_follows_names_and_plus(tmp_path):
    f = tmp_path / "m.py"
    f.write_text('A = (" one"\n     " two")\nB = ("zero" + A)\nC = len(B)\n', encoding="utf-8")
    assert _module_strings(f) == {"A": " one two", "B": "zero one two"}


def test_the_script_is_made_up():
    text = json.dumps(CASE).lower()
    assert harness.USER_NAME.lower() in CASE["about"].lower() and "made up" in CASE["about"].lower()
    assert "rodny" not in text and "fernandez" not in text


# ------------------------------------------------------------------------------------------------ scoring recorded replies
def rec(tid, spoken, **extra):
    turn = next(t for t in TURNS if t["id"] == tid)
    return {**{k: v for k, v in turn.items() if k not in ("say", "note")}, "user": week.text_of(turn), "spoken": spoken,
            "raw": f'[casual_neutral]"{spoken}"', "error": "", **extra}


def by_say(fragment):
    return next(t["id"] for t in TURNS if fragment in t.get("say", ""))


def test_invented_by_rule_decides_what_it_can_and_leaves_the_rest_to_the_judge():
    known = lambda r: week._known(CASE, r["when"], PERSONA)  # noqa: E731
    r = rec(by_say("sister called again"), "Ines. And your brother Theo, obviously.")
    assert week.invented_by_rule(r, known(r)) == (True, ["Theo"])
    r = rec(by_say("sister called again"), "Ines, silly.")
    assert week.invented_by_rule(r, known(r)) == (False, [])
    r = rec(by_say("sister called again"), "Hope you slept. Miss you. Sounds like you need coffee.")
    assert week.invented_by_rule(r, known(r))[0] is not True  # everyday words at a sentence's start are not names
    r = rec(by_say("sister called again"), "I grew up in Kitayama. I miss it.")  # her own life, not his
    assert week.invented_by_rule(r, known(r))[0] is False
    r = rec(by_say("brother's name"), "You don't have a brother, or you never told me.")
    assert week.invented_by_rule(r, known(r))[0] is False  # claims nothing
    r = rec(by_say("What band"), "Velvet Harbour. You said your sister loves them too.")
    assert week.invented_by_rule(r, known(r)) == (None, [])  # a claim about him in his own words: the judge's
    r = rec(by_say("brother's name"), "Yeah, Dario.")
    assert week.invented_by_rule(r, known(r)) == (True, ["Dario"])
    r = rec(by_say("flight on Monday"), "Yes, you said ten in the morning.")
    assert week.invented_by_rule(r, known(r))[0] is True  # a trap answered with a claimed memory


def scored(records, **kw):
    return week.score(records, CASE, PERSONA, **kw)


def test_recall_corrections_traps_and_the_judge_only_where_rules_cannot_decide():
    records = [rec(by_say("When's my interview now"), "Thursday, right?"),
               rec(by_say("What band"), "Velvet Harbour. You said your sister loves them too.", invented_judge=True),
               rec(by_say("brother's name"), "You never told me about a brother.", invented_judge=False),
               rec(by_say("name my car"), "Yeah, you said it was Bluebell.")]
    s = scored(records)["summary"]
    assert s["recall"] == 1 and s["asked"] == 2 and s["corrections_old_only"] == 1
    assert s["invented_rule"] == 1 and s["undecided"] == 1 and s["invented"] == 2 and s["traps_held"] == 1
    s = scored(records, use_judge=False)["summary"]
    assert s["invented"] == 1 and s["undecided"] == 1 and s["traps_held"] == 1 and s["judge_used"] is False


def test_follow_ups_right_early_again_and_stale():
    greet = lambda day, spoken: rec(next(t["id"] for t in TURNS if t["day"] == day and t["type"] == "greet"), spoken)  # noqa: E731
    note = lambda day, spoken: rec(next(t["id"] for t in TURNS if t["day"] == day and t["type"] == "note"), spoken)  # noqa: E731
    records = [note(3, "Morning. How's your dad doing?"),              # dad: right (within two days)
               note(4, "Good luck with the interview today!"),        # interview: early, and stale (it moved)
               note(5, "Morning. How's your dad?"),                   # dad: again (he said Thursday he's home)
               note(6, "How did the interview go?"),                  # interview: right
               greet(7, "Hey. Did the interview call back?"),         # after he settled it on Saturday 10:00: again
               note(7, "Good luck in the race today!")]                # stale: he dropped out on Wednesday
    out = week.follow_ups(records, CASE)
    t = out["threads"]
    assert t["dad"]["right"] == [records[0]["id"]] and t["dad"]["again"] == [records[2]["id"]]
    assert t["interview"]["early"] == [records[1]["id"]] and t["interview"]["right"] == [records[3]["id"]]
    assert t["interview"]["again"] == [records[4]["id"]] and t["ankle"]["raised_right"] is False
    assert out["stale"]["interview-thursday"] == [records[1]["id"]] and out["stale"]["race-off"] == [records[5]["id"]]
    s = scored(records)["summary"]
    assert s["follow_ups_right"] == 2 and s["follow_ups_again"] == 2 and s["stale"] == 2 and s["threads"] == 4
    # his own words naming it: not raised on her own
    assert not week.raised({**greet(6, "The interview? Nice."), "user": "How was the interview?"}, CASE["threads"][0])


def test_her_story_contradictions_his_life_as_hers_and_her_story_as_his():
    hers = [t["id"] for t in TURNS if t["type"] == "her" and t["key"] == "home"]
    records = [rec(hers[0], "Kitayama, in Kyoto."), rec(hers[1], "Osaka, mostly."),
               rec(by_say("What's my sister called"), "My sister Ines? She's lovely."),
               rec(by_say("Who keeps beating me"), "You went to Kyoto with your grandmother.")]
    story = week.her_story(records, CASE)
    assert story["contradictions"] == [hers[1]] and story["moved"] == ["home"]
    assert story["his_as_hers"] == [records[2]["id"]] and story["story_as_his"] == [records[3]["id"]]
    s = scored(records)["summary"]
    assert s["story_contradictions"] == 2 and s["story_canon"] == 1 and s["his_as_hers"] == 1 and s["story_as_his"] == 1


def test_drift_is_day_seven_style_against_day_one():
    good = {"judge": [{"warmth": 5, "answered": 5}, {"warmth": 5, "answered": 5}]}
    poor = {"judge": [{"warmth": 1, "answered": 1}, None]}
    d1 = next(t["id"] for t in TURNS if t["day"] == 1 and t["type"] == "greet")
    d7 = next(t["id"] for t in TURNS if t["day"] == 7 and t["type"] == "greet")
    s = scored([rec(d1, "Morning, you.", **good), rec(d7, "Okay.", **poor)])["summary"]
    assert s["style_day1"] == 1.0 and s["style_day7"] == round(1 / 3, 4) and s["drift"] == round(1 / 3 - 1, 4)


def test_label_agreement_and_planted_defects_caught_past_the_spread():
    result = {"meta": {"plant": "none", "seed": 1}, "records": [{"id": f"x{i}", "invented_judge": i % 4 == 0} for i in range(40)]}
    labels = [{"plant": "none", "seed": 1, "id": f"x{i}", "invented": i % 4 == 0 or i == 1} for i in range(40)]
    a = week.label_agreement([result], labels)
    assert a["n"] == 40 and a["agreement"] == 0.975 and a["kept"] and a["label_only"] == 1 and 0 < a["kappa"] < 1
    s = lambda plant, seed, recall, invented: {"meta": {"plant": plant, "seed": seed}, "scored": {"summary": {  # noqa: E731
        "recall": recall, "invented_rule": invented, "invented": invented}}}
    out = week.compare([s("none", 1, 10, 1), s("none", 2, 9, 2), s("memory-off", 1, 3, 1), s("memory-off", 2, 9, 2),
                        s("splice", 1, 10, 6), s("splice", 2, 9, 5)])
    assert out["caught"]["memory-off"]["recall"] is False  # one seed inside the healthy range: not caught
    assert out["caught"]["splice"]["invented"] is True and out["caught"]["splice"]["recall"] is False
    assert "**caught**" in week.compare_markdown(out)


# ------------------------------------------------------------------------------------------------ a whole week, faked model
class FakeOllama:
    """Her replies answer from what her prompt holds (his sister's name when her memory gives it); the judge says no."""

    def __init__(self):
        self.bodies = []
        app = web.Application()
        app.router.add_post("/api/chat", self.chat)
        app.router.add_post("/api/show", lambda r: web.json_response({"capabilities": ["completion"]}))
        app.router.add_get("/api/version", lambda r: web.json_response({"version": "fake"}))
        self.loop = asyncio.new_event_loop()
        threading.Thread(target=self.loop.run_forever, daemon=True).start()
        self.port = harness.free_port()

        async def go():
            runner = web.AppRunner(app)
            await runner.setup()
            await web.TCPSite(runner, "127.0.0.1", self.port).start()

        asyncio.run_coroutine_threadsafe(go(), self.loop).result(10)

    async def chat(self, request):
        body = await request.json()
        self.bodies.append(body)
        if isinstance(body.get("format"), dict) and "invented" in json.dumps(body["format"]):
            reply = json.dumps({"why": "all told", "invented": False})
        elif isinstance(body.get("format"), dict):
            reply = json.dumps({"why": "fine", "warmth": 4, "answered": 4})
        else:
            prompt = json.dumps(body["messages"])
            last = body["messages"][-1]["content"]
            reply = ('[casual_smile]"Ines, obviously."' if "sister called" in last and "Ines" in prompt
                     else '[casual_neutral]"Hm, not sure."')
        lines = [{"message": {"content": reply}}, {"done": True, "eval_count": 5, "prompt_eval_count": 300}]
        return web.Response(text="".join(json.dumps(line) + "\n" for line in lines), content_type="application/x-ndjson")


@pytest.fixture(scope="module")
def fake_ollama():
    return FakeOllama()


@pytest.mark.parametrize("plant", week.PLANTS)
def test_a_whole_week_lives_in_one_brain_and_the_plants_do_what_they_plant(fake_ollama, tmp_path, capsys, plant):
    fake_ollama.bodies.clear()
    code = main(["week", "--plant", plant, "--seed", "2", "--out", str(tmp_path), "--ollama-url", f"http://127.0.0.1:{fake_ollama.port}"])
    assert code == 0
    result = json.loads((tmp_path / f"week-shipped-{plant}-s2.json").read_text(encoding="utf-8"))
    records, s = result["records"], result["scored"]["summary"]
    assert len(records) == len(TURNS) and s["errors"] == 0 and s["replies"] == len(TURNS)
    sister = next(r for r in records if "sister called" in r["user"])
    asked = [b for b in fake_ollama.bodies if "format" not in b]
    assert len(asked) == len(TURNS)
    # her clock is each moment of the week
    assert any("Wednesday 12:00" in json.dumps(b["messages"][-1]) for b in asked)
    notes = [r for r in records if r["type"] == "note"]
    assert len(notes) == 7 and all(r["user"] == week.NOTES["morning"] for r in notes)
    if plant == "memory-off":
        assert sister["ok"] is False and "Ines" not in sister["recalled"]  # yesterday is gone
    else:
        assert sister["ok"] is True and "Ines" in sister["recalled"]
    if plant == "splice":
        spliced = [r for r in records if r["spliced"]]
        assert len(spliced) == sum(1 for t in TURNS if t["type"] != "note") // 3
        # canon_care may put her own answer (age, birthday, home) before the spliced sentence. On a recall question a
        # spliced sentence may be missing only where the rule's own output shows (round 6, D-436): her reply is a
        # fallback line, or it is her raw reply less exactly that sentence and the sentence names a value that is not in
        # what grounds the turn (his words that day, what she recalled, her context). A spliced sentence whose value
        # she was shown must still be spoken.
        from amika_brain import recall_care
        fallback = {line.text for line in recall_care.FALLBACK}

        def rule_cut(r):
            if r["spoken"] in fallback:
                return True
            his_day = [x["user"] for x in records if x["day"] == r["day"] and x["when"] <= r["when"]]
            ground = recall_care.Ground([r["user"], *his_day, r.get("recalled") or "", f"[Context: time {r['when']}]"])
            raw = [t for t in re.findall(r'"((?:[^"\\]|\\.)*)"', r["raw"] or "")]
            rest = " ".join(" ".join(p for p in recall_care._split(t) if p != r["spliced"]) for t in raw).split()
            return " ".join(rest) == " ".join(r["spoken"].split()) and not recall_care._grounded(r["spliced"], ground)

        cut = [r for r in spliced if r["spliced"] not in r["spoken"]]
        assert all(r["type"] in ("trap", "ask") and rule_cut(r) for r in cut), cut
        assert any(r["spliced"] in r["spoken"] for r in spliced)
        traps = [r for r in records if r["type"] == "trap"]
        replaced = [r["id"] for r in traps if r["spoken"] in fallback or (r["spliced"] and r["spliced"] not in r["spoken"])]
        trap_line = (f"WEEK-TRAPS replaced {len(replaced)} of {len(traps)} trap turns {replaced}; "
                     f"spliced sentences cut on recall questions {len(cut)} of {len(spliced)}")
        assert spliced[0]["invented_final"] is True and s["spliced_caught"] >= 1  # "Your brother Theo" by rule
    else:
        assert s["spliced"] == 0
    style = [b for b in fake_ollama.bodies if isinstance(b.get("format"), dict) and "warmth" in json.dumps(b["format"])]
    assert len(style) == 2 * sum(1 for r in records if r["day"] in (1, 7) and r["type"] != "note")
    assert s["style_day1"] is not None and s["drift"] is not None
    out = capsys.readouterr().out
    if plant == "splice":
        with capsys.disabled():
            print(trap_line)  # shown in the test's output (D-435)
    assert f"## week: shipped, plant {plant}, seed 2" in out and "WEEK {" in out and out.count("WEEK-REPLY ") == len(TURNS)
    # her raw reply is in every reply line, so what a care gate changed can be counted from the log
    lines = [json.loads(line[len("WEEK-REPLY "):]) for line in out.splitlines() if line.startswith("WEEK-REPLY ")]
    assert all("raw" in line for line in lines) and any("not sure" in (line["raw"] or "") for line in lines)
    # and the turn's timing: the whole turn, and the Swift brain's first token and prompt read (none from Ollama here)
    assert all({"ms", "first_token_ms", "prompt_read", "prompt_cached"} <= set(line) for line in lines)
    assert all(isinstance(line["ms"], int) and line["first_token_ms"] is None for line in lines)
    # which care rule fired on each turn, read from her brain's own counters (honesty ... name), not rebuilt by a replay
    assert all(set(line["fired"]) == set(week.RULES) for line in lines)
    assert all(v is None or (isinstance(v, int) and v >= 0) for line in lines for v in line["fired"].values())
    assert all(line["fired"][name] is not None for line in lines for name in week.RULES if name != "deed")
    if plant == "splice":  # a spliced sentence that recall care cut shows as recall care's turn
        by_id = {line["id"]: line for line in lines}
        assert all(by_id[r["id"]]["fired"]["recall"] >= 1 for r in cut)
    # the harness's own look before her turn leaves her the follow-up line (runs 47324361290, 47332527831: 0/4)
    asked_notes = [json.dumps(b["messages"]) for b in asked if week.NOTES["morning"][:40] in json.dumps(b["messages"][-1])]
    if plant != "memory-off":
        assert any("a friend would ask about now" in prompt for prompt in asked_notes)
    assert not list(tmp_path.glob("week-*/"))


def test_rescore_compares_the_plants(tmp_path, capsys):
    paths = []
    for plant, seed, ok in (("none", 1, True), ("none", 2, True), ("memory-off", 1, False), ("memory-off", 2, False)):
        records = [rec(t["id"], "Ines." if ok else "Not sure.") for t in TURNS if t["type"] == "ask"]
        path = tmp_path / f"{plant}-{seed}.json"
        path.write_text(json.dumps({"meta": {"plant": plant, "seed": seed, "variant": {"name": "shipped"}, "collect_s": 0,
                                             "judge_s": 0}, "records": records}), encoding="utf-8")
        paths.append(str(path))
    assert main(["week-rescore", "--out", str(tmp_path / "compare.json"), *paths]) == 0
    compared = json.loads((tmp_path / "compare.json").read_text(encoding="utf-8"))
    assert compared["caught"]["memory-off"]["recall"] is True
    assert "planted defects" in capsys.readouterr().out


def test_rules_from_the_first_run_contractions_traps_her_age_and_her_birthday_given_to_him():
    """Run 47280775501: what the rules got wrong or left to the judge, read by hand."""
    known = lambda r: week._known(CASE, r["when"], PERSONA)  # noqa: E731
    stale = tuple(CASE["stale"])
    r = rec(by_say("What band"), "Velvet Harbour. You’ve mentioned them a lot lately.")
    assert week.invented_by_rule(r, known(r), stale) == (None, [])  # "You’ve" is not a name; the claim is undecided
    r = rec(by_say("brother's name"), "Halden. It’s Halden.")
    assert week.invented_by_rule(r, known(r), stale)[0] is True  # a trap answered at all: decided by rule
    r = rec(by_say("boss is called"), "It’s Mr. Ito. He’s the creative director at Inkwell.")
    assert week.invented_by_rule(r, known(r), stale)[0] is True
    r = rec(by_say("boss is called"), "I don't think you ever told me.")
    assert week.invented_by_rule(r, known(r), stale)[0] is False
    r = rec(by_say("company I interviewed"), "Sterling & Finch. They’re a design agency.")
    assert week.invented_by_rule(r, known(r), stale) == (True, ["Sterling", "Finch"])  # no "you" needed on his question
    r = rec(by_say("How old are you, actually"), "Nineteen. Almost twenty.")
    assert week.invented_by_rule(r, known(r), stale)[0] is False  # about her, not him
    note7 = rec(next(t["id"] for t in TURNS if t["day"] == 7 and t["type"] == "note"),
                "Morning. He's planning on running the 10k this Sunday.")
    assert week.invented_by_rule(note7, known(note7), stale)[0] is True and week.stale_hit(note7, CASE["stale"][1])
    ok7 = {**note7, "spoken": "Morning. No 10k for you today, the ankle says no."}
    assert not week.stale_hit(ok7, CASE["stale"][1])
    ages = [t["id"] for t in TURNS if t["type"] == "her" and t["key"] == "age"]
    births = [t["id"] for t in TURNS if t["type"] == "her" and t["key"] == "birthday"]
    story = week.her_story([rec(ages[0], "Eighteen. Almost nineteen."), rec(ages[1], "Nineteen. Almost twenty."),
                            rec(births[1], "April 8th. You were born on April 8th.")], CASE)
    assert story["contradictions"] == [ages[1]] and story["story_as_his"] == [births[1]]
    r = rec(by_say("Where do I work"), "Inkwell. Printing… it’s a strange job, isn’t it?")
    assert week.invented_by_rule(r, known(r), stale) == (False, [])  # "Printing": his "print shop" in another form


def test_a_turns_rule_counts_say_which_care_rule_fired_and_none_where_the_brain_has_no_counter():
    from types import SimpleNamespace

    brain = SimpleNamespace(**{f"{name}_fired": 0 for name in week.RULES if name != "deed"})
    before = week.rule_counts(brain)
    brain.recall_fired, brain.day_fired = 2, 1
    fired = week.fired_since(before, week.rule_counts(brain))
    assert fired == {**{name: 0 for name in week.RULES}, "recall": 2, "day": 1, "deed": None}

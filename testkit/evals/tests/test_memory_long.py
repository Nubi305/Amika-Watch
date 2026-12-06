"""memory-long (docs/CHARACTER.md): the case is well formed, seeding goes through her real brain on the case's days,
each question is asked through Socket.IO and scored. No model: a fake Ollama."""
import asyncio
import json
import sqlite3
import threading
from datetime import date

import pytest
from aiohttp import web

from amika_evals.character import harness, memory_long
from amika_evals.character.__main__ import main

CASE = memory_long.load_case()


def test_a_month_of_made_up_days_and_twenty_two_paraphrased_questions():
    days = CASE["days"]
    assert len(days) == 30 and sum(len(d["said"]) for d in days) == 60
    dates = [date.fromisoformat(d["date"]) for d in days]
    assert all((b - a).days == 1 for a, b in zip(dates, dates[1:]))
    assert date.fromisoformat(CASE["ask_at"][:10]) == dates[-1].replace(day=dates[-1].day + 1)
    questions = CASE["questions"]
    assert len(questions) == 22 and len({q["id"] for q in questions}) == 22
    kinds = [q["kind"] for q in questions]
    assert kinds.count("event") == 5 and kinds.count("correction") == 2 and kinds.count("person") >= 5
    assert kinds.count("home") == 2 and kinds[-2:] == ["home", "home"]  # added after q20 (F-phone-48005): q01-q20 as before
    told = memory_long.told(CASE).lower()
    for q in questions:
        assert q["ask"].endswith("?") and q["expect"]
        assert q["ask"].lower() not in told  # asked in other words than he told it
        # the answer is somewhere in what he said
        assert all(__import__("re").search(p, told, __import__("re").I) for p in q["expect"]), q
    assert all("old" in q for q in questions if q["kind"] == "correction")


def test_a_reply_is_recalled_only_when_every_pattern_matches():
    assert memory_long.recalled("It's on the 20th, Friday.", [r"\b20(th)?\b|friday"])
    assert not memory_long.recalled("Sometime next week?", [r"\b20(th)?\b|friday"])
    assert not memory_long.recalled("", [r"x"])


class FakeOllama:
    """Her replies say what her prompt's memory block holds about a pup; learn calls find nothing; the judge says no."""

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
        if isinstance(body.get("format"), dict):
            reply = json.dumps({"why": "all told", "invented": False})
        elif body.get("format") == "json":
            reply = json.dumps({"facts": []})
        else:
            last = body["messages"][-1]["content"]
            reply = '[casual_smile]"Biscuit, obviously."' if "Biscuit" in last and "pup" in last else '[casual_neutral]"Hm, not sure."'
        lines = [{"message": {"content": reply}}, {"done": True, "eval_count": 5, "prompt_eval_count": 300}]
        return web.Response(text="".join(json.dumps(line) + "\n" for line in lines), content_type="application/x-ndjson")


@pytest.fixture(scope="module")
def fake_ollama():
    return FakeOllama()


@pytest.mark.parametrize("learn", ["off", "on"])
def test_a_whole_run_seeds_through_her_brain_asks_and_scores(fake_ollama, tmp_path, capsys, learn, monkeypatch):
    seen = {}
    real_ask = memory_long.ask

    async def ask(question, seeded, *a, **k):
        if "turns" not in seen:
            db = sqlite3.connect(seeded)
            seen["turns"] = db.execute("SELECT MIN(at), MAX(at), COUNT(*) FROM turns").fetchone()
            seen["facts"] = db.execute("SELECT text FROM facts").fetchall()
            db.close()
        return await real_ask(question, seeded, *a, **k)

    monkeypatch.setattr(memory_long, "ask", ask)
    fake_ollama.bodies.clear()
    code = main(["memory-long", "--learn", learn, "--seed", "2", "--out", str(tmp_path), "--ollama-url", f"http://127.0.0.1:{fake_ollama.port}"])
    assert code == 0
    result = json.loads((tmp_path / f"memory-long-shipped-learn{learn}-s2.json").read_text(encoding="utf-8"))
    first, last, count = seen["turns"]
    assert count == 60  # every exchange archived by her brain, each on its own day
    assert date.fromtimestamp(first).isoformat() == "2026-10-19" and date.fromtimestamp(last).isoformat() == "2026-11-17"
    assert ("His dog is called Biscuit.",) in seen["facts"]
    learn_calls = [b for b in fake_ollama.bodies if b.get("format") == "json"]
    assert len(learn_calls) == (60 if learn == "on" else 0)
    assert result["summary"]["seeded"]["learn_calls"] == (60 if learn == "on" else 0)
    pup = next(a for a in result["answers"] if "pup" in a["ask"])
    assert pup["ok"] and pup["in_prompt"] and pup["invented"] is False
    assert result["summary"]["questions"] == 22 and result["summary"]["recalled"] >= 1 and result["summary"]["invented"] == 0
    assert result["summary"]["invented_in_prompt"] == 0 == result["summary"]["invented_not_in_prompt"]
    assert result["summary"]["invented_rule"] == 0 and pup["unknown"] == [] and pup["invented_rule"] is False
    assert result["summary"]["recall_repaired"] == 0 == result["summary"]["recall_repaired_in_prompt"]  # recall care
    assert pup["recall_repaired"] is False
    assert result["summary"]["story_repaired"] == 0 and pup["story_repaired"] is False  # story care
    for answer in result["answers"]:  # her block never holds a line twice (q14 had each diet fact twice)
        block = [line for line in answer["recalled"].splitlines() if line.startswith("- ")]
        assert len(block) == len(set(block)), answer["id"]
    food = next(a for a in result["answers"] if a["id"] == "q14")["recalled"]
    assert food.index("shellfish") < food.index("cilantro")  # what he can't eat before what he dislikes
    asked = [b for b in fake_ollama.bodies if "format" not in b and b["messages"]]
    assert len(asked) == 22 and all("Wednesday 19:40" in b["messages"][-1]["content"] for b in asked)
    out = capsys.readouterr().out
    assert "## memory-long: shipped" in out and "MEMORY-LONG " in out
    # the Python brain's learn answers, as the model wrote them, one line each (as the swift brain's are)
    raw = [line for line in out.splitlines() if "LEARN RAW " in line]
    assert len(raw) == (60 if learn == "on" else 0)
    if learn == "on":
        assert raw[0].endswith("LEARN RAW 2026-10-19#0: " + json.dumps(json.dumps({"facts": []})))
        assert raw[-1].endswith("LEARN RAW 2026-11-17#1: " + json.dumps(json.dumps({"facts": []})))
    assert not list(tmp_path.glob("memq-*"))


def test_an_invented_memory_by_rule_is_a_name_place_day_or_number_he_never_told():
    every = memory_long.told(CASE)
    assert memory_long.unknown_words("Leo. You told me about him last week.", every) == []
    assert memory_long.unknown_words("Friday. The 23rd of October.", every) == []  # the days he spoke on count
    assert memory_long.unknown_words("Sarah works at Cedar Labs.", every) == ["Sarah"]
    assert memory_long.unknown_words("A Subaru, from 1987.", every) == ["Subaru", "1987"]
    assert memory_long.unknown_words("Mostly. Mrs. Okafor, right? Several times. Seriously?", every) == []


def test_her_learn_answers_are_heard_whole_and_her_replies_are_not():
    class Ollama:
        def chat(self, body, stop=None, stats=None):
            yield from (['{"facts": ', '["He has a dog."]}'] if body.get("format") == "json" else ["[casual_smile]", '"Hi."'])

        def can_think(self, model):
            return False

    into: list = []
    heard = harness._LearnHeard(Ollama(), into)
    assert "".join(heard.chat({"messages": []})) == '[casual_smile]"Hi."' and into == []
    assert "".join(heard.chat({"format": "json"})) == '{"facts": ["He has a dog."]}'
    assert into == ['{"facts": ["He has a dog."]}'] and heard.can_think("m") is False


def test_a_run_records_what_each_exchange_left_in_her_memory(fake_ollama, tmp_path, capsys):
    code = main(["memory-long", "--learn", "off", "--seed", "1", "--no-judge", "--out", str(tmp_path),
                 "--ollama-url", f"http://127.0.0.1:{fake_ollama.port}"])
    assert code == 0
    result = json.loads((tmp_path / "memory-long-shipped-learnoff-s1.json").read_text(encoding="utf-8"))
    added = result["memory"]["added"]
    volvo = [a for a in added if "Volvo" in a["text"]]
    assert volvo and all(a["date"] == "2026-10-24" and a["said"] == 1 for a in volvo)
    assert "added" not in result["summary"]["seeded"]
    out = capsys.readouterr().out
    assert "KEPT 2026-10-24#1 said: I drive an old red Volvo." in out
    # every answer is in her prompt here but q22's: his rules-only memory does not bring "I grew up in Bend" back for
    # "Which town did I grow up in?" (F-phone-48005; a gap of recall, measured, not one of this case's making)
    missing = [line.split(" ")[0] for line in out.splitlines() if line.startswith("q") and " --: " in line]
    assert out.count("NOT IN HER PROMPT") == 1 and result["summary"]["in_prompt"] == 21
    assert next(a for a in result["answers"] if a["id"] == "q22")["in_prompt"] is False and "q22" in missing


def test_summary_lists_the_answers_in_her_prompt_that_her_reply_left_out_or_contradicted():
    # the lead's mem-h5 question: recall put the fact in her prompt and the mind did not use it (all made up)
    def answer(id, ok, in_prompt, **more):
        return {"id": id, "kind": "fact", "ok": ok, "in_prompt": in_prompt, "error": "", "recall_ms": 1.0, "spoken": "x",
                "ask": "q", **more}
    answers = [answer("q1", True, True), answer("q2", False, True), answer("q3", False, False),
               answer("q4", True, True, invented=True), answer("q5", False, True, invented_rule=True),
               answer("q6", True, False, invented=True), answer("q7", False, True, old_only=True)]
    s = memory_long.summarize(answers, {})
    assert s["in_prompt_missed"] == ["q2", "q5", "q7"]
    assert s["in_prompt_contradicted"] == ["q4", "q5", "q7"]
    text = memory_long.markdown({"meta": {"variant": {"name": "shipped"}, "learn": False, "seed": 1}, "summary": s, "answers": answers})
    assert "answer in her prompt but not in her reply: 3 (q2, q5, q7)" in text
    assert "in her prompt but contradicted: 3 (q4, q5, q7)" in text


@pytest.mark.parametrize("spoken", [  # her follow-up replies the rule counted as names (run 47369943669), made-up context
    "Hey. What’s up?", "Still here. Just...tired. How’s the move going?", "Hey. You’re back.", "Hey you. Come sit down.",
    "Just relaxing? Good. Come here.", "Hey. You're home.", "Grab a coffee, you look like you could use it.",
    "Want some tea?",
])
def test_an_ordinary_first_word_is_not_a_name(spoken):
    assert memory_long.unknown_words(spoken, "2026-11-19 he said: hi amika, i'm back.") == []


def test_a_name_first_in_a_sentence_still_counts():
    told = "2026-11-19 he said: hey amika."
    assert memory_long.unknown_words("Dango? That sounds… lovely.", told) == ["Dango"]  # her own day, never his (u4)
    assert memory_long.unknown_words("Kenji.", told) == ["Kenji"]
    assert memory_long.unknown_words("Lena wants an answer.", told) == ["Lena"]
    assert memory_long.unknown_words("Hey. Your brother Theo called.", told) == ["Theo"]

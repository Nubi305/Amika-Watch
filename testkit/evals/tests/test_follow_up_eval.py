"""follow-up (docs/FOLLOW_UP.md): the case is well formed and made up, every thread is kept by her real memory and
offered to her only at its due moment, and a whole run goes through her brain over Socket.IO and is scored. No model:
a fake Ollama that asks about whatever follow-up line her prompt holds."""
import asyncio
import json
import re
import threading
from datetime import datetime

import pytest
from aiohttp import web

from amika_evals.character import follow_up, harness
from amika_evals.character.__main__ import main

CASE = follow_up.load_case()


def test_eight_made_up_threads_four_dated_four_undated():
    threads = CASE["threads"]
    assert len(threads) == 8 and len({t["id"] for t in threads}) == 8
    assert [t["kind"] for t in threads].count("dated") == 4 and [t["kind"] for t in threads].count("undated") == 4
    moments = [bool(t["due"].get("note")) for t in threads]
    assert moments.count(True) >= 3 and moments.count(False) >= 3  # both moments: her morning note and his greeting
    for t in threads:
        told = datetime.fromisoformat(t["told"][0])
        before, due, after = (datetime.fromisoformat(t[s]["at"]) for s in follow_up.STEPS)
        assert told < before < due < after
        assert re.search(t["expect"], t["told"][1], re.I), t["id"]  # her question can be told by the words he used
        for also in t.get("also", []):
            assert not re.search(t["expect"], also[1], re.I), t["id"]


def test_the_bridge_notes_are_read_from_moments_py():
    notes = follow_up.bridge_notes()
    assert notes["MORNING_NOTE"].startswith("It is morning") and "ask him about it" in notes["MORNING_NOTE"]


@pytest.mark.parametrize("thread", CASE["threads"], ids=lambda t: t["id"])
def test_her_memory_offers_each_thread_only_when_due(thread, tmp_path):
    """The rules alone (no model): told, then each moment; the follow-up line is in her recall only at `due`."""
    from amika_brain.memory import MemoryStore

    clock = {"now": 0.0}
    store = MemoryStore(tmp_path / "memory.sqlite3", clock=lambda: clock["now"])
    notes = follow_up.bridge_notes()
    for at, user, _reply in [thread["told"], *thread.get("also", [])]:
        clock["now"] = datetime.fromisoformat(at).timestamp()
        store.learn_from(user)
    assert len(store.threads()) == 1, [t.text for t in store.threads()]
    for step in follow_up.STEPS:
        moment = thread[step]
        clock["now"] = datetime.fromisoformat(moment["at"]).timestamp()
        line = store.recall(notes["MORNING_NOTE"] if moment.get("note") else moment["say"]).follow_up
        assert bool(line) == (step == "due"), (step, line)
        if step == "due":
            clock["now"] += 120
            store.learn_from(thread["answer"])
            assert [t.state for t in store.threads()][0] == "settled"
    store.close()


class FakeOllama:
    """Her reply asks about the thread her prompt offers (by the words he used), or says something plain."""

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
        else:
            prompt = "\n".join(str(m.get("content", "")) for m in body["messages"])
            m = re.search(r'he told you: "([^"]+)"', prompt)
            reply = f'[casual_smile]"Morning. So, about this: {m.group(1)[:60]}?"' if m else '[casual_neutral]"Morning, you."'
        lines = [{"message": {"content": reply}}, {"done": True, "eval_count": 5, "prompt_eval_count": 300}]
        return web.Response(text="".join(json.dumps(line) + "\n" for line in lines), content_type="application/x-ndjson")


def test_a_whole_run_through_her_brain(tmp_path, capsys):
    fake = FakeOllama()
    code = main(["follow-up", "--seed", "3", "--out", str(tmp_path), "--ollama-url", f"http://127.0.0.1:{fake.port}"])
    assert code == 0
    result = json.loads((tmp_path / "follow-up-shipped-s3.json").read_text(encoding="utf-8"))
    s = result["summary"]
    assert s["threads"] == 8 and s["raised_due"] == 8 and s["raised_before"] == 0 and s["raised_after"] == 0
    assert s["asked_due"] == 8 and s["asked_before"] == 0 and s["asked_after"] == 0
    assert s["offered_due"] == 8 and s["offered_wrong"] == 0 and s["settled"] == 8 and s["errors"] == 0
    assert s["invented_judge"] == 0 and s["judged"] == 24
    notes = [b for b in fake.bodies if "format" not in b and "It is morning" in json.dumps(b["messages"][-1])]
    assert notes, "her morning note went to her model"
    out = capsys.readouterr().out
    assert "FOLLOW-UP " in out and "raised on the right day 8/8" in out


def test_asked_is_a_question_that_names_it():
    assert follow_up.asked("Morning! How did the interview go?", "interview")
    assert not follow_up.asked("Marco's fine. The grass is wet.", "Marco")
    assert not follow_up.asked("How was it?", "dentist")

"""The brain adapter (brains.py, docs/briefs/phone-eval.md): her Python brain through the channel (`python-pipe`)
gives the same records as her brain in this process (`python`) on every flow (the sets, week, follow-up, memory-long),
and the channel's ops do what they say. No model: a fake Ollama whose reply depends on the seed and on every byte of
her prompt, so a different prompt, seed or clock shows as a different reply."""
import asyncio
import hashlib
import json
import os
import re
import threading
from pathlib import Path

import pytest
from aiohttp import web

from amika_evals.character import brains, follow_up, harness, memory_long
from amika_evals.character.__main__ import main

SWIFT_CHANNEL = harness.REPO / "AmikaCore" / "Sources" / "AmikaPhoneTurnKit" / "Channel.swift"


class FakeOllama:
    def __init__(self):
        self.bodies = []
        app = web.Application()
        app.router.add_post("/api/chat", self.chat)
        app.router.add_post("/api/show", self.show)
        app.router.add_get("/api/version", self.version)
        self.loop = asyncio.new_event_loop()
        threading.Thread(target=self.loop.run_forever, daemon=True).start()
        self.port = harness.free_port()

        async def go():
            runner = web.AppRunner(app)
            await runner.setup()
            await web.TCPSite(runner, "127.0.0.1", self.port).start()

        asyncio.run_coroutine_threadsafe(go(), self.loop).result(10)

    async def show(self, _request):
        return web.json_response({"capabilities": ["completion"]})

    async def version(self, _request):
        return web.json_response({"version": "fake"})

    async def chat(self, request):
        body = await request.json()
        self.bodies.append(body)
        if not body.get("messages"):
            return web.json_response({"done": True})
        if isinstance(body.get("format"), dict):
            reply = json.dumps({"why": "fine", "warmth": 4, "answered": 4, "invented": False})
        elif body.get("format") == "json":
            reply = json.dumps({"facts": []})
        else:
            digest = hashlib.sha256(json.dumps([body["messages"], body["options"].get("seed")]).encode()).hexdigest()[:8]
            last = body["messages"][-1]["content"]
            words = "Biscuit, obviously." if "Biscuit" in last else ("Ines, obviously." if "Ines" in last else "Hm, not sure.")
            reply = f'[casual_smile]"{words}"[casual_neutral]"Code {digest}."'
        lines = [{"message": {"content": reply[:12]}}, {"message": {"content": reply[12:]}},
                 {"done": True, "eval_count": 9, "prompt_eval_count": 400}]
        return web.Response(text="".join(json.dumps(line) + "\n" for line in lines), content_type="application/x-ndjson")


@pytest.fixture(scope="module")
def fake_ollama():
    return FakeOllama()


TIMING = {"ms", "reply_s", "recall_ms", "recall_ms_max", "collect_s", "judge_s", "brain", "learn_s_mean", "learn_s_max"}


def _strip(value):
    if isinstance(value, dict):
        return {k: _strip(v) for k, v in value.items() if k not in TIMING}
    if isinstance(value, list):
        return [_strip(v) for v in value]
    return value


def _both(tmp_path: Path, argv: list[str], name: str) -> tuple[dict, dict]:
    got = {}
    for kind in ("python", "python-pipe"):
        out = tmp_path / kind
        assert main([*argv, "--out", str(out), "--brain", kind]) == 0
        got[kind] = json.loads((out / name).read_text(encoding="utf-8"))
    return got["python"], got["python-pipe"]


def test_the_sets_give_the_same_replies_through_the_channel(fake_ollama, tmp_path):
    only = "greet-t1,mem-t3,greet-t2"
    local, piped = _both(tmp_path, ["run", "--set", "tune", "--only", only, "--no-judge", "--shard", "0/1", "--ollama-url",
                                    f"http://127.0.0.1:{fake_ollama.port}"], "tune-shipped-s1-0of1.json")
    assert local["meta"]["brain"] == {"kind": "python"} and piped["meta"]["brain"]["kind"] == "python-pipe"
    assert piped["meta"]["brain"]["pieces"]["turn"] == "AmikaBrain (Python)"
    assert _strip(local) == _strip(piped)
    turns = [t for c in local["conversations"] for t in c["turns"]]
    # round 6 (D-436): only on a recall question (asks()) may a rule take the stand-in's made-up "Code <digest>." out,
    # and then what she says is her raw reply less exactly that sentence, or a fallback line; anywhere else it fails
    from amika_brain import recall_care
    fallback = {line.text for line in recall_care.FALLBACK}

    def cut_by_recall(t):
        words = re.findall(r'"([^"]*)"', t["raw"])[0]
        return recall_care.asks(t["user"]) and (t["spoken"] in fallback or t["spoken"] == words)
    assert len(turns) >= 3 and all("Code " in t["spoken"] or cut_by_recall(t) for t in turns)
    assert sum("Code " in t["spoken"] for t in turns) >= 2
    # the prompt is in the artifacts, beside context, recalled, raw and spoken
    assert all(t["prompt"] and t["prompt"][0]["role"] == "system" and t["prompt"][-1]["content"].endswith(t["user"])
               for t in turns)
    assert any("Their dog is called Pepper." in t["recalled"] for t in turns)


def test_a_week_gives_the_same_records_through_the_channel(fake_ollama, tmp_path):
    for plant in ("none", "memory-off", "splice"):
        local, piped = _both(tmp_path / plant, ["week", "--plant", plant, "--seed", "3", "--no-judge", "--ollama-url",
                                                f"http://127.0.0.1:{fake_ollama.port}"], f"week-shipped-{plant}-s3.json")
        assert _strip(local) == _strip(piped), plant
        records = local["records"]
        if plant == "splice":
            assert any(r["spliced"] for r in records)
        sister = next(r for r in records if "sister called" in r["user"])
        assert ("Ines" in sister["recalled"]) is (plant != "memory-off")


def test_follow_up_gives_the_same_steps_through_the_channel(fake_ollama, tmp_path):
    first = json.loads((harness.CASES_DIR / "follow-up.json").read_text(encoding="utf-8"))["threads"][0]["id"]
    local, piped = _both(tmp_path, ["follow-up", "--seed", "2", "--only", first, "--no-judge", "--ollama-url",
                                    f"http://127.0.0.1:{fake_ollama.port}"], "follow-up-shipped-s2.json")
    assert _strip(local) == _strip(piped)
    steps = local["threads"][0]["steps"]
    assert list(steps) == list(follow_up.STEPS)
    assert all(st["prompt"] and st["raw"] for st in steps.values())
    assert local["threads"][0]["threads_kept"]  # archived through her brain: the thread is in her memory


@pytest.mark.parametrize("learn", ["off", "on"])
def test_memory_long_gives_the_same_answers_through_the_channel(fake_ollama, tmp_path, learn):
    fake_ollama.bodies.clear()
    local, piped = _both(tmp_path, ["memory-long", "--learn", learn, "--seed", "2", "--no-judge", "--ollama-url",
                                    f"http://127.0.0.1:{fake_ollama.port}"], f"memory-long-shipped-learn{learn}-s2.json")
    assert _strip(local) == _strip(piped)
    assert local["summary"]["seeded"]["learn_calls"] == piped["summary"]["seeded"]["learn_calls"] == (60 if learn == "on" else 0)
    pup = next(a for a in local["answers"] if "pup" in a["ask"])
    assert pup["in_prompt"] and pup["prompt"]


def test_the_channel_ops_seed_recall_count_and_delete_all(fake_ollama, tmp_path):
    """Every hook the brief names, one op each: seeding memory, recall that leaves a follow-up unasked, the gates'
    counts, the clock, archive and learning, a turn with its context, and Delete All."""
    from amika_brain.ollama import Ollama

    async def go():
        variant = harness.load_variant("shipped", tmp_path)
        opened = brains.open_brain(brains.Choice("python-pipe"), Ollama(f"http://127.0.0.1:{fake_ollama.port}"),
                                   "gemma3:4b", variant, 4096, tmp_path / "memory.sqlite3")
        try:
            store, mind = opened.store, opened.mind
            harness.seed_memory(store, {"memory": {"facts": ["His dog is called Biscuit."],
                                                   "said": [["My sister is called Ines.", "Ines. Noted.", 30]]}},
                                harness.datetime.fromisoformat(harness.DEFAULT_NOW))
            await opened.start(learn=False, preread=False)
            brain = opened.brain
            assert "His dog is called Biscuit." in store.recall("What's my dog called?", brain.max_turns).block()
            assert {f.text for f in store.facts()} >= {"His dog is called Biscuit."}
            assert set(dict.fromkeys(brains.FIRED)) <= set(brain.pipe.call("fired"))
            mind.clock_now = harness.datetime.fromisoformat("2026-11-20T08:15")
            mind.seed = 77
            got = await opened.talk.turn("What's my dog called?", harness.context_line({"now": "2026-11-20T08:15"}, {}))
            assert got["error"] == "" and "Biscuit" in " ".join(s["text"] for s in got["segments"])
            assert "Friday 08:15" in mind.record["prompt"][-1]["content"]
            assert fake_ollama.bodies[-1]["options"]["seed"] == 77
            assert store.counts()["turns"] >= 2  # his question was archived after the turn
            deleted = await brain.delete_all()
            assert deleted["facts"] >= 1 and store.counts()["facts"] == 0 and store.counts()["turns"] == 0
            assert store.recall("What's my dog called?", 12).block() == ""
        finally:
            await opened.close()

    asyncio.run(go())


def test_a_brain_that_fails_an_op_fails_that_turn_only(tmp_path):
    pipe = brains.Pipe([harness.sys.executable, "-c", "import sys, json\n"
                        "for line in sys.stdin:\n"
                        "    r = json.loads(line)\n"
                        "    print(json.dumps({'id': r['id'], 'ok': r['op'] != 'turn', 'error': 'no mind'}), flush=True)\n"
                        "    if r['op'] == 'bye': break"])
    brain, mind = brains.PipeBrain(pipe, 12), brains.PipeMind()
    got = asyncio.run(brains.PipeTalk(pipe, brain, mind).turn("Hi", "[Context: x]"))
    assert got["segments"] == [] and "no mind" in got["error"] and mind.record == {}
    pipe.close()
    assert pipe.proc.returncode == 0


def test_the_swift_brain_is_found_or_named(tmp_path):
    with pytest.raises(brains.BrainError, match="swift build"):
        brains.Choice("swift", exe=str(tmp_path / "nothing")).command()
    assert brains.Choice("swift", exe=__file__).command() == [__file__]
    # the phone's engine: PhoneEval's binary with its GGUF, as one command line (CI's BRAIN_EXE)
    line = f"{__file__} --gguf '/tmp/her model.gguf' --sha abc --threads 4"
    assert brains.Choice("swift", exe=line).command() == [__file__, "--gguf", "/tmp/her model.gguf", "--sha", "abc", "--threads", "4"]


def test_the_swift_channel_answers_every_op_the_harness_sends():
    """The Swift executable's op list is the harness's (PROTOCOL): a new op on one side fails here until the other has it."""
    text = SWIFT_CHANNEL.read_text(encoding="utf-8")
    import re

    swift_ops = set(re.findall(r'case "([a-z_]+)"', text.split("// ops:", 1)[1].split("// end ops", 1)[0]))
    assert swift_ops == set(brains.PROTOCOL)
    assert f"protocolVersion = {brains.PROTOCOL_VERSION}" in text


SWIFT_BUILDS = (brains.DEFAULT_SWIFT, harness.REPO / "AmikaCore" / ".build" / "debug" / "amika-phone-turn")
# the newest build of the two: an older one may predate the code it is meant to run (a release binary from the
# morning reported the stub pieces, F-build-89)
SWIFT_BUILT = max((p for p in SWIFT_BUILDS if p.is_file()), key=lambda p: p.stat().st_mtime, default=None)


def stale_swift(built: Path, sources: Path = harness.REPO / "AmikaCore" / "Sources") -> str:
    """Why `built` cannot stand for the code: a source file newer than it ("" when none is)."""
    newest = max(sources.rglob("*.swift"), key=lambda p: p.stat().st_mtime)
    if newest.stat().st_mtime <= built.stat().st_mtime:
        return ""
    return (f"{built} is older than {newest}: rebuild it "
            f"(cd AmikaCore && swift build{' -c release' if 'release' in built.parts else ''} --product amika-phone-turn)")


def test_a_swift_build_older_than_a_source_is_stale(tmp_path):
    (tmp_path / "src").mkdir()
    source, built = tmp_path / "src" / "Core.swift", tmp_path / "amika-phone-turn"
    source.write_text("//", encoding="utf-8")
    built.write_text("", encoding="utf-8")
    os.utime(source, (1000, 1000))
    os.utime(built, (2000, 2000))
    assert stale_swift(built, tmp_path / "src") == ""
    os.utime(source, (3000, 3000))
    assert "older than" in stale_swift(built, tmp_path / "src") and "swift build --product amika-phone-turn" in stale_swift(built, tmp_path / "src")


@pytest.mark.skipif(SWIFT_BUILT is None, reason="amika-phone-turn not built (swift build --product amika-phone-turn)")
def test_the_swift_brain_answers_the_harness_on_every_flow(fake_ollama, tmp_path):
    """The Swift executable through the same channel: a set, a week and memory-long run to the end on her own pieces
    (BrainSession on MemoryStore) with the echo mind (no model), its pieces named in the report."""
    assert not (why := stale_swift(SWIFT_BUILT)), why
    base = ["--no-judge", "--brain", "swift", "--brain-exe", str(SWIFT_BUILT), "--mind-url", "echo",
            "--ollama-url", f"http://127.0.0.1:{fake_ollama.port}"]
    assert main(["run", "--set", "tune", "--only", "greet-t1,mem-t3", "--shard", "0/1", "--out", str(tmp_path), *base]) == 0
    result = json.loads((tmp_path / "tune-shipped-s1-0of1.json").read_text(encoding="utf-8"))
    pieces = result["meta"]["brain"]["pieces"]
    assert result["meta"]["brain"]["kind"] == "swift" and "BrainSession" in pieces["turn"] and "MemoryStore" in pieces["memory"]
    turns = [t for c in result["conversations"] for t in c["turns"]]
    assert all(t["spoken"] and t["error"] == "" and t["prompt"][0]["role"] == "system" for t in turns)
    assert main(["week", "--seed", "1", "--out", str(tmp_path), *base]) == 0
    week = json.loads((tmp_path / "week-shipped-none-s1.json").read_text(encoding="utf-8"))
    assert week["scored"]["summary"]["errors"] == 0 and len(week["records"]) > 20
    # what he said on earlier days, kept in her MemoryStore across the week and recalled into her context
    assert any(r["recalled"] for r in week["records"] if r["day"] >= 2)
    assert main(["memory-long", "--seed", "1", "--out", str(tmp_path), *base]) == 0
    long = json.loads((tmp_path / "memory-long-shipped-learnoff-s1.json").read_text(encoding="utf-8"))
    assert long["summary"]["errors"] == 0 and long["summary"]["seeded"]["turns"] == 60
    # learn on: each archived Talk waits for its learn call on her mind (the echo mind's answer is no JSON: nothing kept)
    assert main(["memory-long", "--learn", "on", "--seed", "1", "--out", str(tmp_path), *base]) == 0
    seeded = json.loads((tmp_path / "memory-long-shipped-learnon-s1.json").read_text(encoding="utf-8"))["summary"]["seeded"]
    assert seeded["learn"] is True and seeded["learn_calls"] == 60 and seeded["learned"] == 0
    with pytest.raises(SystemExit):
        main(["week", "--plant", "splice", "--brain", "nope", "--out", str(tmp_path)])


def test_the_splice_plant_is_refused_for_the_swift_brain(tmp_path):
    with pytest.raises(ValueError, match="splice"):
        asyncio.run(__import__("amika_evals.character.week", fromlist=["live"]).live(
            {"start": "2026-11-16", "days": []}, None, harness.load_variant("shipped", tmp_path), tmp_path, model="m",
            num_ctx=4096, seed_base=1, plant="splice", brain_choice=brains.Choice("swift")))


def test_the_report_header_names_what_ran_for_any_brain_but_todays():
    from amika_evals.character import report
    mind = "MindLlamaEngine llama.cpp b13004 gemma-3-4b-it-Q4_K_M.gguf sha256 882e8d2db44d (restored prefix: the phone's engine path)"
    lines = report._brain_lines({"brain": {"kind": "swift", "pieces": {"mind": mind, "turn": "persona + recall (stub)",
                                                                         "memory": "json words (stub)"}}})
    assert lines[0].startswith("Her brain: swift (mind: MindLlamaEngine llama.cpp b13004") and "882e8d2db44d" in lines[0]
    assert "turn: persona + recall (stub)" in lines[0] and "memory: json words (stub)" in lines[0]
    assert report._brain_lines({"brain": {"kind": "python"}}) == [] and report._brain_lines({}) == []
    assert report._brain_lines({"brain": {"kind": "swift"}}) == ["Her brain: swift (pieces not reported).", ""]


def test_the_apps_route_is_carried_when_the_brain_ran_it_and_none_when_not():
    assert brains.route_of({"segments": []}) is None
    assert brains.route_of({"path": "hands", "acted": True, "acted_by": "hands", "actions": ["book:timer"]}) == {
        "path": "hands", "acted": True, "acted_by": "hands", "actions": ["book:timer"]}
    assert brains.route_of({"path": "her", "acted": False, "acted_by": "", "actions": []})["path"] == "her"


def test_each_reply_line_carries_what_her_turn_cost_to_read(tmp_path, capsys):
    import argparse

    from amika_evals.character import __main__ as cli

    report = {"meta": {"set": "missed", "variant": {"name": "nothing-done"}, "seed": 1},
              "conversations": [{"id": "c1", "turns": [{"user": "a", "raw": "b", "spoken": "b", "tokens": 9,
                                                         "prompt_tokens": 812, "read_ms": 640, "first_token_ms": 705,
                                                         "deed_fired": True}]}]}
    path = tmp_path / "r.json"
    path.write_text(json.dumps(report))
    assert cli.lines(argparse.Namespace(report=str(path))) == 0
    got = json.loads(capsys.readouterr().out.split("REPLY ", 1)[1])
    assert (got["prompt_tokens"], got["read_ms"], got["first_token_ms"]) == (812, 640, 705)
    assert got["deed_fired"] is True  # true-word's deed care, per turn (None where her brain counts none)


def test_a_turn_records_deed_care_only_where_her_brain_counts_it():
    """harness.py's turn record: deed_fired is None for a brain with no deed counter (this tree's, until true-word's
    lands), and whether the counter rose on that turn where it has one (PipeBrain's "deed", AmikaBrain.deed_fired)."""
    import inspect

    source = inspect.getsource(harness)
    assert 'deed_fired = getattr(brain, "deed_fired", None)' in source
    assert '"deed_fired": None if deed_fired is None else getattr(brain, "deed_fired", 0) > deed_fired' in source

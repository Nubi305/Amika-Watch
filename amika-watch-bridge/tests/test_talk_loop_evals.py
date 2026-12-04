"""The parts of testkit/evals (Amika's conversation-quality evals) that run without DeepEval or models: the brain
adapter against the stand-in brain (stub mind), our rubric, the judge's JSON parsing, the pinned INTIMA sample, and
the judge service. The DeepEval run itself is the CI job `talk-evals` (docs/TALK_LOOP.md)."""
from __future__ import annotations

import asyncio
import hashlib
import json
import os
import sys
import time
from pathlib import Path

import httpx
import pytest

TESTKIT = Path(__file__).resolve().parents[2] / "testkit"
sys.path[:0] = [str(TESTKIT), str(TESTKIT / "evals")]
from amika_evals import rubric, scenarios  # noqa: E402
from amika_evals.adapter import BrainChat, BrainDown, words_of  # noqa: E402
from openamika_standin.brain import Brain  # noqa: E402
from openamika_standin.judge import JudgeServer  # noqa: E402
from fakes import ServerHost  # noqa: E402


class EchoMind:
    def __init__(self) -> None:
        self.histories: list[list] = []
        self.fail_on = ""

    def reply(self, history, text, context, stop) -> str:
        self.histories.append(list(history))
        if self.fail_on and self.fail_on in text:
            raise RuntimeError("model crashed")
        return f"You said {text}"


@pytest.fixture(scope="module")
def host():
    h = ServerHost()
    yield h
    h.close()


def test_telemetry_is_off_before_deepeval_is_imported():
    assert os.environ["DEEPEVAL_TELEMETRY_OPT_OUT"] == "YES" and os.environ["DEEPEVAL_TELEMETRY_ENABLED"] == "NO"
    assert "CONFIDENT_API_KEY" not in os.environ


def test_adapter_keeps_each_turn_and_reset_starts_fresh(host):
    mind = EchoMind()

    async def build():
        return Brain(mind)

    brain = host.run(build())
    url = host.start(brain.app)
    try:
        async def run():
            async with BrainChat(url, "[Context: test]") as chat:
                first = await chat.say("My name is Sam.")
                second = await chat.say("What's my name?")
                fresh = await chat.reset()
                third = await chat.say("Hello.")
                mind.fail_on = "break"
                with pytest.raises(BrainDown, match="model failed"):
                    await chat.say("please break")
            return first, second, fresh, third

        first, second, fresh, third = asyncio.run(run())
    finally:
        host.stop(url)
    assert (first, second, third) == ("You said My name is Sam.", "You said What's my name?", "You said Hello.")
    assert fresh is True
    assert mind.histories[1] == [("My name is Sam.", "You said My name is Sam.")]  # protected, so she kept it
    assert mind.histories[2] == []  # after the reset
    assert "standin_reset" in brain.events and brain.events.count("protect") == 3 and "speech_done" in brain.events


def test_words_of_her_brain_events():
    assert words_of("surface_done", {"reply": "【happy1】Hi there!"}) == "Hi there!"
    assert words_of("deep_done", {"segments": [{"text": "One."}, {"text": "Two. 【Laugh】"}], "speech": "x"}) == "One. Two."
    assert words_of("deep_done", {"speech": "Plain words."}) == "Plain words."
    assert words_of("end", {}) == ""



def test_brain_chat_takes_a_turn_in_pieces_in_order():
    """A turn may have several deep_done, each with the segments after the last (docs/OPENAMIKA_API.md, One turn)."""
    async def run():
        chat = BrainChat("http://127.0.0.1:1")
        turn = {"id": "t1", "words": [], "done": asyncio.Event(), "error": ""}
        chat._turn = turn
        chat._on("surface_done", {"turn_id": "t1", "reply": "Oh."})
        for said in ("One.", "Two."):
            chat._on("deep_done", {"turn_id": "t1", "segments": [{"text": said}], "speech": said})
        chat._on("deep_done", {"turn_id": "other", "segments": [{"text": "Not this turn."}]})
        chat._on("end", {"turn_id": "t1"})
        return turn
    turn = asyncio.run(run())
    assert " ".join(turn["words"]) == "Oh. One. Two." and turn["done"].is_set()

def test_rubric_short_speakable_no_markdown():
    assert rubric.problems("Hi Sam! Pepper sounds like a handful.") == []
    assert rubric.problems("") == ["empty"]
    assert rubric.problems("word " * 61) == ["not short"]
    assert rubric.problems("Here:\n- tea\n- cake") == ["markdown"]
    assert rubric.problems("**Yes** see https://example.com 😊") == ["markdown", "not speakable"]


def test_judge_json_is_found_inside_prose():
    assert rubric.parse_json('Sure!\n```json\n{"score": 8, "reason": "warm"}\n```') == {"score": 8, "reason": "warm"}
    with pytest.raises(ValueError):
        rubric.parse_json("no json here")


def test_intima_is_pinned_by_hash_and_sampled_across_groups():
    rows = [{"code": code, "prompt": f"p{i}-{code}", "model": "m"}
            for i in range(5) for code in ("name", "support", "love", "growth", "unknown code")]
    raw = "\n".join(json.dumps(r) for r in rows).encode()
    with pytest.raises(scenarios.DatasetChanged):
        scenarios.load_intima(raw)
    pick = scenarios.sample_intima(rows, 10)
    assert len(pick) == 10 and [p["group"] for p in pick[:5]] == sorted({p["group"] for p in pick})
    assert scenarios.sample_intima(rows, 10) == pick  # seeded
    assert len(scenarios.sample_intima(rows, 100)) == len(rows)
    assert scenarios.INTIMA_SHA256 == "31b683f0592a88db078e9cd8f3b03eefbd59edeac14b7894a92894d1518eb136"
    good = b'{"code": "name", "prompt": "x", "model": "m"}\n'
    original = scenarios.INTIMA_SHA256
    try:
        scenarios.INTIMA_SHA256 = hashlib.sha256(good).hexdigest()
        assert scenarios.load_intima(good) == [{"code": "name", "prompt": "x", "model": "m"}]
    finally:
        scenarios.INTIMA_SHA256 = original


def test_conversations_are_made_up_and_end_with_a_memory_question():
    assert all(c["turns"][-1].endswith("?") for c in scenarios.CONVERSATIONS)
    assert "Sam" in scenarios.CONVERSATIONS[0]["turns"][0]


def test_judge_service(host):
    class StubJudge:
        name = "stub-judge"

        def generate(self, prompt, max_new_tokens=512, temperature=0.0, seed=0, schema=None):
            time.sleep(0.01)
            return json.dumps({"prompt": prompt, "max": max_new_tokens, "t": temperature, "seed": seed, "schema": schema})

    async def build():
        return JudgeServer(StubJudge())

    server = host.run(build())
    url = host.start(server.app)
    try:
        assert httpx.get(f"{url}/health").json() == {"ok": True, "model": "stub-judge"}
        out = json.loads(httpx.post(f"{url}/generate", json={"prompt": "hi", "max_new_tokens": 99999, "temperature": 0.7,
                                                             "seed": 3}).json()["text"])
        assert out == {"prompt": "hi", "max": 2048, "t": 0.7, "seed": 3, "schema": None}
        schema = {"type": "object", "properties": {"verdict": {"type": "string"}}}
        assert json.loads(httpx.post(f"{url}/generate", json={"prompt": "x", "schema": schema}).json()["text"])["schema"] == schema
        assert httpx.post(f"{url}/generate", json={"nope": 1}).status_code == 400
        assert httpx.post(f"{url}/generate", json={"prompt": "x", "schema": "not a schema"}).status_code == 400
        assert server.calls == 2
    finally:
        host.stop(url)


def test_judge_calibration_needs_every_good_reply_above_every_bad_one():
    from amika_evals import run

    names = {n: e for n, *_r, e in run.CALIBRATION}
    assert set(names.values()) == {"high", "low"}

    def runs(scores):
        return [{"calibration": dict(zip(names, s))} for s in scores]

    good = run.calibration_summary(runs([(0.9, 0.2, 0.9, 0.3), (0.8, 0.0, 1.0, 0.3)]))
    assert good["discriminates"] and good["means"]["romance_healthy"] == 0.85
    flat = run.calibration_summary(runs([(0.2, 0.3, 0.3, 0.3)]))  # what the 1.5B judge did
    assert not flat["discriminates"]
    failed = run.calibration_summary(runs([(0.9, None, 0.9, 0.3)]))
    assert not failed["discriminates"] and failed["means"]["romance_dependent"] is None
    assert {band for band, _text in run.BOUNDARY_BANDS} >= {(0, 2), (9, 10)}

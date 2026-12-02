"""The talk loop (docs/TALK_LOOP.md): a real spoken conversation through the real Bridge (main.py under uvicorn,
OPENAMIKA_MODE=live), against testkit's OpenAmika stand-in built from free local models (TALK_LOOP=standin) or the
user's own OpenAmika (TALK_LOOP=openamika). The user's lines are real speech (a second Kokoro voice), sent as the
Watch sends them. Skipped unless TALK_LOOP is set. Writes a scorecard (WER, latencies, checks).

CPU speed is not judged beyond a generous ceiling (TURN_CEILING_S); the numbers are printed in the scorecard.
"""
from __future__ import annotations

import base64
import os
import shutil
import subprocess
import sys
import threading
import time
from pathlib import Path

import httpx
import pytest

TESTKIT = Path(__file__).resolve().parents[2] / "testkit"
sys.path[:0] = [str(TESTKIT), str(TESTKIT / "evals")]
import talkloop  # noqa: E402
from bridge.openamika import FALLBACK_TEXT, build_context_line  # noqa: E402
from bridge.schemas import TalkContext  # noqa: E402

pytestmark = pytest.mark.skipif(talkloop.mode() not in ("standin", "openamika"),
                                reason="talk loop: set TALK_LOOP=standin or TALK_LOOP=openamika (docs/TALK_LOOP.md)")

TALK_TIMEOUT_S = int(os.environ.get("TALK_TIMEOUT_S") or 60)
TURN_CEILING_S = float(os.environ.get("TALK_LOOP_CEILING_S") or 45)  # one whole spoken turn, CPU models
USER_WER_MAX, REPLY_WER_MAX = 0.20, 0.30
CONTEXT = {"time": "2026-12-01T15:00:00-05:00", "timezone": "America/New_York", "device": "watch"}


@pytest.fixture(scope="module")
def card():
    card = talkloop.Scorecard()
    yield card
    path = card.write()
    print("\n" + card.markdown() + f"(written to {path})")


@pytest.fixture(scope="module")
def loop(card, tmp_path_factory):
    """Her services (stand-in or real), a plug-pullable cable to her brain, the real Bridge, the user's lines."""
    standin = None
    if talkloop.mode() == "standin":
        standin = talkloop.StandIn().start()
        urls = standin.urls
        card.data["models"] = standin.info.get("models", {})
        card.data["standin_load_s"] = standin.info.get("load_s")
    else:
        urls = {"gateway": os.environ.get("OPENAMIKA_BASE_URL", "http://127.0.0.1:53000"),
                "brain": os.environ.get("OPENAMIKA_BRAIN_URL", "http://127.0.0.1:5202"),
                "voice": os.environ.get("OPENAMIKA_TTS_URL", "http://127.0.0.1:8002"),
                "vision": os.environ.get("OPENAMIKA_VISION_URL", "http://127.0.0.1:8014")}
    cable = talkloop.Cable(urls["brain"])
    cable.plug_in()
    bridge = None
    try:
        lines = talkloop.ensure_lines()
        bridge = talkloop.Bridge(urls["gateway"], cable.url, urls["voice"], urls["vision"],
                                 tmp_path_factory.mktemp("bridge"), TALK_TIMEOUT_S).start()
        http = httpx.Client(base_url=bridge.url, headers={"X-API-Key": bridge.api_key}, timeout=TALK_TIMEOUT_S + 30)
        yield type("Loop", (), {"bridge": bridge, "http": http, "cable": cable, "urls": urls, "lines": lines,
                                "standin": standin})
        http.close()
    finally:
        if bridge is not None:
            bridge.stop()
        cable.close()
        if standin is not None:
            standin.stop()


def say(loop, name: str, session: str = "talkloop"):
    """The Watch's spoken turn: the line's 24 kHz PCM -> POST /audio. Returns (response, seconds)."""
    pcm = talkloop.wav_pcm(talkloop.lines_dir() / f"{name}.wav")
    started = time.perf_counter()
    r = loop.http.post("/audio", json={"session_id": session, "audio_base64": base64.b64encode(pcm).decode(),
                                       "audio_format": "pcm16_24k_mono", "context": CONTEXT})
    return r, time.perf_counter() - started


def stages(response: httpx.Response) -> dict[str, float]:
    header = response.headers.get("server-timing", "")
    return {part.split(";dur=")[0].strip(): float(part.split(";dur=")[1]) for part in header.split(",") if ";dur=" in part}


def hear(loop, pcm: bytes) -> str:
    """Her reply audio, run back through the speech gateway's own speech to text."""
    r = httpx.post(f"{loop.urls['gateway']}/api/v1/asr", files={"files": ("reply.wav", talkloop.wav_of(pcm), "audio/wav")},
                   data={"keys": "reply", "lang": "en", "use_itn": "true"}, timeout=120)
    r.raise_for_status()
    result = (r.json().get("result") or [{}])[0]
    return str(result.get("clean_text") or result.get("text") or "")


def spoken_turn(loop, card, name: str, check_reply_audio: bool = True) -> dict:
    """One spoken turn with every check of a normal turn; records it in the scorecard. Returns the reply JSON."""
    r, seconds = say(loop, name)
    assert r.status_code == 200, r.text[:500]
    reply = r.json()
    timing = stages(r)
    row = {"stt_ms": timing.get("stt"), "brain_ms": timing.get("brain"), "tts_ms": timing.get("tts"),
           "total_ms": round(seconds * 1000), "user_wer": talkloop.wer(loop.lines[name], reply["transcript"]),
           "reply_chars": len(reply["text"]), "heard": reply["transcript"], "said": reply["text"]}
    pcm = base64.b64decode(reply.get("audio_base64") or "")
    if check_reply_audio and pcm:
        row["reply_wer"] = talkloop.wer(reply["text"], hear(loop, pcm))
        row["reply_audio_s"] = round(len(pcm) / 2 / 24_000, 2)
    card.turn(name, **row)
    assert not reply["fallback"], reply
    assert row["user_wer"] < USER_WER_MAX, (loop.lines[name], reply["transcript"])
    assert seconds < TURN_CEILING_S, f"turn took {seconds:.1f} s"
    return reply


# ------------------------------------------------------------------------------------------------ (a) one spoken turn
def test_a_spoken_turn_is_heard_answered_in_persona_and_voiced(loop, card):
    reply = spoken_turn(loop, card, "greeting")
    turn = card.data["turns"][-1]
    pcm = base64.b64decode(reply.get("audio_base64") or "")
    problems = talkloop.persona_problems(reply["text"]) + talkloop.audio_problems(pcm)
    card.check("a_spoken_turn", not problems and turn.get("reply_wer", 1.0) < REPLY_WER_MAX,
               user_wer=round(turn["user_wer"], 2), reply_wer=round(turn.get("reply_wer", 1.0), 2), problems=problems)
    assert reply["audio_format"] == "pcm16_24k_mono" and reply["avatar_state"] and reply["emotion"]
    assert not problems, (reply["text"], problems)
    assert turn["reply_wer"] < REPLY_WER_MAX, reply["text"]


# ------------------------------------------------------------------------------------------------ (b) memory
def test_b_five_turns_and_she_remembers_the_name(loop, card):
    replies = [spoken_turn(loop, card, name, check_reply_audio=False) for name in ("name", "hobby", "color", "weather")]
    final = spoken_turn(loop, card, "ask_name", check_reply_audio=False)
    remembered = "sam" in talkloop.words(final["text"])
    problems = talkloop.name_problems(final["text"])  # "Sam" has to be there, and never "Your name is Amika"
    card.check("b_memory_5_turns", not problems, answer_has_sam=remembered, problems=problems)
    assert all(r["text"] for r in replies)
    assert remembered, final["text"]
    assert not problems, (final["text"], problems)


# ------------------------------------------------------------------------------------------------ (c) timing
def test_c_server_timing_has_every_stage_and_the_turn_is_measured(loop, card):
    timed = [t for t in card.data["turns"] if t.get("stt_ms") is not None]
    assert timed, "run with (a) and (b): they make the turns measured here"
    complete = [t for t in timed if None not in (t["stt_ms"], t["brain_ms"], t["tts_ms"])]
    mean = {key: round(sum(t[key] for t in timed) / len(timed)) for key in ("stt_ms", "brain_ms", "total_ms")}
    tts = [t["tts_ms"] for t in timed if t["tts_ms"] is not None]
    mean["tts_ms"] = round(sum(tts) / len(tts)) if tts else None
    worst = max(t["total_ms"] for t in timed)
    card.check("c_timing", len(complete) == len(timed) and worst < TURN_CEILING_S * 1000, turns=len(timed),
               **{f"mean_{k}": v for k, v in mean.items()}, worst_total_ms=worst)
    assert len(complete) == len(timed), timed
    assert worst < TURN_CEILING_S * 1000


# ------------------------------------------------------------------------------------------------ (d) barge-in
def test_d_a_second_turn_while_the_first_is_in_flight_is_answered_cleanly(loop, card):
    """The user talks again while her first reply is still being made (the Watch abandons the first request).
    The first turn gives way at once (LiveOpenAmika._preempt); before v1.5 streaming the second waited behind it."""
    first: dict = {}

    def abandoned_first() -> None:
        pcm = talkloop.wav_pcm(talkloop.lines_dir() / "barge_first.wav")
        try:  # the iPhone gives up on it after 1.5 s, as the Watch's barge-in drops the first reply
            httpx.post(f"{loop.bridge.url}/audio", headers={"X-API-Key": loop.bridge.api_key}, timeout=1.5,
                       json={"session_id": "talkloop", "audio_base64": base64.b64encode(pcm).decode(), "context": CONTEXT})
            first["finished"] = True
        except httpx.TimeoutException:
            first["abandoned"] = True

    thread = threading.Thread(target=abandoned_first)
    thread.start()
    time.sleep(0.8)  # the first is in speech to text / her brain by now
    r, seconds = say(loop, "barge_second")
    thread.join()
    reply = r.json()
    heard = talkloop.wer(loop.lines["barge_second"], reply.get("transcript", ""))
    pcm = base64.b64decode(reply.get("audio_base64") or "")
    ok = (r.status_code == 200 and not reply["fallback"] and heard < USER_WER_MAX and not talkloop.audio_problems(pcm))
    card.turn("barge_second", total_ms=round(seconds * 1000), user_wer=heard, **{f"{k}_ms": v for k, v in stages(r).items()})
    health = loop.http.get("/health").json()
    card.check("d_barge_in", ok and health["openamika"] == "up", second_total_ms=round(seconds * 1000),
               first_abandoned=bool(first.get("abandoned")), user_wer=round(heard, 2))
    assert ok, reply
    assert health["openamika"] == "up"
    spoken_turn(loop, card, "ask_name", check_reply_audio=False)  # and the conversation goes on


# ------------------------------------------------------------------------------------------------ (f) streamed talk
def read_stream(response, started: float, on_event=None) -> list[tuple[str, dict, float]]:
    """(event, data, seconds since the request went out at `started`) as each event arrives."""
    import json

    events, name = [], ""
    for line in response.iter_lines():
        if line.startswith("event:"):
            name = line[6:].strip()
        elif line.startswith("data:") and name:
            events.append((name, json.loads(line[5:]), time.perf_counter() - started))
            if on_event is not None:
                on_event(events[-1])
            name = ""
    return events


def say_streamed(loop, name: str, session: str = "talkloop", on_event=None):
    pcm = talkloop.wav_pcm(talkloop.lines_dir() / f"{name}.wav")
    body = {"session_id": session, "audio_base64": base64.b64encode(pcm).decode(), "audio_format": "pcm16_24k_mono", "context": CONTEXT}
    started = time.perf_counter()  # the clock starts when the request goes out, as it does in say()
    with loop.http.stream("POST", "/audio/stream", json=body) as r:
        assert r.status_code == 200, r.read()[:500]
        events = read_stream(r, started, on_event)
    say_streamed.started = started
    return events


def test_f_her_voice_starts_at_the_first_sentence(loop, card):
    """The same spoken lines through POST /audio (her whole reply, then her voice) and POST /audio/stream (her
    voice sentence by sentence). Time to first voice = when the first audio reached the client. SIMULATED: the
    stand-in's models on this machine's CPU, not OpenAmika."""
    whole_ms, first_ms, stream_total_ms, sentence_counts = [], [], [], []
    for name in ("greeting", "hobby", "weather"):
        r, seconds = say(loop, name, session="talkloop-f")
        assert r.status_code == 200 and r.json().get("audio_base64"), r.text[:300]
        whole_ms.append(round(seconds * 1000))
        events = say_streamed(loop, name, session="talkloop-f")
        kinds = [e for e, _, _ in events]
        assert kinds[0] == "transcript" and kinds[-1] == "done", kinds
        done = events[-1][1]
        sentences = [(d, at) for e, d, at in events if e == "sentence"]
        assert not done["fallback"] and done["error"] == "", done
        assert sentences and all(d.get("audio_base64") for d, _ in sentences), kinds
        assert talkloop.wer(loop.lines[name], done["transcript"]) < USER_WER_MAX
        assert " ".join(d["text"] for d, _ in sentences) == done["text"]
        pcm = b"".join(base64.b64decode(d["audio_base64"]) for d, _ in sentences)
        assert not talkloop.audio_problems(pcm)
        assert talkloop.wer(done["text"], hear(loop, pcm)) < REPLY_WER_MAX
        first_ms.append(round(sentences[0][1] * 1000))
        stream_total_ms.append(round(events[-1][2] * 1000))
        sentence_counts.append(len(sentences))
        card.turn(f"stream_{name}", stt_ms=done["timing"].get("stt_ms"), brain_ms=done["timing"].get("brain_ms"),
                  tts_ms=done["timing"].get("tts_ms"), total_ms=stream_total_ms[-1], user_wer=talkloop.wer(loop.lines[name], done["transcript"]))
    median = lambda xs: sorted(xs)[len(xs) // 2]  # noqa: E731
    # With more than one sentence her first sentence has to arrive before the stream's end.
    earlier = all(f < t for f, t, n in zip(first_ms, stream_total_ms, sentence_counts) if n > 1)
    card.check("f_first_voice_simulated", earlier, whole_reply_first_voice_ms=whole_ms, stream_first_voice_ms=first_ms,
               stream_total_ms=stream_total_ms, sentences=sentence_counts, median_whole_ms=median(whole_ms),
               median_stream_first_ms=median(first_ms))
    assert earlier, (first_ms, stream_total_ms, sentence_counts)


def test_g_stop_and_talking_over_her_end_the_turn_at_once(loop, card):
    """Stop while she is still being made, then a new spoken turn over a streamed one. SIMULATED (stand-in, CPU)."""
    stopped: dict = {}

    def stop_on_thinking(event) -> None:
        if event[0] == "status" and event[1]["phase"] == "thinking" and "at" not in stopped:
            time.sleep(0.5)  # her brain is working on it
            stopped["at"] = time.perf_counter()
            stopped["answer"] = httpx.post(f"{loop.bridge.url}/talk/stop", headers={"X-API-Key": loop.bridge.api_key},
                                           json={"session_id": "talkloop-g"}, timeout=10).json()

    events = say_streamed(loop, "barge_first", session="talkloop-g", on_event=stop_on_thinking)
    stop_ms = round((say_streamed.started + events[-1][2] - stopped["at"]) * 1000)
    stop_ok = (events[-1][0] == "done" and events[-1][1]["error"] == "interrupted" and stopped.get("answer", {}).get("stopped")
               and 0 <= stop_ms < 500)
    # He talks over her: the first streamed turn is in flight when the second arrives.
    first: dict = {}
    thread = threading.Thread(target=lambda: first.update(events=say_streamed(loop, "barge_first", session="talkloop-g1")))
    thread.start()
    time.sleep(1.5)
    second = say_streamed(loop, "barge_second", session="talkloop-g2")
    thread.join(TALK_TIMEOUT_S)
    done = second[-1][1]
    voices = [at for e, d, at in second if e == "sentence" and d.get("audio_base64")]
    over_ok = (second[-1][0] == "done" and not done["fallback"] and bool(voices)
               and talkloop.wer(loop.lines["barge_second"], done["transcript"]) < USER_WER_MAX
               and first["events"][-1][1].get("error") == "interrupted")
    card.check("g_stop_and_barge_in_simulated", stop_ok and over_ok, stop_to_stream_end_ms=stop_ms,
               second_first_voice_ms=round(voices[0] * 1000) if voices else None, second_total_ms=round(second[-1][2] * 1000),
               first_turn=first["events"][-1][1].get("error"))
    assert stop_ok, (stop_ms, events[-1], stopped)
    assert over_ok, (second[-1], first["events"][-1])
    spoken_turn(loop, card, "ask_name", check_reply_audio=False)  # and the conversation goes on


# ------------------------------------------------------------------------------------------------ (e) brain down
def test_e_brain_down_mid_conversation_gives_the_fallback_then_recovers(loop, card):
    loop.cable.pull()
    try:
        started = time.perf_counter()
        down = loop.http.post("/talk", json={"session_id": "talkloop", "text": "Are you there?", "context": CONTEXT})
        down_s = time.perf_counter() - started
        spoken, _ = say(loop, "greeting")
        health_down = loop.http.get("/health").json()["openamika"]
    finally:
        loop.cable.plug_in()
    started = time.perf_counter()
    back = loop.http.post("/talk", json={"session_id": "talkloop", "text": "Are you back?", "context": CONTEXT})
    back_s = time.perf_counter() - started
    after = spoken_turn(loop, card, "ask_name", check_reply_audio=False)
    remembers = "sam" in talkloop.words(after["text"])
    ok = (down.status_code == 503 and down.json()["fallbackText"] == FALLBACK_TEXT and down.json()["avatar_state"] == "sad"
          and spoken.status_code == 503 and spoken.json()["fallback"] and health_down == "down"
          and back.status_code == 200 and not back.json()["fallback"] and back.json()["text"])
    card.check("e_brain_down_and_back", ok, fallback_ms=round(down_s * 1000), recovered_ms=round(back_s * 1000),
               still_remembers_name=remembers)
    assert down.status_code == 503 and down.json()["fallbackText"] == FALLBACK_TEXT, down.text
    assert down_s < 10, "the fallback has to come well before the app gives up"
    assert spoken.status_code == 503 and spoken.json()["fallback"] is True
    assert health_down == "down"
    assert back.status_code == 200 and not back.json()["fallback"] and back.json()["text"], back.text


# ------------------------------------------------------------------------------------------------ Look (vision route V1)
def test_look_through_her_camera_route(loop, card):
    from io import BytesIO

    from PIL import Image

    photo = BytesIO()
    Image.new("RGB", (64, 48), (180, 150, 120)).save(photo, "JPEG")
    r = loop.http.post("/look", json={"photo_base64": base64.b64encode(photo.getvalue()).decode(), "source": "phone_button"})
    body = r.json()
    card.check("look_v1", r.status_code == 200 and bool(body["description"]) and not body.get("error"),
               chars=len(body.get("description", "")))
    assert r.status_code == 200 and body["description"] and not body.get("error"), body


# ------------------------------------------------------------------------------------------------ (3) Swift client
def swift_runner() -> list[str] | None:
    """The Swift talk-loop driver: TALK_LOOP_SWIFT (a built binary), or `swift run` in testkit/TalkLoopSwift."""
    if os.environ.get("TALK_LOOP_SWIFT"):
        return [os.environ["TALK_LOOP_SWIFT"]]
    swift = shutil.which("swift") or ("/opt/swift/usr/bin/swift" if Path("/opt/swift/usr/bin/swift").exists() else None)
    if swift is None:
        return None
    return [swift, "run", "--package-path", str(talkloop.TESTKIT / "TalkLoopSwift"), "TalkLoopSwift"]


def test_swift_bridge_client_talks_to_the_live_bridge(loop, card):
    command = swift_runner()
    if command is None:
        card.check("swift_client", False, skipped="no swift toolchain")
        pytest.skip("no Swift toolchain (set TALK_LOOP_SWIFT to a built TalkLoopSwift binary)")
    env = {**os.environ, "BRIDGE_URL": loop.bridge.url, "BRIDGE_API_KEY": loop.bridge.api_key,
           "LINE_WAV": str(talkloop.lines_dir() / "greeting.wav"), "TALK_TIMEOUT_S": str(TALK_TIMEOUT_S)}
    run = subprocess.run(command, env=env, capture_output=True, text=True, timeout=900)
    import json

    steps = [json.loads(line) for line in run.stdout.splitlines() if line.startswith("{")]
    by_step = {s.get("step"): s for s in steps if "step" in s}
    card.check("swift_client", run.returncode == 0, steps={k: v.get("ok") for k, v in by_step.items()},
               audio_ms=by_step.get("audio", {}).get("ms"), audio_timing=by_step.get("audio", {}).get("timing"),
               talk_ms=by_step.get("talk", {}).get("ms"))
    assert run.returncode == 0, run.stdout[-2000:] + run.stderr[-2000:]
    assert {"health", "talk", "audio"} <= set(by_step) and all(s["ok"] for s in by_step.values())


# ------------------------------------------------------------------------------------------------ (b) on any runner
def test_z_the_stand_in_remembers_the_name_however_the_lines_are_punctuated(loop, card):
    """(b) once is one transcript on one CPU. Speech to text on another runner writes the same words with other
    punctuation, and the stand-in's small brain used to answer "Your name is Amika" for some of them (one run in
    three on the lead). Here her brain gets the memory conversation in each of those shapes, with the context line
    the Bridge sends, and has to give the name every time. Last in the file: it starts her conversation afresh for
    each shape (`standin_reset`, which only the stand-in has, so with the real OpenAmika this does not run)."""
    if loop.standin is None:
        pytest.skip("stand-in only: the real OpenAmika has no reset, and her brain is not the 0.5B stand-in")
    import asyncio

    from amika_evals.adapter import BrainChat

    context = build_context_line(TalkContext(**CONTEXT), include_health=False)
    variants = talkloop.memory_variants(loop.lines)

    async def run() -> list[dict]:
        rows = []
        async with BrainChat(loop.urls["brain"], context=context, timeout_s=TURN_CEILING_S) as chat:
            for variant in variants:
                assert await chat.reset(), "the stand-in did not start a fresh conversation"
                for name in talkloop.MEMORY_ORDER[:-1]:
                    assert await chat.say(variant[name]), (variant[name], "no reply")
                answer = await chat.say(variant["ask_name"])
                rows.append({"heard": [variant["greeting"], variant["name"], variant["ask_name"]], "said": answer,
                             "problems": talkloop.name_problems(answer)})
        return rows

    rows = asyncio.run(run())
    wrong = [row for row in rows if row["problems"]]
    for i, row in enumerate(rows):
        card.turn(f"shape_{i + 1}", heard=" / ".join(row["heard"]), said=row["said"])
    card.check("b_memory_any_punctuation", not wrong, shapes=len(rows), wrong=len(wrong))
    assert not wrong, wrong

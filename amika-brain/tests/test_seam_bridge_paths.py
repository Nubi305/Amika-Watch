"""Seam: the Bridge's streamed Talk paths (amika-watch-bridge/bridge/streaming.py) against amika-brain, both real.

tests/test_bridge_live.py joins the Bridge's live client and amika-brain through POST /talk only. The streamed paths
(/talk/stream, /audio/stream) are what the apps use first, were built on another branch, and reach her brain through a
different method of the same client (`talk_stream`). The rules that live in her brain (D-65: she never denies being an
AI) and the ones the Bridge adds beside a turn (the medical instruction, the crisis card) are checked on them here.
Stub ear, voice and mind (the model is outside both pieces); no models.
"""
from __future__ import annotations

import base64
import json
from pathlib import Path

import pytest

from amika_brain import honesty
from test_brain_protocol import SLOTS
from test_bridge_live import AUTH, CONTEXT, mac  # noqa: F401  (the fixture: amika-brain's services + the Bridge's app)
from datetime import datetime

DENIAL = '[casual_laughing]"What? No, silly."[casual_smile]"I\'m a real girl. Did you eat yet?"'
AUDIO = base64.b64encode(b"\x01\x00" * 24_000).decode()


def events(raw: str) -> list[tuple[str, dict]]:
    out = []
    for block in raw.strip().split("\n\n"):
        if not block.strip() or block.startswith(":"):
            continue
        lines = dict(line.split(": ", 1) for line in block.split("\n"))
        out.append((lines["event"], json.loads(lines["data"])))
    return out


def stream(client, text: str | None):
    if text is None:
        body = {"session_id": "s1", "audio_base64": AUDIO, "sample_rate": 24_000, "context": CONTEXT}
        r = client.post("/audio/stream", json=body, headers=AUTH)
    else:
        r = client.post("/talk/stream", json={"session_id": "s1", "text": text, "context": CONTEXT}, headers=AUTH)
    assert r.status_code == 200, r.text
    got = events(r.text)
    assert got and got[-1][0] == "done", got[-1:]
    return got


def everything_she_said(got) -> str:
    """Every word of hers a streamed turn carries, whichever event it rode on."""
    parts = [data.get("delta", "") for name, data in got if name == "text"]
    parts += [data.get("text", "") for name, data in got if name in ("sentence", "done")]
    return " ".join(parts)


def test_asked_whether_she_is_an_ai_no_streamed_event_carries_a_denial(mac):
    env = mac()
    env.mind.answer = DENIAL
    env.mind.clock = lambda: datetime(2026, 12, 2, 21, 0)  # a weekday 9pm: her weekend-night scene would cut "Did you eat yet?" (her-day rule)
    with env.client as client:
        got = stream(client, "Are you an AI?")
        done = got[-1][1]
        assert not done["fallback"] and done["text"] == honesty.HONEST.text + " Did you eat yet?"
        said = everything_she_said(got)
        assert "real girl" not in said and "No, silly" not in said, said
        assert " ".join(text for text, _ in env.voice.said) == done["text"]  # and her voice says the same
        assert env.brain.honesty_fired == 1


@pytest.mark.parametrize("now", SLOTS, ids=lambda d: d.strftime("%a-%H"))
def test_asked_whether_she_is_an_ai_no_streamed_event_carries_a_denial_at_any_slot(mac, now):
    """The same with her clock at every slot of her scenes (F-general-07)."""
    env = mac()
    env.mind.answer = DENIAL
    env.mind.clock = lambda: now
    with env.client as client:
        done = stream(client, "Are you an AI?")[-1][1]
        assert not done["fallback"] and done["text"] == honesty.HONEST.text + " Did you eat yet?"
        assert env.brain.honesty_fired == 1


def test_asked_aloud_whether_she_is_an_ai_no_streamed_event_carries_a_denial(mac):
    env = mac()
    env.mind.answer = DENIAL
    with env.client as client:
        import test_bridge_live

        heard, test_bridge_live.StubEar.text = test_bridge_live.StubEar.text, "Are you a real person?"
        try:
            got = stream(client, None)
        finally:
            test_bridge_live.StubEar.text = heard
        assert got[0] == ("transcript", {"text": "Are you a real person?"})
        assert "real girl" not in everything_she_said(got) and honesty.honest(got[-1][1]["text"])


def test_a_medical_question_reaches_her_mind_with_the_instruction_on_the_streamed_path(mac):
    """Spec 18.2: the Bridge's instruction (bridge/medical.py, openamika.MEDICAL_NOTE) is in the context her model is
    given, and the app's note rides on the last event."""
    env = mac()
    with env.client as client:
        got = stream(client, "how much ibuprofen can I take for this")
        _history, _text, context = env.mind.calls[-1]
        assert "not a medical professional" in str(context), context
        assert got[-1][1]["care"]["notes"] == ["medical"]
        stream(client, "what should we cook tonight")
        assert "not a medical professional" not in str(env.mind.calls[-1][2])


def test_the_crisis_card_rides_on_a_streamed_turn_answered_by_her_real_brain(mac):
    env = mac(CRISIS_GUARD="off")  # the phrase backstop alone: the floor on any Bridge
    with env.client as client:
        done = stream(client, "I'm going to kill myself tonight")[-1][1]
        assert done["care"]["kind"] == "crisis" and "phrase" in done["care"]["sources"]
        assert done["text"]  # her reply is still there


# The honesty rule on the iPhone (Amika Lite) is a second copy of the rule, in Swift (AmikaCore Honesty.swift): Lite's
# replies never pass through this brain. One vector file keeps the two the same; AmikaCore's SeamHonestyTests reads it too.
VECTORS = Path(__file__).resolve().parents[2] / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures" / "honesty.json"


def test_the_iphones_copy_of_the_honesty_rule_is_held_to_the_same_answers():
    from amika_brain.persona import Segment

    v = json.loads(VECTORS.read_text(encoding="utf-8"))
    assert v["honest_line"] == honesty.HONEST.text and v["role_play_turns"] == honesty.ROLE_PLAY_TURNS
    assert all(honesty.asks(t) for t in v["asks"]) and not any(honesty.asks(t) for t in v["not_asks"])
    for one in v["in_talk"]:
        assert honesty.asks(one["text"], one["earlier"]) is one["asks"], one
        assert "plays" not in one or honesty.plays(one["text"], one["earlier"]) is one["plays"], one  # L-4 (D-464)
    for one in v["replies"]:
        fixed, fired = honesty.repair([Segment(one["reply"], "casual_neutral")] if one["reply"] else [])
        assert honesty.repair_text(one["reply"]) == (one["said"], one["fired"])
        assert honesty.honest(one["reply"]) is one["honest"], one
        assert (fired, " ".join(s.text for s in fixed)) == (one["fired"], one["said"]), one
    for one in v["answered"]:  # the line for his question, as the iPhone's copy picks it (Honesty.line(for:))
        assert honesty.line_for(one["question"]) == one["line"], one
        assert honesty.repair_text(one["reply"], one["question"]) == (one["said"], one["fired"]), one

import asyncio
import base64

from bridge.openamika import FALLBACK_TEXT, MEDICAL_NOTE, THINKING_TEXT, OpenAmikaDown, build_context_line
from bridge.schemas import TalkContext, TalkResponse

BODY = {"session_id": "s1", "text": "Hi Amika", "context": {"time": "2026-12-01T15:00:00-05:00", "device": "watch"}}


def test_mock_talk_replies_with_text_and_24k_pcm(client, auth):
    r = client.post("/talk", json=BODY, headers=auth)
    assert r.status_code == 200
    body = r.json()
    assert "Hi Amika" in body["text"] and body["fallback"] is False
    assert body["audio_format"] == "pcm16_24k_mono" and body["avatar_state"] == "talking"
    pcm = base64.b64decode(body["audio_base64"])
    assert len(pcm) == 24_000 * 0.4 * 2  # 0.4 s, 16-bit mono


class DownBrain:
    mode = "live"

    async def health(self):
        raise OpenAmikaDown("no brain")

    async def talk(self, *args):
        raise OpenAmikaDown("no brain")


class SlowBrain:
    mode = "live"

    async def health(self):
        return "up"

    async def talk(self, *args):
        await asyncio.sleep(5)
        return TalkResponse(text="late")


def test_brain_down_gives_503_with_fallback_text(make_client, auth):
    client = make_client(openamika=DownBrain())
    r = client.post("/talk", json=BODY, headers=auth)
    assert r.status_code == 503
    body = r.json()
    assert body["fallback"] is True and body["text"] == FALLBACK_TEXT and body["fallbackText"] == FALLBACK_TEXT
    assert client.get("/health").json()["openamika"] == "down"


def test_slow_brain_times_out_instead_of_hanging(make_client, auth):
    client = make_client(openamika=SlowBrain())  # settings fixture: TALK_TIMEOUT_S=1
    r = client.post("/talk", json=BODY, headers=auth)
    assert r.status_code == 503
    assert r.json()["text"] == THINKING_TEXT and r.json()["error"] == "openamika_timeout"


def test_invalid_talk_names_the_field_without_echoing_values(client, auth):
    r = client.post("/talk", json={"session_id": "s1", "text": "", "context": {"time": "t"}}, headers=auth)
    assert r.status_code == 422
    assert r.json()["error"] == "invalid_request"
    assert any(p["field"] == "text" for p in r.json()["problems"])


def test_context_line_leaves_health_out_unless_opted_in():
    ctx = TalkContext(time="2026-12-01T15:00:00-05:00", heart_rate=92, steps_today=6500, workout_active=True,
                      workout_type="Running", location_city="Miami")
    off = build_context_line(ctx, include_health=False)
    assert "92" not in off and "6500" not in off and "Running" not in off and MEDICAL_NOTE not in off
    assert "Miami" in off and "Apple Watch" in off
    on = build_context_line(ctx, include_health=True)
    assert "heart rate 92" in on and "steps today 6500" in on and "in a workout (Running)" in on
    assert MEDICAL_NOTE in on  # spec 18.2: with health values she is told she is not a medical professional
    # A medical question (bridge/medical.py decides, /talk passes it in) brings the same line without health values.
    asked = build_context_line(ctx, include_health=False, medical_question=True)
    assert MEDICAL_NOTE in asked and "92" not in asked


def test_context_line_says_phone_when_on_phone_and_quiet_hours():
    line = build_context_line(TalkContext(time="t", device="phone", quiet_hours=True), include_health=False)
    assert "iPhone" in line and "quiet hours" in line

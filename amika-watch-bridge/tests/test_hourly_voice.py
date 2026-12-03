"""POST /hourly/clip: the hourly line as a notification-sound WAV (docs/HOURLY.md)."""
from __future__ import annotations

import asyncio
import base64
import struct

from bridge.audio import SAMPLE_RATE
from bridge.hourly_voice import MAX_SECONDS, chime_pcm16, fit_to_limit, wav_bytes
from tests.conftest import read_log

LINE = "It's 3pm. You have 2 that need you: Sarah about dinner, Mike about code."
HOUR = "2026-12-01T15:00:00-05:00"


def parse_wav(data: bytes) -> dict:
    """Reads the header fields a notification sound needs; fails loudly on anything else."""
    assert data[:4] == b"RIFF" and data[8:12] == b"WAVE" and data[12:16] == b"fmt "
    riff_size = struct.unpack("<I", data[4:8])[0]
    fmt_size, codec, channels, rate, byte_rate, align, bits = struct.unpack("<IHHIIHH", data[16:36])
    assert data[36:40] == b"data"
    data_size = struct.unpack("<I", data[40:44])[0]
    return {"riff_size": riff_size, "fmt_size": fmt_size, "codec": codec, "channels": channels, "rate": rate,
            "byte_rate": byte_rate, "align": align, "bits": bits, "data_size": data_size, "total": len(data)}


class FakeTTS:
    def __init__(self, pcm: bytes = b"", fail: Exception | None = None, delay: float = 0, voice_label: str = "amika"):
        self.pcm, self.fail, self.delay, self.texts = pcm, fail, delay, []
        self.voice_label = voice_label  # a TTS vouches for its voice; one that does not is "stock"

    async def synthesize(self, text: str) -> bytes:
        self.texts.append(text)
        if self.delay:
            await asyncio.sleep(self.delay)
        if self.fail:
            raise self.fail
        return self.pcm


def with_tts(make_client, tts):
    client = make_client()
    client.app.state.ctx.state["tts"] = tts
    return client


def clip(client, auth, **overrides):
    return client.post("/hourly/clip", json={"text": LINE, "hour": HOUR, **overrides}, headers=auth)


def test_needs_the_api_key(client):
    assert client.post("/hourly/clip", json={"text": LINE, "hour": HOUR}).status_code == 401


def test_without_tts_the_mock_chime_is_a_valid_notification_wav(client, auth):
    r = clip(client, auth)
    assert r.status_code == 200
    body = r.json()
    assert body["voice"] == "tone" and body["error"] == "tts_unavailable" and body["hour"] == HOUR
    assert body["audio_format"] == "wav_pcm16_24k_mono" and body["sample_rate"] == 24_000 and not body["truncated"]
    wav = base64.b64decode(body["audio_base64"])
    h = parse_wav(wav)
    assert (h["codec"], h["channels"], h["rate"], h["bits"], h["align"], h["byte_rate"]) == (1, 1, 24_000, 16, 2, 48_000)
    assert h["fmt_size"] == 16 and h["data_size"] == len(wav) - 44 and h["riff_size"] == len(wav) - 8
    assert h["data_size"] == len(chime_pcm16())
    assert body["duration_ms"] == h["data_size"] // 2 * 1000 // 24_000
    assert 0 < body["duration_ms"] < 30_000


def test_her_tts_renders_the_cleaned_line(make_client, auth):
    tts = FakeTTS(pcm=b"\x10\x00" * SAMPLE_RATE * 3)  # 3 s
    client = with_tts(make_client, tts)
    r = clip(client, auth, text="It's 3pm.\x07 You have 1 that needs you: [Sarah] about dinner")
    body = r.json()
    assert r.status_code == 200 and body["voice"] == "amika" and body["error"] == "" and body["duration_ms"] == 3000
    assert tts.texts == ["It's 3pm. You have 1 that needs you: Sarah about dinner"]
    assert parse_wav(base64.b64decode(body["audio_base64"]))["data_size"] == SAMPLE_RATE * 3 * 2


def test_tts_exposed_by_the_openamika_client_is_used(make_client, auth):
    from bridge.openamika import MockOpenAmika

    class Brain(MockOpenAmika):  # the mock client plus a TTS method, as a live client with TTS would have
        async def voice_label(self):
            return "amika"

        async def synthesize(self, text):
            return b"\x01\x00" * 2400

    body = clip(make_client(openamika=Brain()), auth).json()
    assert body["voice"] == "amika" and body["duration_ms"] == 100


def test_a_tts_that_does_not_vouch_for_her_voice_is_labelled_stock(make_client, auth):
    """Own-voice brief: `amika` only when her own voice made it. A TTS that does not say which voice it is, or says
    Kokoro, is "stock"."""
    for label in (None, "stock"):
        body = clip(with_tts(make_client, FakeTTS(pcm=b"\x01\x00" * 2400, voice_label=label)), auth).json()
        assert body["voice"] == "stock" and body["error"] == "" and body["own_voice_pending"] is False, body


def test_a_long_line_is_cut_under_apples_30_second_limit_with_a_fade(make_client, auth):
    client = with_tts(make_client, FakeTTS(pcm=b"\xff\x7f" * SAMPLE_RATE * 40))  # 40 s at full scale
    body = clip(client, auth).json()
    assert body["truncated"] and body["duration_ms"] == int(MAX_SECONDS * 1000)
    wav = base64.b64decode(body["audio_base64"])
    assert parse_wav(wav)["data_size"] == int(SAMPLE_RATE * MAX_SECONDS) * 2
    last = struct.unpack("<h", wav[-2:])[0]
    assert last == 0  # faded out, no click at the cut


def test_tts_failure_timeout_or_silence_falls_back_to_the_chime(make_client, auth, monkeypatch):
    for tts, error in [(FakeTTS(fail=RuntimeError("boom")), "tts_failed"), (FakeTTS(pcm=b""), "tts_empty")]:
        body = clip(with_tts(make_client, tts), auth).json()
        assert body["voice"] == "tone" and body["error"] == error
        assert parse_wav(base64.b64decode(body["audio_base64"]))["data_size"] == len(chime_pcm16())
    monkeypatch.setattr("bridge.hourly_voice.TTS_TIMEOUT_S", 0.05)
    body = clip(with_tts(make_client, FakeTTS(pcm=b"\x01\x00", delay=1)), auth).json()
    assert body["voice"] == "tone" and body["error"] == "tts_timeout"


def test_bad_requests_are_refused(client, auth):
    assert clip(client, auth, text="").status_code == 422
    assert clip(client, auth, text="x" * 301).status_code == 422
    assert client.post("/hourly/clip", json={"text": LINE}, headers=auth).status_code == 422
    r = clip(client, auth, text="\x00\x01 [] {}")
    assert r.status_code == 400 and r.json() == {"error": "text_required"}


def test_the_line_is_never_logged(make_client, auth, log_dir):
    client = with_tts(make_client, FakeTTS(pcm=b"\x01\x00" * 100))
    clip(client, auth)
    log = read_log(log_dir)
    assert "hourly_clip" in log and '"mode": "amika"' in log
    assert "Sarah" not in log and "dinner" not in log


def test_helpers():
    assert fit_to_limit(b"\x01\x00\x02", limit_s=1) == (b"\x01\x00", False)
    assert parse_wav(wav_bytes(b"\x01\x00\x02"))["data_size"] == 2

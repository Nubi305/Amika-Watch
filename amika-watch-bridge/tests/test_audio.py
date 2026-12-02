import base64

from bridge.openamika import DID_NOT_HEAR, FALLBACK_TEXT, OpenAmikaDown

CONTEXT = {"time": "2026-12-01T15:00:00-05:00", "device": "watch"}


def pcm(seconds: float) -> bytes:
    return b"\x01\x00" * int(24_000 * seconds)


def body(data: bytes, **extra) -> dict:
    return {"session_id": "s1", "audio_base64": base64.b64encode(data).decode(), "context": CONTEXT, **extra}


def test_audio_turn_gives_transcript_reply_and_voice(client, auth):
    r = client.post("/audio", json=body(pcm(2.0)), headers=auth)
    assert r.status_code == 200
    reply = r.json()
    assert reply["transcript"] == "(mock transcript of 2.0 s of audio)"
    assert "mock transcript" in reply["text"] and reply["audio_base64"] and reply["fallback"] is False


def test_silence_or_too_short_is_did_not_hear(client, auth):
    r = client.post("/audio", json=body(pcm(0.1)), headers=auth)
    assert r.status_code == 200 and r.json()["text"] == DID_NOT_HEAR and r.json()["error"] == "stt_empty"


def test_bad_audio_is_refused(client, auth):
    assert client.post("/audio", json={**body(b""), "audio_base64": "!!"}, headers=auth).json()["error"] == "audio_not_base64"
    assert client.post("/audio", json=body(b"\x01\x02\x03"), headers=auth).json()["error"] == "audio_not_pcm16"
    r = client.post("/audio", json=body(pcm(16.5)), headers=auth)
    assert r.status_code == 413 and r.json()["error"] == "audio_too_long"
    assert client.post("/audio", json=body(pcm(1), audio_format="mp3"), headers=auth).status_code == 422


class Recorder:
    mode = "mock"

    def __init__(self, stt_down=False):
        self.heard, self.stt_down = None, stt_down

    async def health(self):
        return "up"

    async def transcribe(self, pcm_buffer, sample_rate=24_000):
        self.heard, self.heard_rate = pcm_buffer, sample_rate
        if self.stt_down:
            raise OpenAmikaDown("speech server down")
        return "hello there"

    async def talk(self, text, context_line, session_id):
        from bridge.schemas import TalkResponse
        return TalkResponse(text=f"echo {text}")


def test_pcm_is_wiped_after_speech_to_text(make_client, auth):
    brain = Recorder()
    r = make_client(openamika=brain).post("/audio", json=body(pcm(1)), headers=auth)
    assert r.json()["transcript"] == "hello there" and r.json()["text"] == "echo hello there"
    assert isinstance(brain.heard, bytearray) and len(brain.heard) == 0


def test_speech_server_down_is_the_brain_down_fallback(make_client, auth):
    r = make_client(openamika=Recorder(stt_down=True)).post("/audio", json=body(pcm(1)), headers=auth)
    assert r.status_code == 503 and r.json()["fallbackText"] == FALLBACK_TEXT and r.json()["fallback"] is True


def test_audio_needs_the_key(client):
    assert client.post("/audio", json=body(pcm(1))).status_code == 401


def test_audio_never_reaches_the_log(client, auth, log_dir):
    from conftest import read_log

    data = body(pcm(1))
    client.post("/audio", json=data, headers=auth)
    log = read_log(log_dir)
    assert data["audio_base64"][:40] not in log and "mock transcript" not in log


# ------------------------------------------------------------------------------------------------ D-47: 16 kHz uploads
def _upload(pcm: bytes, fmt: str | None) -> dict:
    body = {"session_id": "s", "audio_base64": base64.b64encode(pcm).decode(),
            "context": {"time": "2026-12-01T15:00:00-05:00", "timezone": "America/New_York", "device": "watch"}}
    if fmt is not None:
        body["audio_format"] = fmt
    return body


def test_mock_bridge_hears_16k_audio_at_its_own_length(client, auth):
    """32,000 bytes is 1.0 s at 16 kHz (it would read as 0.7 s if taken for 24 kHz)."""
    r = client.post("/audio", json=_upload(b"\x01\x00" * 16_000, "pcm16_16k_mono"), headers=auth)
    assert r.status_code == 200 and r.json()["transcript"] == "(mock transcript of 1.0 s of audio)"
    r = client.post("/audio", json=_upload(b"\x01\x00" * 24_000, None), headers=auth)
    assert r.status_code == 200 and r.json()["transcript"] == "(mock transcript of 1.0 s of audio)"


def test_the_rate_is_passed_to_speech_to_text(make_client, auth):
    fake = Recorder()
    client = make_client(openamika=fake)
    assert client.post("/audio", json=_upload(b"\x01\x00" * 8_000, "pcm16_16k_mono"), headers=auth).status_code == 200
    assert fake.heard_rate == 16_000
    assert client.post("/audio", json=_upload(b"\x01\x00" * 8_000, None), headers=auth).status_code == 200
    assert fake.heard_rate == 24_000


def test_16k_cap_is_16_seconds_not_16_seconds_of_24k_bytes(client, auth):
    """The 15 s cap (+1 s slack) is in seconds at the upload's rate: 17 s of 16 kHz fits under the 24 kHz byte cap
    but is still too long."""
    ok = client.post("/audio", json=_upload(b"\x01\x00" * 16_000 * 15, "pcm16_16k_mono"), headers=auth)
    assert ok.status_code == 200
    long = client.post("/audio", json=_upload(b"\x01\x00" * 16_000 * 17, "pcm16_16k_mono"), headers=auth)
    assert long.status_code == 413 and long.json()["error"] == "audio_too_long"


def test_an_unknown_upload_format_is_refused(client, auth):
    assert client.post("/audio", json=_upload(b"\x01\x00" * 100, "aac_32k"), headers=auth).status_code == 422

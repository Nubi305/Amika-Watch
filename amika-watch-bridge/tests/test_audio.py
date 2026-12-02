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

    async def transcribe(self, pcm_buffer):
        self.heard = pcm_buffer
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

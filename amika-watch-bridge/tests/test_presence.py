"""GET /presence/clips and /presence/clip/{id}: her acknowledgment clips (bridge/presence.py, docs/PRESENCE.md)."""
from __future__ import annotations

import hashlib
import json
import struct

import pytest

from bridge import fallback_voice as fv
from bridge.audio import SAMPLE_RATE, tone_pcm16
from bridge.hourly_voice import wav_bytes
from tests.conftest import read_log

from tests.conftest import API_KEY

AUTH = {"X-API-Key": API_KEY}


class FakeTTS:
    def __init__(self, seconds: float = 0.4, fail: bool = False):
        self.seconds, self.fail, self.texts = seconds, fail, []

    async def synthesize(self, text: str) -> bytes:
        self.texts.append(text)
        if self.fail:
            raise RuntimeError("voice down")
        return bytes(int(SAMPLE_RATE * self.seconds) * 2)


class FakeLines:
    def __init__(self, texts: dict[str, float]):
        self.texts = texts

    def get(self, text: str):
        seconds = self.texts.get(text)
        return None if seconds is None else tone_pcm16(220.0, seconds, volume=0.1)


@pytest.fixture
def pdir(tmp_path, monkeypatch):
    folder = tmp_path / "presence"
    folder.mkdir()
    monkeypatch.setenv("PRESENCE_DIR", str(folder))
    return folder


def recorded(folder, cid: str, seconds: float = 0.5, rate: int = SAMPLE_RATE) -> bytes:
    data = wav_bytes(tone_pcm16(330.0, seconds, volume=0.1) if rate == SAMPLE_RATE else bytes(int(rate * seconds) * 2), rate)
    (folder / f"{cid}.wav").write_bytes(data)
    return data


def listing(client) -> dict:
    r = client.get("/presence/clips", headers=AUTH)
    assert r.status_code == 200
    return r.json()


def by_id(body: dict) -> dict:
    return {c["id"]: c for c in body["clips"]}


def test_needs_the_api_key(client):
    assert client.get("/presence/clips").status_code == 401
    assert client.get("/presence/clip/mm").status_code == 401


def test_mock_bridge_with_nothing_lists_no_clips(make_client, pdir):
    with make_client() as c:
        body = listing(c)
        assert body == {"schema": "amika-presence/1", "clips": []}
        assert c.get("/presence/clip/mm", headers=AUTH).status_code == 404


def test_a_recorded_file_wins_and_the_hash_is_of_the_served_bytes(make_client, pdir):
    recorded(pdir, "mm")
    with make_client() as c:
        c.app.state.ctx.state["tts"] = tts = FakeTTS()
        c.app.state.ctx.state["premade_lines"] = FakeLines({"Mm.": 0.3})
        clips = by_id(listing(c))
        mm = clips["mm"]
        assert mm["voice"] == "own" and mm["source"] == "file" and mm["text"] == "Mm."
        wav = c.get("/presence/clip/mm", headers=AUTH)
        assert wav.status_code == 200 and wav.headers["content-type"] == "audio/wav"
        assert hashlib.sha256(wav.content).hexdigest() == mm["sha256"] and len(wav.content) == mm["bytes"]
        assert mm["duration_ms"] == 500
        assert "Mm." not in tts.texts  # the file was used, her TTS never ran for it


def test_order_is_file_then_made_line_then_tts(make_client, pdir):
    recorded(pdir, "okay")
    with make_client() as c:
        c.app.state.ctx.state["tts"] = tts = FakeTTS()
        c.app.state.ctx.state["premade_lines"] = FakeLines({"Hmm.": 0.4})
        clips = by_id(listing(c))
    assert clips["okay"]["source"] == "file" and clips["okay"]["voice"] == "own"
    assert clips["hmm"]["source"] == "premade" and clips["hmm"]["voice"] == "own"
    assert clips["mm"]["source"] == "tts" and clips["mm"]["voice"] == "stock"
    assert clips["think"]["source"] == "tts" and clips["think"]["text"] == "Let me think."
    assert clips["see"]["source"] == "tts" and clips["see"]["voice"] == "stock"  # stock until her voice makes it
    assert sorted(tts.texts) == ["Let me see.", "Let me think.", "Mm."]


def test_no_synthetic_breath_only_a_recorded_one(make_client, pdir):
    with make_client() as c:
        c.app.state.ctx.state["tts"] = tts = FakeTTS()
        assert "breath" not in by_id(listing(c))
        assert c.get("/presence/clip/breath", headers=AUTH).status_code == 404
        assert all(t for t in tts.texts)  # TTS was never asked for an empty (breath) text
        recorded(pdir, "breath", 0.6)
        breath = by_id(listing(c))["breath"]
    assert breath["source"] == "file" and breath["text"] == "" and breath["voice"] == "own"


def test_a_file_at_another_rate_is_converted_to_24k_mono(make_client, pdir):
    recorded(pdir, "hmm", 0.5, rate=48_000)
    with make_client() as c:
        hmm = by_id(listing(c))["hmm"]
        wav = c.get("/presence/clip/hmm", headers=AUTH).content
    channels, rate = struct.unpack("<HI", wav[22:28])
    assert (channels, rate) == (1, SAMPLE_RATE) and hmm["duration_ms"] == 500


def test_a_long_or_broken_clip_is_not_offered(make_client, pdir):
    recorded(pdir, "think", 3.5)  # a sentence, not an acknowledgment
    (pdir / "mm.wav").write_bytes(b"not a wav")
    with make_client() as c:
        c.app.state.ctx.state["tts"] = FakeTTS(fail=True)
        assert listing(c)["clips"] == []


def test_a_changed_file_changes_the_hash(make_client, pdir):
    recorded(pdir, "mm", 0.5)
    with make_client() as c:
        first = by_id(listing(c))["mm"]["sha256"]
        assert by_id(listing(c))["mm"]["sha256"] == first  # stable while unchanged
        recorded(pdir, "mm", 0.7)
        second = by_id(listing(c))["mm"]
    assert second["sha256"] != first and second["duration_ms"] == 700


def test_unknown_ids_are_404_and_never_paths(make_client, pdir):
    with make_client() as c:
        for cid in ("nope", "..%2Fsecret", "MM"):
            assert c.get(f"/presence/clip/{cid}", headers=AUTH).status_code == 404


def test_delete_all_forgets_rendered_clips(make_client, pdir):
    with make_client() as c:
        c.app.state.ctx.state["tts"] = FakeTTS()
        assert len(listing(c)["clips"]) == 5  # every clip with words (the breath is a file only)
        assert c.app.state.ctx.state["presence_cache"]
        r = c.request("DELETE", "/data", headers=AUTH, json={"confirm": "DELETE"})
        assert r.status_code == 200
        assert not c.app.state.ctx.state.get("presence_cache")


def test_with_the_real_made_lines(make_client, tmp_path, pdir, monkeypatch):
    """studio-b's PremadeLines answers the exact texts; "Hmm." made ahead is served in her own voice."""
    folder = tmp_path / "voice"
    (folder / "lines").mkdir(parents=True)
    key = fv.line_key("Hmm.")
    (folder / "lines" / f"{key}.wav").write_bytes(wav_bytes(tone_pcm16(200.0, 0.4, volume=0.1)))
    (folder / "lines" / "index.json").write_text(json.dumps({"schema": fv.LINES_SCHEMA, "lines": {key: "Hmm."}}))
    with make_client() as c:
        c.app.state.ctx.state["premade_lines"] = fv.PremadeLines(folder)
        clips = by_id(listing(c))
    assert list(clips) == ["hmm"] and clips["hmm"]["voice"] == "own" and clips["hmm"]["source"] == "premade"


def test_texts_are_not_logged(make_client, pdir, log_dir):
    with make_client() as c:
        c.app.state.ctx.state["tts"] = FakeTTS()
        listing(c)
    log = read_log(log_dir)
    assert "presence_clips" in log and "Let me think" not in log

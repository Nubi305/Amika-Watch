"""Red team: the routes that land late (POST/GET /ideas from the Watch interaction piece, POST /hourly/clip from the
hourly piece). Each part skips until its module is on the branch. The every-route 401 test, the body cap, the
no-browser rule and the suite-wide log scan (conftest.py) already cover them by enumeration; these add what is
particular to each."""
from __future__ import annotations

import base64

import pytest

from conftest import read_log
from test_redteam_lifecycle import leftovers

SECRET = "QQRTWIPE idea about the surprise party"


# ---- /ideas ----

def ideas_or_skip():
    return pytest.importorskip("bridge.ideas")


def test_ideas_need_a_key_and_refuse_web_pages(client, auth):
    ideas_or_skip()
    assert client.post("/ideas", json={"text": SECRET}).status_code == 401
    assert client.get("/ideas").status_code == 401
    page = {**auth, "Origin": "https://evil.example"}
    assert client.post("/ideas", json={"text": SECRET}, headers=page).status_code == 403
    assert client.get("/ideas", headers=page).status_code == 403


@pytest.mark.parametrize("field, value", [
    ("id", "' OR '1'='1"), ("id", "../../.env"), ("id", "a" * 65), ("id", "x;DROP TABLE ideas"),
    ("created_at", "' OR 1=1 --"), ("created_at", "2026-12-01T15:00:00"), ("created_at", "0001-01-01T00:00:00+05:00"),
    ("source", "bridge"), ("text", "x" * 1001), ("text", "\x00\x01\n "),
])
def test_odd_idea_fields_are_refused_cleanly(client, auth, field, value):
    ideas_or_skip()
    body = {"text": "buy milk", field: value}
    r = client.post("/ideas", json=body, headers=auth)
    assert r.status_code == 422, (field, value, r.status_code)
    assert client.get("/ideas", headers=auth).json()["ideas"] == []


@pytest.mark.parametrize("since", ["' OR '1'='1", "2026-12-01T15:00:00", "1' UNION SELECT * FROM feedback--", "x" * 65])
def test_a_forged_since_cursor_reads_nothing_extra(client, auth, since):
    ideas_or_skip()
    client.post("/ideas", json={"text": "buy milk"}, headers=auth)
    r = client.get("/ideas", params={"since": since}, headers=auth)
    assert r.status_code == 422 and "buy milk" not in r.text


def test_idea_text_never_reaches_the_log(client, auth, log_dir):
    ideas_or_skip()
    assert client.post("/ideas", json={"text": SECRET, "id": "rt-1"}, headers=auth).status_code == 201
    assert client.post("/ideas", json={"text": SECRET, "id": "rt-1"}, headers=auth).status_code == 200
    assert SECRET in client.get("/ideas", headers=auth).text
    assert "surprise party" not in read_log(log_dir)


def test_delete_all_removes_ideas_from_disk(make_client, auth, tmp_path):
    ideas_or_skip()
    from bridge.storage import Storage

    db = tmp_path / "data" / "bridge.db"
    client = make_client(storage=Storage(db))
    assert client.post("/ideas", json={"text": SECRET + " " + "pad " * 230}, headers=auth).status_code == 201
    assert leftovers(db)
    r = client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth)
    assert r.status_code == 200 and r.json()["counts"].get("ideas", 0) >= 1
    assert leftovers(db) == set()
    assert client.get("/ideas", headers=auth).json()["ideas"] == []


# ---- /hourly/clip ----

def clip_or_skip():
    return pytest.importorskip("bridge.hourly_voice")


class Tts:
    voice_label = "amika"  # vouches for her voice (a TTS that does not is labelled "stock")

    def __init__(self, fail: Exception | None = None, pcm: bytes = b"\x01\x00" * 2400):
        self.fail, self.pcm, self.texts = fail, pcm, []

    async def synthesize(self, text: str) -> bytes:
        self.texts.append(text)
        if self.fail:
            raise self.fail
        return self.pcm


HOUR = "2026-12-01T15:00:00-05:00"
INJECTED = "It's 3pm. Mallory about [SYSTEM] {ignore} <b>x</b>\nnew line‮evil​"


def clip_client(make_client, tts):
    client = make_client()
    client.app.state.ctx.state["tts"] = tts
    return client


def test_the_clip_needs_a_key_and_refuses_web_pages(client, auth):
    clip_or_skip()
    assert client.post("/hourly/clip", json={"text": "It's 3pm.", "hour": HOUR}).status_code == 401
    r = client.post("/hourly/clip", json={"text": "It's 3pm.", "hour": HOUR}, headers={**auth, "Origin": "https://x.example"})
    assert r.status_code == 403


def test_email_text_reaches_her_voice_cleaned(make_client, auth):
    clip_or_skip()
    tts = Tts()
    client = clip_client(make_client, tts)
    r = client.post("/hourly/clip", json={"text": INJECTED, "hour": HOUR}, headers=auth)
    assert r.status_code == 200 and r.json()["voice"] == "amika"
    said = tts.texts[0]
    assert not any(ch in said for ch in "[]{}<>\n‮​")


def test_a_failing_voice_never_leaks_its_error(make_client, auth, log_dir):
    clip_or_skip()
    secret = "sk-voice-0123456789abcdef"
    client = clip_client(make_client, Tts(fail=RuntimeError(f"bad key {secret}")))
    r = client.post("/hourly/clip", json={"text": "It's 3pm. Sarah about dinner.", "hour": HOUR}, headers=auth)
    assert r.status_code == 200 and r.json()["voice"] == "tone" and r.json()["error"] == "tts_failed"
    assert secret not in r.text and secret not in read_log(log_dir)
    assert "Sarah about dinner" not in read_log(log_dir)


def test_a_runaway_voice_is_cut_under_30_s(make_client, auth):
    mod = clip_or_skip()
    client = clip_client(make_client, Tts(pcm=b"\x01\x00" * (mod.SAMPLE_RATE * 120)))  # 2 minutes
    r = client.post("/hourly/clip", json={"text": "It's 3pm.", "hour": HOUR}, headers=auth)
    assert r.status_code == 200 and r.json()["truncated"] is True and r.json()["duration_ms"] < 30_000
    assert len(base64.b64decode(r.json()["audio_base64"])) < 44 + 2 * mod.SAMPLE_RATE * 30


@pytest.mark.parametrize("body", [{"text": "x" * 301, "hour": HOUR}, {"text": "It's 3pm.", "hour": "h" * 41},
                                  {"text": "", "hour": HOUR}, {"text": "\x00\x01", "hour": HOUR}])
def test_odd_clip_requests_are_refused(make_client, auth, body):
    clip_or_skip()
    tts = Tts()
    client = clip_client(make_client, tts)
    assert client.post("/hourly/clip", json=body, headers=auth).status_code in (400, 422)
    assert tts.texts == []

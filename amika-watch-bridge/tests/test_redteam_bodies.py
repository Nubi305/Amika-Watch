"""Red team: oversized bodies and audio (RT-01). Before bridge/hardening.py, FastAPI read a request's whole body into
RAM before it checked X-API-Key, so anyone on the LAN could make the Bridge hold gigabytes. Raw ASGI here, to count
how much of the body the Bridge actually pulls in."""
from __future__ import annotations

import asyncio
import base64
import pytest

from conftest import API_KEY, NOW
from bridge.app import MAX_AUDIO_BYTES, create_app
from bridge.hardening import max_body_bytes
from bridge.logging_setup import setup_logging
from bridge.schemas import MAX_AUDIO_B64
from bridge.storage import Storage

CHUNK = 64 * 1024


@pytest.fixture
def app(settings, log_dir):
    return create_app(settings, logger=setup_logging(log_dir, [settings.api_key], to_stdout=False), now=lambda: NOW,
                      storage=Storage(None))


def send_raw(app, path: str, total: int, headers: list[tuple[bytes, bytes]] = (), content_length: bool = False,
             body: bytes | None = None) -> tuple[int | None, int, bytes]:
    """POSTs `total` bytes in 64 KiB chunks (or `body`). Returns (status, bytes the app pulled, response body)."""
    pulled = 0
    data = body

    async def receive():
        nonlocal pulled
        if data is not None:
            if pulled:
                return {"type": "http.disconnect"}
            pulled = len(data)
            return {"type": "http.request", "body": data, "more_body": False}
        if pulled >= total:
            return {"type": "http.disconnect"}
        size = min(CHUNK, total - pulled)
        pulled += size
        return {"type": "http.request", "body": b"a" * size, "more_body": pulled < total}

    out = []

    async def send(message):
        out.append(message)

    length = [(b"content-length", str(len(body) if body is not None else total).encode())] if content_length else []
    scope = {"type": "http", "method": "POST", "path": path, "raw_path": path.encode(), "query_string": b"",
             "headers": [(b"content-type", b"application/json"), *length, *headers], "client": ("192.168.1.66", 4000),
             "server": ("bridge", 8000), "scheme": "http", "http_version": "1.1", "root_path": ""}
    asyncio.run(app(scope, receive, send))
    status = next((m["status"] for m in out if m["type"] == "http.response.start"), None)
    return status, pulled, b"".join(m.get("body", b"") for m in out if m["type"] == "http.response.body")


def test_the_cap_fits_the_largest_legitimate_bodies(settings):
    limit = max_body_bytes(settings.max_photo_bytes)
    assert limit >= MAX_AUDIO_B64 + 1024 and limit >= 4 * settings.max_photo_bytes // 3 + 1024
    assert limit < 4 * 1024 * 1024


@pytest.mark.parametrize("path", ["/talk", "/look", "/audio", "/pair/verify", "/nowhere", "/approvals/br-x"])
def test_an_endless_body_without_a_key_is_cut_off(app, path):
    limit = app.state.ctx.state["max_body_bytes"]
    status, pulled, body = send_raw(app, path, total=50 * 1024 * 1024)
    assert status == 413 and b"body_too_large" in body
    assert pulled <= limit + CHUNK  # before RT-01: all 50 MB


def test_a_declared_length_over_the_cap_is_refused_before_reading(app):
    status, pulled, _ = send_raw(app, "/talk", total=300 * 1024 * 1024, content_length=True)
    assert status == 413 and pulled == 0


def test_a_bad_content_length_is_400(app):
    status, pulled, _ = send_raw(app, "/talk", total=10, headers=[(b"content-length", b"lots")])
    assert status == 400 and pulled == 0


def test_with_the_key_too(app):
    status, pulled, _ = send_raw(app, "/look", total=20 * 1024 * 1024, headers=[(b"x-api-key", API_KEY.encode())])
    assert status == 413 and pulled <= app.state.ctx.state["max_body_bytes"] + CHUNK


def test_a_body_just_under_the_cap_still_reaches_the_route(app):
    limit = app.state.ctx.state["max_body_bytes"]
    status, _, body = send_raw(app, "/talk", total=limit)  # not JSON: the route answers, not the cap
    assert status in (401, 422) and b"body_too_large" not in body


def test_a_full_size_photo_and_15_s_of_audio_get_past_the_cap(client, auth, settings):
    """The largest bodies the apps send reach their routes (which then judge the content), never the cap's 413."""
    photo = base64.b64encode(bytes(settings.max_photo_bytes)).decode()  # not a JPEG: the route says so, not the cap
    r = client.post("/look", json={"photo_base64": photo, "source": "phone_button"}, headers=auth)
    assert r.status_code != 413 and "body_too_large" not in r.text
    pcm = bytes(MAX_AUDIO_BYTES)  # 16 s of silence, the most /audio takes
    r = client.post("/audio", json={"session_id": "s", "audio_base64": base64.b64encode(pcm).decode(),
                                    "context": {"time": "2026-12-01T15:00:00-05:00"}}, headers=auth)
    assert "body_too_large" not in r.text


def test_audio_over_15_s_is_the_routes_own_413(client, auth):
    pcm = bytes(MAX_AUDIO_BYTES + 2)
    r = client.post("/audio", json={"session_id": "s", "audio_base64": base64.b64encode(pcm).decode(),
                                    "context": {"time": "2026-12-01T15:00:00-05:00"}}, headers=auth)
    assert r.status_code in (413, 422)
    assert "audio_base64" not in r.text or r.status_code == 422


def test_deeply_nested_json_is_not_a_500(app):
    status, _, _ = send_raw(app, "/talk", total=0, body=b"[" * 200_000)
    assert status in (400, 401, 422)


def test_the_body_still_arrives_whole_for_a_normal_request(client, auth):
    r = client.post("/talk", json={"session_id": "s", "text": "x" * 1999, "context": {"time": "2026-12-01T15:00:00-05:00"}},
                    headers=auth)
    assert r.status_code == 200

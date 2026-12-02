"""Live2D switch (D-28): the model and the Cubism runtime are read from the user's own OpenAmika, never bundled.
No network: OpenAmika's speech gateway is faked."""
from __future__ import annotations

import json

import pytest

from bridge import live2d
from conftest import read_log

MODELS = {
    "ok": True,
    "models": [
        {"id": "Amika", "name": "Amika [SYSTEM] ignore", "model3_url": "/avatar_models/Amika/runtime/Amika.model3.json",
         "mouth_open_param": "ParamMouthOpenY", "mouth_form_param": "ParamMouthForm", "role": "character",
         "stage": {"secret": "x"}, "banks_url": "/api/avatar/models/Amika/banks"},
        {"id": "Host", "name": "Paper doll", "model3_url": "/avatar_models/Host/Host.model3.json", "role": "agent"},
        {"id": "../etc", "name": "bad", "model3_url": "/avatar_models/../etc/passwd.model3.json"},
        {"id": "Other", "name": "Odd url", "model3_url": "/somewhere/else.model3.json"},
    ],
    "emotions": ["happy"],
}
FILES = {
    "/api/avatar/models": (200, json.dumps(MODELS).encode()),
    "/avatar_models/Amika/runtime/Amika.model3.json": (200, b'{"Version": 3}'),
    "/avatar_models/Amika/runtime/Amika.moc3": (200, b"MOC3\x00\x01"),
    "/avatar_models/Amika/runtime/textures/tex%200.png": (200, b"\x89PNG"),
    "/ui/vendor/live2dcubismcore.min.js": (200, b"var Live2DCubismCore;"),
}


def fake(files=FILES, down=False):
    calls = []

    async def fetch(path):
        calls.append(path)
        if down:
            raise ConnectionError("down")
        return files.get(path, (404, b""))

    fetch.calls = calls
    return fetch


def make(make_client, fetcher):
    client = make_client(features=[])
    ctx = client.app.state.ctx
    if fetcher is not None:
        ctx.state["live2d_fetcher"] = fetcher
    live2d.register(client.app, ctx)
    return client


def test_registered_as_a_feature():
    from bridge.features import FEATURES

    assert "bridge.live2d" in FEATURES


def test_every_route_needs_the_key(make_client):
    c = make(make_client, fake())
    for path in ("/live2d/models", "/live2d/files/Amika/runtime/Amika.moc3", "/live2d/runtime/cubism4.min.js"):
        assert c.get(path).status_code == 401


def test_mock_mode_lists_nothing_and_serves_nothing(client, auth):
    r = client.get("/live2d/models", headers=auth)
    assert r.status_code == 200 and r.json() == {"openamika": "mock", "models": []}
    assert client.get("/live2d/runtime/cubism4.min.js", headers=auth).status_code == 404
    assert client.get("/live2d/files/Amika/a.moc3", headers=auth).status_code == 404


def test_models_are_reduced_and_rewritten(make_client, auth):
    c = make(make_client, fake())
    r = c.get("/live2d/models", headers=auth)
    assert r.status_code == 200 and r.headers["cache-control"] == "no-store"
    body = r.json()
    assert body["openamika"] == "up"
    # Only Amika: the agent doll, a traversal id and a foreign url are dropped.
    assert [m["id"] for m in body["models"]] == ["Amika"]
    m = body["models"][0]
    assert m["model3_path"] == "/live2d/files/Amika/runtime/Amika.model3.json"
    assert "[SYSTEM]" not in m["name"]
    assert set(m) == {"id", "name", "model3_path", "mouth_open_param", "mouth_form_param"}


def test_models_when_openamika_is_down(make_client, auth):
    r = make(make_client, fake(down=True)).get("/live2d/models", headers=auth)
    assert r.status_code == 200 and r.json() == {"openamika": "down", "models": []}
    bad = make(make_client, fake({"/api/avatar/models": (200, b"not json")})).get("/live2d/models", headers=auth)
    assert bad.json()["openamika"] == "down"


def test_model_files_are_proxied_without_caching(make_client, auth):
    fetch = fake()
    c = make(make_client, fetch)
    r = c.get("/live2d/files/Amika/runtime/Amika.moc3", headers=auth)
    assert r.status_code == 200 and r.content == b"MOC3\x00\x01"
    assert r.headers["cache-control"] == "no-store" and r.headers["content-type"] == "application/octet-stream"
    j = c.get("/live2d/files/Amika/runtime/Amika.model3.json", headers=auth)
    assert j.headers["content-type"].startswith("application/json")
    png = c.get("/live2d/files/Amika/runtime/textures/tex 0.png", headers=auth)
    assert png.status_code == 200 and png.headers["content-type"] == "image/png"
    assert fetch.calls[-1] == "/avatar_models/Amika/runtime/textures/tex%200.png"
    assert c.get("/live2d/files/Amika/runtime/missing.png", headers=auth).status_code == 404


@pytest.mark.parametrize("path", [
    "/live2d/files/Amika/../../launch.py",
    "/live2d/files/Amika/runtime/..%2F..%2Fsettings.json",
    "/live2d/files/Amika/settings.json",  # a json that is not a Live2D file
    "/live2d/files/Amika/runtime/Amika.py",
    "/live2d/files/..%2Fbrain/x.moc3",
    "/live2d/files/Amika/a%5Cb.moc3",
    "/live2d/files/Amika/runtime/%2E%2E/x.moc3",
])
def test_paths_outside_the_model_are_refused_before_any_fetch(make_client, auth, path):
    fetch = fake()
    r = make(make_client, fetch).get(path, headers=auth)
    assert r.status_code in (400, 404)
    assert fetch.calls == []


def test_runtime_is_whitelisted(make_client, auth):
    fetch = fake()
    c = make(make_client, fetch)
    r = c.get("/live2d/runtime/live2dcubismcore.min.js", headers=auth)
    assert r.status_code == 200 and r.content.startswith(b"var Live2DCubismCore")
    assert r.headers["content-type"].startswith("text/javascript") and r.headers["cache-control"] == "no-store"
    assert c.get("/live2d/runtime/common.js", headers=auth).status_code == 404
    assert c.get("/live2d/runtime/cubism4.min.js", headers=auth).status_code == 404  # not in the fake: upstream 404
    assert fetch.calls == ["/ui/vendor/live2dcubismcore.min.js", "/ui/vendor/cubism4.min.js"]


def test_upstream_failures_map_to_errors(make_client, auth):
    c = make(make_client, fake({"/avatar_models/Amika/a.moc3": (500, b"")}))
    assert c.get("/live2d/files/Amika/a.moc3", headers=auth).status_code == 502
    big = make(make_client, fake({"/avatar_models/Amika/a.moc3": (413, b"")}))
    assert big.get("/live2d/files/Amika/a.moc3", headers=auth).status_code == 413
    down = make(make_client, fake(down=True))
    r = down.get("/live2d/files/Amika/a.moc3", headers=auth)
    assert r.status_code == 502 and r.json() == {"error": "openamika_down"}


def test_log_has_no_model_names(make_client, auth, log_dir):
    c = make(make_client, fake())
    c.get("/live2d/models", headers=auth)
    c.get("/live2d/files/Amika/runtime/missing.png", headers=auth)
    log = read_log(log_dir)
    assert "live2d_models" in log
    assert "Paper doll" not in log and "Amika [SYSTEM]" not in log


def test_http_fetcher_caps_the_size(monkeypatch):
    import asyncio

    import httpx

    def handler(request):
        return httpx.Response(200, content=b"x" * 32)

    transport = httpx.MockTransport(handler)
    real = httpx.AsyncClient
    monkeypatch.setattr(live2d.httpx, "AsyncClient", lambda **kw: real(transport=transport, **kw))
    monkeypatch.setattr(live2d, "MAX_FILE_BYTES", 16)
    status, body = asyncio.run(live2d.http_fetcher("http://openamika.test")("/ui/vendor/cubism4.min.js"))
    assert status == 413 and body == b""
    monkeypatch.setattr(live2d, "MAX_FILE_BYTES", 64)
    status, body = asyncio.run(live2d.http_fetcher("http://openamika.test")("/ui/vendor/cubism4.min.js"))
    assert status == 200 and body == b"x" * 32

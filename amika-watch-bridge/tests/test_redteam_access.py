"""Red team: who can reach the Bridge at all (spec 20.1 threats 1, 5, 6, 7; 20.4; 25.5). docs/SECURITY.md lists each
attack and its result. Everything runs against the real create_app; no network."""
from __future__ import annotations

import asyncio
import json
import warnings

import httpx
import pytest
import uvicorn
from fastapi.testclient import TestClient

from conftest import API_KEY, NOW, log_leaks, read_log
from bridge.app import create_app
from bridge.auth import BLOCK_S, MAX_FAILS
from bridge.keys import KeyReloader
from bridge.logging_setup import setup_logging
from bridge.storage import Storage

NEW_KEY = "rotated-key-" + "n" * 40
NEXT_KEY = "next-key-" + "z" * 40


def authed_routes(app) -> list[tuple[str, str]]:
    """Every (method, path) that is not one of the public routes, with path parameters filled in."""
    public = {"/health", "/pair", "/pair.txt", "/pair/verify",
              # The companion app's page and bundled files carry nothing private; its two hand-off routes answer only
              # the page on this PC. tests/test_companion_app.py checks each (GET /app/session does need the key).
              "/app", "/app/", "/app/{name:path}", "/app/local-key", "/app/pair-code"}
    out = []
    for route in app.routes:
        methods = getattr(route, "methods", None) or set()
        if route.path in public or not methods:
            continue
        path = route.path.replace("{approval_id}", "br-x").replace("{server}", "s").replace("{job}", "j")
        out += [(m, path) for m in sorted(methods - {"HEAD"})]
    return out


# ---- 20.4: no key -> 401 on every route; no data ----

def test_every_route_without_a_key_is_401_and_says_nothing(client):
    routes = authed_routes(client.app)
    assert len(routes) >= 29  # the whole surface (29 when written), not a sample
    guard = client.app.state.ctx.state["auth_guard"]
    for method, path in routes:
        guard._fails.clear()  # a missing key counts toward the lockout too (spec 25.5); look at each route alone
        r = client.request(method, path, json={})
        assert r.status_code == 401, (method, path, r.status_code)
        assert r.json() == {"error": "unauthorized"}, (method, path)


def test_a_key_in_the_query_string_or_another_header_is_not_a_key(client):
    for kwargs in ({"params": {"api_key": API_KEY}}, {"headers": {"Authorization": f"Bearer {API_KEY}"}},
                   {"headers": {"X-Api-Key-": API_KEY}}, {"headers": {"X-API-Key": API_KEY + " "}},
                   {"headers": {"X-API-Key": API_KEY[:-1]}}, {"headers": {"X-API-Key": API_KEY.upper()}}):
        assert client.get("/debug", **kwargs).status_code == 401, kwargs


# ---- 20.4: 10 wrong keys -> blocked 10 minutes, logged without the key ----

def test_ten_wrong_keys_block_for_ten_minutes_and_the_log_has_no_key(client, clock, log_dir):
    wrong = [f"guess-{i:02d}-" + "q" * 30 for i in range(MAX_FAILS)]
    codes = [client.get("/hourly-digest", headers={"X-API-Key": k}).status_code for k in wrong]
    assert codes == [401] * (MAX_FAILS - 1) + [429]
    right = {"X-API-Key": API_KEY}
    assert client.get("/hourly-digest", headers=right).status_code == 429  # even the right key, while blocked
    clock.t += BLOCK_S - 1
    assert client.get("/hourly-digest", headers=right).status_code == 429
    clock.t += 1
    assert client.get("/hourly-digest", headers=right).status_code == 200
    log = read_log(log_dir)
    events = [json.loads(line) for line in log.splitlines()]
    assert sum(e.get("event") == "auth_failed" for e in events) == MAX_FAILS
    blocked = [e for e in events if e.get("event") == "ip_blocked"]
    assert len(blocked) == 1 and blocked[0]["blocked_for_s"] == 600 and blocked[0]["ip_hash"]
    assert not any(k in log for k in wrong + [API_KEY]) and "testclient" not in log  # hashed IP, no keys


def test_the_lockout_is_per_ip_and_another_device_still_works(make_client, clock):
    app = make_client().app
    attacker = TestClient(app, client=("192.168.1.66", 5000))
    phone = TestClient(app, client=("192.168.1.20", 5000))
    for _ in range(MAX_FAILS):
        attacker.get("/debug", headers={"X-API-Key": "w" * 40})
    assert attacker.get("/debug", headers={"X-API-Key": API_KEY}).status_code == 429
    assert phone.get("/debug", headers={"X-API-Key": API_KEY}).status_code == 200


# ---- 20.4: key rotation, old key stops at once; api_key_next while switching ----

@pytest.fixture
def rotating(make_client, settings, tmp_path, log_dir):
    env = tmp_path / ".env"
    env.write_text(f"BRIDGE_API_KEY={settings.api_key}\n", encoding="utf-8")
    client = make_client()
    ctx = client.app.state.ctx
    reloader = KeyReloader(ctx.state["auth_guard"], ctx.logger, env, settings.api_key)
    return client, env, reloader


def test_rotation_stops_the_old_key_on_the_next_request(rotating, log_dir):
    client, env, reloader = rotating
    env.write_text(f"BRIDGE_API_KEY={NEW_KEY}\n", encoding="utf-8")
    assert reloader.check_once()
    assert client.get("/debug", headers={"X-API-Key": API_KEY}).status_code == 401
    assert client.get("/debug", headers={"X-API-Key": NEW_KEY}).status_code == 200
    assert NEW_KEY not in read_log(log_dir)


def test_next_key_works_alongside_then_alone(rotating):
    client, env, reloader = rotating
    env.write_text(f"BRIDGE_API_KEY={API_KEY}\nBRIDGE_API_KEY_NEXT={NEXT_KEY}\n", encoding="utf-8")
    reloader.check_once()
    assert client.get("/debug", headers={"X-API-Key": API_KEY}).status_code == 200
    assert client.get("/debug", headers={"X-API-Key": NEXT_KEY}).status_code == 200
    env.write_text(f"BRIDGE_API_KEY={NEXT_KEY}\n", encoding="utf-8")
    reloader.check_once()
    assert client.get("/debug", headers={"X-API-Key": API_KEY}).status_code == 401
    assert client.get("/debug", headers={"X-API-Key": NEXT_KEY}).status_code == 200


def test_a_weak_or_placeholder_key_in_env_is_never_applied(rotating):
    client, env, reloader = rotating
    for bad in ("short", "CHANGE_ME_" + "x" * 40, ""):
        env.write_text(f"BRIDGE_API_KEY={bad}\n", encoding="utf-8")
        assert not reloader.check_once()
        assert client.get("/debug", headers={"X-API-Key": API_KEY}).status_code == 200
    assert client.get("/debug", headers={"X-API-Key": "short"}).status_code == 401


# ---- 20.4: /health is public and holds no token, key or email ----

def test_health_is_public_and_carries_no_secret_or_address(settings, log_dir):
    from test_messages import Live
    from mail_fakes import ACCESS, REFRESH, TOKEN_KEY, USER, Clock

    live = Live(settings, log_dir, Clock(NOW))
    live.digest()
    raw = live.client.get("/health").text
    assert set(json.loads(raw)) == {"status", "openamika", "gmail", "outlook", "server_time", "version"}
    for secret in (API_KEY, ACCESS, REFRESH, TOKEN_KEY, USER, "csecret", "@"):
        assert secret not in raw
    live.storage.close()


# ---- 20.4: .env and tokens are never reachable through any route ----

TRAVERSALS = ["/.env", "/../.env", "/%2e%2e/.env", "/..%2f.env", "/static/../.env", "/bridge.db", "/main.py",
              "/docs", "/redoc", "/openapi.json", "/debug/../.env", "/health/../.env", "//.env", "/.git/config",
              "/hourly-digest/..%2f..%2f.env", "/jobs/..%2f..%2f.env/x/stop", "/pair/../.env"]


@pytest.mark.parametrize("path", TRAVERSALS)
def test_no_path_serves_a_file(path, settings, make_client, auth, tmp_path):
    secret = "ENV-FILE-SECRET-" + "e" * 30
    client = make_client()
    for headers in ({}, auth):
        for method in ("GET", "POST"):
            r = client.request(method, path, headers=headers)
            assert r.status_code in (401, 403, 404, 405, 422), (path, r.status_code)
            assert secret not in r.text and "BRIDGE_API_KEY" not in r.text and API_KEY not in r.text
    client.app.state.ctx.state["auth_guard"]._fails.clear()


def test_error_bodies_never_echo_what_was_sent(client, auth):
    secret = "SECRET-BODY-TEXT-" + "s" * 20
    for path, body in (("/talk", {"session_id": "s", "text": secret, "context": {"time": 5}}),
                       ("/reply", {"thread_id": secret, "source": "nowhere", "text": secret, "confirmed": "maybe"}),
                       ("/look", {"photo_base64": secret + "!!", "source": "x"}),
                       ("/audio", {"session_id": "s", "audio_base64": secret, "context": {"time": "t"}}),
                       ("/pair/verify", {"token": secret * 10})):
        r = client.post(path, json=body, headers=auth)
        assert r.status_code in (400, 401, 404, 413, 422), (path, r.status_code)
        assert secret not in r.text, path


def test_an_unexpected_crash_answers_a_bare_500(settings, log_dir):
    """A bug inside a route must not hand back a traceback, the settings or a key."""
    import sys
    import types

    module = types.ModuleType("redteam_boom")

    def register(app, ctx):
        @app.get("/boom", dependencies=ctx.authed)
        async def boom():
            raise RuntimeError(f"settings were {ctx.settings.api_key}")

    module.register = register
    sys.modules["redteam_boom"] = module
    app = create_app(settings, logger=setup_logging(log_dir, [settings.api_key], to_stdout=False), now=lambda: NOW,
                     storage=Storage(None), features=["redteam_boom"])
    r = TestClient(app, raise_server_exceptions=False).get("/boom", headers={"X-API-Key": API_KEY})
    assert r.status_code == 500 and API_KEY not in r.text and "Traceback" not in r.text and "settings" not in r.text
    assert API_KEY not in read_log(log_dir)


def test_settings_never_print_a_secret(settings):
    assert API_KEY not in repr(settings) and API_KEY not in str(settings)


# ---- RT-03: web pages (any site the user opens, DNS rebinding) cannot reach the Bridge or lock the user out ----

BROWSER_HEADERS = [{"Origin": "https://evil.example"}, {"Origin": "null"}, {"Sec-Fetch-Site": "cross-site"},
                   {"Sec-Fetch-Site": "same-site"}, {"Sec-Fetch-Site": "same-origin", "Sec-Fetch-Mode": "cors"}]


@pytest.mark.parametrize("headers", BROWSER_HEADERS)
def test_a_web_page_cannot_get_the_users_phone_blocked(make_client, headers):
    """Without the guard, 10 requests from an <img> or fetch in any page the iPhone opens block the iPhone's own IP."""
    app = make_client().app
    phone = TestClient(app, client=("192.168.1.20", 5000))
    for i in range(MAX_FAILS + 2):
        r = phone.get("/debug", headers={**headers, "X-API-Key": f"guess-{i}-" + "g" * 30})
        assert r.status_code == 403 and r.json() == {"error": "browser_request_refused"}
        assert phone.post("/pair/verify", json={"token": "t" * 22}, headers=headers).status_code == 403
        assert phone.options("/talk", headers={**headers, "Access-Control-Request-Method": "POST"}).status_code == 403
    assert phone.get("/debug", headers={"X-API-Key": API_KEY}).status_code == 200  # the app itself is not blocked
    assert app.state.ctx.state["auth_guard"].blocked_ips == 0


def test_browsers_get_no_cors_grant(client, auth):
    r = client.get("/health")
    assert "access-control-allow-origin" not in {k.lower() for k in r.headers}


def test_a_url_the_user_types_still_works(client):
    """Sec-Fetch-Site: none is the user's own navigation, e.g. opening /health in a browser on the PC."""
    assert client.get("/health", headers={"Sec-Fetch-Site": "none", "Sec-Fetch-Mode": "navigate"}).status_code == 200


def test_the_pair_page_keeps_its_own_browser_rules(settings, log_dir):
    app = create_app(settings, logger=setup_logging(log_dir, [settings.api_key], to_stdout=False), now=lambda: NOW,
                     storage=Storage(None))
    local = TestClient(app, client=("127.0.0.1", 5000), base_url="http://127.0.0.1:8000")
    assert local.get("/pair", headers={"Sec-Fetch-Site": "none"}).status_code == 200
    assert local.get("/pair", headers={"Origin": "https://evil.example"}).status_code == 403


def test_browser_refusals_are_logged_without_the_key(make_client, log_dir):
    client = make_client()
    client.get("/debug", headers={"Origin": "https://evil.example", "X-API-Key": "k" * 40})
    events = [json.loads(line) for line in read_log(log_dir).splitlines()]
    refused = [e for e in events if e.get("event") == "browser_refused"]
    assert refused and refused[0]["error_kind"] == "origin" and "k" * 40 not in read_log(log_dir)


# ---- RT-04: LAN only, against a forged X-Forwarded-For, through uvicorn's own proxy-header handling ----

def served(app):
    """The app exactly as `uvicorn.run(app, host, port)` in main.py serves it (proxy headers on, trusted 127.0.0.1)."""
    config = uvicorn.Config(app, host="0.0.0.0", port=8000, log_level="warning")
    with warnings.catch_warnings():  # uvicorn imports its websockets protocol (deprecation noise, not ours)
        warnings.simplefilter("ignore", DeprecationWarning)
        config.load()
    return config.loaded_app


def call(asgi, peer: str, path: str, headers: dict | None = None) -> int:
    async def go():
        transport = httpx.ASGITransport(app=asgi, client=(peer, 5000))
        async with httpx.AsyncClient(transport=transport, base_url="http://127.0.0.1:8000") as http:
            return (await http.get(path, headers=headers or {})).status_code

    return asyncio.run(go())


@pytest.fixture
def lan_app(settings, log_dir):
    app = create_app(settings, logger=setup_logging(log_dir, [settings.api_key], to_stdout=False), now=lambda: NOW,
                     storage=Storage(None))
    return served(app)


@pytest.mark.parametrize("peer, xff, expected", [
    ("192.168.1.20", None, 200),              # the iPhone on the LAN
    ("192.168.1.66", "127.0.0.1", 200),       # a LAN client claiming loopback: header ignored, still a LAN client
    ("8.8.8.8", "192.168.1.20", 403),         # the internet claiming to be on the LAN: header not trusted
    ("8.8.8.8", "127.0.0.1", 403),
    ("127.0.0.1", "8.8.8.8", 403),            # a local proxy (tailscale serve / funnel) passing a public caller
    ("127.0.0.1", "192.168.1.66, 8.8.8.8", 403),  # the proxy appends the real caller: the forged first entry loses
    ("127.0.0.1", "8.8.8.8, 127.0.0.1", 403),
    ("127.0.0.1", "192.168.1.66", 200),       # a LAN client through the local proxy
    ("127.0.0.1", "not-an-ip", 403),          # RT-04: before the fix a non-IP value counted as local
    ("127.0.0.1", "testclient", 403),
    ("127.0.0.1", "[::1]", 403),
])
def test_lan_only_with_forwarded_headers(lan_app, peer, xff, expected):
    assert call(lan_app, peer, "/health", {"X-Forwarded-For": xff} if xff else None) == expected


@pytest.mark.parametrize("peer, xff", [("192.168.1.66", "127.0.0.1"), ("127.0.0.1", "127.0.0.1"), ("127.0.0.1", "192.168.1.66"),
                                       ("::1", "::1")])
def test_pair_page_is_never_served_through_a_forwarded_header(lan_app, peer, xff):
    assert call(lan_app, peer, "/pair", {"X-Forwarded-For": xff}) == 403


def test_pair_page_is_served_to_loopback_through_uvicorn(lan_app):
    assert call(lan_app, "127.0.0.1", "/pair") == 200


# ---- the suite-wide log scan works (conftest.redteam_log_scan) ----

def test_the_log_scan_catches_a_planted_leak(tmp_path):
    log = tmp_path / "bridge.log"
    log.write_text(json.dumps({"ts": "x", "msg": "talk", "path": "/talk"}) + "\n"
                   + json.dumps({"ts": "x", "msg": "oops Hi Amika here"}) + "\n", encoding="utf-8")
    assert len(log_leaks([log], {"Hi Amika here"})) == 1
    assert log_leaks([log], {"nothing like it"}) == []


def test_the_log_scan_collects_keys_and_content_from_requests(client, redteam_log_scan):
    client.post("/talk", json={"session_id": "s1", "text": "A private sentence", "context": {"time": "t"}},
                headers={"X-API-Key": "a-wrong-key-for-the-scan"})
    assert {"A private sentence", "a-wrong-key-for-the-scan"} <= redteam_log_scan
    assert "s1" not in redteam_log_scan


def test_no_cors_middleware_is_installed(client):
    """Spec 25.5's CORS * existed only for browsers; the apps never need it (RT-03)."""
    from starlette.middleware.cors import CORSMiddleware

    assert all(m.cls is not CORSMiddleware for m in client.app.user_middleware)


# --- the tailnet (D-34): Tailscale hands out 100.64.0.0/10 and fd7a:115c:a1e0::/48 --------------------------------

@pytest.mark.parametrize("xff, expected", [
    ("100.64.0.1", 200), ("100.101.102.103", 200), ("100.127.255.254", 200),  # inside 100.64.0.0/10
    ("100.63.255.255", 403), ("100.128.0.1", 403),                           # just outside: public internet
    ("fd7a:115c:a1e0::5", 200),
])
def test_tailscale_serve_passes_the_tailnet_caller_and_the_guard_judges_it(lan_app, xff, expected):
    # tailscale serve connects from 127.0.0.1 and sets X-Forwarded-For to the caller's tailnet address (its source:
    # ipn/ipnlocal/serve.go, addProxyForwardedHeaders); a Funnel caller from the internet arrives with a public one.
    assert call(lan_app, "127.0.0.1", "/health", {"X-Forwarded-For": xff}) == expected


@pytest.mark.parametrize("peer, expected", [("100.64.0.0", 200), ("100.127.255.255", 200), ("100.63.255.254", 403),
                                            ("100.128.0.0", 403)])
def test_a_direct_tailnet_peer_is_allowed_and_the_range_edges_are_exact(lan_app, peer, expected):
    assert call(lan_app, peer, "/health") == expected


def test_the_pair_page_is_not_reachable_through_tailscale_serve(lan_app):
    assert call(lan_app, "127.0.0.1", "/pair", {"X-Forwarded-For": "100.101.102.103"}) == 403

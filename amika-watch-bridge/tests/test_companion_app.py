"""The companion app's Bridge side (bridge/companion_app.py, D-50/D-51, docs/COMPANION_APP.md): the page and its
files, the same-origin rule that narrows D-30, the key hand-off on this PC, the pairing link for the iPhone, the
session and its wipe epoch. No browser here: the page itself is tested with Playwright in amika-watch-bridge/web."""
from __future__ import annotations

import dataclasses
import json
import os
import re
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

import bridge.companion_app as companion
import bridge.hardening
import bridge.pairing
from bridge.app import create_app
from bridge.auth import MAX_FAILS
from bridge.companion_app import OwnHosts, host_name, same_origin_problem
from bridge.logging_setup import setup_logging
from bridge.storage import Storage

from conftest import API_KEY, NOW, read_log

HERE = "http://127.0.0.1:8000"
URLS = ["http://192.168.1.20:8000", "http://my-pc.local:8000", "https://my-pc.tail1234.ts.net"]
PAGE = {"Sec-Fetch-Site": "same-origin", "Origin": HERE}  # what the page's own fetch() sends
INDEX = b'<!doctype html><html lang="en"><head><link rel="stylesheet" href="./assets/app.css"></head><body><script type="module" src="./assets/app.js"></script></body></html>'


@pytest.fixture
def dist(tmp_path: Path, monkeypatch) -> Path:
    """A stand-in for the built page (web/dist), so these tests do not depend on the real bundle."""
    root = tmp_path / "dist"
    (root / "assets").mkdir(parents=True)
    (root / "index.html").write_bytes(INDEX)
    (root / "assets" / "app.js").write_text("console.log('amika')", encoding="utf-8")
    (root / "assets" / "app.css").write_text("body{margin:0}", encoding="utf-8")
    (root / "manifest.webmanifest").write_text('{"name":"Amika"}', encoding="utf-8")
    (root / "sw.js").write_text("self.addEventListener('fetch',()=>{})", encoding="utf-8")
    (root / ".secret.txt").write_text("hidden", encoding="utf-8")
    (root / "notes.unknownkind").write_text("x", encoding="utf-8")
    monkeypatch.setattr(companion, "WEB_DIST", root)
    return root


@pytest.fixture
def make_app(settings, log_dir, clock, dist, monkeypatch):
    monkeypatch.setattr(bridge.pairing, "bridge_urls", lambda port, tailscale_url: list(URLS))  # no network lookups

    def make(peer: str = "127.0.0.1", base_url: str = HERE, features=None, **changes) -> TestClient:
        chosen = dataclasses.replace(settings, tailscale_url=URLS[2], **changes)
        logger = setup_logging(log_dir, [chosen.api_key], to_stdout=False)
        app = create_app(chosen, logger=logger, clock=clock, now=lambda: NOW, storage=Storage(None), features=features)
        return TestClient(app, client=(peer, 50000), base_url=base_url, follow_redirects=False)

    return make


@pytest.fixture
def pc(make_app) -> TestClient:
    """A browser on the PC itself."""
    return make_app()


# ---- the page and its files ----

def test_app_redirects_to_the_page_with_a_trailing_slash(pc):
    r = pc.get("/app")
    assert r.status_code == 307 and r.headers["location"] == "/app/"


def test_the_page_is_served_without_a_key_with_a_strict_csp(pc):
    r = pc.get("/app/")
    assert r.status_code == 200 and r.content == INDEX
    assert r.headers["content-type"].startswith("text/html")
    csp = r.headers["content-security-policy"]
    directives = dict(part.strip().split(" ", 1) for part in csp.split(";"))
    assert directives["default-src"] == "'none'"
    assert directives["script-src"] == "'self'" and directives["style-src"] == "'self'"
    assert directives["connect-src"] == "'self'" and directives["frame-ancestors"] == "'none'"
    assert directives["require-trusted-types-for"] == "'script'" and directives["trusted-types"] == "'none'"
    assert "unsafe" not in csp and "http" not in csp and "*" not in csp and "data:" not in csp
    assert r.headers["x-content-type-options"] == "nosniff" and r.headers["x-frame-options"] == "DENY"
    assert r.headers["referrer-policy"] == "no-referrer"
    assert "set-cookie" not in r.headers


@pytest.mark.parametrize("name,kind", [("assets/app.js", "text/javascript"), ("assets/app.css", "text/css"),
                                       ("manifest.webmanifest", "application/manifest+json"), ("sw.js", "text/javascript"),
                                       ("index.html", "text/html")])
def test_bundled_files_have_their_type_and_the_same_headers(pc, name, kind):
    r = pc.get(f"/app/{name}")
    assert r.status_code == 200 and r.headers["content-type"].startswith(kind)
    assert r.headers["content-security-policy"] == companion.CONTENT_SECURITY_POLICY
    assert r.headers["cache-control"] == "no-cache"
    assert ("service-worker-allowed" in r.headers) == (name == "sw.js")


def test_files_revalidate_with_an_etag(pc):
    first = pc.get("/app/assets/app.js")
    again = pc.get("/app/assets/app.js", headers={"If-None-Match": first.headers["etag"]})
    assert again.status_code == 304 and again.content == b""
    assert pc.get("/app/assets/app.js", headers={"If-None-Match": '"other"'}).status_code == 200


@pytest.mark.parametrize("path", ["/app/nope.js", "/app/.secret.txt", "/app/notes.unknownkind", "/app/assets/", "/app/assets",
                                  "/app/../main.py", "/app/%2e%2e/main.py", "/app/..%2f.env", "/app/assets/../../.env",
                                  "/app/assets/..%2f..%2f.env", "/app//etc/passwd", "/app/%2Fetc%2Fpasswd",
                                  "/app/assets%5c..%5c..%5cmain.py", "/app/index.html%00.js"])
def test_nothing_outside_the_bundle_is_ever_served(pc, path):
    r = pc.get(path)
    assert r.status_code in (404, 401), (path, r.status_code)  # 401: the path normalised to another, key-protected route
    assert b"BRIDGE_API_KEY" not in r.content and b"hidden" not in r.content and b"root:" not in r.content


def test_a_symlink_in_the_bundle_folder_is_not_served(make_app, dist, tmp_path):
    secret = tmp_path / "outside.txt"
    secret.write_text("outside the bundle", encoding="utf-8")
    try:
        os.symlink(secret, dist / "link.txt")
    except OSError:
        pytest.skip("no symlinks here")
    assert make_app().get("/app/link.txt").status_code == 404


def test_without_a_built_page_the_app_says_so_and_the_bridge_still_runs(make_app, dist):
    (dist / "index.html").unlink()
    client = make_app()
    assert client.get("/app/").status_code == 503 and client.get("/app/").json() == {"error": "app_not_built"}
    assert client.get("/health").status_code == 200
    assert client.get("/debug", headers={"X-API-Key": API_KEY}).json()["last_error_kind"] is None


def test_the_committed_bundle_is_what_the_bridge_serves_and_fits_the_csp():
    """The real web/dist (committed, because the PC has no Node): no inline script or style, nothing from another
    origin, and every file the page names exists."""
    root = Path(companion.__file__).resolve().parent.parent / "web" / "dist"
    if not (root / "index.html").is_file():
        pytest.skip("the page was never built: work stopped (D-52) before web/dist existed")
    files = companion.StaticFiles(root)
    assert files and len(files.files) < companion.MAX_FILES
    html = (root / "index.html").read_text(encoding="utf-8")
    assert not re.search(r"<script(?![^>]*\bsrc=)[^>]*>", html), "inline script"
    assert "<style" not in html and not re.search(r"\sstyle\s*=", html), "inline style"
    assert not re.search(r"\son[a-z]+\s*=", html), "inline event handler"
    for ref in re.findall(r'(?:src|href)="([^"]+)"', html):
        assert ref.startswith("./") and "//" not in ref, f"{ref} must be a relative, same-origin path"
        assert ref[2:] in files.files, f"index.html names {ref}, which is not in web/dist"
    for name, (data, _kind, _etag) in files.files.items():
        if name.endswith((".js", ".css", ".html", ".webmanifest")):
            text = data.decode("utf-8")
            for origin in re.findall(r"https?://[A-Za-z0-9.-]+", text):
                assert origin in ("http://www.w3.org",), f"{name} names another origin: {origin}"


# ---- D-51: same origin only ----

def test_the_pages_own_requests_reach_the_api(pc):
    r = pc.get("/hourly-digest", headers={"X-API-Key": API_KEY, "Sec-Fetch-Site": "same-origin"})
    assert r.status_code == 200
    r = pc.post("/talk", headers={"X-API-Key": API_KEY, **PAGE},
                json={"session_id": "web-1", "text": "hello", "context": {"time": "2026-12-01T15:00:00-05:00", "device": "pc"}})
    assert r.status_code == 200 and r.json()["text"]


@pytest.mark.parametrize("headers", [
    {"Sec-Fetch-Site": "cross-site", "Origin": "https://evil.example"},
    {"Sec-Fetch-Site": "same-site", "Origin": HERE},
    {"Sec-Fetch-Site": "same-origin", "Origin": "https://evil.example"},
    {"Sec-Fetch-Site": "same-origin", "Origin": "http://127.0.0.1:9999"},
    {"Sec-Fetch-Site": "same-origin", "Origin": "null"},
    {"Origin": HERE},  # a browser too old to send Sec-Fetch-Site, or a forged request
    {"Sec-Fetch-Site": "cross-site"},
])
def test_any_other_origin_is_still_refused_before_the_key_check(pc, headers):
    guard = pc.app.state.ctx.state["auth_guard"]
    for _ in range(MAX_FAILS + 2):
        r = pc.get("/hourly-digest", headers={"X-API-Key": "wrong", **headers})
        assert r.status_code == 403 and r.json() == {"error": "browser_request_refused"}
    assert not guard.is_blocked("127.0.0.1")  # D-30: a web page can never lock the user out
    assert pc.get("/app/", headers=headers).status_code == 403  # not even the page, inside another site


def test_dns_rebinding_is_refused_by_the_host_rule(make_app):
    """evil.example resolving to this PC: the browser calls it same-origin, the Host header gives it away."""
    client = make_app(base_url="http://evil.example:8000")
    same = {"Sec-Fetch-Site": "same-origin", "Origin": "http://evil.example:8000"}
    assert client.get("/hourly-digest", headers={"X-API-Key": API_KEY, **same}).status_code == 403
    assert client.post("/app/local-key", headers=same).status_code == 403
    assert client.get("/app/session", headers={"X-API-Key": API_KEY, **same}).status_code == 403


@pytest.mark.parametrize("base,origin", [
    ("http://192.168.1.20:8000", "http://192.168.1.20:8000"),  # the LAN address
    ("http://[fd7a:115c:a1e0::1]:8000", "http://[fd7a:115c:a1e0::1]:8000"),
    ("http://localhost:8000", "http://localhost:8000"),
    ("http://my-pc.tail1234.ts.net", "https://my-pc.tail1234.ts.net"),  # tailscale serve: https outside, http inside
    ("http://amika.home.arpa:8000", "http://amika.home.arpa:8000"),  # APP_ALLOWED_HOSTS
])
def test_the_bridges_own_names_are_allowed(make_app, base, origin):
    client = make_app(peer="192.168.1.50", base_url=base, app_hosts=("amika.home.arpa",))
    r = client.get("/hourly-digest", headers={"X-API-Key": API_KEY, "Sec-Fetch-Site": "same-origin", "Origin": origin})
    assert r.status_code == 200, r.text


def test_own_hosts_come_from_the_settings_and_this_pc(settings):
    hosts = OwnHosts(dataclasses.replace(settings, tailscale_url="https://pc.tail.ts.net", app_hosts=("nas.lan",)),
                     mdns=lambda: "My-PC.local", hostname=lambda: "My-PC")
    for ok in ("localhost:8000", "127.0.0.1", "[::1]:8000", "10.0.0.7:8000", "my-pc.local:8000", "MY-PC:8000", "pc.tail.ts.net",
               "nas.lan:8000"):
        assert hosts.allows(ok), ok
    for bad in ("evil.example", "localhost.evil.example", "my-pc.local.evil.example:8000", "", None, "127.0.0.1.nip.io"):
        assert not hosts.allows(bad), bad
    assert host_name("[::1]:8000") == "::1" and host_name("Example.COM:80") == "example.com"


def test_a_websocket_from_a_page_is_never_vouched_for(settings):
    hosts = OwnHosts(settings)
    scope = {"type": "websocket", "headers": [(b"host", b"127.0.0.1:8000"), (b"sec-fetch-site", b"same-origin"), (b"origin", HERE.encode())]}
    assert same_origin_problem(scope, hosts) == "not_http"
    scope["type"] = "http"
    assert same_origin_problem(scope, hosts) is None


def test_without_the_companion_feature_every_browser_request_is_refused_as_before(make_app):
    client = make_app(features=["bridge.hardening"])
    r = client.get("/hourly-digest", headers={"X-API-Key": API_KEY, **PAGE})
    assert r.status_code == 403 and r.json() == {"error": "browser_request_refused"}


def test_native_requests_are_untouched(pc):
    assert pc.get("/hourly-digest", headers={"X-API-Key": API_KEY}).status_code == 200
    assert pc.get("/hourly-digest").status_code == 401


# ---- the key hand-off on this PC ----

def test_the_page_on_this_pc_gets_the_key(pc, log_dir):
    r = pc.post("/app/local-key", headers=PAGE)
    assert r.status_code == 200 and r.json()["api_key"] == API_KEY and r.json()["bridge_name"]
    assert r.headers["cache-control"] == "no-store" and "set-cookie" not in r.headers
    log = read_log(log_dir)
    assert '"event": "paired"' in log and '"source": "local_page"' in log and API_KEY not in log


def test_the_key_hand_off_works_under_localhost_and_ipv6(make_app):
    for peer, base in (("127.0.0.1", "http://localhost:8000"), ("::1", "http://[::1]:8000")):
        r = make_app(peer=peer, base_url=base).post("/app/local-key", headers={"Sec-Fetch-Site": "same-origin", "Origin": base})
        assert r.status_code == 200, (base, r.text)


@pytest.mark.parametrize("peer,base,headers,why", [
    ("192.168.1.50", "http://192.168.1.20:8000", {"Sec-Fetch-Site": "same-origin", "Origin": "http://192.168.1.20:8000"}, "another device"),
    ("127.0.0.1", HERE, {**PAGE, "X-Forwarded-For": "203.0.113.9"}, "through a local proxy"),
    ("127.0.0.1", HERE, {**PAGE, "Forwarded": "for=203.0.113.9"}, "through a local proxy"),
    ("127.0.0.1", "http://192.168.1.20:8000", {"Sec-Fetch-Site": "same-origin", "Origin": "http://192.168.1.20:8000"}, "not a local name"),
    ("127.0.0.1", HERE, {"Sec-Fetch-Site": "none"}, "a typed URL or a script, not the page"),
    ("127.0.0.1", HERE, {}, "no browser headers"),
    ("127.0.0.1", HERE, {"Sec-Fetch-Site": "same-origin"}, "no Origin"),
    ("127.0.0.1", HERE, {"Sec-Fetch-Site": "same-origin", "Origin": "https://127.0.0.1:8000"}, "another scheme"),
    ("127.0.0.1", HERE, {"Sec-Fetch-Site": "same-origin", "Origin": "http://localhost:8000"}, "another local origin"),
])
def test_the_key_is_handed_to_nothing_else(make_app, peer, base, headers, why):
    for path in ("/app/local-key", "/app/pair-code"):
        r = make_app(peer=peer, base_url=base).post(path, headers=headers)
        assert r.status_code == 403, (why, path, r.text)
        assert API_KEY not in r.text and "token" not in r.text and "pair=" not in r.text


def test_the_hand_off_routes_are_post_only(pc):
    assert pc.get("/app/local-key", headers={"Sec-Fetch-Site": "same-origin"}).status_code in (404, 405)
    assert pc.get("/app/pair-code", headers={"Sec-Fetch-Site": "same-origin"}).status_code in (404, 405)


def test_during_a_key_rotation_the_page_gets_the_key_that_will_stay(make_app):
    client = make_app(api_key_next="next-key-" + "z" * 40)
    assert client.post("/app/local-key", headers=PAGE).json()["api_key"] == "next-key-" + "z" * 40


# ---- pairing the iPhone's browser ----

def test_pair_code_gives_one_link_per_address_with_the_token_in_the_fragment(pc):
    r = pc.post("/app/pair-code", headers=PAGE)
    assert r.status_code == 200 and r.headers["cache-control"] == "no-store"
    body = r.json()
    assert [link["kind"] for link in body["links"]] == ["lan", "name", "tailscale"]
    assert [link["secure"] for link in body["links"]] == [False, False, True]
    tokens = set()
    for link, base in zip(body["links"], URLS):
        assert link["url"].startswith(f"{base}/app/#pair=")
        tokens.add(link["url"].split("#pair=")[1])
        size = len(link["qr"])
        assert size >= 29 and all(len(row) == size and set(row) <= {"0", "1"} for row in link["qr"])
        assert set(link["qr"][0]) == {"0"} and set(row[0] for row in link["qr"]) == {"0"}  # the quiet zone
    assert len(tokens) == 1 and API_KEY not in json.dumps(body)
    assert body["expires_at"].startswith("2026-12-01T15:05:00")


def test_the_link_pairs_a_phone_once(pc):
    token = pc.post("/app/pair-code", headers=PAGE).json()["links"][0]["url"].split("#pair=")[1]
    phone = TestClient(pc.app, client=("192.168.1.50", 50001), base_url="http://192.168.1.20:8000")
    page = {"Sec-Fetch-Site": "same-origin", "Origin": "http://192.168.1.20:8000"}
    first = phone.post("/pair/verify", json={"token": token, "device_name": "iPhone browser"}, headers=page)
    assert first.status_code == 200 and first.json()["api_key"] == API_KEY
    assert phone.post("/pair/verify", json={"token": token}, headers=page).status_code == 401
    assert phone.get("/app/session", headers={"X-API-Key": API_KEY, **page}).status_code == 200


def test_the_token_is_never_logged(pc, log_dir):
    token = pc.post("/app/pair-code", headers=PAGE).json()["links"][0]["url"].split("#pair=")[1]
    log = read_log(log_dir)
    assert token not in log and '"event": "pair_issued"' in log and '"source": "companion_app"' in log


# ---- the session and Delete All ----

def test_session_needs_the_key_and_says_what_this_bridge_has(pc):
    assert pc.get("/app/session", headers=PAGE).status_code == 401
    r = pc.get("/app/session", headers={"X-API-Key": API_KEY, **PAGE})
    assert r.status_code == 200 and r.headers["cache-control"] == "no-store"
    body = r.json()
    assert body["bridge_name"] and body["version"] and len(body["epoch"]) >= 12
    assert body["features"]["approvals"] is True and body["features"]["hourly_clip"] is True
    assert set(body["features"]) == {"journal", "weather", "art", "approvals", "jobs", "hourly_clip", "audio_16k"}
    paths = {route.path for route in pc.app.routes}
    assert body["features"]["journal"] == ("/journal" in paths) and body["features"]["art"] == ("/art/manifest" in paths)


def test_delete_all_changes_the_epoch_so_every_browser_signs_out(pc):
    headers = {"X-API-Key": API_KEY, **PAGE}
    before = pc.get("/app/session", headers=headers).json()["epoch"]
    assert pc.get("/app/session", headers=headers).json()["epoch"] == before
    refused = pc.request("DELETE", "/data", headers=headers, json={"confirm": "delete"})
    assert refused.status_code == 400 and pc.get("/app/session", headers=headers).json()["epoch"] == before
    done = pc.request("DELETE", "/data", headers=headers, json={"confirm": "DELETE"})
    assert done.status_code == 200 and done.json()["counts"]["companion_app"] == 0
    after = pc.get("/app/session", headers=headers).json()["epoch"]
    assert after != before and pc.get("/app/session", headers=headers).json()["epoch"] == after


def test_the_epoch_survives_a_restart(settings, log_dir, clock, dist, tmp_path):
    db = tmp_path / "bridge.db"
    seen = []
    for _ in range(2):
        logger = setup_logging(log_dir, [settings.api_key], to_stdout=False)
        storage = Storage(db)
        app = create_app(settings, logger=logger, clock=clock, now=lambda: NOW, storage=storage)
        client = TestClient(app, client=("127.0.0.1", 50000), base_url=HERE)
        seen.append(client.get("/app/session", headers={"X-API-Key": API_KEY}).json()["epoch"])
        storage._conn.close()
    assert seen[0] == seen[1]


def test_the_store_is_registered_and_holds_no_user_data(pc):
    ctx = pc.app.state.ctx
    assert "companion_app" in ctx.storage.store_names
    pc.get("/app/session", headers={"X-API-Key": API_KEY})
    rows = ctx.storage.query("SELECT key FROM companion_app")
    assert [r[0] for r in rows] == ["epoch"]
    assert pc.get("/debug", headers={"X-API-Key": API_KEY}).status_code == 200

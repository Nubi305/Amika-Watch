"""Pair by QR (docs/V15_DESIGN.md section 4). Every rule of the contract has a test here."""
from __future__ import annotations

import io
import re
import subprocess
from datetime import timedelta
from urllib.parse import parse_qs, unquote, urlsplit

import pytest
from fastapi.testclient import TestClient

from bridge.app import create_app
from bridge.config import ConfigError, load_settings
from bridge.logging_setup import setup_logging
from bridge.pairing import PairingService, bridge_urls, build_payload, mac_lan_ipv4s, qr_text, terminal_block
from bridge.storage import Storage
from conftest import API_KEY, NOW, read_log

URLS = ["http://192.168.1.20:8000", "http://amika-pc.local:8000", "https://amika-pc.tail1.ts.net"]
LOCAL = {"host": "127.0.0.1:8000"}


class Now:
    def __init__(self):
        self.t = NOW

    def __call__(self):
        return self.t


@pytest.fixture
def now() -> Now:
    return Now()


@pytest.fixture
def pair_app(settings, log_dir, clock, now):
    """The app with only the pairing feature, a movable clock and fixed URLs (no network lookups)."""
    def make(peer: str = "127.0.0.1") -> TestClient:
        logger = setup_logging(log_dir, [settings.api_key], to_stdout=False)
        app = create_app(settings, logger=logger, clock=clock, now=now, storage=Storage(None), features=[])
        app.state.ctx.state["pairing_urls"] = lambda: list(URLS)
        import bridge.pairing

        bridge.pairing.register(app, app.state.ctx)
        return TestClient(app, client=(peer, 50000), base_url="http://127.0.0.1:8000")

    return make


def issue_token(client: TestClient) -> str:
    """Shows the page (as the PC's browser) and reads the live token back from the service: the page holds it
    only inside the QR drawing."""
    assert client.get("/pair", headers=LOCAL).status_code == 200
    service = client.app.state.ctx.state["pairing"]
    return service._ticket.token


# --- payload -------------------------------------------------------------------------------------------------


def test_payload_has_the_contract_shape_and_never_the_api_key():
    service = PairingService(API_KEY, "Rod's PC, desk", lambda: list(URLS), lambda: NOW, 300)
    payload, expires = service.issue()
    assert API_KEY not in payload
    assert expires == NOW + timedelta(seconds=300)
    parts = urlsplit(payload)
    assert (parts.scheme, parts.netloc) == ("amika", "pair")
    query = parse_qs(parts.query)
    assert query["v"] == ["1"]
    assert query["n"] == ["Rod's PC, desk"]  # the comma is encoded, so it cannot split fields
    assert "%2C" in payload.split("&n=")[1].split("&")[0]
    assert [unquote(u) for u in query["u"][0].split(",")] == URLS
    token = query["t"][0]
    assert re.fullmatch(r"[A-Za-z0-9_-]{22}", token)  # 16 random bytes, base64url: 128 bits


def test_tokens_are_fresh_each_time():
    service = PairingService(API_KEY, "pc", lambda: list(URLS), lambda: NOW, 300)
    tokens = {parse_qs(urlsplit(service.issue()[0]).query)["t"][0] for _ in range(50)}
    assert len(tokens) == 50


def test_build_payload_encodes_ampersands():
    payload = build_payload("A&B", ["http://x:1"], "tok")
    assert parse_qs(urlsplit(payload).query)["n"] == ["A&B"]


def test_urls_in_order_lan_then_local_then_tailscale_and_no_duplicates():
    urls = bridge_urls(8000, "http://pc.ts.net:8000/", lan=lambda: "192.168.1.20", mdns=lambda: "pc.local",
                       interfaces=lambda: [])
    assert urls == ["http://192.168.1.20:8000", "http://pc.local:8000", "http://pc.ts.net:8000"]
    assert bridge_urls(8000, None, lan=lambda: None, mdns=lambda: None, interfaces=lambda: []) == []


def test_a_mac_on_a_vpn_offers_its_wifi_address_before_the_vpn_address_the_route_probe_finds():
    # The route probe follows the VPN's default route (a utun address the iPhone cannot reach); the Wi-Fi
    # address read from en0 comes first, and the VPN address stays as a later try.
    urls = bridge_urls(8000, None, lan=lambda: "10.5.0.2", mdns=lambda: "mac.local",
                       interfaces=lambda: ["10.40.41.195"])
    assert urls == ["http://10.40.41.195:8000", "http://10.5.0.2:8000", "http://mac.local:8000"]
    # Without a VPN the probe finds the same Wi-Fi address: listed once.
    urls = bridge_urls(8000, None, lan=lambda: "10.40.41.195", mdns=lambda: None, interfaces=lambda: ["10.40.41.195"])
    assert urls == ["http://10.40.41.195:8000"]


def test_mac_lan_ipv4s_reads_en0_then_en1_with_ipconfig_and_only_on_a_mac():
    calls = []

    def fake_run(argv, **kwargs):
        calls.append(argv)
        out = {"en0": "10.40.41.195\n", "en1": ""}[argv[-1]]
        return subprocess.CompletedProcess(argv, 0 if out else 1, stdout=out, stderr="")

    assert mac_lan_ipv4s(run=fake_run, platform="darwin") == ["10.40.41.195"]
    assert calls == [["/usr/sbin/ipconfig", "getifaddr", "en0"], ["/usr/sbin/ipconfig", "getifaddr", "en1"]]
    calls.clear()
    assert mac_lan_ipv4s(run=fake_run, platform="linux") == []
    assert calls == []


def test_mac_lan_ipv4s_skips_loopback_and_survives_a_missing_or_hung_ipconfig():
    def loopback(argv, **kwargs):
        return subprocess.CompletedProcess(argv, 0, stdout="127.0.0.1\n", stderr="")

    def missing(argv, **kwargs):
        raise FileNotFoundError("ipconfig")

    def hung(argv, **kwargs):
        raise subprocess.TimeoutExpired(argv, 2)

    assert mac_lan_ipv4s(run=loopback, platform="darwin") == []
    assert mac_lan_ipv4s(run=missing, platform="darwin") == []
    assert mac_lan_ipv4s(run=hung, platform="darwin") == []


def test_qr_text_renders_for_a_terminal():
    text = qr_text(build_payload("pc", URLS, "t" * 22))
    assert len(text.splitlines()) > 10 and "t" * 22 not in text


def test_terminal_block_shows_urls_but_not_the_token_or_key():
    service = PairingService(API_KEY, "pc", lambda: list(URLS), lambda: NOW, 300)
    block = terminal_block(service)
    assert API_KEY not in block and service._ticket.token not in block
    assert all(u in block for u in URLS) and "one use" in block


# --- GET /pair is for this PC only ---------------------------------------------------------------------------


def test_pair_page_serves_an_inline_svg_qr_to_loopback(pair_app):
    client = pair_app()
    page = client.get("/pair", headers=LOCAL)
    assert page.status_code == 200
    assert "<svg" in page.text and "</svg>" in page.text and "<img" not in page.text
    assert API_KEY not in page.text
    assert page.headers["cache-control"] == "no-store"
    assert all(u in page.text for u in URLS)


def test_pair_page_works_over_ipv6_loopback(pair_app):
    assert pair_app("::1").get("/pair", headers={"host": "[::1]:8000"}).status_code == 200
    assert pair_app().get("/pair", headers={"host": "localhost:8000"}).status_code == 200


@pytest.mark.parametrize("peer", ["192.168.1.50", "100.101.102.103", "10.0.0.2", "testclient"])
def test_pair_page_refuses_other_machines(pair_app, peer):
    response = pair_app(peer).get("/pair", headers=LOCAL)
    assert response.status_code == 403 and response.json() == {"error": "pair_only_on_this_pc"}
    assert "<svg" not in response.text


@pytest.mark.parametrize("header", ["X-Forwarded-For", "X-Real-IP"])
def test_x_forwarded_for_is_never_trusted_from_a_lan_client(pair_app, header):
    assert pair_app("192.168.1.50").get("/pair", headers={**LOCAL, header: "127.0.0.1"}).status_code == 403


@pytest.mark.parametrize("headers", [{"X-Forwarded-For": "192.168.1.50"}, {"Forwarded": "for=192.168.1.50"},
                                     {"X-Forwarded-Host": "pc.ts.net"}])
def test_a_local_proxy_forwarding_a_remote_caller_is_refused(pair_app, headers):
    """`tailscale serve` or a reverse proxy connects from 127.0.0.1 on behalf of someone else."""
    assert pair_app().get("/pair", headers={**LOCAL, **headers}).status_code == 403


def test_another_website_in_the_pc_browser_cannot_read_the_code(pair_app):
    client = pair_app()
    assert client.get("/pair", headers={**LOCAL, "Origin": "https://evil.example"}).status_code == 403
    assert client.get("/pair", headers={**LOCAL, "Sec-Fetch-Site": "cross-site"}).status_code == 403
    assert client.get("/pair", headers={**LOCAL, "Sec-Fetch-Site": "none"}).status_code == 200


def test_dns_rebinding_host_is_refused(pair_app):
    assert pair_app().get("/pair", headers={"host": "evil.example:8000"}).status_code == 403


def test_pair_txt_is_loopback_only_too(pair_app):
    assert pair_app().get("/pair.txt", headers=LOCAL).status_code == 200
    assert pair_app("192.168.1.50").get("/pair.txt", headers=LOCAL).status_code == 403


def test_pair_local_gives_an_app_on_this_computer_a_one_time_link(pair_app, log_dir):
    client = pair_app()
    response = client.get("/pair/local", headers=LOCAL)
    assert response.status_code == 200 and response.headers["cache-control"] == "no-store"
    body = response.json()
    assert set(body) == {"link", "expires_at"} and body["link"].startswith("amika://pair?")
    assert "k" * 40 not in response.text, "the API key is never in the link"
    token = parse_qs(urlsplit(body["link"]).query)["t"][0]
    verified = client.post("/pair/verify", json={"token": token, "device_name": "Mac"})
    assert verified.status_code == 200 and verified.json()["api_key"]
    assert client.post("/pair/verify", json={"token": token, "device_name": "Mac"}).status_code == 401, "one use"
    assert token not in read_log(log_dir)


def test_pair_local_is_refused_to_other_machines_and_to_browsers(pair_app):
    assert pair_app("192.168.1.50").get("/pair/local", headers=LOCAL).status_code == 403
    assert pair_app().get("/pair/local", headers={"host": "evil.example:8000"}).status_code == 403
    assert pair_app().get("/pair/local", headers={**LOCAL, "origin": "http://127.0.0.1:8000"}).status_code == 403
    for site in ("same-origin", "none", "cross-site"):
        assert pair_app().get("/pair/local", headers={**LOCAL, "sec-fetch-site": site}).status_code == 403, site


def test_refusals_are_logged_without_the_ip(pair_app, log_dir):
    pair_app("192.168.1.50").get("/pair", headers=LOCAL)
    log = read_log(log_dir)
    assert '"event": "pair_refused"' in log and "192.168.1.50" not in log


# --- POST /pair/verify ----------------------------------------------------------------------------------------


def test_verify_gives_the_key_once_then_the_token_is_dead(pair_app, log_dir):
    client = pair_app()
    token = issue_token(client)
    phone = TestClient(client.app, client=("192.168.1.50", 50001))
    first = phone.post("/pair/verify", json={"token": token, "device_name": "Rod's iPhone"})
    assert first.status_code == 200
    assert first.json() == {"api_key": API_KEY, "bridge_name": client.app.state.ctx.state["pairing"].name, "urls": URLS}
    again = phone.post("/pair/verify", json={"token": token, "device_name": "Rod's iPhone"})
    assert again.status_code == 401 and again.json() == {"error": "invalid_token"}
    log = read_log(log_dir)
    assert API_KEY not in log and token not in log and "Rod's iPhone" not in log and '"event": "paired"' in log


def test_token_expires_after_five_minutes(pair_app, now):
    client = pair_app()
    token = issue_token(client)
    now.t = NOW + timedelta(seconds=300)
    assert TestClient(client.app, client=("192.168.1.50", 1)).post("/pair/verify", json={"token": token}).status_code == 401


def test_token_valid_just_before_expiry(pair_app, now):
    client = pair_app()
    token = issue_token(client)
    now.t = NOW + timedelta(seconds=299)
    assert TestClient(client.app, client=("192.168.1.50", 1)).post("/pair/verify", json={"token": token}).status_code == 200


def test_showing_the_page_again_replaces_the_old_token(pair_app):
    client = pair_app()
    old = issue_token(client)
    new = issue_token(client)
    phone = TestClient(client.app, client=("192.168.1.50", 1))
    assert phone.post("/pair/verify", json={"token": old}).status_code == 401
    assert phone.post("/pair/verify", json={"token": new}).status_code == 200


def test_verify_without_any_code_shown_is_refused(pair_app):
    assert pair_app("192.168.1.50").post("/pair/verify", json={"token": "x" * 22}).status_code == 401


def test_wrong_tokens_hit_the_wrong_key_lockout(pair_app, clock):
    client = pair_app()
    token = issue_token(client)
    phone = TestClient(client.app, client=("192.168.1.50", 1))
    for _ in range(9):
        assert phone.post("/pair/verify", json={"token": "wrong"}).status_code == 401
    assert phone.post("/pair/verify", json={"token": "wrong"}).status_code == 429
    # Blocked: even the right token is refused now, and so are API-key routes.
    assert phone.post("/pair/verify", json={"token": token}).status_code == 429
    assert phone.get("/hourly-digest", headers={"X-API-Key": API_KEY}).status_code == 429
    clock.t += 601
    assert phone.post("/pair/verify", json={"token": token}).status_code == 200


def test_wrong_keys_and_wrong_tokens_share_one_counter(pair_app):
    client = pair_app()
    issue_token(client)
    phone = TestClient(client.app, client=("192.168.1.50", 1))
    for _ in range(5):
        assert phone.get("/hourly-digest", headers={"X-API-Key": "nope"}).status_code == 401
    for _ in range(4):
        assert phone.post("/pair/verify", json={"token": "wrong"}).status_code == 401
    assert phone.post("/pair/verify", json={"token": "wrong"}).status_code == 429


def test_verify_rejects_bad_bodies_without_echoing_them(pair_app):
    phone = pair_app("192.168.1.50")
    response = phone.post("/pair/verify", json={"token": "", "device_name": "x" * 65})
    assert response.status_code == 422 and "xxxx" not in response.text


# --- config and main.py --pair --------------------------------------------------------------------------------


def test_pairing_settings_load_and_validate(log_dir):
    base = {"BRIDGE_API_KEY": API_KEY, "BRIDGE_LOG_DIR": str(log_dir)}
    s = load_settings({**base, "BRIDGE_NAME": "Desk PC", "PAIRING_TTL_S": "120", "TAILSCALE_URL": "https://pc.ts.net/"})
    assert (s.bridge_name, s.pairing_ttl_s, s.tailscale_url) == ("Desk PC", 120, "https://pc.ts.net")
    defaults = load_settings(base)
    assert (defaults.bridge_name, defaults.pairing_ttl_s, defaults.tailscale_url) == ("", 300, None)
    with pytest.raises(ConfigError) as bad:
        load_settings({**base, "PAIRING_TTL_S": "5", "TAILSCALE_URL": "http://pc.ts.net:8000"})
    assert len(bad.value.problems) == 2


def test_main_pair_prints_the_qr_from_this_process_or_the_running_bridge(monkeypatch, tmp_path):
    monkeypatch.setenv("BRIDGE_API_KEY", "k" * 40)
    monkeypatch.setenv("BRIDGE_DB_PATH", str(tmp_path / "bridge.db"))
    monkeypatch.setenv("BRIDGE_LOG_DIR", str(tmp_path / "logs"))
    import main

    out = io.StringIO()
    assert main.pair_in_terminal(["main.py"], running=False, out=out) and out.getvalue() == ""
    assert main.pair_in_terminal(["main.py", "--pair"], running=False, out=out)
    assert "Pair Bridge" in out.getvalue() and "k" * 40 not in out.getvalue()

    asked = []
    out = io.StringIO()
    assert main.pair_in_terminal(["main.py", "--pair"], running=True, out=out, fetch=lambda url: asked.append(url) or "QR")
    assert asked == [f"http://127.0.0.1:{main.settings.port}/pair.txt"] and out.getvalue().strip() == "QR"

    def down(url):
        raise OSError("refused")

    assert main.pair_in_terminal(["main.py", "--pair"], running=True, out=io.StringIO(), fetch=down) is False


def test_pairing_is_registered_in_features():
    from bridge.features import FEATURES

    assert "bridge.pairing" in FEATURES


def test_contract_fixtures_for_the_iphone(pair_app):
    """Golden files decoded by AmikaCore's PairingTests (UPDATE_FIXTURES=1 to regenerate)."""
    from test_contract import check

    from bridge.pairing import PairVerifyRequest

    client = pair_app()
    token = issue_token(client)
    request = {"token": token, "device_name": "iPhone"}
    assert PairVerifyRequest.model_validate(request).model_dump() == request
    body = TestClient(client.app, client=("192.168.1.50", 1)).post("/pair/verify", json=request).json()
    check("pair_verify_request.json", {**request, "token": "AAAAAAAAAAAAAAAAAAAAAA"})
    check("pair_verify_response.json", {**body, "api_key": "test-key-for-fixture-" + "x" * 20, "bridge_name": "Desk PC"})
    check("pair_invalid_token.json", TestClient(client.app, client=("192.168.1.50", 1)).post("/pair/verify", json=request).json())
    payload = build_payload("Desk PC", URLS, "AAAAAAAAAAAAAAAAAAAAAA")
    check("pair_payload.json", {"payload": payload, "name": "Desk PC", "urls": URLS, "token": "AAAAAAAAAAAAAAAAAAAAAA"})


def test_pairing_hands_out_the_key_in_use_after_a_rotation(pair_app):
    """Key rotation (bridge/keys.py): the next key while switching over, the new current key after."""
    client = pair_app()
    guard = client.app.state.ctx.state["auth_guard"]
    phone = TestClient(client.app, client=("192.168.1.50", 1))
    new_key = "rotated-key-" + "y" * 40
    guard.set_keys(API_KEY, new_key)
    assert phone.post("/pair/verify", json={"token": issue_token(client)}).json()["api_key"] == new_key
    guard.set_keys(new_key)
    body = phone.post("/pair/verify", json={"token": issue_token(client)}).json()
    assert body["api_key"] == new_key and API_KEY not in str(body)


def test_main_pair_explains_a_bridge_bound_to_one_lan_address(monkeypatch, tmp_path, capsys):
    """Review finding 5: with BRIDGE_HOST set to one LAN address, /pair (loopback only) cannot be reached; say so
    instead of 'no Bridge answered', and do not try the fetch."""
    monkeypatch.setenv("BRIDGE_API_KEY", "k" * 40)
    monkeypatch.setenv("BRIDGE_DB_PATH", str(tmp_path / "bridge.db"))
    monkeypatch.setenv("BRIDGE_LOG_DIR", str(tmp_path / "logs"))
    import main

    asked = []
    ok = main.pair_in_terminal(["main.py", "--pair"], running=True, out=io.StringIO(), host="192.168.1.20",
                               fetch=lambda url: asked.append(url) or "QR")
    assert ok is False and asked == []
    assert "BRIDGE_HOST is 192.168.1.20" in capsys.readouterr().err
    assert main.pair_in_terminal(["main.py", "--pair"], running=True, out=io.StringIO(), host="0.0.0.0",
                                 fetch=lambda url: "QR")


def test_the_qr_offers_the_lan_address_first_and_the_tailnet_https_url_after_it():
    urls = bridge_urls(8000, "https://my-pc.tail1234.ts.net", lan=lambda: "192.168.1.20", mdns=lambda: None,
                       interfaces=lambda: [])
    assert urls == ["http://192.168.1.20:8000", "https://my-pc.tail1234.ts.net"]
    payload = build_payload("Desk PC", urls, "t" * 32)
    assert "192.168.1.20" in payload and "my-pc.tail1234.ts.net" in payload

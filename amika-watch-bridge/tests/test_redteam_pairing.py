"""Red team: QR pairing tokens (docs/V15_DESIGN.md section 4). A token buys the API key, so: no replay, no brute force
within its 5 minutes, never from another machine's browser, never in a log."""
from __future__ import annotations

import asyncio
from datetime import timedelta

import httpx
import pytest

from conftest import API_KEY, read_log
from bridge.auth import BLOCK_S, MAX_FAILS
from test_pairing import LOCAL, issue_token, now, pair_app  # noqa: F401 (fixtures)


def verify(client, token, **headers):
    return client.post("/pair/verify", json={"token": token, "device_name": "iPhone"}, headers=headers)


def test_a_token_works_once_even_from_two_devices_at_the_same_moment(pair_app):
    client = pair_app()
    token = issue_token(client)

    async def race():
        transport = httpx.ASGITransport(app=client.app, client=("192.168.1.20", 4000))
        async with httpx.AsyncClient(transport=transport, base_url="http://bridge") as http:
            return await asyncio.gather(*(http.post("/pair/verify", json={"token": token}) for _ in range(8)))

    codes = sorted(r.status_code for r in asyncio.run(race()))
    assert codes == [200] + [401] * 7


def test_a_used_token_stays_dead_after_new_codes_are_shown(pair_app):
    client = pair_app()
    token = issue_token(client)
    assert verify(client, token).status_code == 200
    issue_token(client)
    assert verify(client, token).status_code == 401


def loopback(client):
    from fastapi.testclient import TestClient

    return TestClient(client.app, client=("127.0.0.1", 5000), base_url="http://127.0.0.1:8000")


def test_brute_force_is_blocked_long_before_and_beyond_the_tokens_life(pair_app, clock, now):
    attacker = pair_app("192.168.1.66")
    token = issue_token(loopback(attacker))
    codes = [verify(attacker, f"guess{i:017d}").status_code for i in range(MAX_FAILS)]
    assert codes == [401] * (MAX_FAILS - 1) + [429]
    assert verify(attacker, token).status_code == 429  # even the right token, while blocked
    clock.t += BLOCK_S
    now.t += timedelta(seconds=BLOCK_S)
    assert verify(attacker, token).status_code == 401  # by then the token itself is dead (5 minutes)


def test_wrong_guesses_do_not_burn_the_real_token(pair_app):
    attacker = pair_app("192.168.1.66")
    token = issue_token(loopback(attacker))
    for i in range(MAX_FAILS - 1):
        verify(attacker, f"guess{i:017d}")
    phone = TestClientFor(attacker, "192.168.1.20")
    assert verify(phone, token).status_code == 200


def TestClientFor(client, peer):  # noqa: N802 - reads like the class it builds
    from fastapi.testclient import TestClient

    return TestClient(client.app, client=(peer, 5000))


def test_a_token_has_128_bits_and_a_fresh_one_each_time(pair_app):
    client = pair_app()
    tokens = {issue_token(client) for _ in range(20)}
    assert len(tokens) == 20 and all(len(t) >= 22 for t in tokens)  # token_urlsafe(16): 16 random bytes


def test_a_web_page_cannot_redeem_or_burn_guesses(pair_app):
    import bridge.hardening

    client = pair_app("192.168.1.20")
    bridge.hardening.register(client.app, client.app.state.ctx)  # the full app has it (FEATURES); this one is minimal
    token = issue_token(loopback(client))
    for _ in range(MAX_FAILS + 1):
        r = verify(client, "x" * 22, Origin="https://evil.example")
        assert r.status_code == 403
    assert verify(client, token, **{"Sec-Fetch-Site": "cross-site"}).status_code == 403
    assert verify(client, token).status_code == 200  # the phone was never locked out, the token never used


@pytest.mark.parametrize("token", ["", " ", "x" * 129, "é" * 22, "\x00" * 22, "../" * 10, None, 12345])
def test_odd_tokens_are_refused_cleanly(pair_app, token):
    client = pair_app()
    issue_token(client)
    r = client.post("/pair/verify", json={"token": token})
    assert r.status_code in (401, 422) and API_KEY not in r.text


def test_the_key_and_token_never_reach_the_log_or_the_page_text(pair_app, log_dir):
    client = pair_app()
    page = client.get("/pair", headers=LOCAL).text
    token = client.app.state.ctx.state["pairing"]._ticket.token
    assert API_KEY not in page and token not in page  # the token is only inside the QR drawing
    answer = verify(client, token)
    assert answer.json()["api_key"] == API_KEY and answer.headers["cache-control"] == "no-store"
    log = read_log(log_dir)
    assert API_KEY not in log and token not in log


def test_another_machine_cannot_get_a_code(pair_app):
    for peer in ("192.168.1.66", "100.101.102.103", "fe80::1", "::ffff:127.0.0.1"):
        client = pair_app(peer)
        assert client.get("/pair", headers=LOCAL).status_code == 403
        assert client.get("/pair.txt", headers=LOCAL).status_code == 403

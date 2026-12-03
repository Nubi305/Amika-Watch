import asyncio

import httpx
import pytest
from cryptography.fernet import Fernet

from conftest import NOW
from mail_fakes import ACCESS, REFRESH, TOKEN_KEY, USER, record
from bridge.config import ConfigError, load_settings
from bridge.storage import Storage
from bridge.tokens import GoogleRefresher, MicrosoftRefresher, RefreshRejected, RefreshUnavailable, TokenKeyError, TokenStore

GOOD = {"BRIDGE_API_KEY": "k" * 32}


def problems(env):
    with pytest.raises(ConfigError) as caught:
        load_settings(env)
    return " ".join(caught.value.problems)


# ---- config ----

def test_no_mail_is_the_default_and_needs_no_token_key():
    s = load_settings(GOOD)  # mail-truth: no made-up mail by default; mock is asked for by name (tests, development)
    assert s.digest_mode == "none" and s.bridge_token_key == "" and s.outlook_tenant == "common"
    assert load_settings({**GOOD, "DIGEST_MODE": "mock"}).digest_mode == "mock"


def test_live_mode_refuses_to_start_without_a_token_key():
    text = problems({**GOOD, "DIGEST_MODE": "live"})
    assert "DIGEST_MODE=live" in text and "BRIDGE_TOKEN_KEY is missing" in text and "Fernet.generate_key()" in text


def test_token_key_must_be_a_fernet_key():
    assert "not a valid key" in problems({**GOOD, "DIGEST_MODE": "live", "BRIDGE_TOKEN_KEY": "password123"})
    assert "not a valid key" in problems({**GOOD, "BRIDGE_TOKEN_KEY": "short"})
    s = load_settings({**GOOD, "DIGEST_MODE": "LIVE", "BRIDGE_TOKEN_KEY": TOKEN_KEY, "OUTLOOK_TENANT": "consumers"})
    assert s.digest_mode == "live" and s.outlook_tenant == "consumers"
    assert TOKEN_KEY not in repr(s)


def test_other_digest_settings_are_checked():
    assert "not one of" in problems({**GOOD, "DIGEST_MODE": "imap"})
    assert "go together" in problems({**GOOD, "GMAIL_CLIENT_ID": "abc.apps.googleusercontent.com"})


# ---- the encrypted store ----

def test_tokens_are_encrypted_at_rest(tmp_path):
    storage = Storage(tmp_path / "bridge.db")
    store = TokenStore(storage, TOKEN_KEY, lambda: NOW)
    store.save("gmail", record(NOW))
    raw = bytes(storage.query("SELECT ciphertext FROM mail_tokens WHERE source = 'gmail'")[0]["ciphertext"])
    for secret in (ACCESS, REFRESH, USER):
        assert secret.encode() not in raw
    storage.close()
    on_disk = (tmp_path / "bridge.db").read_bytes() + b"".join(p.read_bytes() for p in tmp_path.glob("bridge.db-*"))
    assert ACCESS.encode() not in on_disk and REFRESH.encode() not in on_disk
    again = TokenStore(Storage(tmp_path / "bridge.db"), TOKEN_KEY, lambda: NOW).load("gmail")
    assert again.access_token == ACCESS and again.refresh_token == REFRESH and again.account_email == USER


def test_a_different_key_cannot_read_them_and_reads_as_disconnected():
    storage = Storage(None)
    TokenStore(storage, TOKEN_KEY, lambda: NOW).save("outlook", record(NOW))
    other = TokenStore(storage, Fernet.generate_key().decode(), lambda: NOW)
    assert other.load("outlook") is None and other.status("outlook") == "disconnected"


def test_store_refuses_a_missing_key_with_the_how_to():
    with pytest.raises(TokenKeyError) as caught:
        TokenStore(Storage(None), "", lambda: NOW)
    assert "Fernet.generate_key()" in str(caught.value)


def test_status_and_delete():
    store = TokenStore(Storage(None), TOKEN_KEY, lambda: NOW)
    assert store.status("gmail") == "not_connected"
    store.save("gmail", record(NOW))
    store.set_status("gmail", "disconnected")
    assert store.status("gmail") == "disconnected"
    assert store.delete("gmail") and not store.delete("gmail")
    with pytest.raises(ValueError):
        store.save("yahoo", record(NOW))


def test_token_record_repr_hides_tokens():
    text = repr(record(NOW))
    assert ACCESS not in text and REFRESH not in text and USER in text


# ---- refresh ----

def refresh_with(refresher_cls, handler, *args):
    transport = httpx.MockTransport(handler)
    return asyncio.run(refresher_cls(*args, transport=transport).refresh(record(NOW, expires_in=-1), NOW.timestamp()))


def test_google_refresh_keeps_the_refresh_token_when_none_comes_back():
    seen = []

    def handler(request):
        seen.append(request.content.decode())
        return httpx.Response(200, json={"access_token": "new-access", "expires_in": 100})

    fresh = refresh_with(GoogleRefresher, handler, "cid", "secret")
    assert fresh.access_token == "new-access" and fresh.refresh_token == REFRESH and fresh.expires_at == NOW.timestamp() + 100
    assert "client_secret=secret" in seen[0] and "grant_type=refresh_token" in seen[0]


@pytest.mark.parametrize("status,body,error", [
    (400, {"error": "invalid_grant", "error_description": "Bad Request with secret stuff"}, RefreshRejected),
    (401, {"error": "invalid_client"}, RefreshRejected),
    (503, {}, RefreshUnavailable),
    (200, {"no": "token"}, RefreshUnavailable),
    # Throttling and "try later" are temporary: they must never force a manual reconnect.
    (429, {"error": "temporarily_unavailable"}, RefreshUnavailable),
    (429, {}, RefreshUnavailable),
    (408, {}, RefreshUnavailable),
    (400, {"error": "temporarily_unavailable"}, RefreshUnavailable),
    (403, {"error": "unauthorized_client"}, RefreshRejected),
])
def test_refresh_failures_are_sorted_into_rejected_and_unavailable(status, body, error):
    with pytest.raises(error) as caught:
        refresh_with(MicrosoftRefresher, lambda r: httpx.Response(status, json=body), "cid", "common")
    assert "secret stuff" not in str(caught.value)


def test_refresh_without_a_client_id_is_rejected():
    with pytest.raises(RefreshRejected):
        refresh_with(GoogleRefresher, lambda r: httpx.Response(200, json={}), "", "")

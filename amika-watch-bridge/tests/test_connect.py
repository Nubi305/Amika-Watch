"""`python -m bridge.connect` with the Google / Microsoft sign-in replaced by fakes (no browser, no network)."""
from dataclasses import replace
from types import SimpleNamespace

import httpx
import pytest

from conftest import NOW
from mail_fakes import ACCESS, REFRESH, TOKEN_KEY, USER
from bridge import connect
from bridge.storage import Storage
from bridge.tokens import GMAIL_SCOPES, OUTLOOK_SCOPES, TokenStore


@pytest.fixture
def env(settings):
    return replace(settings, bridge_token_key=TOKEN_KEY, gmail_client_id="cid.apps.example", gmail_client_secret="csecret",
                   outlook_client_id="00000000-aaaa", outlook_tenant="consumers")


@pytest.fixture
def storage():
    storage = Storage(None)
    yield storage
    storage.close()


class Output(list):
    def __call__(self, line):
        self.append(line)

    @property
    def text(self):
        return "\n".join(self)


def profile_transport():
    def handler(request):
        assert request.headers["Authorization"] == f"Bearer {ACCESS}"
        return httpx.Response(200, json={"emailAddress": USER})
    return httpx.MockTransport(handler)


def fake_gmail(client_id, secret):
    assert (client_id, secret) == ("cid.apps.example", "csecret")
    return {"access_token": ACCESS, "refresh_token": REFRESH, "expires_at": NOW.timestamp() + 3600, "scopes": GMAIL_SCOPES}


def fake_outlook(client_id, tenant, out):
    assert (client_id, tenant) == ("00000000-aaaa", "consumers")
    out("To sign in, open the device login page and enter the code ABCD1234.")
    return {"access_token": ACCESS, "refresh_token": REFRESH, "expires_at": NOW.timestamp() + 3600,
            "account_email": "me@example.org", "scopes": OUTLOOK_SCOPES}


def test_connect_gmail_stores_an_encrypted_token_and_never_prints_it(env, storage):
    out = Output()
    code = connect.main(["gmail"], settings=env, storage=storage, gmail_flow=fake_gmail, transport=profile_transport(), out=out)
    assert code == 0 and f"gmail connected for {USER}" in out.text
    saved = TokenStore(storage, TOKEN_KEY, lambda: NOW).load("gmail")
    assert saved.access_token == ACCESS and saved.account_email == USER
    assert ACCESS not in out.text and REFRESH not in out.text


def test_connect_outlook_shows_the_device_code_line(env, storage):
    out = Output()
    assert connect.main(["outlook"], settings=env, storage=storage, outlook_flow=fake_outlook, out=out) == 0
    assert "ABCD1234" in out.text and "outlook connected for me@example.org" in out.text
    assert connect.main(["status"], settings=env, storage=storage, out=out) == 0
    assert "outlook: connected (me@example.org)" in out.text and "gmail: not_connected" in out.text


def test_disconnect_revokes_gmail_and_deletes(env, storage):
    connect.main(["gmail"], settings=env, storage=storage, gmail_flow=fake_gmail, transport=profile_transport(), out=Output())
    revoked = []

    def revoke(request):
        revoked.append(request.content.decode())
        return httpx.Response(200)

    out = Output()
    assert connect.main(["disconnect", "gmail"], settings=env, storage=storage, revoke_transport=httpx.MockTransport(revoke), out=out) == 0
    assert "Google access revoked." in out.text and "gmail disconnected." in out.text and len(revoked) == 1
    assert TokenStore(storage, TOKEN_KEY, lambda: NOW).status("gmail") == "not_connected"
    out = Output()
    connect.main(["disconnect", "gmail"], settings=env, storage=storage, out=out)
    assert "was not connected" in out.text


@pytest.mark.parametrize("key", ["", "wrong-key"])
def test_disconnect_works_without_a_usable_token_key(env, storage, key):
    """A user who lost BRIDGE_TOKEN_KEY can still remove a token from the command line (deleting needs no key)."""
    connect.main(["gmail"], settings=env, storage=storage, gmail_flow=fake_gmail, transport=profile_transport(), out=Output())
    out = Output()
    assert connect.main(["disconnect", "gmail"], settings=replace(env, bridge_token_key=key), storage=storage, out=out) == 0
    assert "gmail disconnected." in out.text and "could not revoke" in out.text
    assert TokenStore(storage, TOKEN_KEY, lambda: NOW).status("gmail") == "not_connected"
    out = Output()
    assert connect.main(["disconnect", "outlook"], settings=replace(env, bridge_token_key=key), storage=storage, out=out) == 0
    assert "outlook was not connected." in out.text


def test_missing_token_key_or_client_ids_are_explained(env, storage):
    out = Output()
    assert connect.main(["gmail"], settings=replace(env, bridge_token_key=""), storage=storage, out=out) == 2
    assert "BRIDGE_TOKEN_KEY is missing" in out.text
    out = Output()
    assert connect.main(["gmail"], settings=replace(env, gmail_client_id="", gmail_client_secret=""), storage=storage, out=out) == 2
    assert "GMAIL_CLIENT_ID" in out.text
    out = Output()
    assert connect.main(["outlook"], settings=replace(env, outlook_client_id=""), storage=storage, out=out) == 2
    assert "OUTLOOK_CLIENT_ID" in out.text


def test_usage_and_failed_sign_in(env, storage):
    out = Output()
    assert connect.main([], settings=env, storage=storage, out=out) == 2 and "python -m bridge.connect gmail" in out.text
    assert connect.main(["disconnect", "yahoo"], settings=env, storage=storage, out=out) == 2

    def refuses(*args):
        raise connect.ConnectFailed("Microsoft sign-in did not finish (authorization_declined).")

    out = Output()
    assert connect.main(["outlook"], settings=env, storage=storage, outlook_flow=refuses, out=out) == 1
    assert "authorization_declined" in out.text
    assert TokenStore(storage, TOKEN_KEY, lambda: NOW).status("outlook") == "not_connected"


# ---- the real flows' glue, with the libraries faked ----

def test_gmail_flow_asks_for_readonly_and_send_with_consent(monkeypatch):
    seen = {}

    class FakeFlow:
        @classmethod
        def from_client_config(cls, config, scopes):
            seen["config"], seen["scopes"] = config, scopes
            return cls()

        def run_local_server(self, **kwargs):
            seen["kwargs"] = kwargs
            return SimpleNamespace(token=ACCESS, refresh_token=REFRESH, expiry=NOW.replace(tzinfo=None), scopes=GMAIL_SCOPES)

    import google_auth_oauthlib.flow

    monkeypatch.setattr(google_auth_oauthlib.flow, "InstalledAppFlow", FakeFlow)
    data = connect.run_gmail_flow("cid", "secret")
    assert seen["scopes"] == ["https://www.googleapis.com/auth/gmail.readonly", "https://www.googleapis.com/auth/gmail.send"]
    assert seen["config"]["installed"]["client_id"] == "cid" and seen["kwargs"]["prompt"] == "consent"
    assert seen["kwargs"]["port"] == 0 and seen["kwargs"]["host"] == "localhost"
    assert data["refresh_token"] == REFRESH and data["access_token"] == ACCESS


def test_outlook_flow_uses_device_code_and_reads_the_account(monkeypatch):
    seen = {}

    class FakeApp:
        def __init__(self, client_id, authority):
            seen["client_id"], seen["authority"] = client_id, authority

        def initiate_device_flow(self, scopes):
            seen["scopes"] = scopes
            return {"user_code": "ABCD", "message": "Enter code ABCD at the device login page."}

        def acquire_token_by_device_flow(self, flow):
            return {"access_token": ACCESS, "refresh_token": REFRESH, "expires_in": 3600,
                    "id_token_claims": {"preferred_username": "me@example.org"}}

    import msal

    monkeypatch.setattr(msal, "PublicClientApplication", FakeApp)
    out = Output()
    data = connect.run_outlook_flow("oid", "consumers", out)
    assert seen == {"client_id": "oid", "authority": "https://login.microsoftonline.com/consumers", "scopes": ["Mail.Read", "Mail.Send"]}
    assert "ABCD" in out.text and data["account_email"] == "me@example.org" and data["refresh_token"] == REFRESH


def test_outlook_flow_without_refresh_token_fails(monkeypatch):
    class NoRefresh:
        def __init__(self, *a, **k):
            pass

        def initiate_device_flow(self, scopes):
            return {"user_code": "X", "message": "m"}

        def acquire_token_by_device_flow(self, flow):
            return {"access_token": ACCESS}

    import msal

    monkeypatch.setattr(msal, "PublicClientApplication", NoRefresh)
    with pytest.raises(connect.ConnectFailed):
        connect.run_outlook_flow("oid", "common", Output())

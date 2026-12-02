"""Red team: Bark payloads on the public server carry no content without a key (brief must; docs/BARK.md, D-005).
RT-15: the public check compared urlparse's hostname with "api.day.app", but httpx dials what it normalises: a trailing
dot or ideographic full stops reached the public server while the Bridge thought it was self-hosted, and sent the
alert's title, body and link in clear (to the public server and APNs)."""
from __future__ import annotations

import json

import pytest

from bridge.alerts import Alert, BarkChannel, is_public_bark
from test_alerts import FakeBark, deliver, make

SECRET = Alert(kind="notify", title="Sarah needs you", body="Dinner at 7? QQBARKSECRET", deep_link="amika://digest/mock-g-1")

PUBLIC_SPELLINGS = ["https://api.day.app", "https://API.DAY.APP", "https://api.day.app.", "https://api.day.app./",
                    "https://API.Day.App.:443", "http://api.day.app", "https://u:p@api.day.app", "https://api。day。app",
                    "https://api｡day｡app", "https://api.day.app#x", "https://day.app", "https://eu.day.app."]


@pytest.mark.parametrize("server", PUBLIC_SPELLINGS)
def test_every_spelling_of_the_public_server_gets_no_content(server):
    assert is_public_bark(server)
    body = json.dumps(BarkChannel(server, "k", "", "cbc", transport=lambda: None).payload("al-1", SECRET), ensure_ascii=False)
    assert "Sarah" not in body and "QQBARKSECRET" not in body and "amika://" not in body and "al-1" not in body


@pytest.mark.parametrize("server", ["https://api.day.app%2e", "https://ａｐｉ.day.app", "https://[::1", "https://"])
def test_a_server_the_bridge_cannot_read_is_treated_as_public(server):
    assert is_public_bark(server)  # fail safe: if we cannot tell where it goes, nothing readable goes


@pytest.mark.parametrize("server", ["http://127.0.0.1:8080", "http://192.168.1.10:8080", "https://bark.example.net",
                                    "https://api.day.app.example.net"])
def test_a_self_hosted_server_is_not_public(server):
    assert not is_public_bark(server)


def test_end_to_end_through_the_hub_with_a_trailing_dot(tmp_path):
    bark = FakeBark()
    _, ctx, _, _ = make(tmp_path, env={"ALERT_CHANNELS": "app,bark", "BARK_SERVER": "https://api.day.app.",
                                       "BARK_DEVICE_KEY": "devkey123"}, bark=bark)
    deliver(ctx, SECRET)
    sent = json.dumps(bark.requests[0]["json"])
    assert "QQBARKSECRET" not in sent and "Sarah" not in sent and bark.requests[0]["json"]["body"] == "Amika: notify"


def test_with_an_encryption_key_the_public_server_gets_only_ciphertext(tmp_path):
    bark = FakeBark()
    _, ctx, _, _ = make(tmp_path, env={"ALERT_CHANNELS": "app,bark", "BARK_SERVER": "public", "BARK_DEVICE_KEY": "devkey123",
                                       "BARK_ENCRYPTION_KEY": "0123456789abcdef"}, bark=bark)
    deliver(ctx, SECRET)
    payload = bark.requests[0]["json"]
    assert set(payload) == {"device_key", "ciphertext", "iv"} and "QQBARKSECRET" not in json.dumps(payload)

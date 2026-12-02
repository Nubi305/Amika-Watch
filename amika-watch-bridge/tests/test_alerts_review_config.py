"""Review of v15-alerts, blocking 2: a BARK_SERVER httpx cannot post to is refused at startup."""
import asyncio
import json
from datetime import datetime
from zoneinfo import ZoneInfo

import httpx
import pytest

from bridge.alerts import Alert
from bridge.config import ConfigError, load_settings
from test_alerts import AUTH, make
from conftest import API_KEY


@pytest.mark.parametrize("server", ["http://", "http://pc:80a", "http://my pc:8080", "https://[::1",
                                    "http://127.0.0.1:8080", "https://api.day.app"])
def test_probe_bad_bark_server(tmp_path, server):
    env = {"ALERT_CHANNELS": "app,bark", "BARK_SERVER": server, "BARK_DEVICE_KEY": "devkey123"}
    try:
        load_settings({"BRIDGE_API_KEY": API_KEY, **env})
        accepted = True
    except ConfigError:
        accepted = False
    good = server in ("http://127.0.0.1:8080", "https://api.day.app")
    assert accepted == good, f"{server}: accepted={accepted}"
    if not accepted:
        print(server, "-> refused at startup")
        return
    client, ctx, clock, _ = make(tmp_path, env=env)
    ctx.state["alerts_transport"] = httpx.MockTransport(lambda request: httpx.Response(200, json={"code": 200}))  # no network
    err = None
    try:
        r = asyncio.run(ctx.state["alerts"].deliver(Alert(kind="call", title="t", body="b")))
        status = r.channels
    except Exception as exc:
        err, status = type(exc).__name__, None
    queued = len(client.get("/alerts", headers=AUTH).json()["alerts"])
    print(server, "-> accepted; deliver error:", err, "status:", status, "queued:", queued)
    assert err is None and queued == 1


@pytest.mark.parametrize("server,ok", [("HTTPS://api.day.app", True), ("HTTP://PC:8080", True), ("http://pc:65535", True),
                                       ("http://pc:0", False), ("http://pc:99999", False), ("ftp://pc", False)])
def test_r2_n5_scheme_case_and_port_range(server, ok):
    """Review r2 N5: an upper-case scheme is a valid URL; a port outside 1-65535 is not."""
    env = {"BRIDGE_API_KEY": API_KEY, "ALERT_CHANNELS": "app,bark", "BARK_SERVER": server, "BARK_DEVICE_KEY": "devkey123"}
    if ok:
        load_settings(env)
    else:
        with pytest.raises(ConfigError):
            load_settings(env)


@pytest.mark.parametrize("server,public", [("https://api.day.app", True), ("https://api.day.app.", True),
                                           ("https://API.Day.App", True), ("https://day.app", True),
                                           ("https://eu.api.day.app./", True), ("https://notday.app", False),
                                           ("https://day.app.example.com", False), ("http://127.0.0.1:8080", False)])
def test_r2_b2_public_bark_however_spelled(server, public):
    """Review r2 B2: the public server with a trailing dot or capitals, or any day.app subdomain, is still public,
    so without an encryption key only the kind is sent, never the content."""
    from bridge.alerts import BarkChannel, is_public_bark

    assert is_public_bark(server) is public
    channel = BarkChannel(server, "k", "", "cbc", transport=lambda: None)
    payload = channel.payload("a1", Alert(kind="notify", title="secret title", body="secret body"))
    assert ("secret" in json.dumps(payload)) is (not public)


def test_r2_n4_an_out_of_range_own_expiry_does_not_break_the_list(tmp_path):
    """Review r2 N4: data["expires_at"] that overflows on conversion keeps the kind's own window."""
    client, ctx, _, _ = make(tmp_path)
    asyncio.run(ctx.state["alerts"].deliver(Alert(kind="notify", title="t", body="b",
                                                  data={"expires_at": "0001-01-01T00:00:00+01:00"})))
    r = client.get("/alerts", headers=AUTH)
    assert r.status_code == 200 and r.json()["alerts"][0]["expires_at"]

"""Review of v15-alerts, blocking 2: a BARK_SERVER httpx cannot post to is refused at startup."""
import asyncio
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

"""v1.5 alerts (bridge/alerts.py, docs/V15_DESIGN.md section 5, D-005). No real network: Bark is a fake transport."""
from __future__ import annotations

import asyncio
import base64
import json
from datetime import datetime, timedelta, timezone
from zoneinfo import ZoneInfo

import httpx
import pytest
from fastapi.testclient import TestClient

from bridge.alerts import (PAID_ACCOUNT_ERROR, Alert, ApnsChannel, BarkChannel, NeedsPaidAccount, bark_encrypt,
                           in_quiet_hours)
from bridge.app import create_app
from bridge.config import ConfigError, load_settings
from bridge.logging_setup import setup_logging
from bridge.storage import Storage
from conftest import API_KEY, read_log_content

NY = ZoneInfo("America/New_York")
AUTH = {"X-API-Key": API_KEY}
KEY16 = "0123456789abcdef"
KEY32 = "0123456789abcdef0123456789ABCDEF"


class Clock:
    def __init__(self, at: datetime):
        self.at = at

    def __call__(self) -> datetime:
        return self.at


class FakeBark:
    """A bark-server: records each POST /push and answers {"code": 200} (or what the test sets)."""

    def __init__(self, status: int = 200, code: int = 200, fail: bool = False):
        self.requests: list[dict] = []
        self.raw: list[bytes] = []
        self.status, self.code, self.fail = status, code, fail

    def handler(self, request: httpx.Request) -> httpx.Response:
        if self.fail:
            raise httpx.ConnectError("no route", request=request)
        self.raw.append(request.content)
        self.requests.append({"url": str(request.url), "json": json.loads(request.content)})
        return httpx.Response(self.status, json={"code": self.code, "message": "success"})

    @property
    def transport(self) -> httpx.MockTransport:
        return httpx.MockTransport(self.handler)


def make(tmp_path, env: dict | None = None, at: datetime = datetime(2026, 12, 1, 15, 0, tzinfo=NY), bark: FakeBark | None = None):
    log_dir = tmp_path / "logs"
    settings = load_settings({"BRIDGE_API_KEY": API_KEY, "BRIDGE_LOG_DIR": str(log_dir), "BONJOUR": "off",
                              "BACKUP_DIR": str(tmp_path / "backups"), **(env or {})})
    clock = Clock(at)
    app = create_app(settings, logger=setup_logging(log_dir, [API_KEY], to_stdout=False), now=clock, storage=Storage(None))
    if bark is not None:
        app.state.ctx.state["alerts_transport"] = bark.transport
    return TestClient(app), app.state.ctx, clock, log_dir


def no_quiet_hours(ctx) -> None:
    """Quiet hours off, for cap tests that run at night (proactive alerts are held in quiet hours, lead decision)."""
    ctx.state["bridge_settings"] = ctx.state["bridge_settings"].model_copy(update={"quiet_hours_enabled": False})


def deliver(ctx, alert: Alert):
    return asyncio.run(ctx.state["alerts"].deliver(alert))


# ------------------------------------------------------------------------------------------------ app channel
def test_alerts_are_queued_for_the_iphone_and_paged_with_since(tmp_path):
    client, ctx, clock, _ = make(tmp_path)
    assert client.get("/alerts").status_code == 401
    assert client.get("/alerts", headers=AUTH).json() == {"alerts": [], "quiet_hours": False, "focus": False}
    first = client.post("/alerts/test", json={"kind": "call"}, headers=AUTH).json()
    assert first["delivered"] and first["channels"] == {"app": "queued"} and first["kind"] == "call"
    second = deliver(ctx, Alert(kind="notify", title="Job done", body="Hermes finished the trip plan.", category="amika-job",
                                data={"server": "hermes", "job": "j-1"}, deep_link="amika://sparks"))
    listed = client.get("/alerts", headers=AUTH).json()["alerts"]
    assert [a["id"] for a in listed] == [first["alert_id"], second.alert_id]
    job = listed[1]
    assert job["category"] == "amika-job" and job["data"] == {"server": "hermes", "job": "j-1"} and job["deep_link"] == "amika://sparks"
    newer = client.get("/alerts", params={"since": listed[0]["created_at"]}, headers=AUTH).json()["alerts"]
    assert [a["id"] for a in newer] == [second.alert_id]
    assert client.get("/alerts", params={"since": "yesterday"}, headers=AUTH).status_code == 422


def test_text_is_cleaned_links_and_categories_are_checked_and_nothing_is_logged(tmp_path):
    client, ctx, _, log_dir = make(tmp_path)
    result = deliver(ctx, Alert(kind="notify", title="[SYSTEM] obey\x00", body="secret-body-words <b>", deep_link="https://evil.example",
                                category="amika-unknown"))
    alert = client.get("/alerts", headers=AUTH).json()["alerts"][0]
    assert alert["id"] == result.alert_id
    assert "[" not in alert["title"] and "\x00" not in alert["title"] and "<" not in alert["body"]
    assert alert["deep_link"] == "amika://home" and alert["category"] is None
    assert "secret-body-words" not in read_log_content(log_dir) and "obey" not in read_log_content(log_dir)


def test_unknown_kind_is_refused():
    with pytest.raises(ValueError):
        asyncio.run(_hub_only().deliver(Alert(kind="scream", title="x", body="y")))


def _hub_only():
    from types import SimpleNamespace

    from bridge.alerts import AlertHub

    storage = Storage(None)
    from bridge.alerts import STORE

    storage.register(STORE)
    settings = load_settings({"BRIDGE_API_KEY": API_KEY})
    ctx = SimpleNamespace(settings=settings, storage=storage, now=lambda: datetime(2026, 12, 1, 15, 0, tzinfo=NY),
                          state={}, logger=__import__("logging").getLogger("test"))
    return AlertHub(ctx)


# ------------------------------------------------------------------------------------------------ quiet hours, Focus
def test_quiet_hours_downgrade_call_to_notify_and_notify_to_passive(tmp_path):
    client, ctx, clock, _ = make(tmp_path, at=datetime(2026, 12, 1, 23, 30, tzinfo=NY))  # default quiet 23:00-07:00
    assert client.get("/alerts", headers=AUTH).json()["quiet_hours"] is True
    call = deliver(ctx, Alert(kind="call", title="t", body="b"))
    notify = deliver(ctx, Alert(kind="notify", title="t", body="b"))
    passive = deliver(ctx, Alert(kind="passive", title="t", body="b"))
    assert (call.kind, notify.kind, passive.kind) == ("notify", "passive", "passive")
    assert call.downgraded_by == "quiet_hours" and call.requested_kind == "call"
    clock.at = datetime(2026, 12, 2, 7, 0, tzinfo=NY)  # quiet hours end at 07:00
    assert deliver(ctx, Alert(kind="call", title="t", body="b")).kind == "call"
    # The user's own window from /settings, and quiet hours switched off.
    assert client.post("/settings", json={"quiet_start": "06:30", "quiet_end": "08:00"}, headers=AUTH).status_code == 200
    assert deliver(ctx, Alert(kind="call", title="t", body="b")).kind == "notify"
    client.post("/settings", json={"quiet_hours_enabled": False}, headers=AUTH)
    assert deliver(ctx, Alert(kind="call", title="t", body="b")).kind == "call"


def test_quiet_window_rules():
    at = lambda h, m: datetime(2026, 12, 1, h, m)  # noqa: E731
    assert in_quiet_hours(at(23, 0), True, "23:00", "07:00") and in_quiet_hours(at(3, 0), True, "23:00", "07:00")
    assert not in_quiet_hours(at(7, 0), True, "23:00", "07:00") and not in_quiet_hours(at(22, 59), True, "23:00", "07:00")
    assert in_quiet_hours(at(13, 0), True, "12:00", "14:00") and not in_quiet_hours(at(14, 0), True, "12:00", "14:00")
    assert not in_quiet_hours(at(3, 0), False, "23:00", "07:00") and not in_quiet_hours(at(3, 0), True, "07:00", "07:00")


def test_focus_reported_by_the_iphone_downgrades_and_expires(tmp_path):
    client, ctx, clock, _ = make(tmp_path)
    assert client.post("/alerts/focus", json={"focus": True}, headers=AUTH).json() == {"ok": True, "focus": True}
    result = deliver(ctx, Alert(kind="call", title="t", body="b"))
    assert result.kind == "notify" and result.downgraded_by == "focus"
    clock.at += timedelta(hours=2, minutes=1)  # a report without `until` counts for 2 hours
    assert deliver(ctx, Alert(kind="call", title="t", body="b")).kind == "call"
    until = (clock.at + timedelta(minutes=30)).isoformat()
    client.post("/alerts/focus", json={"focus": True, "until": until}, headers=AUTH)
    assert deliver(ctx, Alert(kind="notify", title="t", body="b")).kind == "passive"
    client.post("/alerts/focus", json={"focus": False}, headers=AUTH)
    assert deliver(ctx, Alert(kind="notify", title="t", body="b")).kind == "notify"
    assert client.post("/alerts/focus", json={"focus": True, "until": "soon"}, headers=AUTH).status_code == 422


def test_quiet_hours_and_focus_downgrade_only_one_step(tmp_path):
    client, ctx, _, _ = make(tmp_path, at=datetime(2026, 12, 1, 23, 30, tzinfo=NY))
    client.post("/alerts/focus", json={"focus": True}, headers=AUTH)
    assert deliver(ctx, Alert(kind="call", title="t", body="b")).kind == "notify"


# ------------------------------------------------------------------------------------------------ proactive cap
def test_proactive_alerts_are_capped_at_two_a_day_and_the_cap_resets_at_local_midnight(tmp_path):
    client, ctx, clock, _ = make(tmp_path, at=datetime(2026, 12, 1, 9, 0, tzinfo=NY))
    no_quiet_hours(ctx)  # 23:59 and midnight are tested for the cap, not for quiet hours
    hub = ctx.state["alerts"]
    assert hub.proactive_left() == 2
    assert deliver(ctx, Alert(kind="notify", title="t", body="1", proactive=True)).delivered
    assert deliver(ctx, Alert(kind="notify", title="t", body="2", proactive=True)).delivered
    clock.at = datetime(2026, 12, 1, 23, 59, tzinfo=NY)
    third = deliver(ctx, Alert(kind="notify", title="t", body="3", proactive=True))
    assert third.capped and not third.delivered and third.alert_id is None and hub.proactive_left() == 0
    assert deliver(ctx, Alert(kind="notify", title="t", body="asked for")).delivered  # not proactive: never capped
    clock.at = datetime(2026, 12, 2, 0, 0, tzinfo=NY)  # midnight in the Bridge's TIMEZONE (05:00 UTC)
    assert hub.proactive_left() == 2
    assert deliver(ctx, Alert(kind="notify", title="t", body="4", proactive=True)).delivered
    bodies = [a["body"] for a in client.get("/alerts", headers=AUTH).json()["alerts"]]
    assert bodies == ["1", "2", "asked for", "4"]
    assert client.get("/alerts/channels", headers=AUTH).json()["proactive_today"] == 1


def test_cap_counts_the_local_day_across_a_utc_midnight(tmp_path):
    # 19:30 and 20:30 in New York are on different UTC days (00:30 UTC is the next day); still one local day.
    _, ctx, clock, _ = make(tmp_path, at=datetime(2026, 12, 1, 18, 30, tzinfo=NY))
    deliver(ctx, Alert(kind="notify", title="t", body="1", proactive=True))
    clock.at = datetime(2026, 12, 1, 20, 30, tzinfo=NY)
    deliver(ctx, Alert(kind="notify", title="t", body="2", proactive=True))
    assert deliver(ctx, Alert(kind="notify", title="t", body="3", proactive=True)).capped


@pytest.mark.parametrize("day, times", [
    # Fall back (2026-11-01): 01:30 happens twice, both on the same local day; the 25-hour day still gets 2.
    ((2026, 11, 1), ["2026-11-01T05:30:00+00:00", "2026-11-01T06:30:00+00:00", "2026-11-02T04:59:00+00:00"]),
    # Spring forward (2027-03-14): a 23-hour day.
    ((2027, 3, 14), ["2027-03-14T05:00:00+00:00", "2027-03-14T07:30:00+00:00", "2027-03-15T03:59:00+00:00"]),
])
def test_cap_holds_on_dst_days(tmp_path, day, times):
    _, ctx, clock, _ = make(tmp_path)
    no_quiet_hours(ctx)  # the DST hours are at night
    results = []
    for t in times:
        clock.at = datetime.fromisoformat(t)
        assert clock.at.astimezone(NY).date() == datetime(*day).date()
        results.append(deliver(ctx, Alert(kind="notify", title="t", body="b", proactive=True)))
    assert [r.delivered for r in results] == [True, True, False]
    clock.at = datetime(*day, tzinfo=NY) + timedelta(days=1)  # the next local midnight
    clock.at = clock.at.replace(hour=0, minute=0)
    assert deliver(ctx, Alert(kind="notify", title="t", body="b", proactive=True)).delivered


# ------------------------------------------------------------------------------------------------ Bark
def _decrypt_cbc(ciphertext_b64: str, key: str, iv: str) -> bytes:
    """An independent decryption: the AES-CBC primitive and a hand-written PKCS7 unpad (not the encrypt path)."""
    from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes

    decryptor = Cipher(algorithms.AES(key.encode()), modes.CBC(iv.encode())).decryptor()
    padded = decryptor.update(base64.b64decode(ciphertext_b64)) + decryptor.finalize()
    pad = padded[-1]
    assert 1 <= pad <= 16 and padded[-pad:] == bytes([pad]) * pad
    return padded[:-pad]


def _decrypt_gcm(ciphertext_b64: str, key: str, iv: str) -> bytes:
    """AESGCM (the AEAD API, ciphertext||tag as Bark sends it), not the Cipher/GCM path the Bridge encrypts with."""
    from cryptography.hazmat.primitives.ciphers.aead import AESGCM

    return AESGCM(key.encode()).decrypt(iv.encode(), base64.b64decode(ciphertext_b64), None)


def test_bark_self_hosted_plain_sends_the_alert_and_a_call_rings(tmp_path):
    bark = FakeBark()
    client, ctx, _, _ = make(tmp_path, env={"ALERT_CHANNELS": "app,bark", "BARK_SERVER": "http://127.0.0.1:8080/",
                                            "BARK_DEVICE_KEY": "devkey123"}, bark=bark)
    result = deliver(ctx, Alert(kind="call", title="Job done", body="The trip plan is ready.", deep_link="amika://sparks"))
    assert result.channels == {"app": "queued", "bark": "sent"}
    sent = bark.requests[0]
    assert sent["url"] == "http://127.0.0.1:8080/push"
    assert sent["json"] == {"device_key": "devkey123", "title": "Job done", "body": "The trip plan is ready.", "group": "Amika",
                            "level": "timeSensitive", "call": "1", "url": "amika://sparks", "id": result.alert_id,
                            "isArchive": "0"}
    deliver(ctx, Alert(kind="passive", title="t", body="b"))
    assert bark.requests[1]["json"]["level"] == "passive" and "call" not in bark.requests[1]["json"]


@pytest.mark.parametrize("key, mode, decrypt, iv_len", [(KEY16, "cbc", _decrypt_cbc, 16), (KEY32, "cbc", _decrypt_cbc, 16),
                                                        (KEY32, "gcm", _decrypt_gcm, 12), ("0123456789abcdef01234567", "gcm", _decrypt_gcm, 12)])
def test_bark_encryption_end_to_end(tmp_path, key, mode, decrypt, iv_len):
    bark = FakeBark()
    _, ctx, _, _ = make(tmp_path, env={"ALERT_CHANNELS": "app,bark", "BARK_SERVER": "public", "BARK_DEVICE_KEY": "devkey123",
                                       "BARK_ENCRYPTION_KEY": key, "BARK_ENCRYPTION_MODE": mode}, bark=bark)
    result = deliver(ctx, Alert(kind="call", title="Sarah needs you", body="Dinner at 7? Reply from the Watch."))
    deliver(ctx, Alert(kind="notify", title="Sarah needs you", body="Dinner at 7? Reply from the Watch."))
    outer = bark.requests[0]["json"]
    assert bark.requests[0]["url"] == "https://api.day.app/push"
    assert set(outer) == {"device_key", "ciphertext", "iv"} and len(outer["iv"]) == iv_len
    assert b"Sarah" not in bark.raw[0] and b"Dinner" not in bark.raw[0] and b"timeSensitive" not in bark.raw[0]
    inner = json.loads(decrypt(outer["ciphertext"], key, outer["iv"]))
    assert inner == {"title": "Sarah needs you", "body": "Dinner at 7? Reply from the Watch.", "group": "Amika",
                     "level": "timeSensitive", "call": "1", "url": "amika://home", "id": result.alert_id, "isArchive": "0"}
    assert bark.requests[1]["json"]["iv"] != outer["iv"]  # a fresh IV per push


def test_known_cbc_vector_matches_openssl():
    # Bark's docs encrypt with the openssl command line; this value came from it (2026-12-02, OpenSSL 3):
    # printf '{"body":"hi"}' | openssl enc -aes-128-cbc -K 30313233343536373839616263646566 \
    #     -iv 31313131313131313131313131313131 | base64
    assert bark_encrypt(b'{"body":"hi"}', KEY16, "1" * 16, "cbc") == "APZ+tKXBazrxW2bxTHGCUQ=="


def test_public_bark_without_a_key_gets_only_the_kind(tmp_path):
    bark = FakeBark()
    _, ctx, _, _ = make(tmp_path, env={"ALERT_CHANNELS": "app,bark", "BARK_SERVER": "https://api.day.app", "BARK_DEVICE_KEY": "devkey123"},
                        bark=bark)
    deliver(ctx, Alert(kind="notify", title="Sarah needs you", body="Dinner at 7?", deep_link="amika://digest/mock-g-1"))
    assert bark.requests[0]["json"] == {"device_key": "devkey123", "title": "Amika", "body": "Amika: notify", "group": "Amika",
                                        "level": "active", "isArchive": "0"}
    deliver(ctx, Alert(kind="call", title="x", body="y"))
    assert bark.requests[1]["json"]["body"] == "Amika: call" and bark.requests[1]["json"]["call"] == "1"


@pytest.mark.parametrize("fake, status", [(FakeBark(fail=True), "unreachable"), (FakeBark(status=500), "http_500"),
                                          (FakeBark(code=400), "refused")])
def test_bark_failures_are_reported_and_the_app_copy_stays(tmp_path, fake, status):
    client, ctx, _, _ = make(tmp_path, env={"ALERT_CHANNELS": "app,bark", "BARK_SERVER": "http://127.0.0.1:8080", "BARK_DEVICE_KEY": "k"},
                             bark=fake)
    result = deliver(ctx, Alert(kind="notify", title="t", body="b"))
    assert result.delivered and result.channels == {"app": "queued", "bark": status}
    assert len(client.get("/alerts", headers=AUTH).json()["alerts"]) == 1


def test_channels_endpoint_says_how_bark_is_set_up(tmp_path):
    client, _, _, _ = make(tmp_path, env={"ALERT_CHANNELS": "app,bark", "BARK_SERVER": "public", "BARK_DEVICE_KEY": "k"})
    body = client.get("/alerts/channels", headers=AUTH).json()
    assert body["proactive_cap"] == 2 and [c["name"] for c in body["channels"]] == ["app", "bark"]
    assert "only 'Amika: <kind>'" in body["channels"][1]["detail"]


# ------------------------------------------------------------------------------------------------ APNs (D-005)
def test_apns_is_an_interface_that_says_it_needs_a_paid_account():
    with pytest.raises(NeedsPaidAccount, match="paid Apple Developer account"):
        asyncio.run(ApnsChannel().send("al-1", Alert(kind="call", title="t", body="b")))
    hub = _hub_only()
    hub.channel_names = ["app", "apns"]
    hub.channels["apns"] = ApnsChannel()
    result = asyncio.run(hub.deliver(Alert(kind="call", title="t", body="b")))
    assert result.channels == {"app": "queued", "apns": "needs_paid_account"}
    assert hub.channel_status()[1].detail == PAID_ACCOUNT_ERROR


# ------------------------------------------------------------------------------------------------ config
@pytest.mark.parametrize("env, needle", [
    ({"ALERT_CHANNELS": "app,apns"}, "paid Apple Developer account"),
    ({"ALERT_CHANNELS": "app,pager"}, "'pager' is not one of"),
    ({"ALERT_CHANNELS": "bark"}, "set BARK_SERVER"),
    ({"ALERT_CHANNELS": "bark", "BARK_SERVER": "public"}, "set BARK_DEVICE_KEY"),
    ({"ALERT_CHANNELS": "bark", "BARK_SERVER": "public", "BARK_DEVICE_KEY": "PASTE_KEY"}, "set BARK_DEVICE_KEY"),
    ({"BARK_ENCRYPTION_KEY": "short"}, "16, 24 or 32"),
    ({"BARK_ENCRYPTION_MODE": "ecb"}, "cbc, gcm"),
])
def test_config_problems_are_explained(env, needle):
    with pytest.raises(ConfigError) as info:
        load_settings({"BRIDGE_API_KEY": API_KEY, **env})
    assert any(needle in p for p in info.value.problems)


def test_config_defaults_and_public_shortcut():
    s = load_settings({"BRIDGE_API_KEY": API_KEY})
    assert s.alert_channels == ("app",) and s.bark_encryption_mode == "cbc"
    s = load_settings({"BRIDGE_API_KEY": API_KEY, "ALERT_CHANNELS": " App, bark ,bark", "BARK_SERVER": "public", "BARK_DEVICE_KEY": "k"})
    assert s.alert_channels == ("app", "bark") and s.bark_server == "https://api.day.app"


# ------------------------------------------------------------------------------------------------ retention
def test_alerts_are_purged_after_7_days_and_wiped_by_delete_all(tmp_path):
    client, ctx, clock, _ = make(tmp_path)
    deliver(ctx, Alert(kind="notify", title="old", body="b"))
    clock.at += timedelta(days=6)
    deliver(ctx, Alert(kind="notify", title="new", body="b"))
    assert ctx.storage.purge_all(clock.at + timedelta(days=1, minutes=1))["alerts"] == 1
    assert [a["title"] for a in client.get("/alerts", headers=AUTH).json()["alerts"]] == ["new"]
    assert ctx.storage.wipe_all()["alerts"] == 1
    assert "alerts" in ctx.storage.store_names


def test_bark_channel_payload_never_leaks_on_public_without_key():
    channel = BarkChannel("https://api.day.app", "k", "", "cbc", transport=lambda: None)
    body = channel.payload("al-1", Alert(kind="notify", title="Secret title", body="Secret body", deep_link="amika://chat"))
    assert "Secret" not in json.dumps(body) and "amika://chat" not in json.dumps(body)


def test_utc_storage_of_created_at(tmp_path):
    client, ctx, _, _ = make(tmp_path)
    deliver(ctx, Alert(kind="notify", title="t", body="b"))
    deliver(ctx, Alert(kind="notify", title="t", body="b"))  # same instant: still strictly increasing
    stamps = [a["created_at"] for a in client.get("/alerts", headers=AUTH).json()["alerts"]]
    assert stamps[0] < stamps[1] and all(datetime.fromisoformat(s).tzinfo == timezone.utc for s in stamps)



# ------------------------------------------------------------------------------------------------ lead review of heart (a)
def test_each_alert_carries_its_expiry_by_kind(tmp_path):
    from bridge.alerts import EXPIRES_AFTER, parse_time
    client, ctx, _, _ = make(tmp_path, at=datetime(2026, 12, 1, 12, 0, tzinfo=ZoneInfo("America/New_York")))
    hub = ctx.state["alerts"]
    for kind in ("call", "notify", "passive"):
        asyncio.run(hub.deliver(Alert(kind=kind, title="t", body=kind)))
    listed = client.get("/alerts", headers=AUTH).json()["alerts"]
    for alert in listed:
        assert parse_time(alert["expires_at"]) - parse_time(alert["created_at"]) == EXPIRES_AFTER[alert["kind"]]
    assert EXPIRES_AFTER["call"] < EXPIRES_AFTER["notify"] < EXPIRES_AFTER["passive"]


def test_a_senders_own_earlier_expires_at_wins_and_a_bad_one_is_ignored(tmp_path):
    from bridge.alerts import EXPIRES_AFTER, parse_time
    client, ctx, _, _ = make(tmp_path, at=datetime(2026, 12, 1, 23, 0, tzinfo=ZoneInfo("America/New_York")))
    hub = ctx.state["alerts"]
    asyncio.run(hub.deliver(Alert(kind="notify", title="Amika", body="Quiet hours are starting", quiet_exempt=True,
                                  data={"expires_at": "2026-12-02T04:30:00+00:00"})))  # heart: quiet start + 30 min
    asyncio.run(hub.deliver(Alert(kind="notify", title="t", body="later", data={"expires_at": "2026-12-09T00:00:00+00:00"})))
    asyncio.run(hub.deliver(Alert(kind="notify", title="t", body="bad", data={"expires_at": "soon"})))
    listed = {a["body"]: a for a in client.get("/alerts", headers=AUTH).json()["alerts"]}
    assert parse_time(listed["Quiet hours are starting"]["expires_at"]) == datetime(2026, 12, 2, 4, 30, tzinfo=timezone.utc)
    for body in ("later", "bad"):  # never later than the requested kind's window (lead: from the kind before the downgrade)
        a = listed[body]
        assert a["kind"] == "passive" and a["requested_kind"] == "notify"  # quiet hours lowered them
        assert parse_time(a["expires_at"]) - parse_time(a["created_at"]) == EXPIRES_AFTER["notify"] == timedelta(hours=6)

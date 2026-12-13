"""GET /debug, the LAN-only guard, file permissions and API key rotation (spec 16.12, 17.13, 21.1, 20.1 threats 1/5/6)."""
import asyncio
import dataclasses
import json
import logging
import os
import re
import stat
import sys
import threading
from datetime import timedelta

import pytest
from fastapi.testclient import TestClient

from bridge.config import ConfigError, load_settings
from bridge.keys import RELOAD_INTERVAL_S, KeyReloader, key_problems
from bridge.ops import check_permissions, is_local_address
from bridge.storage import Storage
from conftest import API_KEY, NOW, read_log

NEW_KEY = "new-key-" + "n" * 40
NEXT_KEY = "next-key-" + "z" * 40

# --- /debug ----------------------------------------------------------------------------------------------------------


def test_debug_needs_the_key(client):
    assert client.get("/debug").status_code == 401


def test_debug_on_a_fresh_bridge(client, auth):
    body = client.get("/debug", headers=auth).json()
    assert body["version"] and body["openamika"] == "mock" and body["openamika_mode"] == "mock"
    assert body["server_time"] == body["started_at"] == "2026-12-01T15:00:00-05:00" and body["uptime_s"] == 0
    assert body["last_talk_at"] is None and body["last_error_kind"] is None and body["errors_24h"] == 0
    assert body["bonjour"] == "off" and body["lan_only"] is True and body["api_key_rotation"] == "none"
    assert body["backup_age_days"] is None and body["health_context_enabled"] is False
    assert {"bridge_settings", "feedback", "health_context", "avatar_state"} <= set(body["store_counts"])


def test_debug_tracks_activity_errors_and_auth_failures(make_client, auth):
    from test_contract import DownBrain

    client = make_client(openamika=DownBrain())
    ctx = client.app.state.ctx
    talk = {"session_id": "s", "text": "a private sentence", "context": {"time": "t"}}
    client.get("/hourly-digest", headers=auth)
    client.post("/talk", json=talk, headers=auth)  # brain down -> 503 + error kind "down"
    client.get("/hourly-digest", headers={"X-API-Key": "wrong"})
    client.post("/look", json={}, headers=auth)  # 400 photo_required: not a look
    body = client.get("/debug", headers=auth).json()
    assert body["last_digest_at"] == "2026-12-01T15:00:00-05:00" and body["last_talk_at"] is None
    assert body["last_look_at"] is None
    assert body["last_error_kind"] == "down" and body["errors_24h"] == 1 and body["auth_failures_24h"] == 1
    assert body["openamika"] == "down"
    ctx.now = lambda: NOW + timedelta(hours=25)
    later = client.get("/debug", headers=auth).json()
    assert later["errors_24h"] == 0 and later["auth_failures_24h"] == 0 and later["last_error_kind"] == "down"
    assert later["uptime_s"] == 25 * 3600


def test_debug_shows_purge_backup_and_health_age_but_no_values(client, auth, settings, tmp_path):
    ctx = client.app.state.ctx
    (tmp_path / "backups" / "20261130-120000").mkdir(parents=True)
    (tmp_path / "backups" / "20261130-120000" / "bridge.db").write_text("x")
    stamp = (NOW - timedelta(days=2)).timestamp()
    os.utime(tmp_path / "backups" / "20261130-120000", (stamp, stamp))
    ctx.settings = dataclasses.replace(settings, backup_dir=tmp_path / "backups")
    client.post("/settings", json={"health_context_enabled": True}, headers=auth)
    client.post("/health-context", json={"heart_rate": 171, "steps_today": 12345}, headers=auth)
    client.post("/feedback", json={"said": "a private complaint"}, headers=auth)
    ctx.state["last_purge"] = (NOW, 7)
    r = client.get("/debug", headers=auth)
    body = r.json()
    assert body["backup_age_days"] == 2.0 and body["last_purge_rows"] == 7
    assert body["health_context_enabled"] is True and body["health_context_age_s"] == 0
    assert body["store_counts"]["feedback"] == 1 and body["store_counts"]["health_context"] == 1
    # The numbers as whole numbers: "171" inside another figure (RAM 1719 MB on one runner) is not his heart rate.
    for number in ("171", "12345"):
        assert not re.search(rf"(?<![\d.]){number}(?![\d.])", r.text), number
    for private in ("a private complaint", API_KEY):
        assert private not in r.text


def test_debug_says_when_the_next_key_is_set_and_in_use(make_client, settings):
    client = make_client(settings=dataclasses.replace(settings, api_key_next=NEXT_KEY))
    assert client.get("/debug", headers={"X-API-Key": API_KEY}).json()["api_key_rotation"] == "next_key_set"
    assert client.get("/debug", headers={"X-API-Key": NEXT_KEY}).json()["api_key_rotation"] == "next_key_in_use"


# --- LAN only (threat 1) ---------------------------------------------------------------------------------------------

@pytest.mark.parametrize("host, local", [
    ("127.0.0.1", True), ("192.168.1.23", True), ("10.0.0.5", True), ("172.20.1.1", True), ("169.254.3.3", True),
    ("100.101.102.103", True),  # Tailscale
    ("100.64.0.0", True), ("100.127.255.255", True), ("100.63.255.255", False), ("100.128.0.0", False),  # its edges
    ("::1", True), ("fe80::1", True), ("fd7a:115c:a1e0::1", True), ("::ffff:192.168.1.9", True),
    ("8.8.8.8", False), ("93.184.216.34", False), ("172.32.0.1", False), ("2001:4860:4860::8888", False),
    ("203.0.113.7", True),  # a documentation range: Python counts it as private, and it never comes from the internet
    ("::ffff:8.8.8.8", False), ("testclient", True), (None, True),
    # Teredo (2001::/32) tunnels internet hosts over IPv6; Python counts all of 2001::/23 as private.
    ("2001:0:4136:e378:8000:63bf:3fff:fdd2", False), ("2001::1", False),
])
def test_which_addresses_count_as_local(host, local):
    assert is_local_address(host) is local


def test_public_clients_are_refused_before_the_key_check(settings, log_dir):
    from bridge.app import create_app
    from bridge.logging_setup import setup_logging

    app = create_app(settings, logger=setup_logging(log_dir, [API_KEY], to_stdout=False), storage=Storage(None),
                     now=lambda: NOW)
    public = TestClient(app, client=("93.184.216.34", 50000))
    r = public.get("/health")
    assert r.status_code == 403 and r.json() == {"error": "forbidden"}
    assert public.get("/hourly-digest", headers={"X-API-Key": API_KEY}).status_code == 403
    assert TestClient(app, client=("192.168.1.20", 50000)).get("/health").status_code == 200
    log = read_log(log_dir)
    assert '"event": "lan_only_refused"' in log and "93.184.216.34" not in log
    assert '"auth_failed"' not in log  # never reached the key check, so it cannot count toward a block


def test_public_clients_are_refused_on_websockets_too(settings, log_dir):
    # A socket route (M4) must get the same threat-1 guard: an @app.middleware("http") never sees websocket scopes.
    from starlette.websockets import WebSocket, WebSocketDisconnect

    from bridge.app import create_app
    from bridge.logging_setup import setup_logging

    app = create_app(settings, logger=setup_logging(log_dir, [API_KEY], to_stdout=False), storage=Storage(None),
                     now=lambda: NOW)

    async def echo(websocket: WebSocket):
        await websocket.accept()
        await websocket.send_text("hello")
        await websocket.close()

    app.add_api_websocket_route("/socket-probe", echo)
    with TestClient(app, client=("192.168.1.20", 50000)).websocket_connect("/socket-probe") as ws:
        assert ws.receive_text() == "hello"
    with pytest.raises(WebSocketDisconnect) as refused:
        with TestClient(app, client=("93.184.216.34", 50000)).websocket_connect("/socket-probe") as ws:
            ws.receive_text()
    assert refused.value.code == 1008  # policy violation (a real server turns a close before accept into HTTP 403)
    log = read_log(log_dir)
    assert '"event": "lan_only_refused"' in log and '"path": "/socket-probe"' in log and "93.184.216.34" not in log


def test_lan_only_can_be_turned_off(settings, log_dir):
    from bridge.app import create_app
    from bridge.logging_setup import setup_logging

    app = create_app(dataclasses.replace(settings, lan_only=False), logger=setup_logging(log_dir, [API_KEY], to_stdout=False),
                     storage=Storage(None), now=lambda: NOW)
    assert TestClient(app, client=("93.184.216.34", 50000)).get("/health").status_code == 200


# --- file permissions (threat 6) -------------------------------------------------------------------------------------

@pytest.mark.skipif(sys.platform == "win32", reason="POSIX mode bits")
def test_bridge_db_is_made_owner_only_and_a_readable_env_is_reported(client, tmp_path, log_dir):
    db = tmp_path / "bridge.db"
    storage = Storage(db)
    storage.execute("CREATE TABLE t (x)")
    os.chmod(db, 0o644)
    env = tmp_path / ".env"
    env.write_text("BRIDGE_API_KEY=x\n")
    os.chmod(env, 0o644)
    ctx = client.app.state.ctx
    ctx.storage = storage
    check_permissions(ctx, env)
    assert stat.S_IMODE(db.stat().st_mode) == 0o600
    assert stat.S_IMODE(env.stat().st_mode) == 0o644  # the user's file: reported, not changed
    log = read_log(log_dir)
    assert '"file": "bridge.db", "file_mode": "0o644"' in log and "env_readable_by_others" in log
    assert str(tmp_path) not in log  # base names only
    os.chmod(env, 0o600)
    check_permissions(ctx, env)
    assert read_log(log_dir).count("env_readable_by_others") == 1


# --- key rotation (threat 5) -----------------------------------------------------------------------------------------

def test_next_key_is_validated():
    base = {"BRIDGE_API_KEY": API_KEY}
    assert load_settings({**base, "BRIDGE_API_KEY_NEXT": NEXT_KEY}).api_key_next == NEXT_KEY
    for bad, words in ((API_KEY, "same as"), ("short", "at least 32"), ("CHANGE_ME" + "x" * 40, "placeholder")):
        with pytest.raises(ConfigError) as caught:
            load_settings({**base, "BRIDGE_API_KEY_NEXT": bad})
        assert words in " ".join(caught.value.problems)


def test_both_keys_work_during_a_switch_and_the_switch_is_logged_once(make_client, settings, log_dir):
    client = make_client(settings=dataclasses.replace(settings, api_key_next=NEXT_KEY))
    assert client.get("/settings", headers={"X-API-Key": API_KEY}).status_code == 200
    assert client.get("/settings", headers={"X-API-Key": NEXT_KEY}).status_code == 200
    assert client.get("/settings", headers={"X-API-Key": NEXT_KEY}).status_code == 200
    assert client.get("/settings", headers={"X-API-Key": "x" * 48}).status_code == 401
    log = read_log(log_dir)
    assert log.count('"event": "api_key_next_used"') == 1 and NEXT_KEY not in log


def test_a_replaced_key_is_refused_after_restart(make_client, settings):
    client = make_client(settings=dataclasses.replace(settings, api_key=NEW_KEY))
    assert client.get("/settings", headers={"X-API-Key": API_KEY}).status_code == 401
    assert client.get("/settings", headers={"X-API-Key": NEW_KEY}).status_code == 200


def write_env(path, key, key_next=""):
    path.write_text(f"BRIDGE_PORT=8000\nBRIDGE_API_KEY={key}\nBRIDGE_API_KEY_NEXT={key_next}\n", encoding="utf-8")


@pytest.fixture
def reloading(client, tmp_path):
    env = tmp_path / ".env"
    write_env(env, API_KEY)
    ctx = client.app.state.ctx
    reloader = KeyReloader(ctx.state["auth_guard"], ctx.logger, env, API_KEY)
    return client, env, reloader


def test_editing_env_rotates_the_key_without_a_restart(reloading, log_dir):
    client, env, reloader = reloading
    assert reloader.enabled and reloader.check_once() is False  # nothing changed yet
    write_env(env, NEW_KEY)
    assert reloader.check_once() is True
    assert client.get("/settings", headers={"X-API-Key": API_KEY}).status_code == 401  # old key refused at once
    assert client.get("/settings", headers={"X-API-Key": NEW_KEY}).status_code == 200
    log = read_log(log_dir)
    assert '"event": "api_keys_reload", "keys": 1' in log and NEW_KEY not in log


def test_a_planned_switch_through_the_next_slot(reloading):
    client, env, reloader = reloading
    write_env(env, API_KEY, NEXT_KEY)
    assert reloader.check_once()
    for key in (API_KEY, NEXT_KEY):
        assert client.get("/settings", headers={"X-API-Key": key}).status_code == 200
    write_env(env, NEXT_KEY)  # promote: the old key stops working
    assert reloader.check_once()
    assert client.get("/settings", headers={"X-API-Key": API_KEY}).status_code == 401
    assert client.get("/settings", headers={"X-API-Key": NEXT_KEY}).status_code == 200


def test_invalid_keys_in_env_are_not_applied(reloading, log_dir):
    client, env, reloader = reloading
    for key, key_next in (("short", ""), ("CHANGE_ME_32_PLUS_RANDOM_CHARS_xxxxxx", ""), ("", ""), (NEW_KEY, NEW_KEY)):
        write_env(env, key, key_next)
        assert reloader.check_once() is False
        assert client.get("/settings", headers={"X-API-Key": API_KEY}).status_code == 200
    assert "env_keys_invalid" in read_log(log_dir)
    assert key_problems(NEW_KEY, NEXT_KEY) == []


def test_new_keys_are_redacted_from_the_log(reloading, log_dir):
    client, env, reloader = reloading
    write_env(env, NEW_KEY)
    reloader.check_once()
    logging.getLogger("amika.bridge").info(f"oops {NEW_KEY}")
    assert NEW_KEY not in read_log(log_dir) and "<redacted>" in read_log(log_dir)


def test_env_is_not_watched_when_the_running_key_came_from_elsewhere(client, tmp_path):
    env = tmp_path / ".env"
    write_env(env, NEW_KEY)  # an old line in .env; the key in use was set in the process environment
    ctx = client.app.state.ctx
    reloader = KeyReloader(ctx.state["auth_guard"], ctx.logger, env, API_KEY)
    assert reloader.enabled is False
    write_env(env, NEXT_KEY)
    assert reloader.check_once() is False
    assert KeyReloader(ctx.state["auth_guard"], ctx.logger, tmp_path / "missing", API_KEY).enabled is False


def test_reloader_runs_in_the_lifespan(make_client, tmp_path):
    client = make_client()
    env = tmp_path / ".env"
    write_env(env, API_KEY)
    ctx = client.app.state.ctx
    ctx.state["env_path"] = env
    reloaded = threading.Event()

    async def sleep(seconds):
        if seconds == RELOAD_INTERVAL_S and not env.read_text().count(NEW_KEY):
            write_env(env, NEW_KEY)  # the user edits .env during the first wait
            return
        if seconds == RELOAD_INTERVAL_S:
            reloaded.set()  # the reloader has checked the edited file and is waiting again
        await asyncio.Event().wait()

    ctx.state["scheduler_sleep"] = sleep
    with client:
        assert reloaded.wait(5)
        assert client.get("/settings", headers={"X-API-Key": NEW_KEY}).status_code == 200
        assert client.get("/settings", headers={"X-API-Key": API_KEY}).status_code == 401
    assert ctx.state["key_reloader"].enabled


def test_ops_fields_load_from_env(tmp_path):
    s = load_settings({"BRIDGE_API_KEY": API_KEY, "BONJOUR": "off", "BRIDGE_LAN_ONLY": "OFF", "BACKUP_DIR": str(tmp_path)})
    assert (s.bonjour, s.lan_only, s.backup_dir) == (False, False, tmp_path)
    d = load_settings({"BRIDGE_API_KEY": API_KEY})
    assert d.bonjour is True and d.lan_only is True and d.backup_dir.name == "AmikaBackups"
    with pytest.raises(ConfigError) as caught:
        load_settings({"BRIDGE_API_KEY": API_KEY, "BONJOUR": "sometimes"})
    assert "BONJOUR must be on or off" in " ".join(caught.value.problems)


def test_new_log_fields_are_names_and_numbers(tmp_path):
    from bridge.logging_setup import log_event, setup_logging

    logger = setup_logging(tmp_path, [], to_stdout=False)
    log_event(logger, "x", event="purge", store_counts={"feedback": 2}, stores=["feedback"], changed=["voice_enabled"],
              age_days=8.5, heart_rate=92, said="words")
    for h in logger.handlers:
        h.flush()
    entry = json.loads((tmp_path / "bridge.log").read_text().strip())
    assert entry["store_counts"] == {"feedback": 2} and entry["age_days"] == 8.5
    assert "heart_rate" not in entry and "said" not in entry


def test_debug_counts_blocked_ips_without_showing_them(client, auth):
    for _ in range(10):
        client.get("/settings", headers={"X-API-Key": "wrong"})
    guard = client.app.state.ctx.state["auth_guard"]
    assert guard.blocked_ips == 1
    client.app.state.ctx.state["auth_guard"]._blocked_until.clear()  # the test client shares one IP: unblock to look
    body = client.get("/debug", headers=auth).json()
    assert body["auth_failures_24h"] == 10 and "testclient" not in str(body)


def test_an_invalid_next_key_in_env_is_not_applied(reloading):
    client, env, reloader = reloading
    write_env(env, API_KEY, "short")
    assert reloader.check_once() is False
    assert key_problems(API_KEY, "short") == ["BRIDGE_API_KEY_NEXT must be at least 32 characters (spec 7)."]
    assert client.get("/settings", headers={"X-API-Key": API_KEY}).status_code == 200

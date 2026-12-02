"""GET/POST /settings (spec 25.3, 16.8): validated, stored in bridge.db, Health Context opt-in wired to /talk."""
from bridge.schemas import BridgeSettings
from bridge.storage import Storage
from conftest import read_log, read_log_content

DEFAULTS = BridgeSettings().model_dump()


def test_defaults_are_the_spec_defaults_and_health_is_off(client, auth):
    r = client.get("/settings", headers=auth)
    assert r.status_code == 200
    body = r.json()
    assert {k: body[k] for k in DEFAULTS} == DEFAULTS
    assert body["health_context_enabled"] is False and body["auto_look_enabled"] is False
    assert (body["quiet_start"], body["quiet_end"], body["voice_speed"]) == ("23:00", "07:00", "normal")
    assert body["updated_at"] is None and body["ignored"] == []


def test_settings_need_the_key(client):
    assert client.get("/settings").status_code == 401
    assert client.post("/settings", json={"voice_enabled": False}).status_code == 401


def test_post_changes_only_the_keys_sent(client, auth):
    r = client.post("/settings", json={"quiet_start": "22:30", "voice_speed": "fast"}, headers=auth)
    assert r.status_code == 200
    body = r.json()
    assert body["quiet_start"] == "22:30" and body["voice_speed"] == "fast"
    assert body["quiet_end"] == "07:00" and body["hourly_enabled"] is True  # untouched
    assert body["updated_at"] == "2026-12-01T15:00:00-05:00"
    again = client.post("/settings", json={"haptics_only": True}, headers=auth).json()
    assert again["quiet_start"] == "22:30" and again["haptics_only"] is True
    assert client.get("/settings", headers=auth).json() == {**again, "ignored": []}


def test_values_are_checked_strictly_and_nothing_is_stored_on_error(client, auth):
    for bad in ({"quiet_start": "25:00"}, {"quiet_end": "7am"}, {"voice_enabled": "yes"}, {"haptics_enabled": 1},
                {"voice_speed": "turbo"}, {"health_context_enabled": None}):
        r = client.post("/settings", json={**bad, "auto_look_enabled": True}, headers=auth)
        assert r.status_code == 422, bad
        assert r.json()["error"] == "invalid_request"
        assert [p["field"] for p in r.json()["problems"]] == list(bad)
    assert client.get("/settings", headers=auth).json()["auto_look_enabled"] is False


def test_errors_name_the_field_but_never_echo_the_value(client, auth):
    r = client.post("/settings", json={"quiet_start": "secret-bedtime"}, headers=auth)
    assert "secret-bedtime" not in r.text


def test_unknown_keys_are_ignored_and_listed(client, auth):
    body = client.post("/settings", json={"voice_enabled": False, "future_toggle": True, "type": "settings"}, headers=auth).json()
    assert body["voice_enabled"] is False and body["ignored"] == ["future_toggle", "type"]
    assert "future_toggle" not in client.get("/settings", headers=auth).json()


def test_body_must_be_an_object(client, auth):
    assert client.post("/settings", json=["voice_enabled"], headers=auth).status_code == 422


def test_health_context_switch_drives_the_talk_opt_in(client, auth):
    ctx = client.app.state.ctx
    assert ctx.state["health_opt_in"] is False
    client.post("/settings", json={"health_context_enabled": True}, headers=auth)
    assert ctx.state["health_opt_in"] is True and ctx.state["bridge_settings"].health_context_enabled
    client.post("/settings", json={"health_context_enabled": False}, headers=auth)
    assert ctx.state["health_opt_in"] is False


def test_settings_survive_a_restart(make_client, auth, tmp_path):
    db = tmp_path / "bridge.db"
    first = make_client(storage=Storage(db))
    first.post("/settings", json={"health_context_enabled": True, "quiet_end": "06:15"}, headers=auth)
    second = make_client(storage=Storage(db))
    body = second.get("/settings", headers=auth).json()
    assert body["health_context_enabled"] is True and body["quiet_end"] == "06:15"
    assert second.app.state.ctx.state["health_opt_in"] is True


def test_a_damaged_row_falls_back_to_defaults_with_health_off(make_client, auth, tmp_path, log_dir):
    db = tmp_path / "bridge.db"
    make_client(storage=Storage(db)).post("/settings", json={"health_context_enabled": True}, headers=auth)
    raw = Storage(db)
    raw.execute("UPDATE bridge_settings SET body = ?", ('{"health_context_enabled": "yes please"}',))
    client = make_client(storage=Storage(db))
    assert client.get("/settings", headers=auth).json()["health_context_enabled"] is False
    assert client.app.state.ctx.state["health_opt_in"] is False
    assert "settings_unreadable" in read_log(log_dir)


def test_log_names_the_changed_settings_never_their_values(client, auth, log_dir, monkeypatch):
    # The log's clock reads 21:45:07, as it does once a day: "21:45" in "ts" is the clock, not the setting.
    import time

    from bridge import logging_setup

    monkeypatch.setattr(logging_setup.time, "localtime", lambda secs=None: time.struct_time((2026, 12, 2, 21, 45, 7, 2, 336, 0)))
    client.post("/settings", json={"quiet_start": "21:45", "voice_enabled": False}, headers=auth)
    assert "21:45" in read_log(log_dir)  # in "ts": a check on the raw log would fail once a day
    log = read_log_content(log_dir)
    assert '"changed": ["quiet_start", "voice_enabled"]' in log
    assert "21:45" not in log


def test_delete_all_puts_the_defaults_back(client, auth):
    client.post("/settings", json={"health_context_enabled": True, "voice_speed": "slow"}, headers=auth)
    r = client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth)
    assert r.json()["counts"]["bridge_settings"] == 1
    body = client.get("/settings", headers=auth).json()
    assert body["health_context_enabled"] is False
    assert body["voice_speed"] == "normal" and body["updated_at"] is None
    assert client.app.state.ctx.state["health_opt_in"] is False


def test_always_listening_settings_are_stored_and_checked(client, auth):
    """D-007: the switch, phrase, battery floor and device travel with the other settings; off by default."""
    body = client.get("/settings", headers=auth).json()
    assert (body["always_listening"], body["wake_phrase"], body["listening_battery_floor"], body["listening_device"]) \
        == (False, "Hey Amika", 20, "watch")
    r = client.post("/settings", json={"always_listening": True, "wake_phrase": "Hello Luna", "listening_battery_floor": 0,
                                       "listening_device": "both"}, headers=auth)
    assert r.status_code == 200
    stored = client.get("/settings", headers=auth).json()
    assert (stored["always_listening"], stored["wake_phrase"], stored["listening_battery_floor"], stored["listening_device"]) \
        == (True, "Hello Luna", 0, "both")
    for bad in ({"listening_battery_floor": 101}, {"listening_battery_floor": -1}, {"listening_device": "toaster"},
                {"wake_phrase": "x"}, {"wake_phrase": "a" * 41}, {"always_listening": "yes"}):
        assert client.post("/settings", json=bad, headers=auth).status_code == 422, bad
    assert client.get("/settings", headers=auth).json()["listening_device"] == "both"

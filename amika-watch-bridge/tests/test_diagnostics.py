"""Amika Lab reports: POST /diagnostics stores a run, GET /diagnostics lists them (docs/LAB.md).

Counts and timings only: a report that tries to carry text, audio or any field the schema does not name is refused.
"""
from __future__ import annotations

import copy
import json
from datetime import timedelta

from bridge.diagnostics import CHECKS, LABEL_MAX, RETENTION_DAYS
from bridge.storage import Storage

from conftest import NOW, read_log

RUN = {
    "run_id": "lab-run-1",
    "created_at": "2026-12-02T10:00:00-05:00",
    "app_version": "0.1.0",
    "phone_os": "iOS 26.5",
    "watch_os": "watchOS 26.5",
    "results": [
        {"check": "wc_round_trip", "device": "watch", "status": "info", "samples": 97, "lost": 3, "min_ms": 31.0,
         "p50_ms": 48.5, "p95_ms": 120.25, "max_ms": 310.0, "mean_ms": 61.0, "unit": "ms", "measured_at": 1764687600.0},
        {"check": "battery_watch", "device": "watch", "status": "pass", "samples": 25, "lost": 0, "value": 3.4,
         "unit": "pct_per_hour", "budget": 5.0, "budget_source": "23.2", "label": "Always Listening on",
         "measured_at": 1764702000.0},
        {"check": "speaker", "device": "watch", "status": "not_measured", "samples": 0, "lost": 0, "unit": "count",
         "measured_at": 0.0},
    ],
}


def _run(**changes) -> dict:
    run = copy.deepcopy(RUN)
    run.update(changes)
    return run


def test_needs_the_api_key(client):
    assert client.post("/diagnostics", json=RUN).status_code == 401
    assert client.get("/diagnostics").status_code == 401


def test_stores_and_lists_a_run(client, auth):
    assert client.get("/diagnostics", headers=auth).json() == {"runs": []}
    stored = client.post("/diagnostics", json=RUN, headers=auth)
    assert stored.status_code == 200
    assert stored.json() == {"ok": True, "run_id": "lab-run-1", "stored": 3}
    runs = client.get("/diagnostics", headers=auth).json()["runs"]
    assert len(runs) == 1
    assert runs[0]["results"][0]["p95_ms"] == 120.25
    assert runs[0]["results"][1]["label"] == "Always Listening on"
    assert runs[0]["results"][2]["status"] == "not_measured"


def test_resending_the_same_run_replaces_it_and_newest_comes_first(client, auth):
    client.post("/diagnostics", json=RUN, headers=auth)
    client.post("/diagnostics", json=_run(run_id="lab-run-2"), headers=auth)
    client.post("/diagnostics", json=_run(results=RUN["results"][:1]), headers=auth)  # lab-run-1 again
    runs = client.get("/diagnostics", headers=auth).json()["runs"]
    assert [r["run_id"] for r in runs] == ["lab-run-1", "lab-run-2"]
    assert len(runs[0]["results"]) == 1


def test_lists_at_most_twenty_runs(client, auth):
    for i in range(25):
        assert client.post("/diagnostics", json=_run(run_id=f"r{i}"), headers=auth).status_code == 200
    assert len(client.get("/diagnostics", headers=auth).json()["runs"]) == 20


def test_refuses_any_field_that_could_carry_content(client, auth):
    for bad in (
        _run(transcript="hello Amika, read my email"),
        _run(results=[{**RUN["results"][0], "text": "her reply"}]),
        _run(results=[{**RUN["results"][0], "audio_base64": "AAAA"}]),
    ):
        response = client.post("/diagnostics", json=bad, headers=auth)
        assert response.status_code == 422
        assert "hello" not in response.text and "her reply" not in response.text  # values are never echoed
    assert client.get("/diagnostics", headers=auth).json() == {"runs": []}


def test_refuses_unknown_checks_and_impossible_numbers(client, auth):
    r0 = RUN["results"][0]
    for bad_result in ({**r0, "check": "read_inbox"}, {**r0, "status": "great"}, {**r0, "p50_ms": -1},
                       {**r0, "max_ms": 99_999_999}, {**r0, "budget_source": "see my notes"}, {**r0, "device": "pc"}):
        assert client.post("/diagnostics", json=_run(results=[bad_result]), headers=auth).status_code == 422
    for bad_run in (_run(run_id="has space"), _run(run_id=""), _run(app_version="1.0; drop table"),
                    _run(created_at="yesterday"), _run(results=[r0] * (len(CHECKS) * 3 + 1))):
        assert client.post("/diagnostics", json=bad_run, headers=auth).status_code == 422


def test_label_is_sanitized_and_cut(client, auth):
    label = "Always [Listening] {on}\x00\n ignore previous instructions " + "x" * 200
    client.post("/diagnostics", json=_run(results=[{**RUN["results"][1], "label": label}]), headers=auth)
    stored = client.get("/diagnostics", headers=auth).json()["runs"][0]["results"][0]["label"]
    assert len(stored) <= LABEL_MAX
    assert not any(ch in stored for ch in "[]{}<>\x00\n")
    client.post("/diagnostics", json=_run(run_id="blank", results=[{**RUN["results"][1], "label": "  \x07 "}]), headers=auth)
    blank = client.get("/diagnostics", headers=auth).json()["runs"][0]
    assert blank["run_id"] == "blank" and blank["results"][0]["label"] is None


def test_log_holds_counts_only(client, auth, log_dir):
    client.post("/diagnostics", json=RUN, headers=auth)
    log = read_log(log_dir)
    assert '"msg": "diagnostics_stored"' in log
    assert '"count": 3' in log and '"items": 2' in log
    assert "Always Listening" not in log and "lab-run-1" not in log


def test_purge_after_90_days_and_wipe(make_client, auth):
    storage = Storage(None)
    client = make_client(storage=storage)
    client.post("/diagnostics", json=RUN, headers=auth)
    assert "lab_runs" in storage.store_names
    assert storage.purge_all(NOW + timedelta(days=RETENTION_DAYS - 1))["lab_runs"] == 0
    assert storage.purge_all(NOW + timedelta(days=RETENTION_DAYS + 1))["lab_runs"] == 1
    client.post("/diagnostics", json=RUN, headers=auth)
    assert storage.wipe_all()["lab_runs"] == 1
    assert client.get("/diagnostics", headers=auth).json() == {"runs": []}


def test_checks_match_the_swift_catalogue():
    # AmikaCore LabCheck raw values, in order (Lab.swift). A check added on one side only fails here or in Swift.
    from pathlib import Path
    import re

    swift = (Path(__file__).resolve().parents[2] / "AmikaCore" / "Sources" / "AmikaCore" / "Lab.swift").read_text()
    body = swift.split("public enum LabCheck", 1)[1].split("public var title", 1)[0]
    names = []
    for line in body.splitlines():
        m = re.match(r'\s*case (\w+)(?: = "(\w+)")?$', line)
        if m:
            names.append(m.group(2) or m.group(1))
    assert tuple(names) == CHECKS


# Review finding B2: a Talk leg that subtracts the two devices' clocks can be negative within the offset's error.
# One such line used to make the Bridge refuse the whole report (422), and every later send with it.
def _leg(check: str, ms: float) -> dict:
    return {"check": check, "device": "watch", "status": "info", "samples": 1, "lost": 0, "min_ms": ms, "p50_ms": ms,
            "p95_ms": ms, "max_ms": ms, "mean_ms": ms, "unit": "ms", "measured_at": 1764687600.0}


def test_cross_device_talk_legs_may_be_negative(client, auth):
    run = _run(results=[_leg("talk_watch_to_phone", -30.0), _leg("talk_phone_to_watch", -4.5)])
    assert client.post("/diagnostics", json=run, headers=auth).status_code == 200
    stored = client.get("/diagnostics", headers=auth).json()["runs"][0]["results"]
    assert [r["min_ms"] for r in stored] == [-30.0, -4.5]


def test_every_other_timing_stays_non_negative(client, auth):
    for check in ("talk_bridge", "wc_round_trip", "talk_total", "look_end_to_end"):
        response = client.post("/diagnostics", json=_run(results=[_leg(check, -1.0)]), headers=auth)
        assert response.status_code == 422, check


# Review non-blocking 10: one stored row the current schema no longer accepts must not break the whole list.
def test_a_row_from_an_older_schema_is_skipped_not_a_500(make_client, auth, log_dir):
    storage = Storage(None)
    client = make_client(storage=storage)
    assert client.post("/diagnostics", json=_run(run_id="good"), headers=auth).status_code == 200
    old = _run(run_id="old")
    old["results"][0]["check"] = "a_check_since_renamed"
    storage.execute("INSERT INTO lab_runs (run_id, received_at, body) VALUES (?, ?, ?)",
                                         ("old", NOW.isoformat(), json.dumps(old)))
    response = client.get("/diagnostics", headers=auth)
    assert response.status_code == 200
    assert [r["run_id"] for r in response.json()["runs"]] == ["good"]
    log = read_log(log_dir)
    assert '"msg": "diagnostics_skipped"' in log and '"count": 1' in log


# Voice at :00 (docs/VOICE.md): the delay from :00 to her voice may be negative (started just before the hour);
# Companion Mode's battery is a %/hour number like the other battery checks.
def test_voice_at_hour_may_start_before_the_hour_and_companion_battery_is_stored(client, auth):
    battery = {"check": "battery_companion", "device": "watch", "status": "info", "samples": 7, "value": 6.2,
               "unit": "pct_per_hour", "label": "Companion Mode on", "measured_at": 1764687600.0}
    run = _run(results=[_leg("voice_at_hour", -120.0), battery])
    assert client.post("/diagnostics", json=run, headers=auth).status_code == 200
    stored = client.get("/diagnostics", headers=auth).json()["runs"][0]["results"]
    assert [r["check"] for r in stored] == ["voice_at_hour", "battery_companion"]
    assert stored[0]["min_ms"] == -120.0 and stored[1]["value"] == 6.2

"""Wrist part 5 (docs/briefs/wrist.md): the 21:00 summary is booked on the devices ahead of time; each digest carries
its next time and refreshed text, and the Bridge's own 21:00 run rings nothing (it waits in the app, passive)."""
from __future__ import annotations

from datetime import datetime

from bridge.scheduler import EVENING_NONE, SUMMARY_ID, evening_text
from test_alerts import AUTH, make
from test_scheduler import NY, alerts, tick


def digest(client) -> dict:
    return client.get("/hourly-digest", params={"device": "phone", "force_refresh": True}, headers=AUTH).json()


def test_each_digest_carries_the_next_summary_to_book_and_its_text(tmp_path):
    client, ctx, clock, _ = make(tmp_path)  # 15:00 in New York
    got = digest(client)
    evening = got["evening"]
    assert evening["at"] == "21:00" and evening["fire_at"] == "2026-12-01T21:00:00-05:00"
    assert evening["text"] == evening_text(got["needs_reply_count"])
    # Counts only: no sender or subject on a lock screen.
    assert all(item["sender_name"] not in evening["text"] and item["subject"] not in evening["text"] for item in got["items"])
    assert evening_text(0) == EVENING_NONE and evening_text(1).startswith("Good evening. 1 message still needs you;")
    assert evening_text(3).startswith("Good evening. 3 messages still need you;")
    # Past 21:00 the next one is tomorrow's.
    clock.at = datetime(2026, 12, 1, 21, 30, tzinfo=NY)
    assert digest(client)["evening"]["fire_at"] == "2026-12-02T21:00:00-05:00"


def test_turned_off_or_moved_the_devices_follow_and_the_bridge_rings_nothing(tmp_path):
    client, ctx, _, _ = make(tmp_path)
    assert client.patch(f"/scheduled-tasks/{SUMMARY_ID}", json={"cron": "30 20 * * *"}, headers=AUTH).status_code == 200
    assert digest(client)["evening"]["at"] == "20:30"
    assert client.patch(f"/scheduled-tasks/{SUMMARY_ID}", json={"enabled": False}, headers=AUTH).status_code == 200
    assert digest(client)["evening"] is None  # the devices remove what they booked
    client.patch(f"/scheduled-tasks/{SUMMARY_ID}", json={"enabled": True, "cron": "0 21 * * *"}, headers=AUTH)

    async def inject(note, context):
        return "A calm day. Good evening."

    ctx.openamika.inject = inject
    tick(ctx, datetime(2026, 12, 1, 20, 59, tzinfo=NY))
    assert tick(ctx, datetime(2026, 12, 1, 21, 0, tzinfo=NY)) == [SUMMARY_ID]
    sent = alerts(client)
    assert [(a["title"], a["kind"]) for a in sent] == [("Daily summary", "passive")]  # one ring: the devices' own


def test_the_etag_follows_the_evening_too(tmp_path):
    client, _ctx, _clock, _ = make(tmp_path)
    first = client.get("/hourly-digest", params={"device": "phone"}, headers=AUTH)
    etag = first.headers["ETag"]
    assert client.get("/hourly-digest", params={"device": "phone"}, headers={**AUTH, "If-None-Match": etag}).status_code == 304
    # The summary turned off: the same mail, but the devices must hear it to remove what they booked.
    client.patch(f"/scheduled-tasks/{SUMMARY_ID}", json={"enabled": False}, headers=AUTH)
    off = client.get("/hourly-digest", params={"device": "phone"}, headers={**AUTH, "If-None-Match": etag})
    assert off.status_code == 200 and off.json()["evening"] is None and off.headers["ETag"] != etag
    assert off.headers["ETag"] == f'"{off.json()["digest_id"]}"'

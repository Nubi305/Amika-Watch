"""Quick Idea (#17): POST/GET /ideas, idempotent resend, 30-day purge, wipe, no idea text in the log."""
from __future__ import annotations

from datetime import timedelta

from conftest import NOW, read_log

IDEA_ID = "7A0E1C2B-0000-4000-8000-0000000000AA"


def post(client, auth, **body):
    return client.post("/ideas", json={"text": "Call mom about Sunday", **body}, headers=auth)


def test_saves_an_idea_and_lists_it(client, auth):
    created = post(client, auth, id=IDEA_ID, created_at="2026-12-01T14:58:00-05:00")
    assert created.status_code == 201
    body = created.json()
    assert body["duplicate"] is False
    assert body["idea"] == {"id": IDEA_ID, "text": "Call mom about Sunday", "source": "watch",
                            "created_at": "2026-12-01T19:58:00+00:00", "received_at": "2026-12-01T20:00:00.000000+00:00"}
    listed = client.get("/ideas", headers=auth).json()["ideas"]
    assert [i["id"] for i in listed] == [IDEA_ID]


def test_resending_the_same_id_is_harmless(client, auth):
    assert post(client, auth, id=IDEA_ID).status_code == 201
    again = post(client, auth, id=IDEA_ID, text="something else")
    assert again.status_code == 200 and again.json()["duplicate"] is True
    assert again.json()["idea"]["text"] == "Call mom about Sunday"
    assert len(client.get("/ideas", headers=auth).json()["ideas"]) == 1


def test_without_an_id_the_bridge_makes_one(client, auth):
    a = post(client, auth).json()["idea"]["id"]
    b = post(client, auth).json()["idea"]["id"]
    assert a != b and len(a) == 36


def test_since_returns_only_newer_ideas(settings, log_dir, auth):
    from fastapi.testclient import TestClient

    from bridge.app import create_app
    from bridge.logging_setup import setup_logging
    from bridge.storage import Storage

    clock = {"now": NOW}
    first = TestClient(create_app(settings, logger=setup_logging(log_dir, [settings.api_key], to_stdout=False),
                                  storage=Storage(None), now=lambda: clock["now"]))
    post(first, auth, id="old-1")
    clock["now"] = NOW + timedelta(minutes=5)
    post(first, auth, id="new-1", source="phone")
    newer = first.get("/ideas", params={"since": "2026-12-01T15:01:00-05:00"}, headers=auth).json()["ideas"]
    assert [i["id"] for i in newer] == ["new-1"] and newer[0]["source"] == "phone"
    assert [i["id"] for i in first.get("/ideas", params={"limit": 1}, headers=auth).json()["ideas"]] == ["old-1"]


def test_requires_the_api_key(client):
    assert client.post("/ideas", json={"text": "x"}).status_code == 401
    assert client.get("/ideas").status_code == 401


def test_rejects_bad_input_without_echoing_it(client, auth):
    for body in ({"text": ""}, {"text": "x" * 1001}, {"text": "ok", "id": "no spaces"}, {"text": "ok", "created_at": "2026-12-01T10:00:00"},
                 {"text": "ok", "source": "fridge"}, {"text": "\u0007\u0000 "}):
        response = client.post("/ideas", json=body, headers=auth)
        assert response.status_code == 422, body
        assert "fridge" not in response.text and "no spaces" not in response.text
    assert client.get("/ideas", params={"since": "yesterday"}, headers=auth).status_code == 422


def test_keeps_the_users_words_but_drops_control_characters(client, auth):
    idea = post(client, auth, text="  Buy [milk] <2%>\u0007\nand eggs  ").json()["idea"]
    assert idea["text"] == "Buy [milk] <2%>\nand eggs"


def test_purge_after_30_days_and_wipe(make_client, auth):
    from bridge.storage import Storage

    storage = Storage(None)
    client = make_client(storage=storage)
    post(client, auth, id="keep")
    storage.execute("INSERT INTO ideas (id, text, source, created_at, received_at) VALUES (?, ?, ?, ?, ?)",
                    ("old", "old idea", "watch", "2026-10-01T00:00:00+00:00", "2026-10-01T00:00:00+00:00"))
    assert storage.purge_all(NOW)["ideas"] == 1
    assert [i["id"] for i in client.get("/ideas", headers=auth).json()["ideas"]] == ["keep"]
    assert storage.purge_all(NOW + timedelta(days=31))["ideas"] == 1
    post(client, auth, id="again")
    assert storage.wipe_all()["ideas"] == 1
    assert client.get("/ideas", headers=auth).json()["ideas"] == []


def test_idea_text_never_reaches_the_log(client, auth, log_dir):
    post(client, auth, text="secret plan for the surprise party")
    client.get("/ideas", headers=auth)
    log = read_log(log_dir)
    assert '"event": "idea"' in log and '"status": "saved"' in log
    assert "surprise" not in log


def test_ideas_store_is_registered(client):
    assert "ideas" in client.app.state.ctx.storage.store_names


# Review of 595ee86 (docs/reviews/v15-watch-interaction.md), non-blocking 4-6 and blocking 4.

def test_keeps_zero_width_joiners_and_non_joiners(client, auth):
    family = "\U0001F468‍\U0001F469‍\U0001F467"  # one family emoji, joined by ZWJ
    persian = "می‌خواهم"  # ZWNJ inside a Persian word
    saved = post(client, auth, text=f"{family} {persian}\x07").json()["idea"]["text"]
    assert saved == f"{family} {persian}"


def test_same_instant_ideas_page_without_loss(client, auth):
    # The test clock is frozen: all three arrive "at the same time".
    for n in range(3):
        assert post(client, auth, id=f"i-{n}", text=f"idea {n}").status_code == 201
    first = client.get("/ideas", params={"limit": 2}, headers=auth).json()["ideas"]
    assert [i["id"] for i in first] == ["i-0", "i-1"]
    rest = client.get("/ideas", params={"since": first[-1]["received_at"]}, headers=auth).json()["ideas"]
    assert [i["id"] for i in rest] == ["i-2"]


def test_out_of_range_times_are_422_not_500(client, auth):
    assert post(client, auth, created_at="0001-01-01T00:00:00+05:00").status_code == 422
    assert client.get("/ideas", params={"since": "9999-12-31T23:59:59-05:00"}, headers=auth).status_code == 422


def test_a_watch_made_idea_of_1000_code_points_is_accepted(client, auth):
    # AmikaCore's QuickIdea.make now cuts at 1000 code points, which is what this limit counts.
    thumbs = "\U0001F44D\U0001F3FD" * 500
    assert len(thumbs) == 1000
    assert post(client, auth, text=thumbs).status_code == 201
    assert post(client, auth, text=thumbs + "x").status_code == 422

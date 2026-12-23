"""The Bridge's routes for turns the iPhone answers (amika-watch-bridge/bridge/phone_brain.py) against her real brain:
recall through the Bridge is recall in her brain, and a turn filed through the Bridge is hers on the Mac's next turn."""
from __future__ import annotations

import pytest

pytest.importorskip("fastapi")
from test_bridge_live import AUTH, mac, settled, talk  # noqa: E402,F401  (mac is a fixture)


def test_recall_through_the_bridge_is_recall_in_her_brain(mac):
    env = mac()
    with env.client as client:
        assert talk(client, "My name is Sam and my dog is called Max.").status_code == 200
        # crisis-reach (d), D-469: a turn's facts are learned once the next turn's crisis verdict settles clear
        assert talk(client, "Thanks.").status_code == 200
        assert settled(env.store, {"turns": 2, "facts": 2})
        for message in ("What's my dog's name?", "Hello", ""):
            mine = env.store.recall(message, env.brain.max_turns)
            got = client.post("/brain/recall", json={"text": message}, headers=AUTH).json()
            assert got["source"] == "brain"
            assert (tuple(got["facts"]), tuple(got["moments"]), got["block"]) == (mine.facts, mine.moments, mine.block())
        assert got["core"] == ["Their name is Sam."]
    assert len(env.mind.calls) == 2  # recall asked no model (the two calls are the two turns)


def test_a_turn_filed_through_the_bridge_is_recalled_by_the_macs_brain_on_the_next_turn(mac):
    env = mac()
    with env.client as client:
        filed = client.post("/brain/turns", headers=AUTH, json={"turns": [
            {"turn_id": "phone-1", "session_id": "s-phone", "user": "My name is Sam and my dog is called Max.",
             "amika": "Max. Good name.", "at": "2026-12-01T15:00:00-05:00"}]})
        assert filed.status_code == 200 and filed.json() == {"filed": 1, "skipped": 0, "stored": 2, "brain": "filed", "error": ""}
        again = client.post("/brain/turns", headers=AUTH, json={"turns": [
            {"turn_id": "phone-1", "session_id": "s-phone", "user": "My name is Sam and my dog is called Max.",
             "amika": "Max. Good name.", "at": "2026-12-01T15:00:00-05:00"}]})
        assert again.json() == {"filed": 0, "skipped": 1, "stored": 0, "brain": "filed", "error": ""}
        assert env.store.counts()["turns"] == 1
        assert talk(client, "What's my dog's name?").status_code == 200  # the Mac answers the next turn
        history, text, context = env.mind.calls[-1]
        assert history == [("My name is Sam and my dog is called Max.", '[casual_neutral]"Max. Good name."')]
        assert "What you remember about him:" in context and "Their dog is called Max." in context
        chat = client.get("/chat/history", params={"limit": 50}, headers=AUTH).json()["turns"]
        assert [(t["role"], t["text"]) for t in chat][:2] == [("user", "My name is Sam and my dog is called Max."),
                                                               ("amika", "Max. Good name.")]


def test_delete_all_from_the_app_deletes_filed_turns_in_her_brain(mac):
    env = mac()
    with env.client as client:
        client.post("/brain/turns", headers=AUTH, json={"turns": [
            {"turn_id": "phone-1", "session_id": "s-phone", "user": "My name is Sam.", "amika": "Sam. Got it.",
             "at": "2026-12-01T15:00:00-05:00"}]})
        assert env.store.counts()["turns"] == 1
        wiped = client.request("DELETE", "/data", headers=AUTH, json={"confirm": "DELETE"})
        assert wiped.status_code == 200, wiped.text
        assert env.store.counts() == {"turns": 0, "facts": 0}
        assert client.post("/brain/recall", json={"text": "What is my name?"}, headers=AUTH).json()["facts"] == []
        assert client.get("/chat/history", params={"limit": 50}, headers=AUTH).json()["turns"] == []

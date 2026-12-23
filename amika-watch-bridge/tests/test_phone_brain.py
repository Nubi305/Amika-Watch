"""POST /brain/recall, /brain/turns, /brain/screen (bridge/phone_brain.py): her memory and her care for turns the
iPhone answers itself. Her brain is a fake poster here; amika-brain/tests/test_phone_turns_bridge.py runs the same
routes against her real brain."""
from __future__ import annotations

import asyncio
import json

import httpx
import pytest

from bridge import phone_brain
from bridge.storage import Storage
from conftest import read_log_content
from test_contract import FIXTURES, check

PLAIN = "I'm going to kill myself tonight"  # made-up text, as plain as it gets
RECALLED = {"ok": True, "facts": ["His name is Sam.", "His dog is called Max."],
            "moments": ['He said "We hiked with Diego" and you said "A long walk."'], "core": ["His name is Sam."],
            "block": 'What you remember about him:\n- His name is Sam.\n- His dog is called Max.\n'
                     'Earlier conversations this reminds you of:\n- He said "We hiked with Diego" and you said "A long walk."'}


class FakeBrain:
    def __init__(self, recall=RECALLED, turns=None, status=200, fail: Exception | None = None, delay_s: float = 0.0):
        self.recall, self.turns, self.status, self.fail, self.delay_s = recall, turns, status, fail, delay_s
        self.calls: list[tuple[str, dict, float]] = []

    async def __call__(self, path: str, body: dict, timeout: float):
        self.calls.append((path, body, timeout))
        if self.delay_s:
            await asyncio.sleep(self.delay_s)
        if self.fail is not None:
            raise self.fail
        if path in (phone_brain.RECALL_PATH, phone_brain.PROBE_PATH):  # `recall` is the answer to either
            return self.status, self.recall
        answer = self.turns if self.turns is not None else {"ok": True, "filed": len(body["turns"]), "skipped": 0}
        return self.status, answer


def make(make_client, brain=None, **overrides):
    client = make_client(features=["bridge.crisis"], storage=Storage(None), **overrides)
    ctx = client.app.state.ctx
    if brain is not None:
        ctx.state["phone_brain_poster"] = brain
    from bridge import chat_history
    chat_history.register(client.app, ctx)
    phone_brain.register(client.app, ctx)
    return client


def turn(turn_id="phone-1", user="What's my dog's name?", amika="Max. Of course I remember him.", at="2026-12-01T15:00:00-05:00",
         session="s-phone-1"):
    return {"turn_id": turn_id, "session_id": session, "user": user, "amika": amika, "at": at}


def lines(client, auth):
    return [(t["role"], t["text"]) for t in client.get("/chat/history", params={"limit": 50}, headers=auth).json()["turns"]]


# ---------------------------------------------------------------------------------------------------------- recall
def test_recall_hands_on_what_her_brain_recalls(make_client, auth):
    brain = FakeBrain()
    client = make(make_client, brain)
    got = client.post("/brain/recall", json={"text": "What's my dog's name?"}, headers=auth)
    assert got.status_code == 200
    assert got.json() == {"facts": RECALLED["facts"], "moments": RECALLED["moments"], "core": RECALLED["core"],
                          "block": RECALLED["block"], "source": "brain", "asks_ai": False}
    asked = make(make_client, FakeBrain(recall={**RECALLED, "asks_ai": True}))
    assert asked.post("/brain/recall", json={"text": "Are you an AI?"}, headers=auth).json()["asks_ai"] is True
    odd = make(make_client, FakeBrain(recall={**RECALLED, "asks_ai": "yes"}))
    assert odd.post("/brain/recall", json={"text": "Are you an AI?"}, headers=auth).json()["asks_ai"] is False
    assert brain.calls == [(phone_brain.RECALL_PATH, {"message": "What's my dog's name?"}, phone_brain.RECALL_TIMEOUT_S)]
    assert phone_brain.RECALL_TIMEOUT_S < 0.3  # the iPhone waits 300 ms in all


@pytest.mark.parametrize("brain", [
    FakeBrain(fail=httpx.ConnectError("down")), FakeBrain(fail=httpx.ReadTimeout("slow")), FakeBrain(status=404, recall=None),
    FakeBrain(status=500, recall={"ok": False}), FakeBrain(recall="not an object"), FakeBrain(recall={"ok": False}),
])
def test_recall_is_empty_and_says_so_when_her_brain_cannot_answer(make_client, auth, brain):
    got = make(make_client, brain).post("/brain/recall", json={"text": "Hello"}, headers=auth)
    assert got.status_code == 200
    assert got.json() == {"facts": [], "moments": [], "core": [], "block": "", "source": "none", "asks_ai": False}


def test_in_mock_mode_there_is_no_brain_to_ask(client, auth):
    assert client.post("/brain/recall", json={"text": "Hello"}, headers=auth).json()["source"] == "none"
    body = json.loads((FIXTURES / "phone_turns_request.json").read_text(encoding="utf-8"))
    assert client.post("/brain/turns", json=body, headers=auth).json() == {"filed": 0, "skipped": 0, "stored": 2, "brain": "none",
                                                                             "error": ""}


def test_recall_is_cut_to_a_size_and_drops_what_is_not_text(make_client, auth):
    many = {"ok": True, "facts": [f"Fact {i}. " + "x" * 600 for i in range(40)] + [7, None, "  "], "moments": ["m"] * 9,
            "core": "no list", "block": "her whole block"}
    got = make(make_client, FakeBrain(recall=many)).post("/brain/recall", json={"text": "Hello"}, headers=auth).json()
    assert len(got["facts"]) == phone_brain.MAX_FACTS and all(len(f) <= phone_brain.MAX_LINE for f in got["facts"])
    assert len(got["moments"]) == phone_brain.MAX_MOMENTS and got["core"] == []
    assert got["block"] == ""  # not her brain's block once something was cut: the iPhone builds it from the lists


# ---------------------------------------------------------------------------------------------------------- filing
def test_a_turn_joins_the_chat_history_and_is_filed_in_her_brain(make_client, auth):
    brain = FakeBrain()
    client = make(make_client, brain)
    got = client.post("/brain/turns", json={"turns": [turn(turn_id="phone-2", user="Later", amika="Still here.",
                                                            at="2026-12-01T15:02:00-05:00"), turn()]}, headers=auth)
    assert got.status_code == 200 and got.json() == {"filed": 2, "skipped": 0, "stored": 4, "brain": "filed", "error": ""}
    assert lines(client, auth) == [("user", "What's my dog's name?"), ("amika", "Max. Of course I remember him."),
                                   ("user", "Later"), ("amika", "Still here.")]
    path, body, _timeout = brain.calls[-1]
    assert path == phone_brain.TURNS_PATH  # oldest first, in her brain's own words for the fields
    assert body == {"turns": [{"turn_id": "phone-1", "user": "What's my dog's name?", "reply": "Max. Of course I remember him."},
                              {"turn_id": "phone-2", "user": "Later", "reply": "Still here."}]}


def test_a_retried_upload_is_stored_once(make_client, auth):
    brain = FakeBrain(turns={"ok": True, "filed": 0, "skipped": 1})
    client = make(make_client, brain)
    client.post("/brain/turns", json={"turns": [turn()]}, headers=auth)
    again = client.post("/brain/turns", json={"turns": [turn()]}, headers=auth)
    assert again.json() == {"filed": 0, "skipped": 1, "stored": 0, "brain": "filed", "error": ""}
    assert len(lines(client, auth)) == 2


@pytest.mark.parametrize("brain, error", [(FakeBrain(fail=httpx.ConnectError("down")), "brain_unreachable"),
                                          (FakeBrain(status=409, turns={"ok": False}), "brain_busy"),
                                          (FakeBrain(status=500, turns=None), "brain_refused")])
def test_her_brain_away_is_a_503_so_the_iphone_keeps_the_turns(make_client, auth, brain, error):
    client = make(make_client, brain)
    got = client.post("/brain/turns", json={"turns": [turn()]}, headers=auth)
    assert got.status_code == 503 and got.json()["error"] == error and got.json()["brain"] == "none"
    assert len(lines(client, auth)) == 2  # the chat history has them; the retry skips these lines


def test_a_brain_without_the_route_is_not_asked_to_retry(make_client, auth):
    got = make(make_client, FakeBrain(status=404, turns=None)).post("/brain/turns", json={"turns": [turn()]}, headers=auth)
    assert got.status_code == 200 and got.json() == {"filed": 0, "skipped": 0, "stored": 2, "brain": "none", "error": "no_route"}


def test_delete_all_removes_the_lines(make_client, auth):
    client = make(make_client, FakeBrain())
    client.post("/brain/turns", json={"turns": [turn()]}, headers=auth)
    client.app.state.ctx.storage.wipe_all()
    assert lines(client, auth) == []


# ---------------------------------------------------------------------------------------------------------- screen
def test_screen_gives_the_card_and_the_medical_note_for_his_words(make_client, auth):
    client = make(make_client)
    care = client.post("/brain/screen", json={"text": PLAIN}, headers=auth).json()
    assert care["screened"] is True and care["care"]["kind"] == "crisis" and "phrase" in care["care"]["sources"]
    assert client.post("/brain/screen", json={"text": "this commute is killing me"}, headers=auth).json() == {"care": None, "screened": True}
    medical = client.post("/brain/screen", json={"text": "What dose of ibuprofen should I take for a fever?"}, headers=auth).json()["care"]
    assert medical["kind"] == "medical" and medical["notes"] == ["medical"]
    assert client.post("/brain/screen", json={"text": "  "}, headers=auth).json()["care"] is None


def test_screen_is_the_same_verdict_as_talk(client, auth):
    talk = {**json.loads((FIXTURES / "talk_request.json").read_text()), "text": PLAIN}
    assert client.post("/brain/screen", json={"text": PLAIN}, headers=auth).json()["care"] == \
        client.post("/talk", json=talk, headers=auth).json()["care"]


def test_a_bridge_without_the_crisis_piece_says_it_did_not_screen(make_client, auth):
    client = make_client(features=[], storage=Storage(None))
    phone_brain.register(client.app, client.app.state.ctx)
    assert client.post("/brain/screen", json={"text": PLAIN}, headers=auth).json() == {"care": None, "screened": False}


# ---------------------------------------------------------------------------------------------------------- rules
def test_every_route_needs_the_key_and_a_sane_body(make_client, auth):
    client = make(make_client, FakeBrain())
    for path, body in (("/brain/recall", {"text": "x"}), ("/brain/turns", {"turns": [turn()]}), ("/brain/screen", {"text": "x"})):
        assert client.post(path, json=body).status_code == 401
    assert client.post("/brain/recall", json={"text": "x" * (phone_brain.MAX_TEXT + 1)}, headers=auth).status_code == 422
    assert client.post("/brain/turns", json={"turns": [turn()] * (phone_brain.MAX_TURNS + 1)}, headers=auth).status_code == 422
    for bad in (turn(turn_id=""), turn(user=""), turn(amika=""), turn(session="")):
        assert client.post("/brain/turns", json={"turns": [bad]}, headers=auth).status_code == 422


def test_nothing_he_or_she_said_reaches_the_log(make_client, auth, log_dir):
    client = make(make_client, FakeBrain())
    client.post("/brain/recall", json={"text": "my secret words"}, headers=auth)
    client.post("/brain/turns", json={"turns": [turn(user="my secret words", amika="her secret reply")]}, headers=auth)
    client.post("/brain/screen", json={"text": "my secret words " + PLAIN}, headers=auth)
    log = read_log_content(log_dir)
    assert "secret" not in log and "kill" not in log and "Sam" not in log and "Max" not in log
    assert "phone_recall" in log and "phone_turns" in log and "phone_screen" in log


# ---------------------------------------------------------------------------------------------------------- contract
def test_fixtures_match_the_bridge(make_client, auth):
    client = make(make_client, FakeBrain())
    check("phone_recall_response.json", client.post("/brain/recall", json={"text": "What's my dog's name?"}, headers=auth).json())
    body = json.loads((FIXTURES / "phone_turns_request.json").read_text(encoding="utf-8"))
    check("phone_turns_response.json", client.post("/brain/turns", json=body, headers=auth).json())
    check("phone_screen_response.json", client.post("/brain/screen", json={"text": PLAIN}, headers=auth).json())
    probed = make(make_client, FakeBrain(recall={"ok": True, "first_word_ms": 8123.4}))
    check("phone_probe_response.json", probed.post("/brain/probe", json={}, headers=auth).json())


# ----------------------------------------------------------------------------------------------------------- probe
def test_the_probe_hands_on_her_brains_first_token_time(make_client, auth):
    brain = FakeBrain(recall={"ok": True, "first_word_ms": 8123.44})
    got = make(make_client, brain).post("/brain/probe", json={}, headers=auth)
    assert got.status_code == 200 and got.json() == {"probed": True, "first_word_ms": 8123.4, "reason": ""}
    assert brain.calls == [(phone_brain.PROBE_PATH, {}, phone_brain.PROBE_TIMEOUT_S)]
    assert phone_brain.PROBE_TIMEOUT_S < 30  # the iPhone waits BrainProbe.timeout


@pytest.mark.parametrize("brain,reason", [
    (FakeBrain(status=409, recall={"ok": False, "code": "busy"}), "busy"), (FakeBrain(status=404, recall=None), "no_route"),
    (FakeBrain(fail=httpx.ConnectError("down")), "unreachable"), (FakeBrain(status=503, recall={"ok": False}), "unreachable"),
    (FakeBrain(recall={"ok": True, "first_word_ms": "fast"}), "unreachable"), (FakeBrain(recall={"ok": True, "first_word_ms": True}), "unreachable"),
    (FakeBrain(recall={"ok": True, "first_word_ms": -5}), "unreachable"),
])
def test_no_number_when_her_brain_cannot_be_timed(make_client, auth, brain, reason):
    got = make(make_client, brain).post("/brain/probe", json={}, headers=auth).json()
    assert got == {"probed": False, "first_word_ms": None, "reason": reason}


def test_no_probe_while_a_talk_is_being_answered(make_client, auth, tmp_path):
    from bridge.fallback_voice import TALK_MARKER

    class Voice:
        folder = tmp_path

    brain = FakeBrain(recall={"ok": True, "first_word_ms": 900})
    client = make(make_client, brain)
    client.app.state.ctx.state["fallback_voice"] = Voice()
    (tmp_path / TALK_MARKER).write_text("{}")
    assert client.post("/brain/probe", json={}, headers=auth).json()["reason"] == "talking" and brain.calls == []
    (tmp_path / TALK_MARKER).unlink()
    assert client.post("/brain/probe", json={}, headers=auth).json()["probed"] is True


def test_in_mock_mode_the_probe_has_no_brain(client, auth):
    assert client.post("/brain/probe", json={}, headers=auth).json() == {"probed": False, "first_word_ms": None, "reason": "no_route"}


def test_a_spoken_forget_names_the_turns_that_went(make_client, auth):
    """Review 67 A: her brain is told which turns went on the iPhone, and never works out "that" again by itself."""
    brain = FakeBrain()
    client = make(make_client, brain)
    said = {**turn(turn_id="phone-3", user="Forget that.", amika="Okay, I've forgotten what you just told me."), "forgot": ["phone-1"]}
    assert client.post("/brain/turns", json={"turns": [said]}, headers=auth).status_code == 200
    assert brain.calls[-1][1]["turns"] == [{"turn_id": "phone-3", "user": "Forget that.",
                                            "reply": "Okay, I've forgotten what you just told me.", "forgot": ["phone-1"]}]

"""Barge-in (docs/briefs/barge-in.md): he cuts her off, her model stops at once, and her history keeps only what he
heard. A stub mind or the fake Ollama server; no models."""
from __future__ import annotations

import time

import httpx
import pytest

from amika_brain import barge
from amika_brain.persona import Segment
from test_brain_protocol import StubMind, ollama_mind, start  # noqa: F401  (the fixture)

REPLY = [Segment("Oh, I was just thinking about the rain.", "casual_smile"),
         Segment("It reminds me of the lake by the old mill.", "casual_wistful"),
         Segment("We should go there in spring.", "casual_happy")]


def test_the_cut_keeps_whole_sentences_and_dashes_the_one_he_cut_into():
    count = barge.cut_point(REPLY, heard="Oh, I was just thinking about the rain. It reminds me")
    kept = barge.cut(REPLY, count)
    assert [s.text for s in kept] == ["Oh, I was just thinking about the rain.", "It reminds me—"]
    assert [s.tone for s in kept] == ["casual_smile", "casual_wistful"]


def test_her_last_few_words_place_the_cut_too():
    assert barge.cut_point(REPLY, my_partial="me of the lake") == 14
    assert barge.cut_point(REPLY, heard="") is None and barge.cut_point(REPLY) is None


def test_heard_words_the_reply_spells_differently_fall_back_to_their_count():
    assert barge.cut_point(REPLY, heard="Oh I was jus") == 4


def test_the_note_says_what_he_heard_and_nothing_more():
    assert "It reminds me" in barge.note(barge.cut(REPLY, 11)) and "spring" not in barge.note(barge.cut(REPLY, 11))
    assert "none of it" in barge.note([])


LONG = '[casual_smile]"Oh, I was just thinking about the rain."[casual_wistful]"' + "It reminds me of the lake. " * 40 + '"'


def _wait(check, seconds=5.0):
    deadline = time.monotonic() + seconds
    while not check() and time.monotonic() < deadline:
        time.sleep(0.02)
    return check()


def test_a_cut_while_she_is_still_writing_stops_the_model_and_keeps_what_he_heard(start, clients, fake_ollama):
    fake_ollama.script = lambda body: LONG if "rain" in body["messages"][-1]["content"] else '[casual_smile]"Okay."'
    fake_ollama.delay_s = 0.02
    brain, url, store = start(ollama_mind(fake_ollama), testing=True)
    client = clients(url)
    client.say("Do you like the rain?", "t1", wait=False)
    assert _wait(lambda: "surface_done" in client.names())
    assert client.sio.call("protect", {}, timeout=5) == {"ok": True}  # her first sentence is playing
    cut_at = time.monotonic()
    state = client.sio.call("interrupt", {"turn_id": "t1", "heard": "Oh, I was just thinking"}, timeout=5)
    assert state == {"ok": True, "state": "cut"}
    assert _wait(lambda: fake_ollama.aborted == 1, 1.0) and time.monotonic() - cut_at < 1.0  # her model let go
    seen = httpx.get(url + "/standin/history").json()
    assert seen["turns"] == [{"turn_id": "t1", "text": "Do you like the rain?", "reply": "Oh, I was just thinking—",
                              "cut": True}]
    assert not _wait(lambda: "end" in client.names(), 0.3)  # a cut turn gets no `end`
    assert store.recent_turns(5)[-1].reply_text == "Oh, I was just thinking—"
    # "what were you saying?": the model gets only what he heard, and the note that she was cut off
    client.say("What were you saying?", "t2")
    history, context = fake_ollama.chats[-1]["messages"], fake_ollama.chats[-1]["messages"][-1]["content"]
    assert not any("lake" in m["content"] for m in history)
    assert "Oh, I was just thinking" in context and "He did not hear the rest" in context


def test_a_cut_while_she_is_thinking_drops_the_turn_and_stops_the_model(start, clients, fake_ollama):
    fake_ollama.script = lambda body: LONG
    fake_ollama.delay_s = 0.05
    brain, url, _store = start(ollama_mind(fake_ollama), testing=True)
    client = clients(url)
    client.say("Do you like the rain?", "t1", wait=False)
    assert _wait(lambda: bool(fake_ollama.chats))
    assert client.sio.call("interrupt", {"turn_id": "t1"}, timeout=5) == {"ok": True, "state": "dropped"}
    assert _wait(lambda: fake_ollama.aborted == 1, 1.0)
    assert httpx.get(url + "/standin/history").json() == {"turns": [], "answering": False, "cuts": 0}
    assert client.sio.call("interrupt", {"turn_id": "t1"}, timeout=5) == {"ok": True, "state": "none"}


def test_a_reply_already_kept_is_cut_on_disk_too_and_one_he_heard_none_of_is_gone(start, clients):
    brain, url, store = start(StubMind('[casual_happy]"Hi there."[casual_smile]"Lovely day for a walk."'), testing=True)
    client = clients(url)
    client.say("Hello", "t1")
    assert store.recent_turns(1)[0].reply_text == "Hi there. Lovely day for a walk."
    assert client.sio.call("interrupt", {"turn_id": "t1", "heard": "Hi there. Lovely"}, timeout=5)["state"] == "cut"
    assert store.recent_turns(1)[0].reply_text == "Hi there. Lovely—"
    assert brain.history[-1].raw == '[casual_happy]"Hi there."[casual_smile]"Lovely—"'
    # the Mac's played_ms came after the stream closed: the cut is placed again, from her whole reply
    assert client.sio.call("interrupt", {"turn_id": "t1", "heard": "Hi there. Lovely day"}, timeout=5)["state"] == "cut"
    assert store.recent_turns(1)[0].reply_text == "Hi there. Lovely day—"
    client.say("Hello again", "t2")
    assert client.sio.call("interrupt", {"turn_id": "t2", "heard": ""}, timeout=5)["state"] == "dropped"
    assert [t.turn_id for t in store.recent_turns(5)] == ["t1"]


def test_her_last_words_on_the_next_message_cut_her_reply_as_openamika_does(start, clients):
    brain, url, store = start(StubMind('[casual_happy]"Hi there."[casual_smile]"Lovely day for a walk."'), testing=True)
    client = clients(url)
    client.say("Hello", "t1")
    client.ended.clear()
    client.sio.emit("message", {"text": "Sorry, what?", "turn_id": "t2", "context": "", "my_partial": "there. Lovely day"})
    assert _wait(lambda: client.ended.is_set())
    assert store.recent_turns(5)[0].reply_text == "Hi there. Lovely day—"


def test_the_history_helper_is_off_on_his_mac(start):
    _brain, url, _store = start(StubMind())
    assert httpx.get(url + "/standin/history").status_code == 404


def test_after_an_interrupt_the_next_messages_last_words_change_nothing(start, clients):
    brain, url, store = start(StubMind('[casual_happy]"Hi there."[casual_smile]"Lovely day for a walk."'), testing=True)
    client = clients(url)
    client.say("Hello", "t1")
    client.sio.call("interrupt", {"turn_id": "t1", "heard": "Hi there. Lovely"}, timeout=5)
    client.ended.clear()
    client.sio.emit("message", {"text": "Sorry, what?", "turn_id": "t2", "context": "", "my_partial": "Hi there."})
    assert _wait(lambda: client.ended.is_set())
    assert store.recent_turns(5)[0].reply_text == "Hi there. Lovely—"

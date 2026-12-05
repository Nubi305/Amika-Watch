"""Listen-ahead (docs/briefs/listen-ahead.md): a turn the Bridge starts at his provisional end leaves no trace in her
brain when he goes on (dropped before `protect`), and is like any turn once kept. Stub minds and the fake Ollama server;
no models, made-up words."""
from __future__ import annotations

import time

import httpx

from amika_brain.memory import Recall
from test_brain_protocol import StubMind, ollama_mind, start  # noqa: F401  (the fixture)

LONG = '[casual_smile]"Oh, I was just thinking about the rain."[casual_wistful]"' + "It reminds me of the lake. " * 40 + '"'


def _wait(check, seconds=5.0):
    deadline = time.monotonic() + seconds
    while not check() and time.monotonic() < deadline:
        time.sleep(0.02)
    return check()


def _spy_recall(store, follow_up="How did the bakery interview go?"):
    marks: list[bool] = []

    def recall(message, *args, mark=True, **kwargs):
        marks.append(mark)
        return Recall((), (), follow_up)

    store.recall = recall
    return marks


def test_a_provisional_turn_he_went_on_from_leaves_no_trace(start, clients, fake_ollama):
    fake_ollama.script = lambda body: LONG
    fake_ollama.delay_s = 0.05
    brain, url, store = start(ollama_mind(fake_ollama), testing=True)
    marks = _spy_recall(store)
    brain._cut_note = "He cut you off. He heard: \"Oh, I was\""
    client = clients(url)
    client.sio.emit("message", {"text": "I was thinking maybe we could", "turn_id": "p1", "context": "",
                                "channel": "voice", "voice": True, "provisional": True})
    assert _wait(lambda: bool(fake_ollama.chats))
    assert "He heard" in fake_ollama.chats[-1]["messages"][-1]["content"]  # the turn read the note
    assert client.sio.call("interrupt", {"turn_id": "p1"}, timeout=5) == {"ok": True, "state": "dropped"}
    assert _wait(lambda: fake_ollama.aborted == 1, 1.0)  # her model let go
    assert marks == [False]  # the follow-up it saw was not marked asked
    assert brain._cut_note.startswith("He cut you off")  # the note waits for his real turn
    assert brain._provisional == set()
    assert httpx.get(url + "/standin/history").json() == {"turns": [], "answering": False, "cuts": 0}
    assert store.recent_turns(5) == []
    # his whole turn comes next and is like any other: it reads the note, and its follow-up is marked
    fake_ollama.script = lambda body: '[casual_smile]"Sure, let us go."'
    fake_ollama.delay_s = 0.0
    client.say("I was thinking maybe we could go to the lake on Sunday", "t2")
    assert "He heard" in fake_ollama.chats[-1]["messages"][-1]["content"]
    assert marks == [False, True]
    assert [t.turn_id for t in store.recent_turns(5)] == ["t2"]


def test_a_new_message_drops_a_provisional_turn_without_trace_too(start, clients):
    mind = StubMind('[casual_happy]"Hi there."')
    brain, url, store = start(mind, testing=True)
    marks = _spy_recall(store)
    client = clients(url)
    client.sio.emit("message", {"text": "and, um, then", "turn_id": "p1", "context": "", "provisional": True})
    assert _wait(lambda: "end" in client.names())
    brain._cut_note = ""
    brain.history[-1].cut_note_taken = "the note"  # what the provisional turn took
    client.say("and, um, then we went home", "t2", keep=False)
    assert "the note" in mind.calls[-1][2]  # what the dropped turn took went back, for his whole turn
    assert [t.turn_id for t in brain.history] == ["t2"] and brain._provisional == set()
    assert marks[0] is False


def test_a_confirmed_provisional_turn_is_kept_and_marks_its_follow_up_at_protect(start, clients):
    brain, url, store = start(StubMind('[casual_happy]"Hi there."'), testing=True)
    marks = _spy_recall(store)
    client = clients(url)
    client.ended.clear()
    client.sio.emit("message", {"text": "Morning!", "turn_id": "p1", "context": "", "provisional": True})
    assert _wait(lambda: client.ended.is_set())
    assert marks == [False]
    assert client.sio.call("protect", {}, timeout=5) == {"ok": True}  # his end confirmed: the Bridge keeps it
    assert marks == [False, True]
    client.sio.call("speech_done", {"turn_id": "p1"}, timeout=5)
    assert [t.turn_id for t in store.recent_turns(5)] == ["p1"]
    assert brain._provisional == set()


def test_a_provisional_turn_with_no_follow_up_does_not_look_again(start, clients):
    brain, url, store = start(StubMind('[casual_happy]"Hi there."'), testing=True)
    marks = _spy_recall(store, follow_up="")
    client = clients(url)
    client.ended.clear()
    client.sio.emit("message", {"text": "Morning!", "turn_id": "p1", "context": "", "provisional": True})
    assert _wait(lambda: client.ended.is_set())
    client.sio.call("protect", {}, timeout=5)
    assert marks == [False]


def test_a_dropped_provisional_turn_does_not_leave_her_reading_ahead_stopped(start, clients, fake_ollama):
    """The lead's must: his ears stop the reading ahead for the provisional turn, which never reaches its `end`; after
    the drop the next idle reading ahead still starts, on the history without the dropped turn."""
    from test_brain_protocol import BRIDGE, read_aheads

    brain, url, _store = start(ollama_mind(fake_ollama), preread_idle_s=0.05)
    client = clients(url)
    client.say("Hello", "t1", BRIDGE)
    assert _wait(lambda: brain.prereads["done"] == 1)
    with brain.activity("ear"):  # his clip so far reaches her ears: the reading ahead is stopped
        pass
    fake_ollama.script = lambda body: LONG
    fake_ollama.delay_s = 0.05
    client.sio.emit("message", {"text": "I was thinking maybe we could", "turn_id": "p1", "context": BRIDGE,
                                "channel": "voice", "voice": True, "provisional": True})
    assert _wait(lambda: any(c["messages"][-1]["content"].endswith("maybe we could") for c in fake_ollama.chats))
    assert client.sio.call("interrupt", {"turn_id": "p1"}, timeout=5) == {"ok": True, "state": "dropped"}
    assert _wait(lambda: brain.prereads["done"] == 2, 5.0), brain.prereads  # it starts again in the quiet
    last = read_aheads(fake_ollama)[-1]["messages"]
    assert not any("maybe we could" in m["content"] for m in last)  # the dropped turn is not in what it read


def test_a_provisional_turn_reads_its_prompt_in_pieces_and_an_ordinary_turn_in_one_request(start, clients, fake_ollama):
    """llama-server does not stop a read under way (D-175): a dropped turn's whole read took the CPU his next clip's
    ears needed (Intel run 47477661178). A provisional turn reads what is new in pieces first, then streams her reply."""
    mind = ollama_mind(fake_ollama)
    mind.preread_piece_tokens = 16
    _brain, url, _store = start(mind, preread=False)
    client = clients(url)
    client.say("I was thinking maybe we could go to the lake on Sunday afternoon if the weather holds", "t1")
    assert fake_ollama.warms == [] or all(w["messages"][-1]["content"] == "..." for w in fake_ollama.warms)
    before = len(fake_ollama.warms)
    words = "and maybe we could take the dog and some sandwiches"
    client.sio.emit("message", {"text": words, "turn_id": "p1", "context": "", "channel": "voice", "voice": True,
                                "provisional": True})
    assert _wait(lambda: any(c["messages"][-1]["content"].endswith(words) for c in fake_ollama.chats))
    read = fake_ollama.warms[before:]
    assert len(read) >= 3  # pieces of about 64 characters, each one token
    reply = [c for c in fake_ollama.chats if c["messages"][-1]["content"].endswith(words)][-1]["messages"]
    for piece in read:  # each piece is the prompt cut a little further on: the start of the reply's prompt
        last = piece["messages"][-1]
        assert piece["messages"][:-1] == reply[:len(piece["messages"]) - 1]
        assert reply[len(piece["messages"]) - 1]["content"].startswith(last["content"])
    assert not any(p["messages"] == reply for p in read)  # the whole prompt is read once, by the reply


def test_a_stop_during_a_pieced_read_ends_it_at_the_piece_and_asks_for_no_reply(fake_ollama):
    import threading

    mind = ollama_mind(fake_ollama)
    fake_ollama.models.append("qwen3:8b")
    fake_ollama.warm_s = 0.2
    stop, stats = threading.Event(), {}
    text = "and then " * 40
    timer = threading.Timer(0.3, stop.set)
    timer.start()
    began = time.monotonic()
    out = list(mind.stream([("Hi", '[casual_happy]"Hello."')], text, "", stop, stats, piece_tokens=16))
    took = time.monotonic() - began
    assert out == [] and fake_ollama.chats == [] and 1 <= len(fake_ollama.warms) <= 3
    assert took < 0.8  # the piece under way finished, no more were asked for
    # without a stop: the pieces, then the reply, and the counts summed
    fake_ollama.warm_s = 0.0
    stats = {}
    out = "".join(mind.stream([("Hi", '[casual_happy]"Hello."')], "Hello again", "", threading.Event(), stats, piece_tokens=16))
    assert out and stats["pieces"] >= 1 and stats["prompt_eval_count"] >= 880 * stats["pieces"]

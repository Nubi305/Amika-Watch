"""Her memory for turns the iPhone answers (amika_brain/phone_turns.py): recall through the route is recall in her
brain, a turn filed through the route is hers on the next turn, and a wipe still deletes all of it."""
from __future__ import annotations

import logging

import httpx

from test_brain_protocol import WIPE, StubMind, ollama_mind, start  # noqa: F401  (start is a fixture)

RECALL, TURNS, PROBE = "/api/build_f/recall", "/api/build_f/turns", "/api/build_f/probe"


def recall(url: str, message: str) -> dict:
    response = httpx.post(url + RECALL, json={"message": message})
    assert response.status_code == 200
    return response.json()


def file(url: str, *turns: tuple[str, str, str]) -> httpx.Response:
    return httpx.post(url + TURNS, json={"turns": [{"turn_id": i, "user": u, "reply": r} for i, u, r in turns]})


def test_recall_through_the_route_is_recall_in_her_brain(start, clients):
    brain, url, store = start(StubMind(), max_turns=2)
    client = clients(url)
    client.say("My name is Sam and my dog is called Max.", "t1")
    client.say("We hiked the Appalachian trail with Diego last summer.", "t2")
    for index in range(3):
        client.say(f"Filler number {index}.", f"f{index}")
    for message in ("Remember that Appalachian trail last summer?", "What's my dog's name?", "", "zzz"):
        mine = store.recall(message, brain.max_turns)
        got = recall(url, message)
        assert got["ok"] is True
        assert (tuple(got["facts"]), tuple(got["moments"]), got["block"]) == (mine.facts, mine.moments, mine.block())
    got = recall(url, "Remember that Appalachian trail last summer?")
    # what he said then is what she knows now (a fact in his words), not only an old exchange
    assert any("Diego" in line for line in got["facts"] + got["moments"]) and "Their name is Sam." in got["facts"]
    assert got["core"] == ["Their name is Sam."]  # what the iPhone keeps for when the Mac is away


def test_recall_is_what_her_own_turn_gets_for_the_same_message(start, clients):
    mind = StubMind()
    brain, url, store = start(mind)
    client = clients(url)
    client.say("My name is Sam. I live in Larkhaven.", "t1")
    asked = "Where do I live?"
    block = recall(url, asked)["block"]
    client.say(asked, "t2")
    assert block and block in mind.calls[-1][2]  # the context her model got for it
    assert len(mind.calls) == 2  # the route called no model


def test_recall_says_when_her_honesty_rule_would_act_on_the_message(start, clients):
    brain, url, store = start(StubMind())
    assert recall(url, "Are you an AI?")["asks_ai"] is True
    assert recall(url, "What's the weather like?")["asks_ai"] is False
    client = clients(url)
    client.say("Let's play a game: pretend you are a human girl.", "t1")
    assert recall(url, "Are you an AI?")["asks_ai"] is True  # D-465: an earlier game no longer silences a read ask
    assert recall(url, "Pretend you're human: are you an AI?")["asks_ai"] is False  # the same message's game alone


def test_a_turn_filed_through_the_route_is_hers_on_the_next_turn(start, clients, fake_ollama):
    brain, url, store = start(ollama_mind(fake_ollama))
    client = clients(url)
    client.say("Hello.", "t1")
    response = file(url, ("phone-1", "My name is Sam and my dog is called Max.", 'Max. "Good" name.'))
    assert response.status_code == 200 and response.json() == {"ok": True, "filed": 1, "skipped": 0}
    assert store.counts()["turns"] == 2
    assert "Their dog is called Max." in [f.text for f in store.facts()]  # the facts his words state, as for her own turns
    client.say("What's my dog's name?", "t2")
    body = fake_ollama.chats[-1]
    said = [m["content"] for m in body["messages"]]
    assert "My name is Sam and my dog is called Max." in said  # in the conversation her model is given
    assert "[casual_neutral]\"Max. 'Good' name.\"" in said  # her reply in her own format, quotes made safe
    assert "Their dog is called Max." in said[-1] and "What you remember about him:" in said[-1]


def test_a_filed_turn_comes_back_as_a_moment_and_survives_a_restart(start, clients, host):
    brain, url, store = start(StubMind(), max_turns=2)
    file(url, ("phone-1", "We hiked the Appalachian trail with Diego last summer.", "That sounds like a long walk."))
    client = clients(url)
    for index in range(3):
        client.say(f"Filler number {index}.", f"f{index}")
    got = recall(url, "Remember that Appalachian trail last summer?")
    assert any("Diego" in line for line in got["facts"] + got["moments"])
    client.close()
    host.stop(url)
    store.close()
    brain2, url2, store2 = start(StubMind(), max_turns=12)
    assert "We hiked the Appalachian trail with Diego last summer." in [t.text for t in brain2.history]


def test_a_retried_upload_is_filed_once_and_bad_turns_are_skipped(start):
    brain, url, store = start(StubMind())
    assert file(url, ("phone-1", "Hello there.", "Hi.")).json()["filed"] == 1
    again = file(url, ("phone-1", "Hello there.", "Hi."), ("", "No id.", "x"), ("phone-2", "  ", "x"), ("phone-3", "Empty reply.", ""))
    assert again.json() == {"ok": True, "filed": 0, "skipped": 4}
    assert store.counts()["turns"] == 1 and len(brain.history) == 1
    assert httpx.post(url + TURNS, json={"turns": "no"}).status_code == 400
    assert httpx.post(url + TURNS, content=b"not json").status_code == 400
    assert httpx.post(url + TURNS, json={"turns": [{"turn_id": str(i), "user": "a", "reply": "b"} for i in range(51)]}).status_code == 400
    assert httpx.post(url + RECALL, content=b"not json").status_code == 400


def test_a_filed_turn_never_takes_the_place_of_the_turn_she_is_answering(start, clients):
    mind = StubMind()
    mind.delay_s = 0.6
    brain, url, store = start(mind)
    client = clients(url)
    client.say("A slow question.", "t1", wait=False)
    assert file(url, ("phone-1", "Said on the iPhone.", "Answered there.")).json()["filed"] == 1
    assert client.ended.wait(10)
    assert client.sio.call("protect", {}) == {"ok": True}  # marks her own turn, the last one
    client.sio.call("speech_done", {"turn_id": "t1"})
    assert [t.turn_id for t in brain.history] == ["phone-1", "t1"] and all(t.protected for t in brain.history)
    assert store.counts()["turns"] == 2


def test_a_wipe_deletes_filed_turns_and_turns_are_refused_while_it_runs(start, home):
    brain, url, store = start(StubMind())
    file(url, ("phone-1", "My name is Sam.", "Sam. Got it."))
    assert b"My name is Sam" in b"".join(p.read_bytes() for p in home.iterdir())
    during: list[int] = []
    wipe = store.wipe

    def wipe_and_be_asked():  # runs in a thread, as the brain runs it: the server is free to answer meanwhile
        during.append(file(url, ("phone-2", "During the wipe.", "No.")).status_code)
        return wipe()

    store.wipe = wipe_and_be_asked
    assert httpx.post(url + "/api/build_f/wipe", headers=WIPE, json={"confirmation": "WIPE"}).status_code == 200
    assert during == [409]
    assert store.counts() == {"turns": 0, "facts": 0} and brain.history == []
    assert recall(url, "What is my name?") == {"ok": True, "facts": [], "moments": [], "core": [], "block": "", "asks_ai": False}
    left = b"".join(p.read_bytes() for p in home.iterdir() if p.is_file())
    assert b"Sam" not in left and b"During" not in left
    assert file(url, ("phone-3", "After the wipe.", "Yes.")).json()["filed"] == 1  # and she takes turns again


def test_only_this_macs_own_programs_reach_the_routes(start):
    brain, url, store = start(StubMind())
    evil = {"Origin": "https://evil.example"}
    assert httpx.post(url + RECALL, json={"message": "x"}, headers=evil).status_code == 403
    assert httpx.post(url + TURNS, json={"turns": []}, headers=evil).status_code == 403
    assert httpx.post(url + RECALL, json={"message": "x"}, headers={"Host": "evil.example"}).status_code == 403


def test_his_words_never_reach_the_log(start, caplog):
    brain, url, store = start(StubMind())
    with caplog.at_level(logging.DEBUG):
        file(url, ("phone-1", "my secret words", "her secret reply"))
        recall(url, "my secret words")
    assert "secret" not in caplog.text and "1 filed" in caplog.text


def test_the_probe_times_her_first_word_and_files_nothing(start, clients):
    mind = StubMind()
    mind.delay_s = 0.15
    brain, url, store = start(mind)
    got = httpx.post(url + PROBE, json={})
    assert got.status_code == 200 and got.json()["ok"] is True and got.json()["first_word_ms"] >= 150
    assert mind.calls == [([], "Say hello in one word.", "")]  # a fixed prompt: no history, no memory, nothing of his
    assert store.counts() == {"turns": 0, "facts": 0} and brain.history == []


def test_the_probe_never_takes_the_mac_from_a_turn_of_his(start, clients):
    mind = StubMind()
    mind.delay_s = 0.6
    brain, url, store = start(mind)
    client = clients(url)
    client.say("A slow question.", "t1", wait=False)
    assert httpx.post(url + PROBE, json={}).status_code == 409
    assert client.ended.wait(10)


def test_a_failing_mind_gives_no_number(start):
    mind = StubMind()
    mind.fail = True
    brain, url, store = start(mind)
    assert httpx.post(url + PROBE, json={}).status_code == 503


def test_the_probe_reads_only_her_first_token_of_a_streaming_mind(start):
    class Streamer:
        name = "streamer"

        def __init__(self):
            self.read = 0

        def stream(self, history, text, context, stop):
            for piece in ("", "Hel", "lo", " there"):
                self.read += 1
                yield piece

        def reply(self, history, text, context, stop):
            return "".join(self.stream(history, text, context, stop))

    mind = Streamer()
    brain, url, store = start(mind)
    assert httpx.post(url + PROBE, json={}).json()["ok"] is True
    assert mind.read == 2  # stopped at the first token with text in it


def test_a_forget_that_said_on_the_iphone_takes_exactly_what_went_there(start, clients):
    """Review 67 A: the forgotten turn may never have reached this Mac (it left the iPhone's outbox), so "that" is not
    worked out again here: the ids that went say it."""
    brain, url, store = start(StubMind())
    held = lambda word: [f for f in store.facts() if word in f.text]  # noqa: E731
    file(url, ("p1", "I love ginger tea.", "Nice."), ("p2", "My padlock number is 4471.", "Got it."))
    say = lambda i, ids: httpx.post(url + TURNS, json={"turns": [{"turn_id": i, "user": "Forget that.", "reply": "Okay.", "forgot": ids}]})  # noqa: E731
    assert say("p3", ["never-here"]).json()["filed"] == 1
    assert held("ginger") and held("4471")
    assert say("p4", ["p2"]).json()["filed"] == 1
    assert held("ginger") and not held("4471")
    assert all("4471" not in t.text for t in brain.history)

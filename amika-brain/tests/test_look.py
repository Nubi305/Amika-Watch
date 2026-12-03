"""A Look as her turn (docs/LOOK.md): the photo rides on his newest message to her model, once; never in her history,
her memory or the next turn. A model that cannot see says so ("cannot see"), and the Bridge's describer looks instead."""
from __future__ import annotations

import base64
from datetime import datetime

import httpx
import pytest

from amika_brain.brain import AmikaBrain
from amika_brain.memory import MemoryStore
from amika_brain.ollama import Ollama, OllamaMind
from amika_brain.persona import Persona
from conftest import _build

NOW = datetime(2026, 12, 3, 15, 0)
PHOTO = base64.b64encode(b"\xff\xd8\xff\xe0 a made-up jpeg for the test \xff\xd9").decode()
LOOK = "(He asks you to look: the photo from his iPhone camera is attached.) What do you see?"


@pytest.fixture
def brain_on(host, home):
    made: list[tuple[str, MemoryStore]] = []

    def go(fake, model: str = "gemma3:4b"):
        fake.models = [model]
        mind = OllamaMind(Ollama(fake.url), model, Persona(user_name="Sam", city="Larkhaven"), clock=lambda: NOW)
        store = MemoryStore(home / "memory.sqlite3")
        brain = host.run(_build(lambda: AmikaBrain(mind, store, Persona(user_name="Sam", city="Larkhaven"))))
        url = host.start(brain.app)
        made.append((url, store))
        return brain, mind, url, store

    yield go
    for url, store in made:
        host.stop(url)
        store.close()


def test_the_photo_goes_on_his_newest_message_only(fake_ollama):
    mind = OllamaMind(Ollama(fake_ollama.url), "gemma3:4b", Persona(user_name="Sam", city="Larkhaven"), clock=lambda: NOW)
    messages = mind.messages([("Hi", '[casual_happy]"Hey."')], LOOK, "[Context: Time 3pm]", images=[PHOTO])
    assert messages[-1]["images"] == [PHOTO] and messages[-1]["role"] == "user"
    assert all("images" not in m for m in messages[:-1])
    assert "images" not in mind.messages([], "Hello", "")[-1]  # a Talk carries none


def test_her_model_sees_the_photo_and_the_next_turn_does_not(brain_on, fake_ollama, clients):
    fake_ollama.vision = {"gemma3:4b"}
    fake_ollama.script = lambda body: '[casual_happy]"Oh, a red mug on your desk!"[casual_smile]"Coffee time?"'
    brain, mind, url, store = brain_on(fake_ollama)
    client = clients(url)
    events = client.say(LOOK, "look-1", "[Context: Time 3pm]", image=PHOTO)
    assert [name for name, _ in events] == ["begin", "surface_done", "deep_done", "end"]
    assert events[1][1]["reply"] == "Oh, a red mug on your desk!"
    looked = fake_ollama.chats[-1]
    assert looked["messages"][-1]["images"] == [PHOTO]
    assert sum("images" in m for m in looked["messages"]) == 1
    # Gone after the turn: not on the turn she keeps, not in her memory, not in the next message to her model
    assert all(turn.image is None for turn in brain.history)
    client.say("Thanks!", "t2")
    assert all("images" not in m for m in fake_ollama.chats[-1]["messages"])
    left = b"".join(p.read_bytes() for p in store.path.parent.iterdir() if p.is_file())
    assert PHOTO.encode() not in left and b"a made-up jpeg" not in left
    # His Look and her answer are her history, in words
    assert any(user == LOOK for user, _ in brain._history_for(brain.history[-1]))
    assert mind.sees is True
    assert httpx.get(f"{url}/api/evo/health").json()["sees"] is True


def test_a_model_that_cannot_see_says_so_and_keeps_nothing(brain_on, fake_ollama, clients):
    brain, mind, url, store = brain_on(fake_ollama, model="gemma3:1b")  # no "vision" capability
    events = clients(url).say(LOOK, "look-1", image=PHOTO, keep=False)
    assert [name for name, _ in events] == ["begin", "error", "end"]
    assert events[1][1]["message"] == "cannot see"
    assert fake_ollama.chats == [] and brain.history == [] and store.counts()["turns"] == 0
    assert httpx.get(f"{url}/api/evo/health").json()["sees"] is False


def test_a_talk_never_asks_whether_she_sees(brain_on, fake_ollama, clients):
    brain, mind, url, _store = brain_on(fake_ollama)
    clients(url).say("Hello", "t1")
    assert mind.sees is None and "sees" not in httpx.get(f"{url}/api/evo/health").json()

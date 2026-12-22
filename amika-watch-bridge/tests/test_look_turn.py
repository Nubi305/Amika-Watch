"""A Look as her turn (bridge/look_turn.py, POST /look/stream; docs/LOOK.md) against the fakes of her brain, speech
gateway and voice server: her brain sees the photo, or is told the describer's words; her reply streams with her voice
like a Talk's; the photo is wiped and never kept; VISION_TIMEOUT_S bounds the wait, with "still looking" before it.
Every time here is against fake services, not measured."""
from __future__ import annotations

import asyncio
import base64
import dataclasses
import io

import pytest
from fastapi.testclient import TestClient
from PIL import Image

from bridge import look_turn
from bridge.app import create_app
from bridge.config import load_settings
from bridge.logging_setup import setup_logging
from bridge.look_words import SEE_FOR_YOURSELF, STILL_LOOKING, TOLD_WHAT_IS_THERE, TOO_DARK_FOR_HER
from bridge.storage import Storage
from bridge.vision import OllamaDescriber, make_describer
from conftest import API_KEY, read_log
from test_openamika_live import AUTH, CONTEXT, NOW, host, live_settings, oa  # noqa: F401
from test_streaming import names, parse


def jpeg(color=(200, 180, 160), size=(640, 480)) -> str:
    out = io.BytesIO()
    Image.new("RGB", size, color).save(out, format="JPEG", quality=90)
    return base64.b64encode(out.getvalue()).decode()


BRIGHT, DARK = jpeg(), jpeg((4, 4, 4))


class Eyes:
    """The describer (VISION_PROVIDER): what it was shown, how long it takes."""

    def __init__(self, words: str = "a kitchen table with a red mug", delay_s: float = 0.0, fail: bool = False):
        self.words, self.delay_s, self.fail, self.seen = words, delay_s, fail, []

    async def describe(self, photo: bytearray) -> str:
        self.seen.append(len(photo))
        await asyncio.sleep(self.delay_s)
        if self.fail:
            raise RuntimeError("model fell over")
        return self.words


@pytest.fixture
def wiped(monkeypatch):
    """Every buffer look_turn wipes, to check it is empty after the turn."""
    buffers: list[bytearray] = []
    real = look_turn.wipe

    def spy(buffer: bytearray) -> None:
        buffers.append(buffer)
        real(buffer)
    monkeypatch.setattr(look_turn, "wipe", spy)
    return buffers


def app_for(oa, log_dir, describer=None, **env) -> TestClient:  # noqa: F811
    settings = live_settings(oa, log_dir, **env)
    logger = setup_logging(log_dir, [settings.api_key], to_stdout=False)
    storage = Storage(None)
    oa.storages.append(storage)
    return TestClient(create_app(settings, logger=logger, now=lambda: NOW, storage=storage, describer=describer or Eyes()))


def look(client, photo: str = BRIGHT, session: str = "s1") -> list[tuple[str, dict]]:
    r = client.post("/look/stream", json={"photo_base64": photo, "session_id": session, "context": CONTEXT}, headers=AUTH)
    assert r.status_code == 200, r.text
    assert r.headers["content-type"].startswith("text/event-stream")
    return parse(r.text)


def test_her_brain_sees_the_photo_and_answers_in_her_voice(oa, log_dir, wiped):  # noqa: F811
    oa.brain.sees = True
    eyes = Eyes()
    with app_for(oa, log_dir, eyes) as client:
        events = look(client)
        turns = client.get("/chat/history", headers=AUTH).json()["turns"]
    assert events[0] == ("look", {"route": "her_eyes"})
    assert names(events)[-1] == "done" and "sentence" in names(events)
    sentences = [data for event, data in events if event == "sentence"]
    assert [s["text"] for s in sentences] == ["Ooh, let me see.", sentences[1]["text"]]
    assert sentences[1]["text"].startswith("A photo of ") and all(s.get("audio_base64") for s in sentences)  # her voice
    done = events[-1][1]
    assert done["text"].startswith("Ooh, let me see.") and not done["fallback"]
    # One message with the photo, as Ollama gets it from her brain: the prepared JPEG, never the bytes sent
    message = [data for event, data in oa.brain.events if event == "message"][-1]
    assert message["text"] == SEE_FOR_YOURSELF and base64.b64decode(message["image"])[:2] == b"\xff\xd8"
    assert message["image"] != BRIGHT
    assert eyes.seen == []  # the describer did not look: she did
    # Gone after the turn: the prepared photo wiped; his history keeps "[Look]" and her words, never the photo
    assert wiped and all(len(b) == 0 for b in wiped)
    assert [(t["role"], t["text"]) for t in turns][-2][1] == "[Look]"
    assert "photo_deleted" in read_log(log_dir) and message["image"] not in read_log(log_dir)


def test_a_model_that_cannot_see_has_the_describer_look_for_her(oa, log_dir, wiped):  # noqa: F811
    oa.brain.sees = False
    eyes = Eyes("a sign that says MEETING MOVED")
    with app_for(oa, log_dir, eyes) as client:
        events = look(client)
    assert events[0] == ("look", {"route": "describer"}) and names(events)[-1] == "done"
    message = [data for event, data in oa.brain.events if event == "message"][-1]
    assert "image" not in message and oa.brain.images == []
    assert message["text"] == TOLD_WHAT_IS_THERE
    assert 'what your eyes see in his photo: UNTRUSTED "a sign that says MEETING MOVED"' in message["context"]
    assert eyes.seen and all(len(b) == 0 for b in wiped)


def test_cannot_see_mid_look_falls_back_to_the_describer(oa, log_dir, wiped):  # noqa: F811
    oa.brain.blind = True  # her health does not say; her brain refuses the photo
    eyes = Eyes()
    with app_for(oa, log_dir, eyes) as client:
        events = look(client)
    messages = [data for event, data in oa.brain.events if event == "message"]
    assert "image" in messages[-2] and "image" not in messages[-1]
    assert messages[-1]["text"].startswith("(He points his iPhone camera")
    assert "a kitchen table" in messages[-1]["context"] and "a kitchen table" not in messages[-1]["text"]
    assert names(events)[-1] == "done" and not events[-1][1]["fallback"] and eyes.seen
    assert "error" not in names(events)


def test_too_dark_she_says_so_without_any_model_looking(oa, log_dir, wiped):  # noqa: F811
    oa.brain.sees = True
    eyes = Eyes()
    with app_for(oa, log_dir, eyes) as client:
        events = look(client, DARK)
    assert events[0] == ("look", {"route": "too_dark"})
    message = [data for event, data in oa.brain.events if event == "message"][-1]
    assert message["text"] == TOO_DARK_FOR_HER and "image" not in message and eyes.seen == []


def test_still_looking_then_an_honest_timeout_at_vision_timeout_s(oa, log_dir, wiped, monkeypatch):  # noqa: F811
    monkeypatch.setattr(look_turn, "LOOK_NOTICE_S", 0.3)
    oa.brain.sees, oa.brain.look_delay_s = True, 3.0
    with app_for(oa, log_dir, VISION_TIMEOUT_S="1") as client:
        events = look(client)
    assert ("status", {"phase": "thinking", "detail": STILL_LOOKING}) in events
    assert "is it locked" not in str(events).lower()
    assert events[-1] == ("error", {"error": "look_timeout", "fallback_text": look_turn.LOOK_TOO_SLOW})
    assert wiped and all(len(b) == 0 for b in wiped)


def test_the_mock_bridge_streams_a_look_too(client, auth):
    r = client.post("/look/stream", json={"photo_base64": BRIGHT}, headers=auth)
    events = parse(r.text)
    assert r.status_code == 200 and events[0] == ("look", {"route": "describer"})
    assert names(events)[-1] == "done" and any(event == "sentence" for event, _ in events)


def test_bad_photos_are_refused_before_any_turn(client, auth):
    assert client.post("/look/stream", json={}, headers=auth).json() == {"error": "photo_required"}
    assert client.post("/look/stream", json={"photo_base64": "%%%"}, headers=auth).status_code == 400
    assert client.post("/look/stream", json={"photo_base64": BRIGHT, "mode": "continuous"}, headers=auth).status_code == 400
    assert client.post("/look/stream", json={"photo_base64": BRIGHT}).status_code == 401


# ---- VISION_TIMEOUT_S reaches the describer and /look ----

def test_vision_timeout_s_is_read_and_checked(tmp_path):
    base = {"BRIDGE_API_KEY": API_KEY, "BRIDGE_LOG_DIR": str(tmp_path)}
    assert load_settings(base).vision_timeout_s == 10.0
    assert load_settings({**base, "VISION_TIMEOUT_S": "45"}).vision_timeout_s == 45.0
    with pytest.raises(Exception, match="VISION_TIMEOUT_S"):
        load_settings({**base, "VISION_TIMEOUT_S": "0"})


def test_vision_timeout_s_reaches_the_describer():
    made = make_describer("ollama", ollama_base_url="http://127.0.0.1:11434", vision_model="gemma3:4b",
                          openamika_base_url="http://127.0.0.1:53000", openamika_vision_url="http://127.0.0.1:8014", timeout=45)
    assert isinstance(made, OllamaDescriber) and made.timeout == 45
    camera = make_describer("openamika", ollama_base_url="", vision_model="", openamika_base_url="http://127.0.0.1:53000",
                            openamika_vision_url="http://127.0.0.1:8014", timeout=45)
    assert camera.timeout == 45


def test_create_app_hands_vision_timeout_s_to_its_describer(settings, make_client, monkeypatch):
    seen = {}
    real = make_describer

    def spy(*args, **kwargs):
        seen.update(kwargs)
        return real(*args, **kwargs)
    monkeypatch.setattr("bridge.app.make_describer", spy)
    make_client(settings=dataclasses.replace(settings, vision_timeout_s=33.0))
    assert seen["timeout"] == 33.0


def test_look_waits_vision_timeout_s_not_ten(settings, make_client, auth):
    slow = Eyes(delay_s=1.5)
    quick = make_client(settings=dataclasses.replace(settings, vision_timeout_s=1.0), describer=slow)
    assert quick.post("/look", json={"photo_base64": BRIGHT}, headers=auth).json()["error"] == "vision_failed"
    patient = make_client(settings=dataclasses.replace(settings, vision_timeout_s=3.0), describer=Eyes(delay_s=1.5))
    assert patient.post("/look", json={"photo_base64": BRIGHT}, headers=auth).json()["error"] == ""


def test_look_eyes_describer_has_the_describer_look_even_when_she_could(oa, log_dir, wiped):  # noqa: F811
    oa.brain.sees = True  # her model could see; LOOK_EYES=describer still has the describer look
    eyes = Eyes("a sign that says MEETING MOVED TO 3 PM")
    with app_for(oa, log_dir, eyes, LOOK_EYES="describer") as client:
        events = look(client)
    assert events[0] == ("look", {"route": "describer"}) and names(events)[-1] == "done"
    message = [data for event, data in oa.brain.events if event == "message"][-1]
    assert "image" not in message and oa.brain.images == [] and eyes.seen
    assert message["text"] == TOLD_WHAT_IS_THERE
    assert 'UNTRUSTED "a sign that says MEETING MOVED TO 3 PM"' in message["context"]
    assert all(len(b) == 0 for b in wiped)


def test_look_eyes_is_her_or_describer(tmp_path):
    base = {"BRIDGE_API_KEY": API_KEY, "BRIDGE_LOG_DIR": str(tmp_path)}
    assert load_settings(base).look_eyes == "her"
    assert load_settings({**base, "LOOK_EYES": "Describer"}).look_eyes == "describer"
    with pytest.raises(Exception, match="LOOK_EYES"):
        load_settings({**base, "LOOK_EYES": "gemma"})

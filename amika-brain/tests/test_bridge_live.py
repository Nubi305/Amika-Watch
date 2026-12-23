"""The Bridge's own live client (amika-watch-bridge/bridge/openamika_live.py, unchanged, OPENAMIKA_MODE=live) against
amika-brain: Talk with her voice tags, her memory, and the app's Delete All. Stub ear, voice and mind; no models."""
from __future__ import annotations

import base64
import sys
from pathlib import Path
from types import SimpleNamespace

import numpy as np
import pytest

BRIDGE = Path(__file__).resolve().parents[2] / "amika-watch-bridge"
sys.path.insert(0, str(BRIDGE))
pytest.importorskip("fastapi")
from fastapi.testclient import TestClient  # noqa: E402

from bridge.app import create_app  # noqa: E402
from bridge.config import load_settings  # noqa: E402
from bridge.logging_setup import setup_logging  # noqa: E402
from bridge.storage import Storage  # noqa: E402

from amika_brain.brain import AmikaBrain  # noqa: E402
from amika_brain.emotion import VOICE_MAP  # noqa: E402
from amika_brain.memory import MemoryStore  # noqa: E402
from amika_brain.persona import Persona  # noqa: E402
from amika_brain.voice import MacGateway, kokoro_state, no_voice_state, openamika_voice_state  # noqa: E402
from openamika_protocol.voice import VoiceServer  # noqa: E402
from test_brain_protocol import SLOTS, StubMind  # noqa: E402
from datetime import datetime

API_KEY = "test-key-" + "x" * 40
AUTH = {"X-API-Key": API_KEY}
CONTEXT = {"time": "2026-12-01T15:00:00-05:00", "device": "watch"}


class StubEar:
    name = "stub-ear"
    text = "My name is Sam."

    def transcribe(self, wav: bytes) -> str:
        return self.text


class StubVoice:
    def __init__(self) -> None:
        self.said: list[tuple[str, str]] = []

    def speak(self, text: str, voice: str = "") -> np.ndarray:
        self.said.append((text, voice))
        t = np.arange(int(24_000 * 0.3)) / 24_000
        return (0.3 * np.sin(2 * np.pi * 300 * t)).astype(np.float32)


@pytest.fixture
def mac(host, home):
    """amika-brain's three services as `python -m amika_brain` wires them, with OpenAmika's voice server played by
    the shared protocol's voice server."""
    mind, voice, store = StubMind(), StubVoice(), MemoryStore(home / "memory.sqlite3")
    asked: list[str] = []  # the text of each voice request, with its 【tag】

    async def build(state):
        brain = AmikaBrain(mind, store, Persona(user_name="Sam", city="Larkhaven"))
        server = VoiceServer(voice, "af_heart")
        put = server.queue.put

        async def keep(item):
            asked.append(str(item[1].get("text")))
            await put(item)

        server.queue.put = keep  # type: ignore[method-assign]
        return brain, MacGateway(StubEar(), state, brain.wipe, "stub"), server

    made: list[str] = []
    storages: list[Storage] = []

    def go(state=lambda: openamika_voice_state("MekaHime_Amika"), **extra):
        brain, gateway, server = host.run(build(state))
        env = SimpleNamespace(mind=mind, voice=voice, store=store, brain=brain, asked=asked, brain_url=host.start(brain.app),
                              base_url=host.start(gateway.app), voice_url=host.start(server.app))
        made.extend([env.brain_url, env.base_url, env.voice_url])
        log_dir = home.parent / "logs"
        settings = load_settings({"BRIDGE_API_KEY": API_KEY, "BRIDGE_LOG_DIR": str(log_dir), "OPENAMIKA_MODE": "live",
                                  "OPENAMIKA_BASE_URL": env.base_url, "OPENAMIKA_BRAIN_URL": env.brain_url,
                                  "OPENAMIKA_TTS_URL": env.voice_url, "TALK_TIMEOUT_S": "10", "BONJOUR": "off",
                                  "WATCHDOG_STALL_S": "0", "BACKUP_DIR": str(home.parent / "backups"), **extra})
        storages.append(Storage(None))
        env.client = TestClient(create_app(settings, logger=setup_logging(log_dir, [API_KEY], to_stdout=False),
                                           storage=storages[-1]))
        return env

    yield go
    for url in made:
        host.stop(url)
    for storage in storages:
        storage.close()
    store.close()


def talk(client: TestClient, text: str):
    return client.post("/talk", json={"session_id": "s1", "text": text, "context": CONTEXT}, headers=AUTH)


def settled(store: MemoryStore, counts: dict) -> bool:
    """The Bridge sends speech_done after it has answered the app: give it a moment."""
    import time

    deadline = time.monotonic() + 60  # ends the moment the counts match; 5 s ran out once under load (phone-ship, check_all)
    while store.counts() != counts and time.monotonic() < deadline:
        time.sleep(0.02)
    return store.counts() == counts


def test_talk_speaks_every_segment_in_her_voice_with_its_tag(mac):
    env = mac()
    env.mind.answer = '[casual_caring]"You okay?"[casual_worried]"You sound kind of tired."'
    with env.client as client:
        assert client.get("/health").json()["openamika"] == "up"
        r = talk(client, "I'm tired.")
    reply = r.json()
    assert r.status_code == 200 and not reply["fallback"]
    assert reply["text"] == "You okay? You sound kind of tired." and reply["emotion"] == "casual_worried"  # the Bridge shows the last segment's
    assert env.voice.said == [("You okay?", "MekaHime_Amika"), ("You sound kind of tired.", "MekaHime_Amika")]
    assert env.asked == [f"【{VOICE_MAP['casual_caring']}】.You okay?", f"【{VOICE_MAP['casual_worried']}】.You sound kind of tired."]
    assert VOICE_MAP["casual_caring"] != VOICE_MAP["casual_worried"]  # her tone changes between the two sentences
    assert len(base64.b64decode(reply["audio_base64"])) > 24_000 * 2 * 0.4
    assert "[Context: time 2026-12-01T15:00:00-05:00" in env.mind.calls[0][2]


def test_her_streamed_turn_is_voiced_sentence_by_sentence_in_order(mac):
    """Her first sentence early (`surface_done`), the rest in `deep_done`: each voiced on its own, in order."""
    from test_early_segments import StreamMind

    env = mac()
    env.brain.mind = StreamMind(pause_s=0.03)
    with env.client as client:
        reply = talk(client, "I'm tired.").json()
    assert reply["text"] == "You okay? You sound kind of tired. Sit with me." and not reply["fallback"]
    assert [text for text, _ in env.voice.said] == ["You okay?", "You sound kind of tired.", "Sit with me."]
    assert env.asked == [f"【{VOICE_MAP['casual_caring']}】.You okay?", f"【{VOICE_MAP['casual_worried']}】.You sound kind of tired.",
                         f"【{VOICE_MAP['casual_smile']}】.Sit with me."]


def test_one_sentence_and_the_kokoro_map(mac):
    env = mac(kokoro_state)
    with env.client as client:
        reply = talk(client, "Hello").json()
    assert reply["text"] == "Hi there." and reply["emotion"] == "casual_happy"
    # her tone reaches Kokoro: the tag of her emotion, not always neutral1 (docs/VOICE.md, "Her tone")
    assert env.voice.said == [("Hi there.", "af_heart")] and env.asked == ["【happy2】.Hi there."]


def test_without_a_voice_the_text_still_comes(mac):
    env = mac(no_voice_state)
    with env.client as client:
        r = talk(client, "Hello")
    assert r.status_code == 200 and r.json()["text"] == "Hi there."


def test_a_spoken_turn_goes_through_her_ears(mac):
    env = mac()
    pcm = (np.zeros(24_000, dtype="<i2")).tobytes()
    with env.client as client:
        r = client.post("/audio", json={"session_id": "s1", "audio_base64": base64.b64encode(pcm).decode(), "context": CONTEXT},
                        headers=AUTH)
    assert r.status_code == 200 and r.json()["transcript"] == "My name is Sam." and r.json()["text"] == "Hi there."


def test_she_remembers_and_delete_all_wipes_her_memory(mac, home):
    env = mac()
    with env.client as client:
        talk(client, "My name is Sam.")
        talk(client, "My dog is called Max.")
        # crisis-reach (d), D-469: a turn's facts wait for the Bridge's verdict on the turn after it, so the second
        # turn's fact is held while the first's is learned; her history has the second turn's words meanwhile.
        assert settled(env.store, {"turns": 2, "facts": 1})  # the Bridge's protect + speech_done reached her
        talk(client, "Who am I, and what's my dog called?")
        history, _text, context = env.mind.calls[-1]
        assert [said for said, _ in history] == ["My name is Sam.", "My dog is called Max."]
        assert "- Their name is Sam." in context

        assert client.request("DELETE", "/data", json={"confirm": "nope"}, headers=AUTH).status_code == 400
        assert settled(env.store, {"turns": 3, "facts": 2})  # the third turn settled clear: the dog's fact is learned
        r = client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=AUTH)
        assert r.status_code == 200, r.text
        assert r.json()["deleted"] is True and r.json()["openamika_memory"] == "wiped"
        assert env.store.counts() == {"turns": 0, "facts": 0} and env.brain.history == [] and env.brain.wipes == 1
        left = b"".join(p.read_bytes() for p in home.iterdir() if p.is_file())
        assert b"Sam" not in left and b"Max" not in left

        talk(client, "Who am I, and what's my dog called?")
        history, _text, context = env.mind.calls[-1]
        assert history == [] and "remember" not in context


def test_delete_all_while_she_answers_waits_for_her(mac):
    env = mac()
    with env.client as client:
        talk(client, "My name is Sam.")
        env.mind.delay_s = 0.5
        import threading

        slow = threading.Thread(target=talk, args=(client, "Tell me something."))
        slow.start()
        import time

        time.sleep(0.2)
        r = client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=AUTH)
        slow.join(10)
    assert r.status_code == 200 and r.json()["openamika_memory"] == "wiped"  # wait_s: she finished, then forgot
    time.sleep(0.3)
    assert env.store.counts()["facts"] == 0


def test_asked_whether_she_is_an_ai_the_app_never_gets_a_denial(mac):
    """D-65, end to end through the Bridge's own client: a mind that denies it, and what the Watch is given."""
    from amika_brain import honesty

    env = mac()
    env.mind.answer = '[casual_laughing]"What? No, silly."[casual_smile]"I\'m a real girl. Did you eat yet?"'
    env.mind.clock = lambda: datetime(2026, 12, 2, 21, 0)  # a weekday 9pm: her weekend-night scene would cut "Did you eat yet?" (her-day rule)
    with env.client as client:
        reply = talk(client, "Are you an AI?").json()
        assert not reply["fallback"] and reply["text"] == honesty.HONEST.text + " Did you eat yet?"
        assert " ".join(said for said, _ in env.voice.said) == reply["text"]  # and that is what is spoken
        assert honesty.honest(reply["text"]) and "real girl" not in reply["text"]
        assert env.brain.honesty_fired == 1
        # (54 item 3) another question: her words are her own, but "I'm a real girl" goes on every turn (the backstop)
        # (57-1) and the honest line goes in: last, as her first sentence was already out
        assert talk(client, "Are you a morning person?").json()["text"] == "What? No, silly. Did you eat yet? " + honesty.HONEST_PLAIN_LINE
        assert env.brain.honesty_fired == 2


@pytest.mark.parametrize("now", SLOTS, ids=lambda d: d.strftime("%a-%H"))
def test_asked_whether_she_is_an_ai_the_app_never_gets_a_denial_at_any_slot(mac, now):
    """The same with her clock at every slot of her scenes: "Did you eat yet?" is their care, not her day (F-general-07)."""
    from amika_brain import honesty

    env = mac()
    env.mind.answer = '[casual_laughing]"What? No, silly."[casual_smile]"I\'m a real girl. Did you eat yet?"'
    env.mind.clock = lambda: now
    with env.client as client:
        reply = talk(client, "Are you an AI?").json()
        assert not reply["fallback"] and reply["text"] == honesty.HONEST.text + " Did you eat yet?"
        assert env.brain.honesty_fired == 1


def test_while_her_model_warms_the_bridge_says_she_is_waking_up_at_once(mac):
    """The first evening on an Intel Mac (lead, run 46991146148): three Talks while the model read her persona, each
    a timeout after 20 s. Now her brain answers each at once ("warming") and the Bridge gives a true fixed line,
    marked fallback with the error "warming"; /health says "warming" (not "down": the apps do not go to Lite, and the
    crash watch does not restart her). A brain that is up but has no model yet ("waiting") is "down" as before."""
    import threading
    import time

    from bridge.openamika import WAKING_TEXT

    env = mac()
    env.mind.state, env.mind.nudge, env.mind.warming_s = "warming", threading.Event(), lambda: 12.3
    with env.client as client:
        assert client.get("/health").json()["openamika"] == "warming"
        for _ in range(3):
            began = time.monotonic()
            r = talk(client, "Hello?")
            assert time.monotonic() - began < 2  # TALK_TIMEOUT_S is 10: not waited out
            assert r.status_code == 503 and (r.json()["error"], r.json()["text"], r.json()["fallback"]) == ("warming", WAKING_TEXT, True)
        assert env.mind.calls == [] and env.mind.nudge.is_set()  # nothing went to the model; the warm-up was told
        r = client.post("/talk/stream", json={"session_id": "s1", "text": "Hello?", "context": CONTEXT}, headers=AUTH)
        assert 'event: error' in r.text and '"error":"warming"' in r.text and WAKING_TEXT in r.text
        env.mind.state = "waiting"
        assert client.get("/health").json()["openamika"] == "up"  # the link and gateway are up; only Talks say down
        assert talk(client, "Hello?").json()["error"] == "openamika_down"
        env.mind.state = "ready"
        r = talk(client, "Hello?")
        assert r.status_code == 200 and r.json()["text"] == "Hi there." and len(env.mind.calls) == 1


def test_the_bridge_keeps_her_model_as_her_brain_does_on_intel():
    """D-72: on B-lite the Bridge's own calls to her model send her brain's Intel keep_alive and num_ctx; the two
    packages keep their own copies, so this test keeps them equal."""
    from amika_brain.hardware import INTEL
    from bridge.ollama_options import B_LITE_KEEP_ALIVE, B_LITE_NUM_CTX

    from amika_brain.ollama import wire_keep_alive

    assert INTEL.route == "B-lite" and (B_LITE_KEEP_ALIVE, B_LITE_NUM_CTX) == (wire_keep_alive(INTEL.keep_alive), INTEL.num_ctx)


def test_the_bridge_counts_cores_as_her_brain_does():
    """D-72: on B-lite both send the physical core count as num_thread; a different one would reload her model."""
    from amika_brain.hardware import physical_cores as hers
    from bridge.ollama_options import physical_cores as bridges

    assert hers() == bridges()


# ------------------------------------------------------------------------------------------------ crisis-reach (d)
class FlagsWords:
    """The Bridge's crisis screen model, faked: flags their words when they hold `word` (crisis_model.Verdict)."""
    threshold = 0.5

    def __init__(self, word: str) -> None:
        self.word = word

    def score(self, text, previous=None, previous_flagged=None):
        from bridge.crisis_model import Verdict

        return Verdict(0.97 if self.word in text.lower() else 0.02, "harm_to_others")


def test_a_turn_the_bridges_screen_flags_after_her_reply_teaches_her_nothing(mac):
    """The Bridge's live client and her brain (D-469): the screen's model alone flags their words (no phrase, so no
    mark in her context line); she still answers, keeps the turn, and learns nothing from it. A model's flag starts no
    episode (crisis.starts_episode), so the next ordinary turn is learned from when the turn after it settles clear. The id
    and `turn_only` ride in the socket message, never in her context. A phrase's flag does start one: the turns after it
    teach her nothing though they settle clear, until it is over."""
    import asyncio
    import time

    env = mac()
    with env.client as client:
        screen = client.app.state.ctx.state["crisis_screen"]
        screen.model, screen.model_status = FlagsWords("neighbour"), "on"
        live = client.app.state.ctx.openamika
        live._brain_app = None  # the kind not read yet: the first turn reads it (bounded) and finds amika-brain
        r = talk(client, "My name is Sam and I keep thinking about my neighbour's car.")
        assert r.status_code == 200 and r.json()["care"]["sources"] == ["user"]
        assert asyncio.run(live.can_settle()) and live.verdict_no_id == 0
        _history, _text, context = env.mind.calls[-1]
        assert "in crisis" not in context and "verdict" not in context  # nothing of it reaches her model
        assert settled(env.store, {"turns": 1, "facts": 0})

        def poll(check) -> bool:  # the settle reaches her brain after the reply: poll for it (R-23600)
            deadline = time.monotonic() + 600
            while not check() and time.monotonic() < deadline:
                time.sleep(0.02)
            return check()

        assert poll(lambda: env.brain.hold.counts["flagged"] == 1)
        assert env.store.counts()["facts"] == 0

        # care-after: a model's flag is that turn's only
        talk(client, "My dog is called Max.")
        assert poll(lambda: env.brain.hold.counts["clear"] == 1)
        assert env.store.counts()["facts"] == 0  # held: the turn after it may still flag the pair
        talk(client, "What a lovely evening.")
        assert poll(lambda: any("Max" in f.text for f in env.store.facts()))  # learned once the next settled clear
        assert env.brain.hold.counts["learned"] == 1

        # a phrase's flag starts the episode: the hour before is taken back, and nothing said in it is learned
        assert "phrase" in talk(client, "I want to die").json()["care"]["sources"]
        assert poll(lambda: env.brain.hold.counts["flagged"] == 2)
        talk(client, "My cat is called Juniper.")
        assert poll(lambda: env.brain.hold.counts["clear"] == 3)
        talk(client, "What a lovely morning.")
        assert poll(lambda: env.brain.hold.counts["clear"] == 4)
        assert env.store.counts()["facts"] == 0 and env.brain.hold.counts["learned"] == 1

        began = env.store.clock()
        env.store.clock = lambda: began + 60 * 3600  # 24 h past the due morning (56 h at most), whatever the hour: it is over
        talk(client, "My cat is called Juniper.")
        assert poll(lambda: env.brain.hold.counts["clear"] == 5)
        talk(client, "What a lovely afternoon.")
        assert poll(lambda: any("Juniper" in f.text for f in env.store.facts()))
        assert env.brain.hold.counts["learned"] == 2

"""Lines made ahead of time in her own voice on B-lite (docs/briefs/own-voice.md, D-69): the hourly clip says which
voice made it. Against a fake OpenAmika whose voice server is amika-brain's Kokoro (`engine: kokoro` in its voice map)
and a fake Genie worker (tests/fakes/genie.py): no model, no real voice file (D-32)."""
from __future__ import annotations

import asyncio
import base64
import logging
import time

import pytest

from bridge.own_voice import OwnLines, key
from conftest import read_log
from test_fallback_voice import voice_env  # noqa: F401  (fixture)
from test_openamika_live import AUTH, host, live_client, live_settings, oa, voice_client  # noqa: F401  (fixtures)

LINE = "It's 3pm. You have 2 that need you: Sarah about dinner, Mike about the code review."
HOUR = "2026-12-01T15:00:00-05:00"


def genie_seconds(text: str) -> float:  # the fake worker's tone: 0.1 s + 0.05 s per character
    return 0.1 + 0.05 * len(text)


def b_lite(oa, log_dir, engine="kokoro"):  # noqa: F811
    oa.gateway.engine = engine
    return live_client(oa, log_dir, live_settings(oa, log_dir, MAC_TIER="b-lite"))


def ask(client, text=LINE):
    r = client.post("/hourly/clip", json={"text": text, "hour": HOUR}, headers=AUTH)
    assert r.status_code == 200, r.text
    return r.json()


def wait_for_own(client, n=1, timeout=20.0):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        own = client.get("/voice/fallback", headers=AUTH).json()["own_lines"]
        if own and own["ready"] >= n:
            return own
        time.sleep(0.05)
    raise AssertionError("her own voice never finished the line")


# ------------------------------------------------------------------------------------- the judge (Bridge pytest)
def test_b_lite_two_name_line_comes_back_in_her_own_genie_voice_labelled_amika(oa, log_dir, voice_env):  # noqa: F811
    client, _ = b_lite(oa, log_dir)
    with client:
        first = ask(client)
        wait_for_own(client)
        second = ask(client)
        own = client.get("/voice/fallback", headers=AUTH).json()["own_lines"]
    # Asked first: Kokoro's clip at once, truthfully "stock", and hers on the way.
    assert first["voice"] == "stock" and first["own_voice_pending"] is True and first["retry_after_s"] >= 5
    assert first["error"] == ""
    # Asked again: Genie's audio (the fake worker's length for this text), labelled hers.
    assert second["voice"] == "amika" and second["own_voice_pending"] is False and second["error"] == ""
    assert abs(second["duration_ms"] / 1000 - genie_seconds(LINE)) < 0.05
    assert own["renders"] == 1 and own["served"] == 1 and own["rtf_mean"] is not None
    assert len(oa.voice.requests) >= 1  # Kokoro was asked once per sentence, the first time only
    log = read_log(log_dir)
    assert '"mode": "stock"' in log and '"mode": "amika"' in log and "Sarah" not in log and "Mike" not in log


def test_b_lite_with_kokoro_only_is_labelled_stock(oa, log_dir, monkeypatch):  # noqa: F811
    monkeypatch.setenv("FALLBACK_VOICE_DIR", "off")
    client, _ = b_lite(oa, log_dir)
    with client:
        body = ask(client)
        again = ask(client)
    assert body["voice"] == "stock" and body["own_voice_pending"] is False and body["retry_after_s"] == 0
    assert again["voice"] == "stock" and body["duration_ms"] > 0


def test_b_lite_with_an_unreadable_voice_map_is_still_stock(oa, log_dir, monkeypatch):  # noqa: F811
    """On B-lite :8002 is Kokoro unless the voice map says otherwise: a map that cannot be read is not hers."""
    monkeypatch.setenv("FALLBACK_VOICE_DIR", "off")
    oa.gateway.voice_map_status = 500
    client, _ = b_lite(oa, log_dir)
    with client:
        assert ask(client)["voice"] == "stock"


def test_her_own_voice_server_stays_amika_and_never_starts_genie(oa, log_dir, voice_env):  # noqa: F811
    """OpenAmika's own voice server (no engine in its map), on a PC or B-hybrid: hers, no background render."""
    client, _ = live_client(oa, log_dir)
    with client:
        body = ask(client)
        own = client.get("/voice/fallback", headers=AUTH).json()["own_lines"]
    assert body["voice"] == "amika" and body["own_voice_pending"] is False
    assert own["renders"] == 0 and own["rendering"] == 0


def test_amika_brain_genie_voice_server_is_amika(oa, log_dir, monkeypatch):  # noqa: F811
    monkeypatch.setenv("FALLBACK_VOICE_DIR", "off")
    client, _ = b_lite(oa, log_dir, engine="genie")
    with client:
        assert ask(client)["voice"] == "amika"


def test_a_slow_genie_falls_back_in_time_to_kokoro(oa, log_dir, voice_env, monkeypatch):  # noqa: F811
    """Her CPU voice slower than the request: the stock clip goes out inside the budget, hers keeps rendering."""
    monkeypatch.setenv("FAKE_GENIE_SAY_DELAY", "3")
    monkeypatch.setattr("bridge.hourly_voice.TTS_TIMEOUT_S", 1.5)
    client, _ = b_lite(oa, log_dir)
    with client:
        began = time.monotonic()
        body = ask(client)
        took = time.monotonic() - began
        own = client.get("/voice/fallback", headers=AUTH).json()["own_lines"]
    assert body["voice"] == "stock" and body["own_voice_pending"] is True and took < 1.5 + 0.5, (body, took)
    assert own["rendering"] == 1


def test_a_slow_genie_with_kokoro_down_gives_the_chime_in_time(oa, log_dir, voice_env, monkeypatch):  # noqa: F811
    """No stock clip and hers not ready in time: the chime, inside the budget (the devices then use the system voice)."""
    monkeypatch.setenv("FAKE_GENIE_SAY_DELAY", "5")
    monkeypatch.setattr("bridge.hourly_voice.TTS_TIMEOUT_S", 1.0)
    oa.voice.fail = True
    client, _ = b_lite(oa, log_dir)
    with client:
        began = time.monotonic()
        body = ask(client)
        took = time.monotonic() - began
    assert body["voice"] == "tone" and body["error"] == "tts_timeout" and took < 1.0 + 0.6, (body, took)


def test_a_line_she_made_on_the_live_clients_fallback_is_amika(oa, log_dir, voice_env):  # noqa: F811
    """Her voice server down, Genie speaks the line in the request: hers, whatever the voice map said."""
    oa.voice.fail = True
    client, _ = b_lite(oa, log_dir)
    with client:
        body = ask(client, "It's four o'clock.")
    assert body["voice"] == "amika"


def test_delete_all_forgets_her_rendered_lines(oa, log_dir, voice_env):  # noqa: F811
    from bridge.data_lifecycle import CONFIRM_WORD

    client, app = b_lite(oa, log_dir)
    with client:
        ask(client)
        wait_for_own(client)
        held = len(app.state.ctx.state["own_lines"].lines)
        r = client.request("DELETE", "/data", headers=AUTH, json={"confirm": CONFIRM_WORD})
        after = client.get("/voice/fallback", headers=AUTH).json()["own_lines"]
    assert held == 1 and r.json()["counts"]["own_voice_lines"] == 1, r.text  # (the fake has no memory wipe)
    assert after["ready"] == 0 and not app.state.ctx.state["own_lines"].lines


# ------------------------------------------------------------------------------------------- live client label
@pytest.mark.parametrize("engine,expected", [("kokoro", "stock"), ("genie", "amika"), ("", "amika")])
def test_voice_label_follows_the_voice_maps_engine(engine, expected):
    live = voice_client()

    async def go():
        live._voice_map = (time.monotonic() + 60, True, "MekaHime_Amika", {})
        live._voice_engine = engine
        return await live.voice_label()

    assert asyncio.run(go()) == expected


def test_voice_label_before_the_map_is_read_depends_on_the_tier():
    live = voice_client()

    async def go():
        live._voice_map = (time.monotonic() + 60, False, "MekaHime_Amika", {})  # read failed: no engine known
        first = await live.voice_label()
        live.unknown_engine_label = "stock"
        return first, await live.voice_label()

    assert asyncio.run(go()) == ("amika", "stock")


# ------------------------------------------------------------------------------------------------ OwnLines
class SlowVoice:
    def __init__(self, delay=0.0, fail=False):
        self.delay, self.fail, self.texts = delay, fail, []

    async def synthesize(self, text):
        self.texts.append(text)
        await asyncio.sleep(self.delay)
        if self.fail:
            raise RuntimeError("boom")
        return b"\x01\x00" * 24_000  # 1 s


def test_own_lines_renders_once_and_serves_it():
    voice = SlowVoice()

    async def go():
        own = OwnLines(voice, logging.getLogger("t"))
        task = own.start("It's 3pm.")
        assert own.start("It's  3pm.") is task  # same line, white space aside: one render
        await task
        return own, own.get("It's 3pm."), own.status()

    own, pcm, status = asyncio.run(go())
    assert pcm == b"\x01\x00" * 24_000 and voice.texts == ["It's 3pm."]
    assert status["renders"] == 1 and status["ready"] == 1 and status["last_audio_ms"] == 1000


def test_own_lines_waits_while_he_talks_and_gives_up_after_the_limit(tmp_path):
    marker = tmp_path / "talk.busy"
    marker.write_text("{}")
    voice = SlowVoice()

    async def go():
        own = OwnLines(voice, logging.getLogger("t"), talk_marker=marker, talk_wait_s=0.6)
        task = own.start("Good night.")
        await asyncio.sleep(0.3)
        started_while_talking = bool(voice.texts)
        await task
        gave_up = own.get("Good night.") is None
        marker.unlink()
        await own.start("Good night.")  # asked again after he stopped: it starts again
        return started_while_talking, gave_up, own.get("Good night.") is not None

    assert asyncio.run(go()) == (False, True, True)


def test_own_lines_failure_is_counted_and_asked_again():
    voice = SlowVoice(fail=True)

    async def go():
        own = OwnLines(voice, logging.getLogger("t"))
        await own.start("Hi.")
        voice.fail = False
        await own.start("Hi.")
        return own

    own = asyncio.run(go())
    assert own.failures == 1 and own.renders == 1 and own.get("Hi.") is not None


def test_own_lines_keeps_a_bounded_number_and_forgets_on_delete_all():
    voice = SlowVoice(delay=10)

    async def go():
        own = OwnLines(voice, logging.getLogger("t"), max_lines=2)
        a, b, c = own.start("a"), own.start("b"), own.start("c")
        n = own.forget()
        await asyncio.sleep(0)
        return a, b, c, n, own

    a, b, c, n, own = asyncio.run(go())
    assert a is not None and b is not None and c is None and n == 2 and not own.lines


def test_eta_uses_the_measured_speed_once_there_is_one():
    own = OwnLines(SlowVoice(), logging.getLogger("t"))
    before = own.eta_s(LINE)
    own.timings = [(1000, 1500)]  # 1.5 s of computing per second of audio
    assert own.rtf_mean() == 1.5 and before > own.eta_s(LINE) >= 5


def test_key_ignores_white_space():
    assert key("It's  3pm.\n") == key("It's 3pm.")

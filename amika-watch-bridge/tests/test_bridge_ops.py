"""bridge-ops (docs/briefs/bridge-ops.md, docs/SPEC_STATUS.md 2.13): OpenAmika crash watch, GPU guard, /export,
version pin, logs, /debug additions, digest sections, Look mode, reply and triage rules. No network: every service
is a fake."""
from __future__ import annotations

import asyncio
import dataclasses
import json
import re
import sys
import threading
from datetime import datetime, timedelta, timezone
from pathlib import Path

import pytest
from conftest import API_KEY, NOW, read_log

from bridge.config import ConfigError, load_settings, parse_command
from bridge.gpu_guard import GpuGuard, mark_heavy, parse_nvidia_smi
from bridge.logging_setup import component_for, log_event, setup_logging
from bridge.mail_sources import MailThread, group_flags, parse_gmail_thread, parse_outlook_conversation, unread_first
from bridge.openamika import OpenAmikaDown
from bridge.openamika_watch import OpenAmikaWatch, spawn_detached
from bridge.reply_rules import ENGLISH_ONLY_LINE, is_english_script, with_english_note
from bridge.schemas import DigestResponse, TalkResponse
from bridge.triage_llm import GROUP_NOT_ADDRESSED, rule_for
from bridge.version_check import OPENAMIKA_PIN, is_pinned, read_git_commit, shape_hash

AUTH = {"X-API-Key": API_KEY}
TALK = {"session_id": "s1", "text": "Hi Amika", "context": {"time": "2026-12-01T15:00:00-05:00"}}


def events(log_dir: Path, name: str) -> list[dict]:
    return [e for e in (json.loads(line) for line in read_log(log_dir).splitlines() if line.startswith("{"))
            if e.get("event") == name]


class Brain:
    """A fake OpenAmika whose health the test sets."""
    mode = "live"

    def __init__(self, status="up"):
        self.status = status

    async def health(self):
        if self.status == "raise":
            raise OpenAmikaDown("down")
        return self.status

    async def talk(self, text, context_line, session_id):
        return TalkResponse(text="Okay!", emotion="casual_happy")

    async def transcribe(self, pcm):
        return "hello"


class Wall:
    def __init__(self):
        self.t = NOW

    def __call__(self):
        return self.t

    def advance(self, seconds):
        self.t += timedelta(seconds=seconds)


# ------------------------------------------------------------------------- 1. OpenAmika crash watch (spec 17.3)

def test_health_reports_the_probe_and_down_since(make_client, log_dir):
    brain = Brain("up")
    client = make_client(openamika=brain)
    assert client.get("/health").json()["openamika"] == "up"
    brain.status = "raise"
    first = client.get("/health").json()
    assert first["openamika"] == "down" and first["openamika_down_since"] == NOW.isoformat(timespec="seconds")
    client.get("/health")
    assert len(events(log_dir, "openamika_down")) == 1  # once per outage, not per probe
    brain.status = "up"
    back = client.get("/health").json()
    assert back["openamika"] == "up" and back["openamika_down_since"] is None
    assert len(events(log_dir, "openamika_up")) == 1


def test_a_failed_talk_does_not_make_health_say_down(make_client):
    class TalkFails(Brain):
        async def talk(self, *args):
            raise OpenAmikaDown("turn failed")

    client = make_client(openamika=TalkFails("up"))
    assert client.post("/talk", json=TALK, headers=AUTH).status_code == 503
    assert client.get("/health").json()["openamika"] == "up"  # the probe's answer, not the last request's


def run(coro):
    return asyncio.run(coro)


def watch_with(brain, wall, logger, cmd=("restart-openamika",), spawned=None, fail=None):
    spawned = spawned if spawned is not None else []

    class Process:
        async def wait(self):
            return 0

    async def spawner(argv):
        spawned.append((list(argv), wall()))
        if fail is not None:
            raise fail
        return Process()

    return OpenAmikaWatch(brain, logger, wall, cmd, spawner=spawner, clock=lambda: wall().timestamp()), spawned


def test_restart_three_times_with_backoff_then_give_up(log_dir):
    logger = setup_logging(log_dir, [], to_stdout=False)
    brain, wall = Brain("down"), Wall()
    watch, spawned = watch_with(brain, wall, logger)

    async def scenario():
        timeline = [0, 29, 1, 119, 1, 299, 1, 299, 1, 1000]  # seconds between probes
        for step in timeline:
            wall.advance(step)
            await watch.probe()
        await watch.aclose()

    run(scenario())
    offsets = [(at - NOW).total_seconds() for _, at in spawned]
    assert offsets == [30, 150, 450]  # 30 s, then 2 min and 5 min after the try before; never a 4th
    assert all(argv == ["restart-openamika"] for argv, _ in spawned)
    assert len(events(log_dir, "openamika_restart")) == 3
    gave_up = events(log_dir, "openamika_restart_gave_up")
    assert len(gave_up) == 1 and gave_up[0]["attempt"] == 3
    assert watch.summary()["openamika_restart"] == "gave_up"


def test_back_up_resets_the_tries(log_dir):
    logger = setup_logging(log_dir, [], to_stdout=False)
    brain, wall = Brain("down"), Wall()
    watch, spawned = watch_with(brain, wall, logger)

    async def scenario():
        await watch.probe()
        wall.advance(30)
        await watch.probe()  # try 1
        brain.status = "up"
        wall.advance(60)
        await watch.probe()
        brain.status = "down"
        wall.advance(60)
        await watch.probe()  # a new outage
        wall.advance(30)
        await watch.probe()  # its try 1
        await watch.aclose()

    run(scenario())
    assert len(spawned) == 2 and watch.restarts == 1
    up = events(log_dir, "openamika_up")
    assert up[0]["down_s"] == 90 and up[0]["attempt"] == 1


def test_never_restarts_without_a_configured_command(log_dir):
    logger = setup_logging(log_dir, [], to_stdout=False)
    brain, wall = Brain("down"), Wall()
    watch, spawned = watch_with(brain, wall, logger, cmd=())

    async def scenario():
        for _ in range(40):
            wall.advance(60)
            await watch.probe()

    run(scenario())
    assert spawned == [] and events(log_dir, "openamika_restart") == []
    assert watch.summary()["openamika_restart"] == "off"
    assert len(events(log_dir, "openamika_down")) == 1


def test_a_command_that_cannot_start_counts_as_a_try(log_dir):
    logger = setup_logging(log_dir, [], to_stdout=False)
    brain, wall = Brain("down"), Wall()
    watch, spawned = watch_with(brain, wall, logger, fail=FileNotFoundError("no such file"))

    async def scenario():
        await watch.probe()
        wall.advance(30)
        await watch.probe()

    run(scenario())
    assert len(spawned) == 1 and watch.restarts == 1
    assert events(log_dir, "openamika_restart")[0]["error_kind"] == "restart_cmd_not_found"


def turn(watch, wall, seconds=30):
    """One turn of the loop, `seconds` after the last: tick, then probe."""
    wall.advance(seconds)
    woke = watch.tick(30)
    return woke


def test_a_mac_waking_from_sleep_is_not_a_crash(log_dir):
    """D-52: the user's PC is a laptop. An overdue loop turn = it slept; OpenAmika gets 90 s to wake before she is "down"."""
    logger = setup_logging(log_dir, [], to_stdout=False)
    brain, wall = Brain("up"), Wall()
    watch, spawned = watch_with(brain, wall, logger)

    async def scenario():
        watch.tick(30)
        await watch.probe()
        assert turn(watch, wall) is False  # on time: no wake
        await watch.probe()
        assert turn(watch, wall, 3 * 3600) is True  # the lid was closed for three hours
        brain.status = "down"  # she is still waking
        assert await watch.probe() == "down"  # /health tells what the probe saw
        assert watch.down_since is None and events(log_dir, "openamika_down") == []
        for _ in range(2):
            turn(watch, wall)
            await watch.probe()
        assert watch.down_since is None and spawned == []
        brain.status = "up"
        turn(watch, wall)
        await watch.probe()
        assert events(log_dir, "openamika_up") == []  # she was never "down"
        # A second sleep; this time she does not come back: a normal outage once the grace is over.
        turn(watch, wall, 3600)
        brain.status = "down"
        await watch.probe()
        for _ in range(3):  # three more turns of the loop: 90 s after the wake
            turn(watch, wall)
            await watch.probe()
        assert watch.down_since == wall() and len(events(log_dir, "openamika_down")) == 1
        turn(watch, wall)
        await watch.probe()
        assert len(spawned) == 1  # try 1, 30 s after she counted as down
        await watch.aclose()

    run(scenario())
    woke = events(log_dir, "pc_woke")
    assert len(woke) == 2 and woke[0]["asleep_s"] == 3 * 3600 - 30 - 5 and woke[0]["component"] == "pc"
    assert watch.summary()["pc_woke_at"] is not None


def test_a_health_probe_right_after_the_wake_before_the_loops_turn_is_not_a_crash(log_dir):
    """Review B1: /health (probe()) can run before the loop's next tick(). The lead's timeline: loop turn at T, lid
    closes 10 s later, 3 h asleep, /health 5 s after the wake finds her down."""
    logger = setup_logging(log_dir, [], to_stdout=False)
    brain, wall = Brain("up"), Wall()
    watch, spawned = watch_with(brain, wall, logger)

    async def scenario():
        watch.tick(30)
        await watch.probe()  # the loop's turn at T; it now sleeps 30 s
        wall.advance(10 + 3 * 3600 + 5)  # lid closed at T+10, three hours, then /health 5 s after the wake
        brain.status = "down"
        assert await watch.probe() == "down"  # /health's probe, before any tick
        assert watch.down_since is None and events(log_dir, "openamika_down") == []
        assert len(events(log_dir, "pc_woke")) == 1 and watch.woke_at == wall()
        wall.advance(15)
        assert watch.tick(30) is False  # the loop's own turn: the wake is already known, not logged twice
        await watch.probe()
        assert watch.down_since is None and len(events(log_dir, "pc_woke")) == 1
        wall.advance(30)
        watch.tick(30)
        await watch.probe()
        wall.advance(30)
        watch.tick(30)
        await watch.probe()  # 75 s after the wake: still inside the grace
        assert watch.down_since is None and spawned == []
        wall.advance(30)
        watch.tick(30)
        await watch.probe()  # 105 s after the wake: she is down, from now
        assert watch.down_since == wall() and len(events(log_dir, "openamika_down")) == 1
        await watch.aclose()

    run(scenario())


def test_a_probe_in_flight_as_the_lid_closes_is_not_a_crash(log_dir):
    logger = setup_logging(log_dir, [], to_stdout=False)
    brain, wall = Brain("up"), Wall()
    watch, _ = watch_with(brain, wall, logger)

    class Slow(Brain):
        async def health(self):
            wall.advance(2 * 3600)  # the answer comes back after the sleep, as a failure
            raise OpenAmikaDown("down")

    async def scenario():
        watch.tick(30)
        await watch.probe()
        wall.advance(30)
        watch.tick(30)  # on time; the probe below is the one in flight
        watch.client = Slow()
        assert await watch.probe() == "down"
        assert watch.down_since is None and len(events(log_dir, "pc_woke")) == 1

    run(scenario())


def test_a_wall_clock_jump_is_not_a_wake_and_a_short_nap_gets_no_grace(log_dir):
    logger = setup_logging(log_dir, [], to_stdout=False)
    brain, wall = Brain("up"), Wall()
    steady = [1000.0]
    watch, _ = watch_with(brain, wall, logger)
    watch.clock = lambda: steady[0]

    async def scenario():
        watch.tick(30)
        await watch.probe()
        wall.advance(6 * 3600)  # the user set the clock forward; 30 s really passed
        steady[0] += 30
        assert watch.tick(30) is False
        await watch.probe()
        steady[0] += 30 + 5 + 14  # a 14 s nap (beyond the interval and one probe): under WAKE_GAP_S
        brain.status = "down"
        assert watch.tick(30) is False
        await watch.probe()
        assert watch.down_since is not None and events(log_dir, "pc_woke") == []

    run(scenario())


def test_the_continuous_clock_moves_forward():
    from bridge.openamika_watch import continuous_clock

    first = continuous_clock()
    assert continuous_clock() >= first > 0


def test_sleeping_through_the_backoff_neither_fires_at_once_nor_gives_up(log_dir):
    logger = setup_logging(log_dir, [], to_stdout=False)
    brain, wall = Brain("down"), Wall()
    watch, spawned = watch_with(brain, wall, logger)

    async def scenario():
        watch.tick(30)
        await watch.probe()  # down at 0
        down_since = watch.down_since
        for step in (30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30):  # awake 450 s: tries at 30, 150, 450
            turn(watch, wall, step)
            await watch.probe()
        assert len(spawned) == 3 and not watch.gave_up
        assert turn(watch, wall, 8 * 3600) is True  # asleep overnight, long past the 5 min after the third try
        await watch.probe()
        assert not watch.gave_up and len(spawned) == 3 and watch.down_since == down_since
        for _ in range(9):  # 270 s awake
            turn(watch, wall)
            await watch.probe()
        assert not watch.gave_up  # 5 min awake since the wake are not over
        turn(watch, wall)
        await watch.probe()
        assert watch.gave_up and len(spawned) == 3
        await watch.aclose()

    run(scenario())


def test_the_loop_ticks_before_each_probe(log_dir):
    logger = setup_logging(log_dir, [], to_stdout=False)
    brain, wall = Brain("up"), Wall()
    watch, _ = watch_with(brain, wall, logger)
    turns = []

    async def sleep(seconds):
        turns.append(seconds)
        wall.advance(seconds if len(turns) != 2 else 7200)  # the second sleep(30) spans a two-hour nap
        if len(turns) == 3:
            raise asyncio.CancelledError

    async def scenario():
        with pytest.raises(asyncio.CancelledError):
            await watch.run_forever(sleep)

    run(scenario())
    assert len(events(log_dir, "pc_woke")) == 1 and watch.woke_at is not None


def test_spawn_runs_the_argv_without_a_shell(tmp_path):
    marker = tmp_path / "ran.txt"
    code = "import sys, pathlib; pathlib.Path(sys.argv[1]).write_text(' '.join(sys.argv[2:]))"

    async def scenario():
        process = await spawn_detached([sys.executable, "-c", code, str(marker), "&&", "echo", "$HOME"])
        return await process.wait()

    assert run(scenario()) == 0
    assert marker.read_text() == "&& echo $HOME"  # handed over as words: no shell joined, expanded or chained them


def test_the_watch_probes_every_30_s_in_the_lifespan(make_client):
    brain = Brain("up")
    client = make_client(openamika=brain)
    ctx = client.app.state.ctx
    ctx.state["openamika_watch_force"] = True  # mock settings: the loop only runs for a live OpenAmika
    waits: list[float] = []
    twice = threading.Event()

    async def sleep(seconds):
        waits.append(seconds)
        if len(waits) >= 2:
            twice.set()
            await asyncio.Event().wait()

    ctx.state["openamika_watch_sleep"] = sleep
    with client:
        assert twice.wait(5)
    assert waits[:2] == [30.0, 30.0]
    assert ctx.state["openamika_watch"].last_probe_at is not None


def test_restart_command_parsing():
    assert parse_command("") == []
    assert parse_command('["cmd", "/c", "C:\\\\OpenAmika\\\\Start_OpenAmika.bat"]') == ["cmd", "/c", "C:\\OpenAmika\\Start_OpenAmika.bat"]
    assert parse_command('cmd /c "C:\\Open Amika\\Start_OpenAmika.bat"') == ["cmd", "/c", "C:\\Open Amika\\Start_OpenAmika.bat"]
    assert parse_command("/home/me/openamika/start.sh --quiet") == ["/home/me/openamika/start.sh", "--quiet"]
    s = load_settings({"BRIDGE_API_KEY": API_KEY, "OPENAMIKA_RESTART_CMD": "/opt/oa/start.sh"})
    assert s.openamika_restart_cmd == ("/opt/oa/start.sh",)
    assert load_settings({"BRIDGE_API_KEY": API_KEY}).openamika_restart_cmd == ()
    with pytest.raises(ConfigError) as caught:
        load_settings({"BRIDGE_API_KEY": API_KEY, "OPENAMIKA_RESTART_CMD": '["unclosed"'})
    assert "OPENAMIKA_RESTART_CMD" in " ".join(caught.value.problems)


# ------------------------------------------------------------------------- 2. digest sections, Look mode (18.4, 24.1)

def test_digest_sections_group_the_items_in_order(client):
    digest = client.get("/hourly-digest?device=phone", headers=AUTH).json()
    assert [s["kind"] for s in digest["sections"]] == ["needs_reply", "waiting", "suspicious", "done"]
    by_kind = {s["kind"]: s["item_ids"] for s in digest["sections"]}
    for kind, urgency in (("needs_reply", "NEEDS_REPLY"), ("waiting", "WAITING"), ("suspicious", "SUSPICIOUS"), ("done", "DONE")):
        assert by_kind[kind] == [i["id"] for i in digest["items"] if i["urgency"] == urgency]
    assert sum(len(ids) for ids in by_kind.values()) == len(digest["items"])


def test_older_digest_without_sections_still_reads():
    old = {"digest_id": "x", "timestamp": "t", "needs_reply_count": 0, "waiting_count": 0, "items": [], "summary": ""}
    assert DigestResponse.model_validate(old).sections == []


def test_look_mode_continuous_is_not_in_v1(client):
    r = client.post("/look", json={"photo_base64": "aGk=", "mode": "continuous"}, headers=AUTH)
    assert r.status_code == 400 and r.json()["error"] == "not_in_v1"
    assert client.post("/look", json={"mode": "later"}, headers=AUTH).status_code == 422
    assert client.post("/look", json={"mode": "single"}, headers=AUTH).json()["error"] == "photo_required"


# ------------------------------------------------------------------------- 3. GPU guard (17.4)

def test_nvidia_smi_parsing():
    assert parse_nvidia_smi("") is None
    assert parse_nvidia_smi("[N/A], [N/A], [N/A]\n") is None
    one = parse_nvidia_smi("4000, 8192, 60\n")
    assert (one.used_mb, one.total_mb, one.temp_c, one.vram_pct) == (4000, 8192, 60, 48.8)
    two = parse_nvidia_smi("1000, 24576, 85\n7900, 8192, 50\n")  # the hottest and the fullest count
    assert two.temp_c == 85 and two.vram_pct == pytest.approx(96.4, abs=0.1)


def gpu_client(make_client, output, **overrides):
    client = make_client(**overrides)
    calls = []

    async def reader():
        calls.append(1)
        if isinstance(output, Exception):
            raise output
        return output

    client.app.state.ctx.state["gpu_guard"].reader = reader
    return client, calls


LOOK = {"photo_base64": None, "source": "phone_button"}


@pytest.mark.parametrize("output", ["5000, 8192, 84\n", "7900, 8192, 60\n"])  # too hot / too full
def test_heavy_routes_wait_when_the_gpu_is_busy(make_client, output, log_dir):
    client, _ = gpu_client(make_client, output)
    r = client.post("/look", json=LOOK, headers=AUTH)
    assert r.status_code == 503 and r.json()["error"] == "pc_busy" and r.headers["Retry-After"] == "60"
    assert client.post("/talk", json=TALK, headers=AUTH).status_code == 200  # talking is never refused
    assert len(events(log_dir, "gpu_busy")) == 1


# ---- Mac guard (D-52: the user's PC is a Mac laptop; no nvidia-smi there)

def test_mac_parsers():
    from bridge.mac_guard import MacReading, parse_pressure, parse_therm

    assert [parse_pressure(x) for x in ("1\n", "2", "4\n", "", None, "x", "3")] == ["normal", "warn", "critical", None, None, None, None]
    calm = "Note: No thermal warning level has been recorded\nNote: No performance warning level has been recorded\n"
    assert parse_therm(calm) == (None, 0)
    intel = "CPU_Scheduler_Limit \t= 100\nCPU_Available_CPUs \t= 8\nCPU_Speed_Limit \t= 48\n"
    assert parse_therm(intel) == (48, None)
    assert parse_therm("Thermal warning level set to 2\n") == (None, 2)
    assert parse_therm("something new\n") == (None, None) and parse_therm(None) == (None, None)
    assert MacReading("critical", None, 0).busy and MacReading("normal", 59, None).busy and MacReading(None, None, 1).busy
    assert not MacReading("warn", 60, 0).busy and MacReading(None, None, None).empty


def mac_client(make_client, outputs):
    client = make_client()

    async def reader():
        if isinstance(outputs, Exception):
            raise outputs
        return outputs

    client.app.state.ctx.state["mac_guard"].reader = reader
    return client


CALM = "Note: No thermal warning level has been recorded\n"


@pytest.mark.parametrize("outputs,why", [(("4\n", CALM), "critical"), (("1\n", "CPU_Speed_Limit = 40\n"), "hot")])
def test_heavy_routes_wait_when_the_mac_is_short_of_memory_or_hot(make_client, outputs, why, log_dir):
    client = mac_client(make_client, outputs)
    r = client.post("/look", json=LOOK, headers=AUTH)
    assert r.status_code == 503 and r.json()["error"] == "pc_busy" and r.headers["Retry-After"] == "60"
    assert client.post("/talk", json=TALK, headers=AUTH).status_code == 200  # talking is never refused
    assert len(events(log_dir, "mac_busy")) == 1 and len(events(log_dir, "mac_refused")) == 1
    assert client.post("/look", json=LOOK).status_code == 401  # without the key: nothing about the Mac
    mac = client.get("/debug", headers=AUTH).json()["mac"]
    assert mac["state"] == "busy" and mac["guard"] == "on"
    assert mac["memory_pressure"] == ("critical" if why == "critical" else "normal")


@pytest.mark.parametrize("outputs,state", [(("2\n", CALM), "ok"), (None, "not_a_mac"), (("", "gibberish"), "read_failed"),
                                           (OSError("boom"), "read_failed")])
def test_a_calm_mac_or_no_mac_lets_look_through(make_client, outputs, state):
    client = mac_client(make_client, outputs)
    assert client.post("/look", json=LOOK, headers=AUTH).status_code != 503  # the guard lets it through to Look
    mac = client.get("/debug", headers=AUTH).json()["mac"]
    assert mac["state"] == state and mac["guard"] == ("on" if state == "ok" else "off")


def test_this_linux_box_is_not_a_mac():
    from bridge.mac_guard import read_mac

    assert run(read_mac()) is None


def test_gpu_under_its_limits_lets_look_through(make_client):
    client, _ = gpu_client(make_client, "7700, 8192, 83\n")  # 94 % and 83 C: at, not above, the limits
    assert client.post("/look", json=LOOK, headers=AUTH).json()["error"] == "photo_required"


def test_no_reading_means_no_guard(make_client):
    for output, state in ((None, "no_nvidia_smi"), (OSError("nvidia-smi exit 9"), "read_failed")):
        client, _ = gpu_client(make_client, output)
        assert client.post("/look", json=LOOK, headers=AUTH).json()["error"] == "photo_required"
        gpu = client.get("/debug", headers=AUTH).json()["gpu"]
        assert gpu["state"] == state and gpu["guard"] == "off" and gpu["temp_c"] is None


def test_only_a_caller_with_the_key_learns_the_pc_is_busy(make_client):
    client, calls = gpu_client(make_client, "5000, 8192, 95\n")
    assert client.post("/look", json=LOOK).status_code == 401
    assert client.post("/look", json=LOOK, headers={"X-API-Key": "wrong" * 10}).status_code == 401
    assert calls == []


def test_readings_are_cached_and_limits_come_from_env(make_client, settings):
    custom = dataclasses.replace(settings, gpu_max_temp_c=70, gpu_max_vram_pct=50)
    client, calls = gpu_client(make_client, "5000, 8192, 72\n", settings=custom)
    for _ in range(3):
        assert client.post("/look", json=LOOK, headers=AUTH).status_code == 503
    assert len(calls) == 1  # one nvidia-smi per READ_TTL_S
    assert load_settings({"BRIDGE_API_KEY": API_KEY, "GPU_MAX_TEMP_C": "80", "GPU_MAX_VRAM_PCT": "90"}).gpu_max_vram_pct == 90
    with pytest.raises(ConfigError):
        load_settings({"BRIDGE_API_KEY": API_KEY, "GPU_MAX_VRAM_PCT": "150"})


def test_talk_cannot_be_marked_heavy_and_others_can(make_client):
    client, _ = gpu_client(make_client, "5000, 8192, 99\n")
    ctx = client.app.state.ctx
    for path in ("/talk", "/audio"):
        with pytest.raises(ValueError):
            mark_heavy(ctx, path)
    mark_heavy(ctx, "/feedback")
    r = client.post("/feedback", json={"said": "x"}, headers=AUTH)
    assert r.status_code == 503


def test_guard_logs_when_the_gpu_recovers(log_dir):
    logger = setup_logging(log_dir, [], to_stdout=False)
    outputs = ["100, 8192, 90\n", "100, 8192, 60\n"]
    t = [0.0]

    async def reader():
        return outputs.pop(0)

    guard = GpuGuard(reader, logger, lambda: NOW, clock=lambda: t[0])

    async def scenario():
        assert await guard.busy()
        t[0] += 20
        assert not await guard.busy()

    run(scenario())
    assert len(events(log_dir, "gpu_busy")) == 1 and len(events(log_dir, "gpu_ok")) == 1


# ------------------------------------------------------------------------- 4. GET /export (20.3)

def test_export_holds_what_the_bridge_keeps(client, log_dir):
    client.post("/talk", json=TALK, headers=AUTH)
    client.post("/settings", json={"voice_speed": "slow"}, headers=AUTH)
    client.post("/digest/mute", json={"sender_email": "mike@example.org"}, headers=AUTH)
    client.post("/ideas", json={"text": "Call the bike shop tomorrow", "source": "watch"}, headers=AUTH)
    client.post("/feedback", json={"said": "Wrong city again", "should_say": "Say Miami"}, headers=AUTH)
    r = client.get("/export", headers=AUTH)
    assert r.status_code == 200 and r.headers["Cache-Control"] == "no-store"
    body = r.json()
    assert [t["text"] for t in body["chat_history"]][0] == "Hi Amika"
    assert body["settings"]["voice_speed"] == "slow"
    assert body["muted_senders"][0]["sender_email"] == "mike@example.org" and body["muted_senders"][0]["muted"] is True
    assert body["ideas"][0]["text"] == "Call the bike shop tomorrow"
    assert body["feedback"][0]["said"] == "Wrong city again"
    assert body["journal"] == [] and body["user_id"] == "main"
    raw = r.text
    for secret in (API_KEY, "ciphertext", "mail_tokens", "photo_base64", "audio_base64"):
        assert secret not in raw
    line = events(log_dir, "export")[0]
    assert line["store_counts"]["ideas"] == 1 and "Call the bike shop" not in read_log(log_dir)


def test_export_needs_the_key_and_is_empty_after_delete_all(client):
    assert client.get("/export").status_code == 401
    client.post("/talk", json=TALK, headers=AUTH)
    client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=AUTH)
    body = client.get("/export", headers=AUTH).json()
    assert body["chat_history"] == [] and body["ideas"] == [] and body["feedback"] == []


def test_export_includes_the_journal(client):
    """Our Story's tables: the entry's words and day, the day's events, the retention; never the PNG or the job id."""
    ctx = client.app.state.ctx
    ctx.storage.execute("INSERT INTO journal_entries (day, body, created_at, postcard_status, postcard_job, postcard_png) "
                        "VALUES ('2026-12-01', 'A good day', '2026-12-01T21:05:00', 'ready', 'job-1', x'89504e47')")
    ctx.storage.execute("INSERT INTO journal_day_events (kind, detail, at) VALUES ('talk', 'You talked', '2026-12-01T10:00:00')")
    ctx.storage.execute("INSERT OR REPLACE INTO journal_settings (id, retention_days) VALUES (1, 90)")
    response = client.get("/export", headers=AUTH)
    body = response.json()
    assert body["journal"] == [{"day": "2026-12-01", "body": "A good day", "created_at": "2026-12-01T21:05:00",
                                "postcard_status": "ready"}]
    assert [(e["kind"], e["detail"], e["at"]) for e in body["journal_day_events"]] == [("talk", "You talked", "2026-12-01T10:00:00")]
    assert body["journal_settings"] == [{"retention_days": 90}]
    assert "job-1" not in response.text and "postcard_png" not in response.text


def test_every_table_in_the_database_is_exported_or_says_why_not(client):
    from bridge import export

    ctx = client.app.state.ctx
    tables = {r["name"] for r in ctx.storage.query("SELECT name FROM sqlite_master WHERE type = 'table'")
              if not r["name"].startswith("sqlite_")}
    exported = {q.split(" FROM ")[1].split()[0] for q in export.QUERIES.values()}
    undecided = tables - exported - set(export.NOT_EXPORTED)
    assert not undecided, f"decide in bridge/export.py whether GET /export holds: {sorted(undecided)}"
    body = client.get("/export", headers=AUTH).json()
    assert set(export.QUERIES) <= set(body)


def test_every_column_of_an_exported_table_is_exported_or_says_why_not(client):
    from bridge import export

    ctx = client.app.state.ctx
    undecided = []
    for section, query in export.QUERIES.items():
        table = query.split(" FROM ")[1].split()[0]
        columns = {r["name"] for r in ctx.storage.query(f'PRAGMA table_info("{table}")')}
        chosen = query.split("SELECT ")[1].split(" FROM ")[0]
        exported = columns if chosen.strip() == "*" else {c.strip() for c in chosen.split(",")}
        assert exported <= columns or not columns, (section, exported - columns)
        undecided += [f"{table}.{c}" for c in sorted(columns - exported - set(export.COLUMNS_LEFT_OUT.get(table, {})))]
    assert not undecided, f"decide in bridge/export.py (QUERIES or COLUMNS_LEFT_OUT): {undecided}"


def test_export_holds_every_column_of_an_alert_and_a_tasks_run_key(client):
    ctx = client.app.state.ctx
    ctx.storage.execute(
        "INSERT INTO alerts (id, kind, requested_kind, title, body, deep_link, category, data, proactive, local_day, created_at, channels) "
        "VALUES ('al1', 'notify', 'speak', 'Stretch', 'Time to stretch', 'amika://talk', 'task', '{\"task_id\": \"t1\"}', 1, "
        "'2026-12-01', '2026-12-01T09:00:00', '{\"watch\": \"sent\"}')")
    ctx.storage.execute("UPDATE scheduled_tasks SET last_run_key = '2026-12-01T09:00' WHERE id = (SELECT id FROM scheduled_tasks LIMIT 1)")
    body = client.get("/export", headers=AUTH).json()
    assert body["alerts"] == [{"id": "al1", "kind": "notify", "requested_kind": "speak", "title": "Stretch", "body": "Time to stretch",
                               "deep_link": "amika://talk", "category": "task", "data": '{"task_id": "t1"}', "proactive": True,
                               "local_day": "2026-12-01", "created_at": "2026-12-01T09:00:00", "channels": '{"watch": "sent"}'}]
    assert "2026-12-01T09:00" in [t["last_run_key"] for t in body["scheduled_tasks"]]


def test_the_busy_guard_asks_the_auth_guard_not_its_private_list(client):
    guard = client.app.state.ctx.state["auth_guard"]
    assert guard.matches(API_KEY.encode()) is True and guard.matches(b"wrong") is False and guard.matches(b"") is False
    import inspect

    from bridge import gpu_guard
    assert "_keys" not in inspect.getsource(gpu_guard)


def test_export_holds_the_v15_stores(client):
    ctx = client.app.state.ctx
    made = client.post("/scheduled-tasks", json={"cron": "0 9 * * *", "prompt": "Remind me to stretch"}, headers=AUTH)
    assert made.status_code in (200, 201), made.text
    ctx.storage.execute(
        "INSERT INTO approvals (id, kind, title, detail, risk, payload, created_at, expires_at) "
        "VALUES ('a1', 'send_mail', 'Send the reply?', 'To Mike', 'low', '{\"internal\": \"payload-secret\"}', "
        "'2026-12-01T10:00:00', '2026-12-01T10:05:00')")
    r = client.get("/export", headers=AUTH)
    body = r.json()
    mine = [t for t in body["scheduled_tasks"] if t["prompt"] == "Remind me to stretch"]
    assert len(mine) == 1 and mine[0]["enabled"] is True and mine[0]["builtin"] is False
    assert body["approvals"] == [{"id": "a1", "kind": "send_mail", "title": "Send the reply?", "detail": "To Mike",
                                  "risk": "low", "created_at": "2026-12-01T10:00:00",
                                  "expires_at": "2026-12-01T10:05:00", "decision": None, "decided_at": None}]
    assert "payload-secret" not in r.text
    assert body["alerts"] == [] or all(set(a) == {"id", "kind", "title", "body", "category", "proactive", "created_at"}
                                       for a in body["alerts"])
    assert list(body)[:11] == ["format", "exported_at", "bridge_version", "user_id", "chat_history", "digest_marks",
                               "muted_senders", "settings", "ideas", "feedback", "journal"]


def test_export_is_refused_from_a_public_address(make_client):
    from fastapi.testclient import TestClient

    client = make_client()
    public = TestClient(client.app, client=("93.184.216.34", 50000))
    assert public.get("/export", headers=AUTH).status_code == 403


# ------------------------------------------------------------------------- 6. version pin, persona (24.3, 17.2)

def git_repo(tmp_path: Path, commit: str, how: str = "branch") -> Path:
    repo = tmp_path / f"OpenAmika-{how}"
    git = repo / ".git"
    git.mkdir(parents=True)
    if how == "detached":
        (git / "HEAD").write_text(commit + "\n")
    elif how == "branch":
        (git / "HEAD").write_text("ref: refs/heads/main\n")
        (git / "refs" / "heads").mkdir(parents=True)
        (git / "refs" / "heads" / "main").write_text(commit + "\n")
    elif how == "packed":
        (git / "HEAD").write_text("ref: refs/heads/main\n")
        (git / "packed-refs").write_text(f"# pack-refs with: peeled\n{commit} refs/heads/main\n")
    return repo


PINNED = OPENAMIKA_PIN + "a" * (40 - len(OPENAMIKA_PIN))
NEWER = "1234567" + "b" * 33


@pytest.mark.parametrize("how", ["detached", "branch", "packed"])
def test_read_git_commit(tmp_path, how):
    assert read_git_commit(git_repo(tmp_path, PINNED, how)) == PINNED


def test_read_git_commit_gitdir_file_and_missing(tmp_path):
    real = git_repo(tmp_path, NEWER, "detached")
    worktree = tmp_path / "wt"
    worktree.mkdir()
    (worktree / ".git").write_text(f"gitdir: {real / '.git'}\n")
    assert read_git_commit(worktree) == NEWER
    assert read_git_commit(tmp_path / "zip-install") is None
    assert read_git_commit(None) is None
    assert is_pinned(PINNED) is True and is_pinned(NEWER) is False and is_pinned(None) is None


def test_version_change_is_logged_once_and_remembered(make_client, settings, tmp_path, log_dir):
    from bridge.storage import Storage

    db = tmp_path / "bridge.db"
    repo = git_repo(tmp_path, NEWER, "detached")
    client = make_client(settings=dataclasses.replace(settings, openamika_dir=repo), storage=Storage(db))
    check = client.app.state.ctx.state["version_check"]
    run(check.check())
    run(check.check())
    changed = events(log_dir, "openamika_version_changed")
    assert len(changed) == 1 and changed[0]["version"] == NEWER[:12] and changed[0]["pinned"] is False
    health = client.get("/health").json()
    assert health["openamika_version"] == NEWER[:12] and health["openamika_pinned"] is False
    debug = client.get("/debug", headers=AUTH).json()
    assert debug["openamika_version"] == NEWER[:12] and debug["openamika_pinned"] is False
    # a restart with the same commit: nothing new to say
    again = make_client(settings=dataclasses.replace(settings, openamika_dir=repo), storage=Storage(db))
    run(again.app.state.ctx.state["version_check"].check())
    assert len(events(log_dir, "openamika_version_changed")) == 1


def test_pinned_version_logs_nothing(make_client, settings, tmp_path, log_dir):
    client = make_client(settings=dataclasses.replace(settings, openamika_dir=git_repo(tmp_path, PINNED)))
    run(client.app.state.ctx.state["version_check"].check())
    assert events(log_dir, "openamika_version_changed") == []
    assert client.get("/health").json()["openamika_pinned"] is True


def test_no_openamika_dir_means_unknown(client):
    health = client.get("/health").json()
    assert health["openamika_version"] is None and health["openamika_pinned"] is None


def test_api_shape_and_persona_changes_are_logged(make_client, log_dir):
    client = make_client()
    ctx = client.app.state.ctx
    shapes = [shape_hash({"status": "ok", "app": "OpenAmika"}), shape_hash({"status": "ok", "app": "OpenAmika", "v2": 1})]
    ctx.state["version_check"].fingerprinter = lambda: asyncio.sleep(0, shapes[0])
    check = ctx.state["version_check"]

    def persona(text):
        ctx.storage.execute("INSERT OR REPLACE INTO persona_summary (id, body, fetched_at) VALUES (1, ?, ?)",
                            (json.dumps({"summary": text}), "2026-12-01T15:00:00-05:00"))

    persona("You are Amika. Warm and curious.")
    run(check.check())
    assert events(log_dir, "openamika_api_changed") == [] and events(log_dir, "openamika_persona_changed") == []
    shapes.pop(0)
    persona("You are Amika. Cold and distant.")
    run(check.check())
    assert events(log_dir, "openamika_api_changed")[0]["fingerprint"] == shapes[0]
    persona_line = events(log_dir, "openamika_persona_changed")[0]
    assert persona_line["fingerprint"] == check.persona_hash
    assert "Cold and distant" not in read_log(log_dir)
    assert client.get("/debug", headers=AUTH).json()["persona_hash"] == check.persona_hash


def test_shape_hash_looks_at_names_not_values():
    assert shape_hash({"status": "ok", "gpu": "A"}) == shape_hash({"gpu": "B", "status": "down"})
    assert shape_hash({"status": "ok"}) != shape_hash({"status": "ok", "model": "x"})


# ------------------------------------------------------------------------- 7. logs and BRIDGE_USER_ID (21.1, 25.5, 24.1)

ISO_WITH_OFFSET = re.compile(r"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}[+-]\d{2}:\d{2}$")


def test_request_log_line_has_the_spec_fields(client, log_dir):
    client.get("/hourly-digest", headers=AUTH)
    line = [e for e in (json.loads(x) for x in read_log(log_dir).splitlines()) if e["msg"] == "request"][-1]
    assert set(line) == {"ts", "level", "component", "msg", "method", "path", "status", "duration_ms", "ip_hash"}
    assert ISO_WITH_OFFSET.match(line["ts"])
    assert (line["level"], line["component"], line["method"], line["path"], line["status"]) == ("INFO", "digest", "GET", "/hourly-digest", 200)
    assert isinstance(line["duration_ms"], float) and re.fullmatch(r"[0-9a-f]{12}", line["ip_hash"])


def test_every_line_has_a_component(tmp_path):
    assert component_for("request", {"path": "/talk"}) == "talk"
    assert component_for("request", {"path": "/digest/mute"}) == "digest"
    assert component_for("request", {"path": "/health-context"}) == "health_context"
    assert component_for("request", {"path": "/nowhere"}) == "http"
    assert component_for("x", {"event": "look"}) == "look"
    assert component_for("x", {"event": "openamika_down"}) == "openamika"
    assert component_for("x", {}) == "bridge"
    assert component_for("x", {"component": "gpu", "event": "look"}) == "gpu"
    logger = setup_logging(tmp_path, [], to_stdout=False)
    log_event(logger, "hello", event="purge")
    entry = json.loads((tmp_path / "bridge.log").read_text().splitlines()[-1])
    assert entry["component"] == "data" and ISO_WITH_OFFSET.match(entry["ts"])


def test_bridge_user_id_is_read_and_used(make_client, settings):
    s = load_settings({"BRIDGE_API_KEY": API_KEY, "BRIDGE_USER_ID": "home-main"})
    assert s.user_id == "home-main"
    with pytest.raises(ConfigError):
        load_settings({"BRIDGE_API_KEY": API_KEY, "BRIDGE_USER_ID": "has space"})
    client = make_client(settings=dataclasses.replace(settings, user_id="home-main"))
    assert client.post("/talk", json={**TALK, "user_id": "home-main"}, headers=AUTH).status_code == 200
    assert client.post("/talk", json=TALK, headers=AUTH).status_code == 200  # the apps' default "main" means this user
    other = client.post("/talk", json={**TALK, "user_id": "guest"}, headers=AUTH)
    assert other.status_code == 403 and other.json()["error"] == "unknown_user"
    assert client.post("/look", json={"user_id": "guest"}, headers=AUTH).status_code == 403
    assert client.get("/export", headers=AUTH).json()["user_id"] == "home-main"
    assert client.get("/debug", headers=AUTH).json()["user_id"] == "home-main"


# ------------------------------------------------------------------------- 8. /debug: mail, PC (21.1)

def test_debug_shows_mail_status_and_pc_load(client):
    debug = client.get("/debug", headers=AUTH).json()
    assert debug["gmail"] == "not_connected" and debug["outlook"] == "not_connected"
    pc = debug["pc"]
    assert pc["source"] == "psutil"
    assert 0 <= pc["cpu_pct"] <= 100 and 0 < pc["ram_pct"] <= 100 and 0 < pc["ram_used_mb"] <= pc["ram_total_mb"]


def test_debug_pc_without_psutil(client, monkeypatch):
    monkeypatch.setitem(sys.modules, "psutil", None)
    pc = client.get("/debug", headers=AUTH).json()["pc"]
    assert pc == {"cpu_pct": None, "ram_pct": None, "ram_used_mb": None, "ram_total_mb": None, "source": "unavailable"}


def test_debug_shows_live_mail_status(settings, log_dir):
    from mail_fakes import Clock
    from test_messages import Live

    live = Live(settings, log_dir, Clock(NOW), connect=("gmail",))
    live.digest()
    debug = live.client.get("/debug", headers=AUTH).json()
    assert debug["gmail"] == "connected" and debug["outlook"] == "not_connected"
    live.storage.close()


# ------------------------------------------------------------------------- 9. reply and triage rules

def test_english_only_line():
    assert with_english_note("Sure, here you go.") == "Sure, here you go."
    assert with_english_note("こんにちは、元気ですか？") == f"{ENGLISH_ONLY_LINE} こんにちは、元気ですか？"
    assert with_english_note("你好，我很好。") .startswith(ENGLISH_ONLY_LINE)
    assert with_english_note("Привет! Как дела?").startswith(ENGLISH_ONLY_LINE)
    assert with_english_note("OK, 東京 is lovely in spring.") == "OK, 東京 is lovely in spring."  # mostly English
    assert is_english_script("¡Hola! ¿Cómo estás?")  # Latin script: not caught (documented)
    once = with_english_note("こんにちは")
    assert with_english_note(once) == once


def test_talk_adds_the_english_line_only_when_she_answers_in_another_script(make_client):
    class Speaks(Brain):
        def __init__(self, reply):
            super().__init__("up")
            self.reply = reply

        async def talk(self, text, context_line, session_id):
            return TalkResponse(text=self.reply)

    japanese = make_client(openamika=Speaks("はい、わかりました。")).post("/talk", json={**TALK, "text": "こんにちは"}, headers=AUTH)
    assert japanese.json()["text"] == f"{ENGLISH_ONLY_LINE} はい、わかりました。"
    english = make_client(openamika=Speaks("Hello! I am fine.")).post("/talk", json={**TALK, "text": "こんにちは"}, headers=AUTH)
    assert english.json()["text"] == "Hello! I am fine."


ME = "rodny.f@example.com"


def thread(**extra) -> MailThread:
    return MailThread(source="gmail", thread_id="t", message_id="m", sender_name="Ana", sender_email="ana@example.com",
                      subject="Plans", snippet="Let's meet", received_at=NOW, last_from_user=False, extra=extra)


def test_group_flags():
    one_to_one = group_flags(ME, [("Rodny F", ME)], [], "Lunch?", "Are you free?")
    assert one_to_one == {"group": False, "addressed": True}
    crowd = [("Rodny F", ME), ("Ben", "ben@example.com"), ("Cy", "cy@example.com")]
    assert group_flags(ME, crowd, [], "Team update", "Shipping Friday.") == {"group": True, "addressed": False}
    assert group_flags(ME, crowd, [], "Team update", "Rodny, can you check the build?")["addressed"]
    assert group_flags(ME, crowd, [], "Team update", "thanks @rodny for the review")["addressed"]
    assert group_flags(ME, [("Rodny F", ME)], [("Ben", "ben@example.com")], "Q", "Can you send it today?")["addressed"]  # asked
    assert not group_flags(ME, [("Rodny F", ME)], [("Ben", "ben@example.com")], "Q", "Sent it today.")["addressed"]
    assert not group_flags(ME, crowd, [], "Q", "Can anyone send it today?")["addressed"]  # a question to everyone


def test_group_rule_in_triage():
    assert rule_for(thread(group=True, addressed=False), set()).status == "DONE"
    assert rule_for(thread(group=True, addressed=False), set()).reason == GROUP_NOT_ADDRESSED
    assert rule_for(thread(group=True, addressed=True), set()) is None  # named: the model decides, as for 1:1 mail
    assert rule_for(thread(), set()) is None


def test_gmail_and_outlook_parsers_read_cc(tmp_path):
    def header(name, value):
        return {"name": name, "value": value}

    gmail = {"id": "t1", "messages": [{"id": "m1", "threadId": "t1", "internalDate": "1764619200000", "labelIds": ["INBOX"],
                                       "snippet": "Shipping Friday.", "payload": {"headers": [
                                           header("From", "Ben <ben@example.com>"), header("To", f"Rodny F <{ME}>"),
                                           header("Cc", "Cy <cy@example.com>"), header("Subject", "Team update")]}}]}
    parsed = parse_gmail_thread(gmail, ME, timezone.utc)
    assert parsed.extra == {"group": True, "addressed": False}
    message = {"id": "o1", "conversationId": "c1", "subject": "Team update", "bodyPreview": "Rodny, thoughts?",
               "from": {"emailAddress": {"name": "Ben", "address": "ben@example.com"}},
               "toRecipients": [{"emailAddress": {"name": "Rodny F", "address": ME}}],
               "ccRecipients": [{"emailAddress": {"name": "Cy", "address": "cy@example.com"}}],
               "receivedDateTime": "2026-12-01T19:00:00Z", "isRead": False, "parentFolderId": "inbox-id"}
    outlook = parse_outlook_conversation("c1", [message], ME, "sent-id", timezone.utc, "inbox-id")
    assert outlook.extra == {"group": True, "addressed": True, "unread": True}


def test_outlook_lists_unread_first():
    def t(name, minutes_ago, unread):
        return dataclasses.replace(thread(unread=unread), thread_id=name, received_at=NOW - timedelta(minutes=minutes_ago))

    ordered = unread_first([t("read-new", 1, False), t("unread-old", 50, True), t("unread-new", 5, True), t("read-old", 60, False)])
    assert [x.thread_id for x in ordered] == ["unread-new", "unread-old", "read-new", "read-old"]


def test_readme_restart_examples_parse_through_dotenv(tmp_path):
    from dotenv import dotenv_values

    readme = (Path(__file__).resolve().parent.parent / "README.md").read_text(encoding="utf-8")
    lines = [line for line in readme.splitlines() if line.startswith("OPENAMIKA_RESTART_CMD=")]
    assert len(lines) == 5
    parsed = []
    for line in lines:
        env = tmp_path / ".env"
        env.write_text(line + "\n", encoding="utf-8")
        parsed.append(parse_command(dotenv_values(env)["OPENAMIKA_RESTART_CMD"]))
    assert parsed == [["cmd", "/c", "C:\\OpenAmika\\Start_OpenAmika.bat"],
                      ["cmd", "/c", "C:\\Program Files\\OpenAmika\\Start_OpenAmika.bat"],
                      ["/Users/me/OpenAmika/start.sh"],
                      ["launchctl", "kickstart", "-k", "gui/501/com.me.openamika"],
                      ["/home/me/OpenAmika/start.sh"]]

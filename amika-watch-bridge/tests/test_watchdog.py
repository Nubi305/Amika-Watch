"""bridge/watchdog.py: the Bridge exits (code 3) when its event loop stalls, so its supervisor restarts it."""
import asyncio
import subprocess
import sys
import textwrap
import time
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from bridge.app import create_app
from bridge.config import ConfigError, load_settings
from bridge.storage import Storage
from bridge.watchdog import EXIT_STALL, LoopWatchdog, exit_on_stall

from conftest import API_KEY, read_log

BRIDGE = Path(__file__).resolve().parent.parent


class Clock:
    def __init__(self):
        self.t = 100.0

    def __call__(self):
        return self.t


def test_check_fires_once_after_the_stall_time():
    clock, fired = Clock(), []
    dog = LoopWatchdog(60, fired.append, clock=clock, check_s=60)
    clock.t += 59
    assert not dog.check()
    dog.beat()
    clock.t += 60
    assert not dog.check()  # exactly the limit is still fine
    clock.t += 1
    assert dog.check() and fired == [61]
    clock.t += 100
    assert dog.check() and fired == [61]  # never twice


def test_a_clock_jump_from_system_sleep_is_not_a_stall_but_a_stall_after_it_is():
    # The checking thread runs every 5 s (60 / 4, at most 5). A PC that slept an hour wakes with the clock 3600 s on:
    # one check sees that gap and starts counting again; the loop then has 60 s to beat, as always.
    clock, fired = Clock(), []
    dog = LoopWatchdog(60, fired.append, clock=clock)
    assert dog.check_s == 5
    clock.t += 3600
    assert not dog.check() and dog.resumes == 1 and fired == []
    for _ in range(12):  # 60 s more without a beat, checked every 5 s: still within the limit
        clock.t += 5
        assert not dog.check()
    clock.t += 5
    assert dog.check() and fired == [65]  # a real stall after waking is still caught


def test_a_stall_checked_every_few_seconds_is_not_mistaken_for_sleep():
    clock, fired = Clock(), []
    dog = LoopWatchdog(60, fired.append, clock=clock)
    for _ in range(13):
        clock.t += 5
        dog.check()
    assert fired == [65] and dog.resumes == 0


def test_a_real_blocked_loop_is_caught_and_a_beating_one_is_not():
    fired = []
    dog = LoopWatchdog(0.4, fired.append, beat_s=0.05, check_s=0.05)

    async def main(block_s):
        beat = asyncio.create_task(dog.heartbeat())
        dog.start_thread()
        await asyncio.sleep(0.6)  # healthy: beats keep coming
        healthy = list(fired)
        time.sleep(block_s)  # a synchronous call that blocks the loop
        beat.cancel()
        dog.stop()
        return healthy

    assert asyncio.run(main(1.0)) == []
    assert len(fired) == 1 and fired[0] > 0.4


def test_exit_on_stall_logs_and_exits_with_code_3(log_dir):
    from bridge.logging_setup import setup_logging

    logger = setup_logging(log_dir, [API_KEY], to_stdout=False)
    codes = []
    exit_on_stall(logger, exit_fn=codes.append)(75.5)
    assert codes == [EXIT_STALL] == [3]
    line = [l for l in read_log(log_dir).splitlines() if "watchdog_stall" in l][-1]
    assert '"duration_ms": 75500' in line and '"level": "CRITICAL"' in line


def test_a_real_process_with_a_stuck_loop_exits_with_code_3(tmp_path):
    script = textwrap.dedent(f"""
        import asyncio, sys, time
        from pathlib import Path
        sys.path.insert(0, {str(BRIDGE)!r})
        from bridge.logging_setup import setup_logging
        from bridge.watchdog import LoopWatchdog, exit_on_stall
        logger = setup_logging(Path({str(tmp_path)!r}), ["k" * 40], to_stdout=False)
        dog = LoopWatchdog(0.5, exit_on_stall(logger), beat_s=0.05, check_s=0.05)
        async def main():
            asyncio.create_task(dog.heartbeat())
            dog.start_thread()
            await asyncio.sleep(0.3)
            time.sleep(30)  # stuck: the watchdog must end the process long before this returns
        asyncio.run(main())
        sys.exit(0)
    """)
    started = time.monotonic()
    result = subprocess.run([sys.executable, "-c", script], capture_output=True, text=True, timeout=60)
    assert result.returncode == 3, result.stderr
    assert time.monotonic() - started < 10
    assert "watchdog_stall" in (tmp_path / "bridge.log").read_text()


def test_the_app_starts_and_stops_the_watchdog_in_its_lifespan(settings, log_dir):
    from dataclasses import replace

    from bridge.logging_setup import setup_logging

    made = []

    def factory():
        dog = LoopWatchdog(30, lambda age: pytest.fail("stalled"), beat_s=0.01, check_s=0.01)
        made.append(dog)
        return dog

    app = create_app(replace(settings, watchdog_stall_s=30), logger=setup_logging(log_dir, [API_KEY], to_stdout=False),
                     storage=Storage(None))
    app.state.ctx.state["watchdog_factory"] = factory
    with TestClient(app) as client:
        assert client.get("/health").status_code == 200
        dog = made[0]
        before = dog.last_beat
        time.sleep(0.1)
        assert dog.last_beat > before  # the heartbeat runs on the app's loop
        assert dog._thread.is_alive()
    assert not dog._thread.is_alive()  # stopped with the app


def test_off_means_no_watchdog(settings, log_dir):
    from bridge.logging_setup import setup_logging

    app = create_app(settings, logger=setup_logging(log_dir, [API_KEY], to_stdout=False), storage=Storage(None))
    with TestClient(app):
        assert "watchdog" not in app.state.ctx.state


def test_setting_defaults_to_60_and_is_checked():
    base = {"BRIDGE_API_KEY": API_KEY, "BONJOUR": "off"}
    assert load_settings(base).watchdog_stall_s == 60
    assert load_settings({**base, "WATCHDOG_STALL_S": "0"}).watchdog_stall_s == 0
    for bad in ("5", "4000", "soon"):
        with pytest.raises(ConfigError, match="WATCHDOG_STALL_S"):
            load_settings({**base, "WATCHDOG_STALL_S": bad})

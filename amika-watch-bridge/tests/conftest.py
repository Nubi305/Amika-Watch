from __future__ import annotations

import sys
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

import pytest
from fastapi.testclient import TestClient

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from bridge.app import create_app  # noqa: E402
from bridge.config import load_settings  # noqa: E402
from bridge.logging_setup import setup_logging  # noqa: E402

API_KEY = "test-key-" + "x" * 40
NOW = datetime(2026, 12, 1, 15, 0, 0, tzinfo=ZoneInfo("America/New_York"))


class FakeClock:
    def __init__(self) -> None:
        self.t = 1000.0

    def __call__(self) -> float:
        return self.t


@pytest.fixture
def log_dir(tmp_path: Path) -> Path:
    return tmp_path / "logs"


@pytest.fixture
def settings(log_dir: Path):
    # BONJOUR off: a test that runs the app's lifespan must not multicast on the build machine's network.
    return load_settings({"BRIDGE_API_KEY": API_KEY, "BRIDGE_LOG_DIR": str(log_dir), "TALK_TIMEOUT_S": "1", "BONJOUR": "off",
                          "BACKUP_DIR": str(log_dir.parent / "backups")})


@pytest.fixture
def clock() -> FakeClock:
    return FakeClock()


@pytest.fixture
def make_client(settings, log_dir, clock):
    def make(**overrides) -> TestClient:
        logger = setup_logging(log_dir, [settings.api_key], to_stdout=False)
        from bridge.storage import Storage

        overrides.setdefault("storage", Storage(None))
        app = create_app(overrides.pop("settings", settings), logger=logger, clock=clock, now=lambda: NOW, **overrides)
        return TestClient(app)

    return make


@pytest.fixture
def client(make_client) -> TestClient:
    return make_client()


@pytest.fixture
def auth() -> dict[str, str]:
    return {"X-API-Key": API_KEY}


def read_log(log_dir: Path) -> str:
    for handler in __import__("logging").getLogger("amika.bridge").handlers:
        handler.flush()
    return (log_dir / "bridge.log").read_text(encoding="utf-8")


# Fields a needle can match by chance and that never carry request content: the clock ("ts", so "21:45" matches at
# 21:45:xx), the hex of a per-process random salt ("ip_hash", so "187" matches now and then) and a timing.
LOG_NOISE_FIELDS = ("ts", "ip_hash", "duration_ms")


def read_log_content(log_dir: Path) -> str:
    """The log without LOG_NOISE_FIELDS, for "this value never reaches the log" checks. A line that is not a JSON
    object is kept whole."""
    import json

    kept = []
    for line in read_log(log_dir).splitlines():
        try:
            entry = json.loads(line)
        except ValueError:
            entry = None
        if not isinstance(entry, dict):
            kept.append(line)
            continue
        kept.append(json.dumps({k: v for k, v in entry.items() if k not in LOG_NOISE_FIELDS}, ensure_ascii=False))
    return "\n".join(kept)

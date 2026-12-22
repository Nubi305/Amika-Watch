from __future__ import annotations

import os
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


@pytest.fixture(scope="session", autouse=True)
def _gc_between_modules():
    """No automatic garbage collection while tests run; a full collection between test modules instead
    (_gc_collect_per_module). In a full run the collector's generation-2 passes paused the process 0.3 to 0.94 s,
    36 times (26.8 s; a gc.callbacks tracker, crisis-reach round 6), against TALK_TIMEOUT_S = 1 s, so a /talk test a
    pause landed in got 503 and failed (test_redteam_bodies, test_crisis). Tests see collection only at module
    boundaries; reference counting still frees everything without a cycle at once. Cost, measured: peak RSS +0.46 GB
    (to 3.6 GB), and the full run 425 s against 407 s (120 collections between modules, 57 s, all outside tests)."""
    import gc
    gc.disable()
    yield
    gc.enable()


@pytest.fixture(scope="module", autouse=True)
def _gc_collect_per_module():
    import gc
    gc.collect()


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
                          "CRISIS_GUARD": "off",  # no model in tests; tests/test_crisis.py puts a fake guard in
                          # An empty model folder, as on CI: a machine where the Bridge downloaded its models (the
                          # user's Mac) must not load the real crisis screen into tests that assume none (F-build-77).
                          "MODEL_DIR": str(log_dir.parent / "models"),
                          "WATCHDOG_STALL_S": "0",  # off: a slow test must never os._exit the test run
                          "DIGEST_MODE": "mock",  # MockInbox: tests only (the default is "none", no made-up mail)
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


# ---- red team (docs/SECURITY.md): every log line the whole suite writes is scanned ----
# Each request a test sends through a TestClient adds its secrets and content to a list of needles: the X-API-Key it
# presented (right or wrong) and every string in its JSON body under a content field. At the end of the test, every
# bridge.log the Bridge's logger wrote is read, and no needle may appear in it (noise fields excepted). So a log line
# carrying message text, a transcript, a photo, audio, a health value, a token or a key fails the test that caused it.
CONTENT_FIELDS = frozenset({
    "text", "said", "should_say", "user", "amika", "transcript", "audio_base64", "photo_base64", "token", "api_key",
    "device_name", "last_look_description", "digest_summary", "location_city", "workout_type", "snippet", "subject",
    "label", "answer", "prompt", "body", "note", "idea", "title", "detail",
})
MIN_NEEDLE = 8  # shorter strings ("ok", "Yes", "gmail") match ordinary log words by chance


def _needles_from(value, under_content: bool, out: set[str]) -> None:
    if isinstance(value, dict):
        for key, inner in value.items():
            _needles_from(inner, under_content or str(key) in CONTENT_FIELDS, out)
    elif isinstance(value, list):
        for inner in value:
            _needles_from(inner, under_content, out)
    elif isinstance(value, str) and under_content and len(value.strip()) >= MIN_NEEDLE:
        out.add(value.strip())


@pytest.fixture(autouse=True)
def redteam_log_scan(monkeypatch):
    import logging

    needles: set[str] = {API_KEY}
    original = TestClient.request

    def request(self, method, url, *args, **kwargs):
        headers = kwargs.get("headers") or {}
        for name, value in (headers.items() if hasattr(headers, "items") else headers):
            if str(name).lower() == "x-api-key" and value and len(str(value)) >= MIN_NEEDLE:
                needles.add(str(value))
        if kwargs.get("json") is not None:
            _needles_from(kwargs["json"], False, needles)
        return original(self, method, url, *args, **kwargs)

    monkeypatch.setattr(TestClient, "request", request)
    written: set[str] = set()
    original_emit = logging.FileHandler.emit

    def emit(self, record):
        if getattr(self, "baseFilename", "").endswith(".log"):
            written.add(self.baseFilename)
        return original_emit(self, record)

    monkeypatch.setattr(logging.FileHandler, "emit", emit)
    yield needles
    for handler in logging.getLogger("amika.bridge").handlers:
        handler.flush()
    leaks = log_leaks(written, needles)
    assert not leaks, f"red team: a log line carries request content or a key: {leaks[0][:200]}"


def log_leaks(paths, needles) -> list[str]:
    """Log lines (noise fields left out) that contain any needle."""
    import json as _json

    leaks = []
    for path in paths:
        try:
            lines = Path(path).read_text(encoding="utf-8").splitlines()
        except OSError:
            continue
        for line in lines:
            try:
                entry = _json.loads(line)
            except ValueError:
                entry = None
            content = (_json.dumps({k: v for k, v in entry.items() if k not in LOG_NOISE_FIELDS}, ensure_ascii=False)
                       if isinstance(entry, dict) else line)
            if any(n in content for n in needles):
                leaks.append(line)
    return leaks


def pytest_configure(config):
    # tests/test_crisis.py: the optional run of the real guard model on the labelled set (CRISIS_GUARD_LIVE).
    config.addinivalue_line("markers", "guard_model: needs the crisis guard model (skipped unless CRISIS_GUARD_LIVE is set)")


@pytest.fixture(autouse=True)
def no_real_home(tmp_path_factory, monkeypatch):
    """Delete All deletes BACKUP_DIR's backups (D-29), and its default is ~/AmikaBackups: no test may reach the real
    one, whatever settings it builds."""
    monkeypatch.setenv("HOME", str(tmp_path_factory.mktemp("home")))
    monkeypatch.setenv("USERPROFILE", os.environ["HOME"])
    # AGENT.md (bridge/agent_gate.py) is read from the brain's home: the test's own, never the machine's
    monkeypatch.setenv("AMIKA_BRAIN_HOME", str(tmp_path_factory.mktemp("brain-home")))


@pytest.fixture(autouse=True)
def _no_fallback_voice(monkeypatch):
    """Amika Studio's fallback voice (bridge/fallback_voice.py) is off in every test unless the test sets it up: a
    developer's own ~/AmikaStudio/voice must not change what the suite sees."""
    monkeypatch.setenv("FALLBACK_VOICE_DIR", "off")


# ---- Ollama's refusal of a keep_alive without a unit, in every test's fake Ollama ----
# Ollama 0.40.19 answers keep_alive "-1" (a string) with HTTP 400; a fake that took it let D-71 ship broken. Every
# httpx.MockTransport a test builds answers an /api/chat or /api/generate request carrying one as Ollama would.
@pytest.fixture(autouse=True)
def _ollama_refuses_a_duration_without_a_unit(monkeypatch):
    import json

    import httpx

    from mail_fakes import ollama_refuses

    def refused(request: httpx.Request):
        if request.method != "POST" or request.url.path not in ("/api/chat", "/api/generate"):
            return None
        try:
            return ollama_refuses(json.loads(request.content or b"{}"))
        except ValueError:
            return None

    original, original_async = httpx.MockTransport.handle_request, httpx.MockTransport.handle_async_request

    def handle(self, request):
        return refused(request) or original(self, request)

    async def handle_async(self, request):
        return refused(request) or await original_async(self, request)

    monkeypatch.setattr(httpx.MockTransport, "handle_request", handle)
    monkeypatch.setattr(httpx.MockTransport, "handle_async_request", handle_async)


def reply_yes(client, json, headers):
    """POST /reply as the apps do after the person's Yes: the Bridge asks with a token for exactly this reply, and the
    same reply goes again with it (bridge/reply_confirm.py)."""
    first = client.post("/reply", json=json, headers=headers)
    token = first.json().get("confirm") if first.status_code == 400 else None
    return client.post("/reply", json={**json, "confirm": token}, headers=headers) if token else first


def shown(client, headers, ident: str) -> str:
    """The whole id of the card on the list for "oc-<id>" or "oj-<...>": it ends in a digest of what the card covers."""
    ids = [a["id"] for a in client.get("/approvals", headers=headers).json()["approvals"]]
    return next(i for i in ids if i.rpartition(".")[0] == ident)

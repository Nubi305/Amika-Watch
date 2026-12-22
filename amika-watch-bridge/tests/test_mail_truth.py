"""mail-truth (docs/briefs/mail-truth.md): a default install never reads made-up mail.

The .env that setup-mac.sh / install.sh writes has no DIGEST_MODE line (or the example's "none"): the digest names no
MockInbox sender, says to connect mail, and marks both sources "not_connected", which is what makes the apps' hourly
text time-only (AmikaCore HourlyNotificationPlan). MockInbox appears only with DIGEST_MODE=mock, labelled sample.
"""
from dataclasses import replace
from pathlib import Path

from fastapi.testclient import TestClient

from conftest import API_KEY, reply_yes
from bridge.app import create_app
from bridge.config import load_settings
from bridge.logging_setup import setup_logging
from bridge.messages import NOTHING_CONNECTED, SAMPLE
from bridge.storage import Storage
from bridge.triage import MockInbox

AUTH = {"X-API-Key": API_KEY}
EXAMPLE = Path(__file__).resolve().parents[1] / ".env.example"
# What setup-mac.sh's install step leaves in .env (tests/test_setup_mac_sh.py FAKE_BRIDGE_INSTALL): no DIGEST_MODE.
SETUP_ENV = {"BRIDGE_PORT": "8000", "OPENAMIKA_MODE": "mock", "OLLAMA_MODEL": "qwen2.5:7b", "VISION_PROVIDER": "mock",
             "VISION_MODEL": "qwen2.5vl:7b", "TALK_TIMEOUT_S": "10"}


def mock_senders() -> set[str]:
    from datetime import datetime, timezone
    items = MockInbox(now=datetime.now(timezone.utc)).items()
    return {i.sender_name.split()[0] for i in items} | {i.sender_email for i in items}


def client_for(env: dict[str, str], log_dir: Path) -> TestClient:
    s = load_settings({"BRIDGE_API_KEY": API_KEY, "BRIDGE_LOG_DIR": str(log_dir), "BONJOUR": "off", "CRISIS_GUARD": "off",
                       "WATCHDOG_STALL_S": "0", "BACKUP_DIR": str(log_dir.parent / "backups"), **env})
    storage = Storage(None)
    return TestClient(create_app(s, logger=setup_logging(log_dir, [s.api_key], to_stdout=False), storage=storage))


def test_the_env_setup_writes_reads_no_made_up_mail_and_says_to_connect(log_dir):
    client = client_for(SETUP_ENV, log_dir)
    for device in ("watch", "phone"):
        d = client.get(f"/hourly-digest?device={device}", headers=AUTH).json()
        assert d["items"] == [] and d["needs_reply_count"] == 0 and d["waiting_count"] == 0
        assert d["summary"] == NOTHING_CONNECTED and "Connect Gmail or Outlook" in d["summary"]
        assert not any(name in str(d) for name in mock_senders()), d
        # Both "not_connected": the apps then say the time only at the hour (no digest line, no "tap for your digest").
        assert d["source_status"] == {"gmail": "not_connected", "outlook": "not_connected"}
    sources = client.get("/digest/sources", headers=AUTH).json()
    assert sources["mode"] == "none" and {s["status"] for s in sources["sources"]} == {"not_connected"}
    health = client.get("/health").json()
    assert health["gmail"] == health["outlook"] == "not_connected"
    reply = reply_yes(client, json={"thread_id": "mock-g-1", "source": "gmail", "text": "Yes", "confirmed": True}, headers=AUTH)
    assert reply.status_code == 404  # a made-up thread cannot be answered either


def test_the_env_example_is_no_mail_too(log_dir):
    lines = [line.strip() for line in EXAMPLE.read_text().splitlines()]
    assert "DIGEST_MODE=none" in lines and "DIGEST_MODE=mock" not in lines
    d = client_for({**SETUP_ENV, "DIGEST_MODE": "none"}, log_dir).get("/hourly-digest?device=watch", headers=AUTH).json()
    assert d["summary"] == NOTHING_CONNECTED and d["items"] == []


def test_mock_mail_is_only_ever_shown_as_sample(settings, log_dir):
    assert settings.digest_mode == "mock"  # tests/conftest.py asks for it; the default is "none"
    assert load_settings({"BRIDGE_API_KEY": API_KEY}).digest_mode == "none"
    storage = Storage(None)
    client = TestClient(create_app(replace(settings), logger=setup_logging(log_dir, [API_KEY], to_stdout=False), storage=storage))
    d = client.get("/hourly-digest?device=watch", headers=AUTH).json()
    assert d["summary"].startswith(SAMPLE + " You have 2 that need you")
    assert {s["status"] for s in client.get("/digest/sources", headers=AUTH).json()["sources"]} == {"mock"}

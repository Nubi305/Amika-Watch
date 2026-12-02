import json
import logging

import pytest

from bridge.config import ConfigError, load_settings
from bridge.logging_setup import BACKUP_COUNT, MAX_BYTES, log_event, setup_logging

GOOD = {"BRIDGE_API_KEY": "k" * 32}


def problems(env):
    with pytest.raises(ConfigError) as caught:
        load_settings(env)
    return " ".join(caught.value.problems)


def test_defaults_are_the_spec_defaults():
    s = load_settings(GOOD)
    assert (s.host, s.port, s.openamika_mode, s.triage_provider, s.timezone) == ("0.0.0.0", 8000, "mock", "ollama", "America/New_York")
    assert "k" * 32 not in repr(s)


def test_key_must_exist_be_long_and_not_the_placeholder():
    assert "missing" in problems({})
    assert "at least 32" in problems({"BRIDGE_API_KEY": "short"})
    assert "placeholder" in problems({"BRIDGE_API_KEY": "CHANGE_ME_32_PLUS_RANDOM_CHARS_xxxxxx"})


def test_only_free_local_triage_models():
    assert "only free local models" in problems({**GOOD, "TRIAGE_PROVIDER": "openrouter"})


def test_vision_provider_must_be_a_known_route():
    assert load_settings({**GOOD, "VISION_PROVIDER": "Ollama"}).vision_provider == "ollama"
    assert load_settings(GOOD).vision_provider == "mock"
    assert "not one of" in problems({**GOOD, "VISION_PROVIDER": "gpt-vision"})


def test_live_openamika_is_accepted_with_its_voice_server_and_unknown_modes_are_not():
    live = load_settings({**GOOD, "OPENAMIKA_MODE": "Live", "OPENAMIKA_TTS_URL": "http://127.0.0.1:9002/"})
    assert live.openamika_mode == "live" and live.openamika_tts_url == "http://127.0.0.1:9002"
    assert live.openamika_tts_character == "MekaHime_Amika"
    assert load_settings(GOOD).openamika_tts_url == "http://127.0.0.1:8002"
    assert "not one of: mock, live" in problems({**GOOD, "OPENAMIKA_MODE": "hermes"})


def test_mode_picks_the_openamika_client():
    from bridge.openamika import MockOpenAmika, make_openamika
    from bridge.openamika_live import LiveOpenAmika

    logger = logging.getLogger("test")
    assert isinstance(make_openamika(load_settings(GOOD), logger), MockOpenAmika)
    live = make_openamika(load_settings({**GOOD, "OPENAMIKA_MODE": "live", "TALK_TIMEOUT_S": "7"}), logger)
    assert isinstance(live, LiveOpenAmika) and live.mode == "live" and live.talk_budget_s == 7 - 0.4


def test_bad_port_and_timezone_are_all_reported_together():
    text = problems({**GOOD, "BRIDGE_PORT": "eighty", "TIMEZONE": "Mars/Olympus"})
    assert "whole number" in text and "IANA" in text
    assert "1-65535" in problems({**GOOD, "BRIDGE_PORT": "70000"})


def test_env_example_holds_no_real_key_and_fails_validation():
    from pathlib import Path

    example = (Path(__file__).resolve().parent.parent / ".env.example").read_text()
    env = dict(line.split("=", 1) for line in example.splitlines() if line and not line.startswith("#"))
    assert "placeholder" in problems(env)


def test_log_keeps_only_whitelisted_fields(tmp_path):
    logger = setup_logging(tmp_path, ["SUPERSECRET"], to_stdout=False)
    log_event(logger, "talk SUPERSECRET", event="talk", path="/talk", snippet="private words", photo_base64="AAAA", heart_rate=92)
    for h in logger.handlers:
        h.flush()
    entry = json.loads((tmp_path / "bridge.log").read_text().strip())
    assert entry["event"] == "talk" and entry["path"] == "/talk"
    assert "snippet" not in entry and "photo_base64" not in entry and "heart_rate" not in entry
    assert entry["msg"] == "talk <redacted>"


def test_log_rotates_at_10mb_keeping_three_files(tmp_path):
    logger = setup_logging(tmp_path, [], to_stdout=False)
    handler = next(h for h in logger.handlers if isinstance(h, logging.handlers.RotatingFileHandler))
    assert handler.maxBytes == MAX_BYTES == 10 * 1024 * 1024 and handler.backupCount == BACKUP_COUNT == 2


def test_port_check_reports_a_taken_port(monkeypatch, tmp_path):
    import socket

    monkeypatch.setenv("BRIDGE_API_KEY", "k" * 40)
    monkeypatch.setenv("BRIDGE_DB_PATH", str(tmp_path / "bridge.db"))
    monkeypatch.setenv("BRIDGE_LOG_DIR", str(tmp_path / "logs"))
    import main

    with socket.socket() as held:
        held.bind(("127.0.0.1", 0))
        held.listen()
        taken = held.getsockname()[1]
        assert main.port_free("127.0.0.1", taken) is False
    assert main.port_free("127.0.0.1", taken) is True


def test_the_look_route_refuses_a_cloud_or_remote_vision_model():
    """Photos never leave the PC: the same rule as mail triage (D-01), checked at startup."""
    cloud = problems({**GOOD, "VISION_PROVIDER": "ollama", "VISION_MODEL": "gemma3:27b-cloud"})
    assert "VISION_MODEL='gemma3:27b-cloud' is an Ollama cloud model" in cloud and "your photos" in cloud
    remote = problems({**GOOD, "VISION_PROVIDER": "ollama", "OLLAMA_BASE_URL": "https://ollama.example.com"})
    assert "ollama.example.com" in remote and "your photos" in remote
    ok = load_settings({**GOOD, "VISION_PROVIDER": "ollama", "VISION_MODEL": "qwen2.5vl:7b",
                        "OLLAMA_BASE_URL": "http://192.168.1.20:11434"})
    assert ok.vision_provider == "ollama"
    assert load_settings({**GOOD, "VISION_PROVIDER": "mock", "VISION_MODEL": "x-cloud"}).vision_provider == "mock"


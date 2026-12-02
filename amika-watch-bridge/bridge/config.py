"""Loads .env, validates it, exposes Settings (spec 25.1, 25.2, 25.5 startup checks)."""
from __future__ import annotations

import os
import platform
from dataclasses import dataclass, field
from pathlib import Path
from typing import Mapping
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

MIN_KEY_LENGTH = 32
PLACEHOLDER_MARKERS = ("CHANGE_ME", "PASTE", "YOUR_KEY")
# Project rule: "No paid models, only free models." Ollama runs locally at no cost (docs/DECISIONS.md D-01).
FREE_TRIAGE_PROVIDERS = ("ollama",)
# M1 serves mock data only; "live" arrives with the real OpenAmika client in M4.
OPENAMIKA_MODES = ("mock",)
# The user asked to try both real vision routes (docs/DECISIONS.md D-06); both are free and local.
VISION_PROVIDERS = ("mock", "ollama", "openamika")


class ConfigError(Exception):
    """Every problem found in the configuration, so the user can fix them in one pass."""

    def __init__(self, problems: list[str]):
        self.problems = problems
        super().__init__("Bridge configuration is invalid:\n- " + "\n- ".join(problems))


def default_log_dir() -> Path:
    """Spec 17.3: %APPDATA%/AmikaBridge/logs on Windows, ~/Library/Logs/AmikaBridge on Mac, ./logs otherwise."""
    system = platform.system()
    if system == "Windows" and os.environ.get("APPDATA"):
        return Path(os.environ["APPDATA"]) / "AmikaBridge" / "logs"
    if system == "Darwin":
        return Path.home() / "Library" / "Logs" / "AmikaBridge"
    return Path(__file__).resolve().parent.parent / "logs"


@dataclass(frozen=True)
class Settings:
    api_key: str
    host: str = "0.0.0.0"
    port: int = 8000
    user_id: str = "main"
    openamika_mode: str = "mock"
    openamika_base_url: str = "http://127.0.0.1:53000"
    openamika_brain_url: str = "http://127.0.0.1:5202"
    openamika_vision_url: str = "http://127.0.0.1:8014"
    triage_provider: str = "ollama"
    ollama_base_url: str = "http://127.0.0.1:11434"
    ollama_model: str = "qwen2.5:7b"
    vision_provider: str = "mock"
    vision_model: str = "qwen2.5vl:7b"
    timezone: str = "America/New_York"
    log_dir: Path = field(default_factory=default_log_dir)
    db_path: Path | None = None  # None: in memory (tests). load_settings defaults it to bridge.db next to the code.
    talk_timeout_s: float = 10.0
    max_photo_bytes: int = 1_000_000
    # Pairing by QR (docs/V15_DESIGN.md section 4). Empty name: the PC's host name.
    bridge_name: str = ""
    pairing_ttl_s: int = 300
    tailscale_url: str | None = None
    bonjour: bool = True  # advertise _amika._tcp on the LAN (spec 17.5)

    def __repr__(self) -> str:  # never print the key, even in a traceback
        return f"Settings(host={self.host!r}, port={self.port}, openamika_mode={self.openamika_mode!r}, api_key=<hidden>)"


def _int(env: Mapping[str, str], name: str, default: int, problems: list[str]) -> int:
    raw = (env.get(name) or "").strip()
    if not raw:
        return default
    try:
        return int(raw)
    except ValueError:
        problems.append(f"{name} must be a whole number, got {raw!r}.")
        return default


def load_settings(env: Mapping[str, str] | None = None) -> Settings:
    """Settings from `env` (default: the process environment after reading .env). Raises ConfigError."""
    if env is None:
        from dotenv import load_dotenv

        load_dotenv(Path(__file__).resolve().parent.parent / ".env")
        env = os.environ
    problems: list[str] = []

    key = (env.get("BRIDGE_API_KEY") or "").strip()
    if not key:
        problems.append("BRIDGE_API_KEY is missing. Generate one: python -c \"import secrets; print(secrets.token_urlsafe(32))\"")
    elif any(marker in key.upper() for marker in PLACEHOLDER_MARKERS):
        problems.append("BRIDGE_API_KEY is still the placeholder from .env.example. Replace it with a random key.")
    elif len(key) < MIN_KEY_LENGTH:
        problems.append(f"BRIDGE_API_KEY must be at least {MIN_KEY_LENGTH} characters (spec 7).")

    port = _int(env, "BRIDGE_PORT", 8000, problems)
    if not 1 <= port <= 65535:
        problems.append(f"BRIDGE_PORT must be 1-65535, got {port}.")

    mode = (env.get("OPENAMIKA_MODE") or "mock").strip().lower()
    if mode not in OPENAMIKA_MODES:
        problems.append(f"OPENAMIKA_MODE={mode!r} is not available yet; this Bridge version supports: {', '.join(OPENAMIKA_MODES)}.")

    provider = (env.get("TRIAGE_PROVIDER") or "ollama").strip().lower()
    if provider not in FREE_TRIAGE_PROVIDERS:
        problems.append(f"TRIAGE_PROVIDER={provider!r} is not allowed: only free local models ({', '.join(FREE_TRIAGE_PROVIDERS)}).")

    vision = (env.get("VISION_PROVIDER") or "mock").strip().lower()
    if vision not in VISION_PROVIDERS:
        problems.append(f"VISION_PROVIDER={vision!r} is not one of: {', '.join(VISION_PROVIDERS)}.")

    tz = (env.get("TIMEZONE") or "America/New_York").strip()
    try:
        ZoneInfo(tz)
    except (ZoneInfoNotFoundError, ValueError):
        problems.append(f"TIMEZONE={tz!r} is not a known IANA time zone (e.g. America/New_York).")

    timeout = _int(env, "TALK_TIMEOUT_S", 10, problems)
    log_dir = Path(env["BRIDGE_LOG_DIR"]) if env.get("BRIDGE_LOG_DIR") else default_log_dir()

    pairing_ttl = _int(env, "PAIRING_TTL_S", 300, problems)
    if not 30 <= pairing_ttl <= 900:
        problems.append(f"PAIRING_TTL_S must be 30-900 seconds, got {pairing_ttl}.")
    tailscale = (env.get("TAILSCALE_URL") or "").strip().rstrip("/")
    if tailscale and not tailscale.startswith("https://"):
        # The iPhone sends plain HTTP only to LAN addresses (spec 16.13); use `tailscale serve` or `tailscale cert`.
        problems.append(f"TAILSCALE_URL must start with https:// (e.g. https://my-pc.tail1234.ts.net), got {tailscale!r}.")

    bonjour = (env.get("BONJOUR") or "on").strip().lower()
    if bonjour not in ("on", "off"):
        problems.append(f"BONJOUR must be on or off, got {bonjour!r}.")

    if problems:
        raise ConfigError(problems)
    return Settings(
        api_key=key,
        host=(env.get("BRIDGE_HOST") or "0.0.0.0").strip(),
        port=port,
        user_id=(env.get("BRIDGE_USER_ID") or "main").strip(),
        openamika_mode=mode,
        openamika_base_url=(env.get("OPENAMIKA_BASE_URL") or "http://127.0.0.1:53000").rstrip("/"),
        openamika_brain_url=(env.get("OPENAMIKA_BRAIN_URL") or "http://127.0.0.1:5202").rstrip("/"),
        openamika_vision_url=(env.get("OPENAMIKA_VISION_URL") or "http://127.0.0.1:8014").rstrip("/"),
        triage_provider=provider,
        ollama_base_url=(env.get("OLLAMA_BASE_URL") or "http://127.0.0.1:11434").rstrip("/"),
        ollama_model=(env.get("OLLAMA_MODEL") or "qwen2.5:7b").strip(),
        vision_provider=vision,
        vision_model=(env.get("VISION_MODEL") or "qwen2.5vl:7b").strip(),
        timezone=tz,
        log_dir=log_dir,
        db_path=Path(env["BRIDGE_DB_PATH"]) if env.get("BRIDGE_DB_PATH") else Path(__file__).resolve().parent.parent / "bridge.db",
        talk_timeout_s=float(timeout),
        bridge_name=(env.get("BRIDGE_NAME") or "").strip()[:64],
        pairing_ttl_s=pairing_ttl,
        tailscale_url=tailscale or None,
        bonjour=bonjour != "off",
    )

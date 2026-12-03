"""Loads .env, validates it, exposes Settings (spec 25.1, 25.2, 25.5 startup checks)."""
from __future__ import annotations

import ipaddress
import json
import os
import platform
import re
import shlex
from dataclasses import dataclass, field
from pathlib import Path
from typing import Mapping
from urllib.parse import urlsplit
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from .ollama_options import MAC_TIERS

MIN_KEY_LENGTH = 32
PLACEHOLDER_MARKERS = ("CHANGE_ME", "PASTE", "YOUR_KEY")
# Project rule: "No paid models, only free models." Ollama runs locally at no cost (docs/DECISIONS.md D-01).
FREE_TRIAGE_PROVIDERS = ("ollama",)
# mock = canned replies (M1, M2); live = the real OpenAmika on this PC (M4, bridge/openamika_live.py).
OPENAMIKA_MODES = ("mock", "live")
# The user asked to try both real vision routes (docs/DECISIONS.md D-06); both are free and local.
VISION_PROVIDERS = ("mock", "ollama", "openamika")
# M5 message triage. none (default) = no mail connected: the digest says to connect mail and the hourly is time-only;
# live = Gmail/Outlook through tokens the Bridge holds, encrypted (setup-mac.sh sets it once an account is connected);
# mock = MockInbox's made-up threads, for development and tests only (mail-truth: never by default).
DIGEST_MODES = ("none", "mock", "live")
# Crisis care (D-31, docs/CRISIS.md): the guard model that screens each turn. Local only (free), like triage.
CRISIS_GUARDS = ("off", "mock", "ollama", "llamacpp")
TOKEN_KEY_HELP = ("BRIDGE_TOKEN_KEY encrypts the Gmail/Outlook tokens on this Mac. Generate one: "
                  "python -c \"from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())\"")


def token_key_problem(key: str) -> str | None:
    """None if `key` is a usable Fernet key (32 url-safe base64 bytes), else what is wrong with it."""
    if not key:
        return "BRIDGE_TOKEN_KEY is missing. " + TOKEN_KEY_HELP
    try:
        from cryptography.fernet import Fernet

        Fernet(key.encode())
    except (ValueError, TypeError):
        return "BRIDGE_TOKEN_KEY is not a valid key (it must be 44 characters, url-safe base64). " + TOKEN_KEY_HELP
    return None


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


# --- M6/M7 operations ---
ENV_PATH = Path(__file__).resolve().parent.parent / ".env"
FLAG_VALUES = {"on": True, "true": True, "1": True, "yes": True, "off": False, "false": False, "0": False, "no": False}


def default_art_pack_dir() -> Path:
    """Where art/alive tools write (art/MANIFEST.md): art/out/alive in this checkout, git-ignored (D-009)."""
    return Path(__file__).resolve().parent.parent.parent / "art" / "out" / "alive"


def default_backup_dir() -> Path:
    """Where backup.sh / backup.bat write by default (spec 21.2), and where the Bridge looks for their age."""
    return Path.home() / "AmikaBackups"


def api_key_problem(name: str, key: str) -> str | None:
    """None if `key` is usable as an X-API-Key (spec 7, 20.1 threat 1), else what is wrong with it."""
    if any(marker in key.upper() for marker in PLACEHOLDER_MARKERS):
        return f"{name} is still the placeholder from .env.example. Replace it with a random key."
    if len(key) < MIN_KEY_LENGTH:
        return f"{name} must be at least {MIN_KEY_LENGTH} characters (spec 7)."
    return None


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
    openamika_tts_url: str = "http://127.0.0.1:8002"  # her voice server (OpenAmika settings.json `tts_url`)
    openamika_tts_character: str = "MekaHime_Amika"  # used when OpenAmika's voice adapter is off (`tts_character`)
    triage_provider: str = "ollama"
    ollama_base_url: str = "http://127.0.0.1:11434"
    ollama_model: str = "qwen2.5:7b"
    ollama_num_thread: int | None = None  # OLLAMA_NUM_THREAD: B-lite only; unset = physical cores, as her brain
    mac_tier: str = ""  # MAC_TIER: a, b-hybrid or b-lite (setup-mac.sh); "" on a PC. b-lite: D-72, bridge/ollama_options.py
    vision_provider: str = "mock"
    vision_model: str = "qwen2.5vl:7b"
    timezone: str = "America/New_York"
    log_dir: Path = field(default_factory=default_log_dir)
    db_path: Path | None = None  # None: in memory (tests). load_settings defaults it to bridge.db next to the code.
    talk_timeout_s: float = 10.0
    # VISION_TIMEOUT_S: seconds a Look may take on the Bridge, to her first sentence (or the describer's words). The
    # Watch waits longer than this (AmikaCore LookTiming). setup-mac.sh sets it higher on an Intel Mac (docs/LOOK.md).
    vision_timeout_s: float = 10.0
    # LOOK_EYES: who looks at a Look's photo (docs/LOOK.md). "her": her brain sees it when her model can (gemma3:4b
    # and others); "describer": VISION_MODEL looks and her brain is told what it saw, as words. A setting only: on the
    # Intel runner no small free model that read the sign was sooner than gemma3:4b (docs/PERF.md).
    look_eyes: str = "her"
    max_photo_bytes: int = 1_000_000
    # M5 message triage (bridge/messages.py). Secrets below are never printed (see __repr__).
    digest_mode: str = "none"
    bridge_token_key: str = ""
    gmail_client_id: str = ""
    gmail_client_secret: str = ""
    outlook_client_id: str = ""
    outlook_tenant: str = "common"
    # M6/M7 operations (bridge/ops.py, bridge/discovery.py, bridge/data_lifecycle.py).
    api_key_next: str = ""  # accepted alongside api_key while the iPhone switches keys (spec 20.1 threat 5)
    bonjour: bool = True  # advertise _amika._tcp on the LAN (spec 17.5)
    lan_only: bool = True  # refuse clients from public IP addresses (spec 20.1 threat 1)
    backup_dir: Path = field(default_factory=default_backup_dir)
    # Lite Amika's on-device voice and VAD models, fetched pinned from Hugging Face and served to the iPhone
    # (bridge/model_files.py). None: not served.
    model_dir: Path | None = None
    # Pairing by QR (docs/V15_DESIGN.md section 4). Empty name: the PC's host name.
    bridge_name: str = ""
    pairing_ttl_s: int = 300
    tailscale_url: str | None = None
    # Crisis care (bridge/crisis.py). "off" here so tests and bare Settings never reach for a model; load_settings
    # defaults to "ollama" (the user said yes to the card, D-31). A guard that is not installed fails open.
    crisis_guard: str = "off"
    crisis_guard_url: str = "http://127.0.0.1:11434"
    crisis_guard_model: str = "amika-guard"
    crisis_wait_ms: int = 1500
    # bridge-ops (spec 17.3, 17.4, 24.3). Empty restart command: the Bridge never restarts OpenAmika itself.
    openamika_restart_cmd: tuple[str, ...] = ()
    gpu_max_temp_c: int = 83
    gpu_max_vram_pct: int = 95
    openamika_dir: Path | None = None  # OpenAmika's folder on this PC: its git commit is compared with the pin
    # Amika's art from the PC (bridge/art_pack.py): the folder the art tools write. None: no pack (tests).
    art_pack_dir: Path | None = None
    # Watchdog (bridge/watchdog.py): exit when the event loop has not run for this many seconds, so start-bridge.bat,
    # launchd, systemd or the WinSW service starts a fresh Bridge. 0 = off (the default here, for tests);
    # load_settings defaults it to 60.
    watchdog_stall_s: int = 0
    # v1.5 alerts (bridge/alerts.py, docs/BARK.md, D-005): channels in order; Bark server, device key, encryption.
    alert_channels: tuple = ("app",)
    bark_server: str = ""
    bark_device_key: str = ""
    bark_encryption_key: str = ""
    bark_encryption_mode: str = "cbc"
    # Her knowledge of your day (docs/CONTEXT.md). Open-Meteo needs no account (D-37); Home Assistant is optional and
    # its token never reaches the Bridge: OpenAmika's own MCP client holds it (D-38).
    weather_unit: str = "celsius"
    open_meteo_url: str = "https://api.open-meteo.com"
    home_assistant_url: str = ""

    def __repr__(self) -> str:  # never print the key, even in a traceback
        return f"Settings(host={self.host!r}, port={self.port}, openamika_mode={self.openamika_mode!r}, api_key=<hidden>)"


def _is_loopback(url: str) -> bool:
    host = (urlsplit(url).hostname or "").lower()
    if host == "localhost":
        return True
    try:
        return ipaddress.ip_address(host).is_loopback
    except ValueError:
        return False


def _on(env: Mapping[str, str], name: str) -> bool:
    return (env.get(name) or "").strip().lower() in ("1", "true", "yes", "on")


def _int(env: Mapping[str, str], name: str, default: int, problems: list[str]) -> int:
    raw = (env.get(name) or "").strip()
    if not raw:
        return default
    try:
        return int(raw)
    except ValueError:
        problems.append(f"{name} must be a whole number, got {raw!r}.")
        return default


def _flag(env: Mapping[str, str], name: str, default: bool, problems: list[str]) -> bool:
    raw = (env.get(name) or "").strip().lower()
    if not raw:
        return default
    if raw not in FLAG_VALUES:
        problems.append(f"{name} must be on or off, got {raw!r}.")
        return default
    return FLAG_VALUES[raw]


def parse_command(raw: str) -> list[str]:
    """OPENAMIKA_RESTART_CMD -> an argv list, never run through a shell. Either a JSON list
    (["cmd", "/c", "C:\\OpenAmika\\Start_OpenAmika.bat"]) or words split like a command line; on Windows backslashes
    are kept as they are and "double quotes" group words with spaces."""
    raw = raw.strip()
    if not raw:
        return []
    if raw.startswith("["):
        value = json.loads(raw)
        if not isinstance(value, list) or not all(isinstance(v, str) and v for v in value):
            raise ValueError("not a list of words")
        return list(value)
    if os.name == "nt" or "\\" in raw:
        words = shlex.split(raw, posix=False)
        return [w[1:-1] if len(w) >= 2 and w[0] == w[-1] == '"' else w for w in words]
    return shlex.split(raw)


def load_settings(env: Mapping[str, str] | None = None) -> Settings:
    """Settings from `env` (default: the process environment after reading .env). Raises ConfigError."""
    if env is None:
        from dotenv import load_dotenv

        load_dotenv(ENV_PATH)
        env = os.environ
    problems: list[str] = []

    key = (env.get("BRIDGE_API_KEY") or "").strip()
    if not key:
        problems.append("BRIDGE_API_KEY is missing. Generate one: python -c \"import secrets; print(secrets.token_urlsafe(32))\"")
    elif api_key_problem("BRIDGE_API_KEY", key):
        problems.append(str(api_key_problem("BRIDGE_API_KEY", key)))
    # Key rotation (spec 20.1 threat 5): the next key works alongside the current one until it replaces it.
    key_next = (env.get("BRIDGE_API_KEY_NEXT") or "").strip()
    if key_next and api_key_problem("BRIDGE_API_KEY_NEXT", key_next):
        problems.append(str(api_key_problem("BRIDGE_API_KEY_NEXT", key_next)))
    elif key_next and key_next == key:
        problems.append("BRIDGE_API_KEY_NEXT is the same as BRIDGE_API_KEY: put the new key there, or leave it empty.")

    port = _int(env, "BRIDGE_PORT", 8000, problems)
    if not 1 <= port <= 65535:
        problems.append(f"BRIDGE_PORT must be 1-65535, got {port}.")

    mode = (env.get("OPENAMIKA_MODE") or "mock").strip().lower()
    if mode not in OPENAMIKA_MODES:
        problems.append(f"OPENAMIKA_MODE={mode!r} is not one of: {', '.join(OPENAMIKA_MODES)}.")

    provider = (env.get("TRIAGE_PROVIDER") or "ollama").strip().lower()
    if provider not in FREE_TRIAGE_PROVIDERS:
        problems.append(f"TRIAGE_PROVIDER={provider!r} is not allowed: only free local models ({', '.join(FREE_TRIAGE_PROVIDERS)}).")

    vision = (env.get("VISION_PROVIDER") or "mock").strip().lower()
    if vision not in VISION_PROVIDERS:
        problems.append(f"VISION_PROVIDER={vision!r} is not one of: {', '.join(VISION_PROVIDERS)}.")
    elif vision == "ollama":  # the Look route must stay on this PC, like mail triage (R-001, D-01)
        from .triage_llm import local_model_problem
        problem = local_model_problem((env.get("OLLAMA_BASE_URL") or "http://127.0.0.1:11434").strip(),
                                      (env.get("VISION_MODEL") or "qwen2.5vl:7b").strip(),
                                      var="VISION_MODEL", what="your photos", example="qwen2.5vl:7b")
        if problem:
            problems.append(problem)

    tz = (env.get("TIMEZONE") or "America/New_York").strip()
    try:
        ZoneInfo(tz)
    except (ZoneInfoNotFoundError, ValueError):
        problems.append(f"TIMEZONE={tz!r} is not a known IANA time zone (e.g. America/New_York).")

    timeout = _int(env, "TALK_TIMEOUT_S", 10, problems)
    vision_timeout = _int(env, "VISION_TIMEOUT_S", 10, problems)
    if not 1 <= vision_timeout <= 300:
        problems.append(f"VISION_TIMEOUT_S must be 1 to 300 seconds, got {vision_timeout}.")
    look_eyes = (env.get("LOOK_EYES") or "her").strip().lower()
    if look_eyes not in ("her", "describer"):
        problems.append(f"LOOK_EYES={look_eyes!r} is not one of: her, describer.")
    watchdog_stall = _int(env, "WATCHDOG_STALL_S", 60, problems)
    if watchdog_stall != 0 and not 10 <= watchdog_stall <= 3600:
        problems.append("WATCHDOG_STALL_S must be 0 (off) or 10 to 3600 seconds.")

    digest_mode = (env.get("DIGEST_MODE") or "none").strip().lower()
    token_key = (env.get("BRIDGE_TOKEN_KEY") or "").strip()
    if digest_mode not in DIGEST_MODES:
        problems.append(f"DIGEST_MODE={digest_mode!r} is not one of: {', '.join(DIGEST_MODES)}.")
    elif digest_mode == "live" and token_key_problem(token_key):
        problems.append("DIGEST_MODE=live needs a token key. " + str(token_key_problem(token_key)))
    elif token_key and token_key_problem(token_key):
        problems.append(str(token_key_problem(token_key)))
    gmail_id, gmail_secret = (env.get("GMAIL_CLIENT_ID") or "").strip(), (env.get("GMAIL_CLIENT_SECRET") or "").strip()
    if bool(gmail_id) != bool(gmail_secret):
        problems.append("GMAIL_CLIENT_ID and GMAIL_CLIENT_SECRET go together: set both (from the Google Cloud Desktop OAuth client) or neither.")
    bonjour = _flag(env, "BONJOUR", True, problems)
    lan_only = _flag(env, "BRIDGE_LAN_ONLY", True, problems)
    log_dir = Path(env["BRIDGE_LOG_DIR"]) if env.get("BRIDGE_LOG_DIR") else default_log_dir()

    pairing_ttl = _int(env, "PAIRING_TTL_S", 300, problems)
    if not 30 <= pairing_ttl <= 900:
        problems.append(f"PAIRING_TTL_S must be 30-900 seconds, got {pairing_ttl}.")
    tailscale = (env.get("TAILSCALE_URL") or "").strip().rstrip("/")
    if tailscale and not tailscale.startswith("https://"):
        # The iPhone sends plain HTTP only to LAN addresses (spec 16.13); use `tailscale serve` or `tailscale cert`.
        problems.append(f"TAILSCALE_URL must start with https:// (e.g. https://my-pc.tail1234.ts.net), got {tailscale!r}.")

    crisis_guard = (env.get("CRISIS_GUARD") or "ollama").strip().lower()
    if crisis_guard not in CRISIS_GUARDS:
        problems.append(f"CRISIS_GUARD={crisis_guard!r} is not one of: {', '.join(CRISIS_GUARDS)} (local models only).")
    crisis_wait = _int(env, "CRISIS_WAIT_MS", 1500, problems)
    if not 0 <= crisis_wait <= 10_000:
        problems.append(f"CRISIS_WAIT_MS must be 0-10000, got {crisis_wait}.")
    # The guard reads the user's most private words, so it runs on this computer: the address must be loopback unless
    # CRISIS_GUARD_ALLOW_REMOTE=1 says otherwise (your own machine on the home network). OLLAMA_BASE_URL is the
    # default only when it is loopback itself.
    ollama_url = (env.get("OLLAMA_BASE_URL") or "").strip()
    default_guard_url = "http://127.0.0.1:8090" if crisis_guard == "llamacpp" else (
        ollama_url if ollama_url and _is_loopback(ollama_url) else "http://127.0.0.1:11434")
    guard_url = (env.get("CRISIS_GUARD_URL") or default_guard_url).strip().rstrip("/")
    if crisis_guard in ("ollama", "llamacpp"):
        parts = urlsplit(guard_url)
        if parts.scheme not in ("http", "https") or not parts.hostname:
            problems.append(f"CRISIS_GUARD_URL={guard_url!r} is not an http:// or https:// address.")
        elif not _is_loopback(guard_url) and not _on(env, "CRISIS_GUARD_ALLOW_REMOTE"):
            problems.append(f"CRISIS_GUARD_URL points at {parts.hostname}, not this computer, so what you say would leave it. "
                            "Use http://127.0.0.1:11434, or set CRISIS_GUARD_ALLOW_REMOTE=1 if that is your own machine.")
    try:
        restart_cmd = parse_command(env.get("OPENAMIKA_RESTART_CMD") or "")
    except ValueError:
        restart_cmd = []
        problems.append("OPENAMIKA_RESTART_CMD must be a command line (e.g. cmd /c C:\\OpenAmika\\Start_OpenAmika.bat) "
                        "or a JSON list of words.")
    gpu_temp = _int(env, "GPU_MAX_TEMP_C", 83, problems)
    if not 40 <= gpu_temp <= 110:
        problems.append(f"GPU_MAX_TEMP_C must be 40-110, got {gpu_temp}.")
    gpu_vram = _int(env, "GPU_MAX_VRAM_PCT", 95, problems)
    if not 10 <= gpu_vram <= 100:
        problems.append(f"GPU_MAX_VRAM_PCT must be 10-100, got {gpu_vram}.")
    user_id = (env.get("BRIDGE_USER_ID") or "main").strip()
    if not re.fullmatch(r"[A-Za-z0-9._-]{1,64}", user_id):
        problems.append(f"BRIDGE_USER_ID must be 1-64 letters, digits, dot, dash or underscore, got {user_id!r}.")
    openamika_dir = (env.get("OPENAMIKA_DIR") or "").strip()
    alert_channels, bark = _alert_settings(env, problems)
    weather_unit = (env.get("WEATHER_UNIT") or "celsius").strip().lower()
    if weather_unit not in ("celsius", "fahrenheit"):
        problems.append(f"WEATHER_UNIT must be celsius or fahrenheit, got {weather_unit!r}.")
    open_meteo = (env.get("OPEN_METEO_URL") or "https://api.open-meteo.com").strip().rstrip("/")
    if not open_meteo.startswith(("https://", "http://")):
        problems.append(f"OPEN_METEO_URL must start with https:// or http://, got {open_meteo!r}.")
    home_url = (env.get("HOME_ASSISTANT_URL") or "").strip().rstrip("/")
    if home_url and not home_url.startswith(("https://", "http://")):
        problems.append(f"HOME_ASSISTANT_URL must look like http://homeassistant.local:8123, got {home_url!r}.")

    mac_tier = (env.get("MAC_TIER") or "").strip().lower()
    num_thread = _int(env, "OLLAMA_NUM_THREAD", 0, problems)
    if num_thread < 0:
        problems.append(f"OLLAMA_NUM_THREAD must be a positive number (or empty), got {num_thread}.")
    if mac_tier not in MAC_TIERS:
        problems.append(f"MAC_TIER must be a, b-hybrid or b-lite (or empty), got {mac_tier!r}.")

    if problems:
        raise ConfigError(problems)
    return Settings(
        api_key=key,
        host=(env.get("BRIDGE_HOST") or "0.0.0.0").strip(),
        port=port,
        user_id=user_id,
        openamika_mode=mode,
        openamika_base_url=(env.get("OPENAMIKA_BASE_URL") or "http://127.0.0.1:53000").rstrip("/"),
        openamika_brain_url=(env.get("OPENAMIKA_BRAIN_URL") or "http://127.0.0.1:5202").rstrip("/"),
        openamika_vision_url=(env.get("OPENAMIKA_VISION_URL") or "http://127.0.0.1:8014").rstrip("/"),
        openamika_tts_url=(env.get("OPENAMIKA_TTS_URL") or "http://127.0.0.1:8002").rstrip("/"),
        openamika_tts_character=(env.get("OPENAMIKA_TTS_CHARACTER") or "MekaHime_Amika").strip(),
        triage_provider=provider,
        ollama_base_url=(env.get("OLLAMA_BASE_URL") or "http://127.0.0.1:11434").rstrip("/"),
        ollama_model=(env.get("OLLAMA_MODEL") or "qwen2.5:7b").strip(),
        mac_tier=mac_tier,
        ollama_num_thread=num_thread or None,
        vision_provider=vision,
        vision_model=(env.get("VISION_MODEL") or "qwen2.5vl:7b").strip(),
        timezone=tz,
        log_dir=log_dir,
        db_path=Path(env["BRIDGE_DB_PATH"]) if env.get("BRIDGE_DB_PATH") else Path(__file__).resolve().parent.parent / "bridge.db",
        talk_timeout_s=float(timeout),
        vision_timeout_s=float(vision_timeout),
        look_eyes=look_eyes,
        digest_mode=digest_mode,
        bridge_token_key=token_key,
        gmail_client_id=gmail_id,
        gmail_client_secret=gmail_secret,
        outlook_client_id=(env.get("OUTLOOK_CLIENT_ID") or "").strip(),
        outlook_tenant=(env.get("OUTLOOK_TENANT") or "common").strip(),
        api_key_next=key_next,
        bonjour=bonjour,
        lan_only=lan_only,
        backup_dir=Path(env["BACKUP_DIR"].strip()).expanduser() if (env.get("BACKUP_DIR") or "").strip() else default_backup_dir(),
        bridge_name=(env.get("BRIDGE_NAME") or "").strip()[:64],
        pairing_ttl_s=pairing_ttl,
        tailscale_url=tailscale or None,
        crisis_guard=crisis_guard,
        crisis_guard_url=guard_url,
        crisis_guard_model=(env.get("CRISIS_GUARD_MODEL") or "amika-guard").strip(),
        crisis_wait_ms=crisis_wait,
        openamika_restart_cmd=tuple(restart_cmd),
        gpu_max_temp_c=gpu_temp,
        gpu_max_vram_pct=gpu_vram,
        openamika_dir=Path(openamika_dir).expanduser() if openamika_dir else None,
        art_pack_dir=Path((env.get("ART_PACK_DIR") or "").strip()).expanduser() if (env.get("ART_PACK_DIR") or "").strip()
        else default_art_pack_dir(),
        watchdog_stall_s=watchdog_stall,
        model_dir=Path(env["MODEL_DIR"].strip()).expanduser() if (env.get("MODEL_DIR") or "").strip()
        else Path(__file__).resolve().parent.parent / "models",
        alert_channels=alert_channels,
        **bark,
        weather_unit=weather_unit,
        open_meteo_url=open_meteo,
        home_assistant_url=home_url,
    )


ALERT_CHANNEL_NAMES = ("app", "bark", "apns")
BARK_MODES = ("cbc", "gcm")


def _alert_settings(env: Mapping[str, str], problems: list[str]) -> tuple[tuple, dict]:
    """ALERT_CHANNELS (default "app") and BARK_* (docs/BARK.md). `apns` is refused: it needs a paid Apple Developer
    account (D-005). BARK_SERVER=public means https://api.day.app."""
    raw = (env.get("ALERT_CHANNELS") or "app").strip().lower()
    channels = tuple(dict.fromkeys(c.strip() for c in raw.split(",") if c.strip())) or ("app",)
    for name in channels:
        if name not in ALERT_CHANNEL_NAMES:
            problems.append(f"ALERT_CHANNELS: {name!r} is not one of: app, bark.")
    if "apns" in channels:
        problems.append("ALERT_CHANNELS=apns: APNs, PushKit and CallKit need a paid Apple Developer account (D-005). "
                        "On a free Apple ID use ALERT_CHANNELS=app,bark.")
    server = (env.get("BARK_SERVER") or "").strip().rstrip("/")
    if server.lower() == "public":
        server = "https://api.day.app"
    device_key = (env.get("BARK_DEVICE_KEY") or "").strip()
    enc_key = (env.get("BARK_ENCRYPTION_KEY") or "").strip()
    mode = (env.get("BARK_ENCRYPTION_MODE") or "cbc").strip().lower()
    if "bark" in channels:
        if not _valid_bark_url(server):
            problems.append("ALERT_CHANNELS has bark: set BARK_SERVER to your bark-server URL (e.g. http://127.0.0.1:8080) or 'public'.")
        if not device_key or any(m in device_key.upper() for m in PLACEHOLDER_MARKERS):
            problems.append("ALERT_CHANNELS has bark: set BARK_DEVICE_KEY (the key the Bark app shows on its first screen).")
    if mode not in BARK_MODES:
        problems.append(f"BARK_ENCRYPTION_MODE={mode!r} is not one of: cbc, gcm (set the same in the Bark app).")
    if enc_key and (len(enc_key) not in (16, 24, 32) or not enc_key.isascii()):
        problems.append("BARK_ENCRYPTION_KEY must be 16, 24 or 32 plain characters (AES-128/192/256), the same as in the Bark app.")
    return channels, {"bark_server": server, "bark_device_key": device_key, "bark_encryption_key": enc_key,
                      "bark_encryption_mode": mode}


def _valid_bark_url(server: str) -> bool:
    """A URL httpx can post to: a host with no spaces, a numeric port (review of v15-alerts: `http://pc:80a` passed)."""
    import httpx  # the Bridge depends on it already (bridge/alerts.py)

    try:
        url = httpx.URL(server)
        port = url.port
    except Exception:
        return False
    host = url.host or ""
    # httpx lower-cases the scheme, so HTTPS:// passes (review r2 N5); a port outside 1-65535 does not.
    return (url.scheme in ("http", "https") and bool(host) and "%" not in host and " " not in server
            and (port is None or 1 <= port <= 65535))

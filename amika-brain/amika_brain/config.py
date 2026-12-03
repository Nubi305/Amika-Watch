"""Settings: defaults, then `config.json` in her data folder, then AMIKA_BRAIN_* environment variables, then the
command line. The mac-setup installer writes config.json (or the launchd plist's EnvironmentVariables).

| key (config.json)  | environment               | default                    |
|--------------------|---------------------------|----------------------------|
| model              | AMIKA_BRAIN_MODEL         | picked from the Mac's memory (hardware.py) |
| num_ctx            | AMIKA_BRAIN_NUM_CTX       | the tier's (4096 or 8192)  |
| keep_alive         | AMIKA_BRAIN_KEEP_ALIVE    | the tier's: 30m; -1 on Intel (D-71) |
| num_thread         | AMIKA_BRAIN_NUM_THREAD    | on Intel the physical core count (hw.physicalcpu), never the logical; else Ollama's own |
| ollama_url         | AMIKA_BRAIN_OLLAMA_URL    | http://127.0.0.1:11434 (this Mac only) |
| voice              | AMIKA_BRAIN_VOICE         | auto: openamika when :8002 answers at start, else kokoro; or none |
| voice_url          | AMIKA_BRAIN_VOICE_URL     | http://127.0.0.1:8002      |
| voice_character    | AMIKA_BRAIN_VOICE_CHARACTER | MekaHime_Amika (openamika) |
| openamika_dir      | AMIKA_BRAIN_OPENAMIKA_DIR | (none) the user's OpenAmika clone: its config/voice_map.json is used |
| ear                | AMIKA_BRAIN_EAR           | small.en; base.en on an Intel Mac (or none) |
| user_name          | AMIKA_BRAIN_USER_NAME     | (none: "the person ...")   |
| city               | AMIKA_BRAIN_CITY          | (none: "his city")         |
| learn              | AMIKA_BRAIN_LEARN         | true on Apple Silicon: the mind adds facts in idle moments; false on an Intel Mac (rules only) |
| embed              | AMIKA_BRAIN_EMBED         | (none: recall by words only) a small local Ollama embedding model for recall by meaning, like all-minilm |
| own_voice_live     | AMIKA_BRAIN_OWN_VOICE_LIVE | with voice auto, live replies may use her own voice through Genie: true on Apple Silicon, false on an Intel Mac (Kokoro first; D-69) |
| (not in the file)  | AMIKA_BRAIN_HOME          | ~/Library/Application Support/AmikaBrain |
"""
from __future__ import annotations

import json
import os
import sys
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Mapping, Optional

from .hardware import INTEL, Tier, chip, memory_gb, physical_cores, tier_for
from .ollama import loopback_url

APP_FOLDER = "AmikaBrain"
PORTS = {"brain": 5202, "gateway": 53000, "voice": 8002}  # OpenAmika's own ports: the Bridge's defaults


def data_dir(env: Mapping[str, str] = os.environ) -> Path:
    """Where her memory and config.json live: Application Support on a Mac; on Linux (tests, CI) the XDG data folder."""
    if env.get("AMIKA_BRAIN_HOME"):
        return Path(env["AMIKA_BRAIN_HOME"]).expanduser()
    home = Path(env.get("HOME") or Path.home())
    if sys.platform == "darwin":
        return home / "Library" / "Application Support" / APP_FOLDER
    return Path(env.get("XDG_DATA_HOME") or home / ".local" / "share") / APP_FOLDER


@dataclass
class Settings:
    home: Path
    tier: Tier
    memory_gb: Optional[float]
    chip: str
    model: str
    num_ctx: int
    keep_alive: str = "30m"
    num_thread: Optional[int] = None  # None: Ollama's own choice
    ollama_url: str = "http://127.0.0.1:11434"
    voice: str = "auto"
    voice_url: str = "http://127.0.0.1:8002"
    voice_character: str = "MekaHime_Amika"
    openamika_dir: str = ""
    ear: str = "small.en"
    user_name: str = ""
    city: str = ""
    learn: bool = True
    own_voice_live: bool = True
    embed: str = ""  # an Ollama embedding model for her memory's recall by meaning; "" words only (memory.py)
    problems: list[str] = field(default_factory=list)

    @property
    def memory_path(self) -> Path:
        return self.home / "memory.sqlite3"


def _truthy(value: Any) -> bool:
    return str(value).strip().lower() not in ("0", "false", "no", "off", "")


def forget_him(home: Path) -> bool:
    """Delete All: take his name and his city out of config.json (the other settings stay). True when the file
    changed. A name given by AMIKA_BRAIN_USER_NAME or AMIKA_BRAIN_CITY is not in this file and stays where it was set."""
    path = Path(home) / "config.json"
    try:
        loaded = json.loads(path.read_text(encoding="utf-8-sig"))
        if not isinstance(loaded, dict) or not ({"user_name", "city"} & set(loaded)):
            return False
        kept = {key: value for key, value in loaded.items() if key not in ("user_name", "city")}
        temporary = path.with_name(path.name + ".tmp")
        temporary.write_text(json.dumps(kept, indent=1) + "\n", encoding="utf-8")
        os.replace(temporary, path)
        return True
    except (OSError, ValueError):
        return False


def load(env: Mapping[str, str] = os.environ, overrides: Optional[Mapping[str, Any]] = None) -> Settings:
    home = data_dir(env)
    problems: list[str] = []
    file: dict[str, Any] = {}
    path = home / "config.json"
    if path.is_file():
        try:
            loaded = json.loads(path.read_text(encoding="utf-8-sig"))
            file = loaded if isinstance(loaded, dict) else {}
            if not isinstance(loaded, dict):
                problems.append(f"{path}: not a JSON object; ignored")
        except (OSError, ValueError):
            problems.append(f"{path}: could not be read as JSON; ignored")
    gb, machine = memory_gb(), chip()
    tier = tier_for(gb, machine)

    def pick(key: str, default: Any) -> Any:
        if overrides and overrides.get(key) not in (None, ""):
            return overrides[key]
        if env.get("AMIKA_BRAIN_" + key.upper(), "") != "":
            return env["AMIKA_BRAIN_" + key.upper()]
        return file.get(key) if file.get(key) not in (None, "") else default

    try:
        num_ctx = max(2048, min(131072, int(pick("num_ctx", tier.num_ctx))))
    except (TypeError, ValueError):
        num_ctx = tier.num_ctx
        problems.append("num_ctx is not a number; using the default")
    # On Intel the CPU does all the work: Ollama's default was slower than 4 threads on the 4-core runner (first word
    # 8.7 vs 6.8 s, persona 141 vs 60 s), and 6 threads on its 4 CPUs never finished (run 46999575919)
    default_threads = physical_cores() if tier == INTEL else None
    try:
        num_thread: Optional[int] = int(pick("num_thread", default_threads or 0)) or None
        if num_thread is not None and num_thread < 1:
            raise ValueError
    except (TypeError, ValueError):
        num_thread = default_threads
        problems.append("num_thread is not a positive number; using the default")
    settings = Settings(home=home, tier=tier, memory_gb=gb, chip=machine, model=str(pick("model", tier.model)), num_ctx=num_ctx,
                        num_thread=num_thread,
                        keep_alive=str(pick("keep_alive", tier.keep_alive)), ollama_url=str(pick("ollama_url", "http://127.0.0.1:11434")),
                        voice=str(pick("voice", "auto")).lower(), voice_url=str(pick("voice_url", "http://127.0.0.1:8002")),
                        voice_character=str(pick("voice_character", "MekaHime_Amika")),
                        openamika_dir=str(pick("openamika_dir", "")), ear=str(pick("ear", tier.ear)).lower(),
                        user_name=str(pick("user_name", "")), city=str(pick("city", "")), learn=_truthy(pick("learn", tier.learn)),
                        own_voice_live=_truthy(pick("own_voice_live", tier.own_voice_live)),
                        embed=str(pick("embed", "")).strip(),
                        problems=problems)
    try:
        loopback_url(settings.voice_url)
    except ValueError:
        problems.append("voice_url is not this Mac (like http://127.0.0.1:8002); using http://127.0.0.1:8002")
        settings.voice_url = "http://127.0.0.1:8002"
    if settings.voice not in ("auto", "openamika", "genie", "kokoro", "none"):
        problems.append(f"voice {settings.voice!r} is not auto, openamika, genie, kokoro or none; using auto")
        settings.voice = "auto"
    if settings.ear not in ("small.en", "base.en", "none"):
        problems.append(f"ear {settings.ear!r} is not small.en, base.en or none; using {tier.ear}")
        settings.ear = tier.ear
    return settings

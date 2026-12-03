"""Her voice on the Mac, and the speech gateway that tells the Bridge which voice speaks.

Two voices (docs/OPENAMIKA_ON_MAC.md):

- "openamika" (B-hybrid): OpenAmika's own voice server (GPT-SoVITS, installed by OpenAmika's scripts/setup_tts.py)
  already listens on :8002. amika-brain does not touch that port: the Bridge talks to it directly, and the gateway's
  `GET /api/voice_map` says what OpenAmika's voice adapter would say: enabled, the voice `MekaHime_Amika`, and the
  69-key -> voice-tag map (emotion.VOICE_MAP; the user's own config/voice_map.json in their OpenAmika clone is laid
  over it when `openamika_dir` is set). Her exact voice.
- "kokoro" (B-lite): amika-brain serves the voice protocol on :8002 itself with Kokoro-82M (the stand-in's voice
  server, `af_heart`). Not her voice. The map is empty: Kokoro has one tone.

"auto" looks once at start: if something answers GET :8002/ping, that is OpenAmika's voice server -> "openamika",
else "kokoro" (and "none" when Kokoro is not installed: the Bridge then falls back to the device's system voice).
Start OpenAmika's voice server before amika-brain, or set `voice: openamika` so the port is never taken.
"""
from __future__ import annotations

import http.client
import json
from pathlib import Path
from typing import Callable, Optional
from urllib.parse import urlsplit

from aiohttp import web

from openamika_protocol.gateway import EarLike, Gateway

from . import genie_voice
from .brain import guard
from .emotion import OPENAMIKA_VOICE, V1_IDS, VOICE_MAP, merged_voice_map

KOKORO_VOICE = "af_heart"


def voice_server_answers(url: str, timeout_s: float = 1.5) -> Optional[str]:
    """What GET {url}/ping says: "ok", "loading" (OpenAmika's answers 503 while its model loads), or None."""
    parts = urlsplit(url)
    conn = http.client.HTTPConnection(parts.hostname or "127.0.0.1", parts.port or 8002, timeout=timeout_s)
    try:
        conn.request("GET", "/ping")
        response = conn.getresponse()
        response.read()
        return "ok" if response.status == 200 else "loading" if response.status == 503 else None
    except (OSError, http.client.HTTPException):
        return None
    finally:
        conn.close()


def kokoro_installed() -> bool:
    import importlib.util

    """Kokoro with PyTorch (the talk loop's own), or without it through ONNX Runtime (onnx_voice.py: an Intel Mac)."""
    from . import onnx_voice

    return kokoro_torch_installed() or onnx_voice.installed()


def kokoro_torch_installed() -> bool:
    import importlib.util

    return importlib.util.find_spec("kokoro") is not None and importlib.util.find_spec("torch") is not None


def load_kokoro():
    """The Kokoro voice that is installed here: `speak(text, voice) -> float32 audio at 24 kHz`."""
    if kokoro_torch_installed():
        from openamika_protocol.models import Voice

        return Voice()
    from .onnx_voice import OnnxVoice

    return OnnxVoice()


def choose_voice(wanted: str, voice_url: str, own_voice_live: bool = True) -> str:
    """"openamika", "genie", "kokoro" or "none" for the setting `wanted` (auto | openamika | genie | kokoro | none).
    `auto` takes the best voice there is, in this order (decision D-63): OpenAmika's own voice server if it answers;
    her own voice through Genie if a converted voice is here; Kokoro; no voice (text, and the device's own voice).
    `own_voice_live` False (the default on an Intel Mac, decision D-69) puts Kokoro before Genie: on a CPU Genie
    makes speech slower than it plays, too slow to talk with. `voice: genie` still asks for Genie by name."""
    if wanted in ("openamika", "none"):
        return wanted
    if wanted == "auto" and voice_server_answers(voice_url) is not None:
        return "openamika"
    if wanted == "auto" and not own_voice_live and kokoro_installed():
        return "kokoro"
    if wanted in ("auto", "genie") and genie_voice.ready()[0]:
        return "genie"
    return "kokoro" if kokoro_installed() else "none"


def why_this_voice(wanted: str, chosen: str, voice_url: str, own_voice_live: bool = True) -> str:
    """One sentence for --check: why `chosen` came out of the setting `wanted`."""
    genie_ok, genie_why = genie_voice.ready()
    if wanted == chosen:
        return f"voice is set to {wanted}"
    if chosen == "openamika":
        return f"OpenAmika's voice server answers at {voice_url}"
    server = f"nothing answers at {voice_url}" if wanted == "auto" else f"voice is set to {wanted}"
    if chosen == "genie":
        return f"{server}; {genie_why}" + ("" if own_voice_live or wanted != "auto" else "; Kokoro is not installed")
    if chosen == "kokoro" and wanted == "auto" and not own_voice_live:
        return (f"{server}; live replies use Kokoro on this Mac, her own voice (Genie) is too slow to talk with here "
                f"(own_voice_live is off; her Genie voice: {genie_why})")
    if chosen == "kokoro":
        return f"{server}; her Genie voice: {genie_why}"
    return f"{server}; her Genie voice: {genie_why}; Kokoro is not installed"


def openamika_voice_state(character: str, openamika_dir: str = "") -> dict:
    """What OpenAmika's gateway answers on GET /api/voice_map with its voice adapter on (speech/api.py:1678)."""
    enabled, voice, picks = True, character or OPENAMIKA_VOICE, None
    path = Path(openamika_dir).expanduser() / "config" / "voice_map.json" if openamika_dir else None
    if path is not None and path.is_file():
        try:  # the user's own adapter settings, as OpenAmika reads them (voice_adapter.live_state)
            raw = json.loads(path.read_text(encoding="utf-8-sig"))
            enabled, voice, picks = bool(raw.get("enabled")), str(raw.get("voice") or "").strip() or voice, raw.get("map")
        except (OSError, ValueError, AttributeError):
            pass  # a broken file never breaks her speech: the defaults
    return {"ok": True, "enabled": enabled, "voice": voice, "map": merged_voice_map(picks), "defaults": dict(VOICE_MAP),
            "v1_ids": list(V1_IDS), "native_character": voice}


class MacGateway(Gateway):
    """The shared speech gateway (ASR, the wipe route) with her voice map and amika-brain's own health answer."""

    def __init__(self, ear: EarLike, voice_state: Callable[[], dict], wipe=None, mind_name: str = ""):
        super().__init__(ear, KOKORO_VOICE, None, wipe)
        self.voice_state, self.mind_name = voice_state, mind_name
        self.app.middlewares.append(guard)

    async def health(self, _request: web.Request) -> web.Response:
        return web.json_response({"status": "ok", "app": "amika-brain", "model": self.ear.name, "device": "cpu",
                                  "cuda_available": False, "gpu_name": "", "mind": self.mind_name})

    async def voice_map(self, _request: web.Request) -> web.Response:
        return web.json_response(self.voice_state())

    async def camera(self, request: web.Request) -> web.WebSocketResponse:
        # No vision model here: Look uses the Bridge's own route (VISION_PROVIDER=ollama), not this socket.
        raise web.HTTPNotFound()


def genie_state() -> dict:
    """Her own voice from one reference clip: one tone, so no map."""
    return {"ok": True, "enabled": True, "voice": OPENAMIKA_VOICE, "map": {}, "defaults": {}, "v1_ids": [],
            "native_character": OPENAMIKA_VOICE, "engine": "genie"}


def kokoro_state() -> dict:
    return {"ok": True, "enabled": True, "voice": KOKORO_VOICE, "map": {}, "defaults": {}, "v1_ids": [],
            "native_character": KOKORO_VOICE, "engine": "kokoro"}


def no_voice_state() -> dict:
    return {"ok": True, "enabled": False, "voice": "", "map": {}, "defaults": {}, "v1_ids": [], "native_character": ""}

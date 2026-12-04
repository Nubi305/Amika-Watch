"""Her voice on the Mac, and the speech gateway that tells the Bridge which voice speaks.

Two voices (docs/OPENAMIKA_ON_MAC.md):

- "openamika" (B-hybrid): OpenAmika's own voice server (GPT-SoVITS, installed by OpenAmika's scripts/setup_tts.py)
  already listens on :8002. amika-brain does not touch that port: the Bridge talks to it directly, and the gateway's
  `GET /api/voice_map` says what OpenAmika's voice adapter would say: enabled, the voice `MekaHime_Amika`, and the
  69-key -> voice-tag map (emotion.VOICE_MAP; the user's own config/voice_map.json in their OpenAmika clone is laid
  over it when `openamika_dir` is set). Her exact voice.
- "kokoro" (B-lite): amika-brain serves the voice protocol on :8002 itself with Kokoro-82M (the stand-in's voice
  server, `af_heart`). Not her voice. Her tone (docs/VOICE.md): the gateway answers the same 69 -> 67 tag map, so
  the Bridge sends `【happy2】` and not always `【neutral1】`; the voice server hands the tag to Kokoro, which voices
  it as one of a few tones (emotion.TONES: speed, a blend of stock voices, pitch, loudness, a pause; onnx_voice.PROSODY).
  Genie ("genie", her own voice on the CPU) does the same with a reference clip per tone when the voice folder has one.

"auto" looks once at start: if something answers GET :8002/ping, that is OpenAmika's voice server -> "openamika",
else "kokoro" (and "none" when Kokoro is not installed: the Bridge then falls back to the device's system voice).
Start OpenAmika's voice server before amika-brain, or set `voice: openamika` so the port is never taken.
"""
from __future__ import annotations

import contextlib
import http.client
import json
import queue
import re
import threading
import time
from collections import deque
from concurrent.futures import Future
from pathlib import Path
from typing import Callable, ContextManager, Optional
from urllib.parse import urlsplit

from aiohttp import web

from openamika_protocol.gateway import EarLike, Gateway

from . import genie_voice
from .brain import guard
from .emotion import OPENAMIKA_VOICE, V1_IDS, VOICE_MAP, merged_voice_map, tone_of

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

        return TonedVoice(Voice())
    from .onnx_voice import OnnxVoice

    return OnnxVoice()


class TonedVoice:
    """The PyTorch Kokoro (Apple Silicon) with her tone after the model: pitch, loudness, pause (onnx_voice.shape).
    The blend and Kokoro's speed are the ONNX voice's only: this one picks its voice file by name."""

    takes_tag = True

    def __init__(self, voice) -> None:
        self.voice = voice

    def __getattr__(self, name):
        return getattr(self.voice, name)

    def speak(self, text: str, voice: str = KOKORO_VOICE, tag: str = ""):
        from .onnx_voice import PROSODY, shape

        return shape(self.voice.speak(text, voice), PROSODY[tone_of(tag)])


# The Bridge's own split (bridge/emotion.py split_sentences, openamika_live._voiced): one voice request per sentence.
_SENTENCE_END = re.compile(r"(?<=[.!?…])\s+|(?<=[。！？])")
_READABLE = re.compile(r"[^\W_]")


_CLEAN = (re.compile(r"【[^】\n]{0,24}】"), re.compile(r"[*＊]{1,2}([^*＊\n]{1,120})[*＊]{1,2}"), re.compile(r"[“”\"「」『』]"))


def voiced_sentences(text: str) -> list[str]:
    """`text` as the Bridge asks her voice for it (bridge/emotion.py clean_spoken, then split_sentences and
    openamika_live._voiced): sound markers, markdown stars and quote marks out, one sentence per request, fragments
    with nothing to say left out."""
    bracketed, markdown, quotes = _CLEAN
    t = quotes.sub("", markdown.sub(lambda m: m.group(1), bracketed.sub(" ", text or "")).replace("\\n", " "))
    t = " ".join(t.split())
    return [s.strip() for s in _SENTENCE_END.split(t) if s and s.strip() and _READABLE.search(s)]


def sentence_key(text: str, tag: str = "") -> tuple[str, str]:
    """The same sentence however the Bridge cleaned it (quotes, stars, spacing, case), in the same tone."""
    return " ".join(re.findall(r"[^\W_]+", (text or "").lower())), tone_of(tag)


class AheadVoice:
    """Her voice making each sentence as soon as its text is whole, not when the Bridge asks for it (docs/VOICE.md,
    "No gaps between her sentences").

    Her brain calls `prepare(segment, tone, stop)` as each segment of her reply is written; its sentences are made one
    after another in the background, in the order she says them. The Bridge's request for a sentence (`speak`) takes
    what was made, or waits for it while it is being made, so no sentence is made twice and none overtakes another;
    one that was never prepared is made at once, as before. A stopped turn's sentences not yet begun are dropped.
    What was made and not asked for within `keep_s` is forgotten."""

    def __init__(self, voice, busy: Optional[Callable[[], ContextManager]] = None, keep_s: float = 120.0,
                 wait_s: float = 60.0) -> None:
        self.voice, self.busy, self.keep_s, self.wait_s = voice, busy, keep_s, wait_s
        self.takes_tag = bool(getattr(voice, "takes_tag", False))
        self.made: dict[tuple[str, str], deque] = {}
        self.jobs: "queue.Queue[tuple]" = queue.Queue()
        self.lock = threading.Lock()
        self.hits = self.misses = self.dropped = 0
        threading.Thread(target=self._work, daemon=True, name="amika-voice-ahead").start()

    def __getattr__(self, name):
        return getattr(self.voice, name)

    def prepare(self, text: str, tag: str = "", stop: Optional[threading.Event] = None) -> int:
        """Queue `text`'s sentences (in `tag`'s tone: a voice tag or an emotion key) to be made now. Returns how many."""
        now, queued = time.monotonic(), 0
        with self.lock:
            for key in [k for k, futures in self.made.items() if all(now - f.at > self.keep_s for f in futures)]:
                del self.made[key]
            for sentence in voiced_sentences(text):
                future: Future = Future()
                future.at = now  # type: ignore[attr-defined]
                key = self._key(sentence, tag)
                self.made.setdefault(key, deque()).append(future)
                self.jobs.put((sentence, tag, stop, future))
                queued += 1
        return queued

    def _work(self) -> None:
        while True:
            sentence, tag, stop, future = self.jobs.get()
            if (stop is not None and stop.is_set()) or not future.set_running_or_notify_cancel():
                with self.lock:
                    self.dropped += 1
                    self._forget(sentence, tag, future)
                if not future.done():
                    future.set_exception(RuntimeError("dropped"))
                continue
            try:
                with self.busy() if self.busy is not None else contextlib.nullcontext():
                    future.set_result(self._speak(sentence, tag))
            except BaseException as exc:  # noqa: BLE001 - the Bridge's own request makes it again
                with self.lock:
                    self._forget(sentence, tag, future)
                future.set_exception(exc)

    def _key(self, text: str, tag: str) -> tuple[str, str]:
        # a voice without tones is asked with no tag (openamika_protocol/voice.py): the tone is not part of its key
        return sentence_key(text, tag if self.takes_tag else "")

    def _forget(self, sentence: str, tag: str, future: Future) -> None:
        key = self._key(sentence, tag)
        futures = self.made.get(key)
        if futures is not None and future in futures:
            futures.remove(future)
            if not futures:
                del self.made[key]

    def _speak(self, text: str, tag: str):
        return self.voice.speak(text, KOKORO_VOICE, tag) if self.takes_tag else self.voice.speak(text)

    def speak(self, text: str, voice: str = KOKORO_VOICE, tag: str = ""):
        with self.lock:
            key = self._key(text, tag)
            futures = self.made.get(key)
            future = futures.popleft() if futures else None
            if futures is not None and not futures:
                del self.made[key]
        if future is not None:
            try:
                audio = future.result(timeout=self.wait_s)
                self.hits += 1
                return audio
            except Exception:  # dropped, failed or too slow: made now, as before
                pass
        self.misses += 1
        return self.voice.speak(text, voice, tag) if self.takes_tag else self.voice.speak(text, voice)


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
    """Her own voice through Genie: the tag map, so each sentence's tag reaches it (a reference clip per tone, or neutral1)."""
    return {"ok": True, "enabled": True, "voice": OPENAMIKA_VOICE, "map": dict(VOICE_MAP), "defaults": dict(VOICE_MAP),
            "v1_ids": list(V1_IDS), "native_character": OPENAMIKA_VOICE, "engine": "genie"}


def kokoro_state() -> dict:
    """Kokoro with her tone: the tag map, so the Bridge sends `【happy2】` and the voice picks a tone from it."""
    return {"ok": True, "enabled": True, "voice": KOKORO_VOICE, "map": dict(VOICE_MAP), "defaults": dict(VOICE_MAP),
            "v1_ids": list(V1_IDS), "native_character": KOKORO_VOICE, "engine": "kokoro"}


def no_voice_state() -> dict:
    return {"ok": True, "enabled": False, "voice": "", "map": {}, "defaults": {}, "v1_ids": [], "native_character": ""}

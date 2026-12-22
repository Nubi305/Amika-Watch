"""WS /live: a live voice conversation with her, relayed to OpenAmika's /ws/dialog (docs/V15_DESIGN.md 1b,
docs/OPENAMIKA_API.md "Live dialog").

The iPhone streams the microphone (24 kHz mono 16-bit PCM, binary frames); OpenAmika hears it at 16 kHz, decides
when he speaks and when he has finished, and answers sentence by sentence. The Bridge:

- lets one /live client in at a time, and says so clearly when OpenAmika's own single seat is taken by her desktop
  window or a browser tab (`error` with `error: "live_busy"` and `owner`);
- closes OpenAmika's socket the moment the client goes away or falls silent for IDLE_S, so the seat is free again;
- passes on only what the apps need: `speech_start`, `partial`, `cancel`, `transcript`, `status`, `sentence` (her
  words as spoken, with her voice as 24 kHz PCM), `stop_audio`, `done`, `error`. Her brain's own events
  (`ai_surface_*`, `ai_deep_*`, receipts, timelines) are never passed on: they can carry her reasoning;
- ends his turn early with Smart Turn (bridge/smart_turn.py) when it is installed: at each short pause the model
  hears the last 8 seconds, and "finished" sends OpenAmika `{"type":"stop"}` instead of waiting out the long pause.
  When he goes on talking right after such a stop, OpenAmika folds the new speech into the same turn (its
  "continuation"); the Bridge tells the client (`still_talking`) and asks for more certainty for the rest of the
  session.

Nothing here has run against a real OpenAmika: the tests drive a stand-in for /ws/dialog written from its source
(speech/api.py). Logs carry event names, ids and numbers only, never words or audio.
"""
from __future__ import annotations

import asyncio
import base64
import contextlib
import json
import logging
import time
from typing import Any, Awaitable, Callable, Optional
from urllib.parse import urlsplit

import numpy as np
from fastapi import FastAPI, WebSocket, WebSocketDisconnect

from .audio import AudioError, wav_to_pcm16_24k_mono
from .auth import AuthFailure
from .care_hook import care_json, medical_rule
from .emotion import avatar_state_for, resolve_emotion
from .features import AppContext
from .logging_setup import log_event
from .reply_screen import ReplyScreen
from .sanitize import clean_untrusted

CLIENT_RATE = 24_000
UPSTREAM_RATE = 16_000
IDLE_S = 30.0                 # no frame from the client for this long: the session ends and her seat is freed
RESUME_WINDOW_S = 4.0         # speech this soon after an early stop, before her voice: he had not finished
THRESHOLD_STEP = 0.1
INTERRUPTED_MARK = "[User interrupted]"  # spec 18.2, as bridge/streaming.py writes it
THRESHOLD_MAX = 0.9
HEARD_MAX_BYTES = 8 * UPSTREAM_RATE * 2   # what Smart Turn listens to: the last 8 seconds
TEXT_MAX = 2_000
FRAME_MAX_BYTES = 64 * 1024
JSON_MAX_BYTES = 8 * 1024
CONNECT_TIMEOUT_S = 4.0
READY_TIMEOUT_S = 20.0        # OpenAmika connects her brain and voice before it says "ready"

Send = Callable[[Any], Awaitable[None]]


class Downsampler:
    """24 kHz -> 16 kHz for a stream that arrives in pieces of any size: the output of the pieces together is the
    same as of the whole (the filter's state and the 3-sample step carry over)."""

    def __init__(self) -> None:
        from scipy.signal import firwin

        self._taps = firwin(95, 1.0 / 3.0) * 2.0   # at 48 kHz: pass below 8 kHz, gain 2 for the zero-stuffing
        self._state = np.zeros(len(self._taps) - 1)
        self._phase = 0
        self._odd = b""

    def feed(self, pcm: bytes) -> bytes:
        from scipy.signal import lfilter

        data = self._odd + pcm
        whole = len(data) // 2 * 2
        self._odd = data[whole:]
        if not whole:
            return b""
        samples = np.frombuffer(data[:whole], dtype="<i2").astype(np.float64)
        stuffed = np.zeros(len(samples) * 2)
        stuffed[::2] = samples
        filtered, self._state = lfilter(self._taps, 1.0, stuffed, zi=self._state)
        out = filtered[self._phase::3]
        self._phase = (self._phase - len(filtered)) % 3
        return np.clip(out.round(), -32768, 32767).astype("<i2").tobytes()


def dialog_url(base_url: str) -> str:
    """http://host:53000 -> ws://host:53000/ws/dialog"""
    parts = urlsplit(base_url)
    scheme = "wss" if parts.scheme == "https" else "ws"
    return f"{scheme}://{parts.netloc}/ws/dialog"


def brain_turn(turn_id: Any) -> str:
    """A sentence's turn id ("20261202-101500-3-0") -> its turn ("20261202-101500-3"), as OpenAmika does."""
    text = str(turn_id or "")
    return text.rsplit("-", 1)[0] if "-" in text else text


def busy_owner(message: dict) -> Optional[str]:
    """OpenAmika's refusal of a second client -> who holds the seat; None when the message is something else."""
    if message.get("type") != "ai_error":
        return None
    if message.get("code") == "pet_session":
        return "desktop"
    text = str(message.get("message") or "")
    if "another tab" in text:
        return "browser"
    if "service control" in text:
        return "maintenance"
    return None


BUSY_LINES = {
    "desktop": "Amika is in her desktop window on the PC. Close it to talk here.",
    "browser": "Amika is open in a browser on the PC. Disconnect it to talk here.",
    "maintenance": "Amika is restarting on the PC. Try again in a moment.",
    "phone": "A live conversation is already running.",
}


class LiveRelay:
    """One live conversation: what each side's messages become for the other. No sockets in here."""

    def __init__(self, to_client: Send, to_upstream: Send, *, logger: logging.Logger, session_id: str = "",
                 smart_turn: Any = None, threshold: Optional[float] = None,
                 clock: Callable[[], float] = time.monotonic,
                 run: Optional[Callable[..., Awaitable[float]]] = None,
                 crisis: Any = None, is_medical: Optional[Callable[[str], bool]] = None,
                 remember: Optional[Callable[[str, str], None]] = None,
                 reads: Optional[Callable[[bool], bool]] = None,
                 instead: Optional[Callable[[bool], str]] = None) -> None:
        # Chat history (bridge/chat_history.py), as on /talk and /talk/stream: `remember(role, text)` gets his line
        # and hers when the turn ends. None: nothing is kept.
        self._remember, self._words, self._said = remember, "", []
        # Crisis care (bridge/crisis.py, when that module is loaded): his words of each turn are screened while she
        # answers; the `care` object rides on the turn's `done` (or brain `error`). None: nothing is screened.
        # inject-guard (bridge/outside_turns.py): `reads(crisis)` says whether her sentences are read before they are
        # said, `instead(crisis)` the line when none was. None: every sentence is said.
        self._reads, self._instead, self._reader = reads, instead, ReplyScreen()
        self._crisis, self._is_medical, self._screening = crisis, is_medical, None
        self._client, self._upstream, self._logger, self._session = to_client, to_upstream, logger, session_id
        self._smart = smart_turn
        self.threshold = float(threshold if threshold is not None else getattr(smart_turn, "threshold", 0.5))
        self._clock = clock
        self._run = run or asyncio.to_thread
        self._down = Downsampler()
        self._heard = bytearray()            # 16 kHz PCM of what he is saying, for Smart Turn
        self._utterance = 0                  # goes up whenever what the model heard is no longer the whole story
        self._judging: Optional[asyncio.Task] = None
        self._early_stop_at: Optional[float] = None
        self._turn: Optional[str] = None     # her running turn
        self._turn_open = False
        self._stopped: Optional[str] = None  # a turn he stopped: the rest of its voice is dropped
        self._speaking = False
        self._withheld = False               # a sentence of this turn was not said (`reads`)
        self._unfinished: dict[Any, str] = {}   # sentence index -> its turn id, sent to the client, not yet played out
        self.last_client_at = clock()
        self.early_stops = 0
        self.false_stops = 0
        self.sentences = 0

    # MARK: the client's side

    def idle_expired(self, now: Optional[float] = None) -> bool:
        return (self._clock() if now is None else now) - self.last_client_at > IDLE_S

    async def client_audio(self, pcm24: bytes) -> None:
        self.last_client_at = self._clock()
        pcm16 = self._down.feed(pcm24)
        if not pcm16:
            return
        self._heard += pcm16
        if len(self._heard) > HEARD_MAX_BYTES:
            del self._heard[:len(self._heard) - HEARD_MAX_BYTES]
        await self._upstream(pcm16)

    async def client_message(self, message: dict) -> None:
        self.last_client_at = self._clock()
        kind = message.get("type")
        if kind in ("playing", "finished"):
            turn_id, index = str(message.get("turn_id") or "")[:64], message.get("index")
            if not isinstance(index, int) or isinstance(index, bool):
                return
            if kind == "finished":
                self._unfinished.pop(index, None)
            await self._upstream({"type": f"tts_{kind}", "turn_id": turn_id, "idx": index})
        elif kind == "end_turn":
            # His tap: "I have finished". OpenAmika commits what it has heard.
            await self._upstream({"type": "stop"})
        elif kind == "stop":
            await self._stop_her()
        elif kind == "text":
            text = str(message.get("text") or "").strip()[:TEXT_MAX]
            if text:
                await self._upstream({"type": "text", "text": text})
        # "ping" and anything unknown: only the idle clock moves.

    async def _stop_her(self) -> None:
        """Stop: her voice ends on the client now. OpenAmika has no message for "stop her" from a client, so the
        Bridge drops the rest of this turn's sentences and tells OpenAmika they were played, which keeps its own
        turn from waiting on them. Her brain may finish the reply it was writing; nobody hears it."""
        turn = self._turn if self._turn_open else None
        for index, turn_id in list(self._unfinished.items()):
            await self._upstream({"type": "tts_finished", "turn_id": turn_id, "idx": index})
        self._unfinished.clear()
        await self._client({"type": "stop_audio"})
        if turn is None:
            return
        self._stopped, self._turn_open, self._speaking = turn, False, False
        log_event(self._logger, "live turn stopped", event="live_stopped", session_id=self._session, turn_id=turn)
        self._keep_turn(interrupted=True)
        await self._client(await self._with_care({"type": "done", "turn_id": turn, "interrupted": True}))

    # MARK: OpenAmika's side

    async def upstream_message(self, message: dict) -> None:
        kind = message.get("type")
        if kind == "speech_start":
            self._utterance += 1
            if self._early_stop_at is not None and self._clock() - self._early_stop_at <= RESUME_WINDOW_S:
                # He went on talking after the model said "finished": it was wrong. OpenAmika joins the new speech
                # to the same turn while she has not spoken yet; from here on the model must be surer.
                self.false_stops += 1
                self.threshold = min(THRESHOLD_MAX, round(self.threshold + THRESHOLD_STEP, 2))
                log_event(self._logger, "live early stop was too early", event="live_false_stop",
                          session_id=self._session, count=self.false_stops)
                await self._client({"type": "still_talking"})
            self._early_stop_at = None
            await self._client({"type": "speech_start"})
        elif kind == "partial":
            await self._on_partial(message)
        elif kind == "cancel":
            self._utterance += 1
            await self._client({"type": "cancel"})
        elif kind == "commit":
            self._utterance += 1
            text = clean_untrusted(str(message.get("text") or ""), TEXT_MAX)
            if text:
                self._screen(text)
                self._words, self._said = text, []
                await self._client({"type": "transcript", "text": text, "turn_id": str(message.get("turn_id") or "")})
            else:
                await self._client({"type": "cancel"})   # nothing was heard after all
        elif kind == "ai_begin":
            self._turn, self._turn_open, self._speaking = str(message.get("turn_id") or ""), True, False
            self._withheld, self._reader = False, ReplyScreen()
            await self._client({"type": "status", "phase": "thinking", "turn_id": self._turn})
        elif kind == "tts_audio":
            await self._on_sentence(message)
        elif kind == "tts_error":
            if brain_turn(message.get("turn_id")) != self._stopped:
                log_event(self._logger, "live sentence has no voice", logging.WARNING, event="live_sentence_failed",
                          session_id=self._session, error_kind="tts_error")
                await self._client({"type": "sentence_failed", "turn_id": str(message.get("turn_id") or ""),
                                    "index": message.get("idx")})
        elif kind == "stop_audio":
            self._unfinished.clear()
            await self._client({"type": "stop_audio"})
        elif kind == "ai_end":
            turn = str(message.get("turn_id") or "")
            if turn == self._stopped:
                return                       # the client already got this turn's `done` at Stop
            if turn == self._turn:
                if self._withheld and not self._said:
                    await self._say_instead(turn)
                self._turn_open, self._speaking = False, False
            self._keep_turn()
            await self._client(await self._with_care({"type": "done", "turn_id": turn, "interrupted": False}))
        elif kind == "ai_error":
            log_event(self._logger, "live brain error", logging.WARNING, event="live_error", session_id=self._session,
                      error_kind="brain_error")
            self._turn_open = False
            self._keep_turn()
            await self._client(await self._with_care(
                {"type": "error", "error": "brain_error", "message": "Amika could not answer. Try again."}))
        # Everything else (ai_surface_*, ai_deep_*, receipts, timelines, sound effects) stays on the PC.

    async def _on_sentence(self, message: dict) -> None:
        turn_id, index = str(message.get("turn_id") or ""), message.get("idx")
        if brain_turn(turn_id) == self._stopped:
            # Stopped by him: not played, and OpenAmika is told it is over so its turn can close.
            await self._upstream({"type": "tts_finished", "turn_id": turn_id, "idx": index})
            return
        words = str(message.get("text") or "")
        if self._reads is not None and self._reads(False) and self._reader.keep(words) != words:
            # Outside text or a care episode is in the conversation and this sentence gives an order or puts the person
            # down (bridge/reply_screen.py): not said, and OpenAmika is told it is over so its turn can close.
            self._withheld = True
            await self._upstream({"type": "tts_finished", "turn_id": turn_id, "idx": index})
            return
        self._early_stop_at = None           # she is answering: the early stop stood
        self._heard.clear()                  # her answer begins; the next turn's audio starts fresh
        audio = None
        if str(message.get("audio_format") or "wav") == "wav":
            try:
                audio = wav_to_pcm16_24k_mono(base64.b64decode(str(message.get("audio_b64") or ""), validate=False))
            except (AudioError, ValueError):
                audio = None
        if audio is None:
            log_event(self._logger, "live sentence has no usable voice", logging.WARNING, event="live_sentence_failed",
                      session_id=self._session, error_kind="audio_format")
        emotion = resolve_emotion(str(message.get("emotion") or ""))
        out: dict[str, Any] = {
            "type": "sentence", "turn_id": turn_id, "index": index,
            "text": clean_untrusted(str(message.get("text") or ""), TEXT_MAX),
            "emotion": emotion, "avatar_state": avatar_state_for(emotion),
            "sample_rate": CLIENT_RATE,
            "duration_ms": int(len(audio) / 2 / CLIENT_RATE * 1000) if audio else 0,
            "pause_after_ms": int(max(0.0, min(5.0, _number(message.get("pause_after")))) * 1000),
            "audio_base64": base64.b64encode(audio).decode() if audio else "",
        }
        if not self._speaking:
            self._speaking = True
            await self._client({"type": "status", "phase": "speaking", "turn_id": brain_turn(turn_id)})
        self.sentences += 1
        if audio:
            self._unfinished[index] = turn_id
        else:
            await self._upstream({"type": "tts_finished", "turn_id": turn_id, "idx": index})
        if out["text"]:
            self._said.append(out["text"])
        await self._client(out)

    async def _say_instead(self, turn: str) -> None:
        """None of her reply was said: a fixed line, without audio (the app reads it out as it does any such line)."""
        line = self._instead(False) if self._instead is not None else ""
        if not line:
            return
        self._said.append(line)
        await self._client({"type": "status", "phase": "speaking", "turn_id": brain_turn(turn)})
        await self._client({"type": "sentence", "turn_id": turn, "index": 0, "text": line, "emotion": "",
                            "avatar_state": "talking", "sample_rate": CLIENT_RATE, "duration_ms": 0, "pause_after_ms": 0,
                            "audio_base64": ""})

    def _keep_turn(self, interrupted: bool = False) -> None:
        """The turn that just ended goes into the chat history: his line, and hers as far as it was sent (with the
        mark when he stopped her; nothing of hers when her brain failed before a sentence). Never fails the turn."""
        words, said = self._words, " ".join(self._said)
        self._words, self._said = "", []
        if self._remember is None or not words:
            return
        try:
            self._remember("user", words)
            if said:
                self._remember("amika", f"{said} {INTERRUPTED_MARK}" if interrupted else said)
        except Exception as exc:
            log_event(self._logger, "live turn not kept", logging.WARNING, event="live_error",
                      session_id=self._session, error_kind=type(exc).__name__)

    # MARK: Smart Turn

    async def _on_partial(self, message: dict) -> None:
        text = clean_untrusted(str(message.get("text") or ""), TEXT_MAX)
        trivial = bool(message.get("trivial"))
        await self._client({"type": "partial", "text": text})
        if self._smart is None or trivial or not text or not self._heard:
            return
        if self._judging is not None and not self._judging.done():
            return
        self._judging = asyncio.create_task(self._judge(self._utterance, bytes(self._heard)))

    async def _judge(self, utterance: int, audio: bytes) -> None:
        try:
            probability = float(await self._run(self._smart.probability, audio))
        except Exception as exc:  # a broken model must never end the conversation: her own pause rule takes over
            self._smart = None
            log_event(self._logger, "smart turn failed; off for this session", logging.WARNING, event="live_smart_turn_off",
                      session_id=self._session, error_kind=type(exc).__name__)
            return
        if utterance != self._utterance:
            return                           # he went on talking (or the turn ended) while the model listened
        if probability <= self.threshold:
            return
        self.early_stops += 1
        self._early_stop_at = self._clock()
        await self._upstream({"type": "stop"})
        await self._client({"type": "end_of_turn", "probability": round(probability, 2)})

    async def settle(self) -> None:
        """Waits for a Smart Turn answer that is on its way (tests, and the end of a session)."""
        task = self._judging
        if task is not None and not task.done():
            await asyncio.gather(task, return_exceptions=True)

    def close(self) -> None:
        if self._judging is not None and not self._judging.done():
            self._judging.cancel()
        self._drop_screening()

    # MARK: crisis care

    def _drop_screening(self) -> None:
        screening, self._screening = self._screening, None
        if screening is not None:
            with contextlib.suppress(Exception):
                screening.cancel()

    def _screen(self, text: str) -> None:
        """His words of a new turn. A screen that fails never costs him her answer."""
        self._drop_screening()
        if self._crisis is None:
            return
        try:
            medical = bool(self._is_medical(text)) if self._is_medical is not None else False
            self._screening = self._crisis.start(text, medical=medical)
        except Exception as exc:
            log_event(self._logger, "live crisis screen failed", logging.WARNING, event="live_error",
                      session_id=self._session, error_kind=type(exc).__name__)

    async def _with_care(self, message: dict) -> dict:
        """The end of a turn, with `care` when the screening of his words asks for the card or the medical note."""
        screening, self._screening = self._screening, None
        if screening is None:
            return message
        try:
            care = care_json(await screening.finish())
        except Exception as exc:
            log_event(self._logger, "live crisis screen failed", logging.WARNING, event="live_error",
                      session_id=self._session, error_kind=type(exc).__name__)
            care = None
        finally:
            with contextlib.suppress(Exception):
                screening.cancel()
        return {**message, "care": care} if care else message


def _number(value: Any) -> float:
    try:
        return float(value)
    except (TypeError, ValueError):
        return 0.0


def _default_connect(url: str):
    from websockets.asyncio.client import connect as ws_connect

    return ws_connect(url, open_timeout=CONNECT_TIMEOUT_S, max_size=16 * 2**20, ping_interval=20)


def register(app: FastAPI, ctx: AppContext) -> None:
    logger = ctx.logger
    state = ctx.state
    state.setdefault("live_connect", _default_connect)       # tests put a stand-in for /ws/dialog here
    state.setdefault("live_clock", time.monotonic)
    if "smart_turn" not in state:
        from . import smart_turn

        state["smart_turn"] = smart_turn.load()                # None without onnxruntime or the model file
        log_event(logger, "smart turn", event="live_smart_turn", status="on" if state["smart_turn"] else "off")
    occupied = {"now": False}

    async def say_error(ws: WebSocket, error: str, message: str, **more: Any) -> None:
        await ws.send_json({"type": "error", "error": error, "message": message, **more})

    async def refuse(ws: WebSocket, error: str, message: str, **more: Any) -> None:
        await say_error(ws, error, message, **more)
        await ws.close(code=1008)

    @app.websocket("/live")
    async def live(ws: WebSocket) -> None:
        ip = ws.client.host if ws.client else "?"
        try:
            state["auth_guard"].check(ip, ws.headers.get("X-API-Key"), "/live")
        except AuthFailure:
            await ws.close(code=1008)        # before accept: the handshake itself fails, nothing is said
            return
        await ws.accept()
        if occupied["now"]:
            await refuse(ws, "live_busy", BUSY_LINES["phone"], owner="phone")
            return
        occupied["now"] = True
        session_id = clean_untrusted(ws.query_params.get("session_id") or "", 64)
        clock = state["live_clock"]
        started = clock()
        upstream = None
        close_code = 1008              # the socket is closed last, after her seat is free (review B1)
        relay: Optional[LiveRelay] = None
        try:
            try:
                upstream = await asyncio.wait_for(
                    state["live_connect"](dialog_url(ctx.settings.openamika_base_url)).__aenter__(), CONNECT_TIMEOUT_S + 1)
                first = json.loads(await asyncio.wait_for(upstream.recv(), READY_TIMEOUT_S))
            except Exception as exc:
                log_event(logger, "live: OpenAmika not reachable", logging.WARNING, event="live_error",
                          session_id=session_id, error_kind=type(exc).__name__)
                await say_error(ws, "openamika_down", "Amika's PC is not answering. Talk the usual way for now.")
                return
            owner = busy_owner(first)
            if owner is not None:
                log_event(logger, "live: seat taken", event="live_busy", session_id=session_id, source=owner)
                await say_error(ws, "live_busy", BUSY_LINES[owner], owner=owner)
                return
            if first.get("type") != "ready" or not first.get("brain", True):
                log_event(logger, "live: OpenAmika not ready", logging.WARNING, event="live_error",
                          session_id=session_id, error_kind="not_ready")
                await say_error(ws, "openamika_down", "Amika's PC is not ready. Talk the usual way for now.")
                return

            async def to_upstream(message: Any) -> None:
                await upstream.send(message if isinstance(message, (bytes, bytearray)) else json.dumps(message))

            def remember(role: str, text: str) -> None:
                history = state.get("chat_history")  # bridge/chat_history.py; absent: nothing is kept
                if history is not None:
                    history.add(session_id or "live", role, text)

            turns = state.get("outside_turns")   # bridge/outside_turns.py: when her reply is read before it is said
            relay = LiveRelay(ws.send_json, to_upstream, logger=logger, session_id=session_id,
                              smart_turn=state.get("smart_turn"), clock=clock,
                              crisis=state.get("crisis_screen"), is_medical=medical_rule(), remember=remember,
                              reads=turns.reads if turns else None, instead=turns.dropped if turns else None)
            log_event(logger, "live started", event="live_started", session_id=session_id)
            await ws.send_json({"type": "ready", "sample_rate": CLIENT_RATE, "format": "pcm_s16le_mono",
                                "voice": bool(first.get("tts", True)), "smart_turn": state.get("smart_turn") is not None,
                                "idle_s": int(IDLE_S)})

            async def from_client() -> str:
                while True:
                    frame = await ws.receive()
                    if frame.get("type") == "websocket.disconnect":
                        return "client_left"
                    data, text = frame.get("bytes"), frame.get("text")
                    if data is not None:
                        if len(data) > FRAME_MAX_BYTES:
                            return "frame_too_large"
                        await relay.client_audio(data)
                    elif text is not None:
                        if len(text) > JSON_MAX_BYTES:
                            return "frame_too_large"
                        try:
                            message = json.loads(text)
                        except ValueError:
                            continue
                        if isinstance(message, dict):
                            if message.get("type") == "bye":
                                return "client_left"
                            await relay.client_message(message)

            async def from_upstream() -> str:
                try:
                    return await read_upstream()
                except Exception as exc:   # her socket dropped without a goodbye: the same as a clean close
                    if isinstance(exc, ConnectionError) or type(exc).__name__.startswith("ConnectionClosed"):
                        return "openamika_closed"
                    raise

            async def read_upstream() -> str:
                async for raw in upstream:
                    if isinstance(raw, (bytes, bytearray)):
                        continue
                    try:
                        message = json.loads(raw)
                    except ValueError:
                        continue
                    if isinstance(message, dict):
                        await relay.upstream_message(message)
                return "openamika_closed"

            async def watch_idle() -> str:
                while not relay.idle_expired():
                    await asyncio.sleep(1.0)
                return "idle"

            tasks = [asyncio.create_task(job()) for job in (from_client, from_upstream, watch_idle)]
            try:
                done, _ = await asyncio.wait(tasks, return_when=asyncio.FIRST_COMPLETED)
                done = {task for task in tasks if task in done}
            finally:                       # also when this handler is itself cancelled (server shutdown)
                for task in tasks:
                    if not task.done():
                        task.cancel()
                await asyncio.gather(*tasks, return_exceptions=True)
            finished = next(iter(done))
            reason = "error" if finished.exception() else finished.result()
            if finished.exception() and not isinstance(finished.exception(), WebSocketDisconnect):
                log_event(logger, "live relay failed", logging.WARNING, event="live_error", session_id=session_id,
                          error_kind=type(finished.exception()).__name__)
            if reason in ("openamika_closed", "idle", "frame_too_large", "error"):
                error = {"openamika_closed": "openamika_down", "idle": "idle"}.get(reason, "live_failed")
                with contextlib.suppress(Exception):   # the client may be gone already
                    await say_error(ws, error, "The live conversation ended.")
            if reason == "client_left":
                close_code = 1000
            log_event(logger, "live ended", event="live_ended", session_id=session_id, status=reason,
                      duration_ms=int((clock() - started) * 1000), count=relay.sentences)
        finally:
            try:
                if relay is not None:
                    relay.close()
                if upstream is not None:
                    with contextlib.suppress(Exception):
                        await asyncio.wait_for(upstream.close(), 2)   # her seat on the PC is free again
            finally:
                # Also when this handler is cancelled during a slow close upstream (review r2 N1): the seat is never
                # left taken, and the client's socket is still closed.
                occupied["now"] = False
                with contextlib.suppress(Exception):   # the client may be gone already
                    await ws.close(code=close_code)   # last: whoever sees this close can connect again at once

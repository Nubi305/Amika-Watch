"""The live OpenAmika client (M4, spec 25.6). Contract: docs/OPENAMIKA_API.md, read from OpenAmika at eaf2a641.

- Talk: one persistent Socket.IO link to her brain (`OPENAMIKA_BRAIN_URL`), the contract her own messengers
  service and speech gateway use (`brain/PROTOCOL.md`, `messengers/service.py` BrainLink). One turn at a time:
  `message` -> `begin` -> `surface_done` (mode say | think | say+think) -> [`deep_done`] -> `end`. Once her reply
  is complete the Bridge sends `protect` (keep the turn in her history), and `speech_done` once the response has
  gone out within TALK_TIMEOUT_S of the request's arrival (the brain archives a turn into long-term memory only after
  both, `brain/f_bridge.py`). TALK_TIMEOUT_S is one budget per request (`bridge/request_scope.py`): on /audio,
  speech to text comes out of it too.
- Speech to text: `POST {OPENAMIKA_BASE_URL}/api/v1/asr`, the Watch's PCM wrapped as a WAV file.
- Her voice: her voice server (`OPENAMIKA_TTS_URL`, default :8002) over Socket.IO, called the way the speech
  gateway's TTSClient calls it (`speech/api.py`): one `tts_request_gateway` per sentence, text `【tag】.sentence`,
  the tag mapped by the gateway's voice adapter (read from `GET /api/voice_map`). The answer (WAV) is resampled to
  24 kHz mono 16-bit and long lead-in silence trimmed. If her voice fails, the reply goes out without audio and
  the Watch speaks it with the system voice (spec 4.6).

Nothing here has run against a real OpenAmika: it is tested against fakes that follow its source (not measured).
"""
from __future__ import annotations

import asyncio
import contextlib
import base64
import io
import logging
import re
import time
import unicodedata
import uuid
from dataclasses import dataclass, field
from typing import Any, AsyncIterator, Awaitable, Callable, Optional

import httpx
import socketio

from . import interruption, request_scope, timing
from .audio import load_dsp, trim_leading_silence, wav_to_pcm16_24k_mono, wav_wrap
from .emotion import (DEFAULT_EMOTION, Segment, avatar_state_for, clean_spoken, dominant_emotion, drop_repeated_opening, parse_tagged,
                      resolve_emotion, segments_from_brain, split_sentences, tts_language)
from .logging_setup import log_event
from .openamika import DID_NOT_HEAR, THINKING_TEXT, CannotSee, OpenAmikaDown, OpenAmikaWarming
from .schemas import TalkResponse

NO_REPLY_TEXT = "Amika didn't say anything - try again"
BRAIN_EVENTS = ("begin", "surface_done", "deep_done", "error", "end")
VOICE_MAP_TTL_S = 60.0
VOICE_MAP_RETRY_S = 10.0
OWN_ENGINES = frozenset({"genie", "openamika", "gpt-sovits"})  # engines that speak in her own voice
_SR_TAG_RE = re.compile(r"<\|[^|>]*\|>")  # SenseVoice tags such as <|en|><|NEUTRAL|>
_READABLE_RE = re.compile(r"[^\W_]")  # a letter or digit (any script): something her voice can say


class SocketLink:
    """One persistent Socket.IO link per event loop, kept open across turns. When it is down (never made, or
    dropped), the next call that needs it reconnects at once, with a fresh client. python-socketio's own background
    reconnection is not used: it waits out a back-off, and does not reconnect at all after a server-sent disconnect."""

    def __init__(self, url: str, name: str, logger: logging.Logger, handlers: dict[str, Callable[[str, dict], None]],
                 on_drop: Callable[[], None], connect_timeout_s: float = 2.0,
                 responders: Optional[dict[str, Callable[[dict], Awaitable[Any]]]] = None):
        self.url, self.name, self.logger = url, name, logger
        self.handlers, self.on_drop = handlers, on_drop
        self.responders = responders or {}  # events the other side `call`s: what they return is the answer
        self.connect_timeout_s = connect_timeout_s
        self.connects = 0  # successful connections so far (1 = never dropped)
        self._sio: Optional[socketio.AsyncClient] = None
        self._loop: Optional[asyncio.AbstractEventLoop] = None
        self._lock: Optional[asyncio.Lock] = None

    @property
    def connected(self) -> bool:
        return bool(self._sio is not None and self._sio.connected)

    def _fresh(self) -> socketio.AsyncClient:
        sio = socketio.AsyncClient(reconnection=False, logger=False, engineio_logger=False)

        async def disconnect(*_reason: Any) -> None:
            if self._sio is sio:
                log_event(self.logger, f"{self.name} link lost", logging.WARNING, event="openamika_link",
                          source=self.name, openamika="down")
                self.on_drop()

        sio.on("disconnect", disconnect)
        for event, handler in self.handlers.items():
            # Handlers never await before recording, so events are applied in the order they arrived.
            async def on_event(data: Any = None, _event: str = event, _handler=handler) -> None:
                if self._sio is sio:
                    _handler(_event, data if isinstance(data, dict) else {})
            sio.on(event, on_event)
        for event, responder in self.responders.items():
            async def on_call(data: Any = None, _responder=responder) -> Any:
                return await _responder(data if isinstance(data, dict) else {})
            sio.on(event, on_call)
        return sio

    async def ensure(self) -> socketio.AsyncClient:
        """The connected client, or OpenAmikaDown."""
        loop = asyncio.get_running_loop()
        if self._loop is not loop:  # a new event loop (tests; a restarted server): start over on this one
            self._sio, self._loop, self._lock = None, loop, asyncio.Lock()
        if self._sio is not None and self._sio.connected:
            return self._sio
        assert self._lock is not None
        async with self._lock:
            if self._sio is not None and self._sio.connected:
                return self._sio
            old, sio = self._sio, self._fresh()
            self._sio = sio
            if old is not None:
                await _quietly_close(old)
            try:
                await asyncio.wait_for(sio.connect(self.url, transports=["websocket"], wait_timeout=self.connect_timeout_s),
                                       self.connect_timeout_s + 1.0)
            except Exception as exc:  # connection refused, timeout, bad handshake
                self._sio = None
                await _quietly_close(sio)
                log_event(self.logger, f"{self.name} unreachable", logging.WARNING, event="openamika_link",
                          source=self.name, openamika="down")
                raise OpenAmikaDown(f"{self.name} unreachable") from exc
            self.connects += 1
            log_event(self.logger, f"{self.name} linked", event="openamika_link", source=self.name, openamika="up",
                      count=self.connects)
            return sio

    async def close(self) -> None:
        sio, loop = self._sio, self._loop
        self._sio, self._loop, self._lock = None, None, None
        if sio is not None and loop is asyncio.get_running_loop():
            await _quietly_close(sio)


def _down(error: str) -> OpenAmikaDown:
    if error == "cannot_see":
        return CannotSee(error)
    return OpenAmikaWarming(error) if error == "warming" else OpenAmikaDown(error)


async def _quietly_close(sio: socketio.AsyncClient) -> None:
    try:
        await asyncio.wait_for(sio.shutdown(), 2.0)
    except Exception:
        pass
    http = getattr(sio.eio, "http", None)  # a failed connect can leave engineio's aiohttp session open
    if http is not None and not http.closed:
        try:
            await http.close()
        except Exception:
            pass


@dataclass
class _Turn:
    turn_id: str
    deadline: float  # loop time by which the reply has to be ready (TALK_TIMEOUT_S from the request's arrival - margin)
    surface: Optional[dict] = None
    deep: Optional[dict] = None
    error: Optional[str] = None
    done: asyncio.Event = field(default_factory=asyncio.Event)
    segments: list[Segment] = field(default_factory=list)
    voice_tasks: list[asyncio.Task] = field(default_factory=list)
    voice_started: Optional[float] = None
    text_only: bool = False  # v1.5 inject and her own turns: words only, no voice requests (they go out as an alert)
    # v1.5 streaming and barge-in (bridge/streaming.py)
    session_id: str = ""
    superseded: bool = False  # a newer turn or a Stop took over: nothing more of this one goes out
    protected: bool = False
    played_ms: Optional[int] = None  # from the Stop: how much of her voice the Watch had played
    stream: Optional["_Stream"] = None  # set on a streamed turn: her sentences go out one by one

    def poke(self) -> None:
        if self.stream is not None:
            self.stream.wake.set()


@dataclass
class _Sentence:
    index: int
    text: str
    emotion: str
    request: Optional["_VoiceRequest"]  # None: no voice was asked for (her voice had already failed this turn)
    requested_at: float = 0.0
    head_since: Optional[float] = None  # when it became the next sentence to go out


@dataclass
class _Stream:
    """A streamed turn: her words and sentences in the order they became known, and what has gone out."""
    wake: asyncio.Event = field(default_factory=asyncio.Event)
    texts: list[str] = field(default_factory=list)  # one per segment, for `text` events
    sentences: list[_Sentence] = field(default_factory=list)
    chain: Optional[asyncio.Task] = None  # the last voice-request task; the next waits for it, so requests stay in order
    voice_failed: bool = False
    first_request_at: Optional[float] = None
    last_audio_at: Optional[float] = None
    spoken: list[interruption.Spoken] = field(default_factory=list)  # sentences that went out


CUT_PLACE_S = 10.0  # how long after a cut by the clock a /talk/stop with played_ms may still place it
STREAM_BUDGET_S = 150.0  # as her messengers service waits for `end` (TURN_TIMEOUT_S)
HELD_CONFIRM_S = 15.0  # as streaming.HOLD_S: a held turn not confirmed by then is not counted
KIND_READ_S = 1.0  # crisis-reach (d), D-469: the one health read for her brain's kind before the first turn's id
SENTENCE_VOICE_TIMEOUT_S = 8.0  # her voice for one sentence, from when it is the next to go out


class _VoiceRequest:
    def __init__(self, task_id: str):
        self.task_id = task_id
        self.chunks: dict[int, bytes] = {}
        self.count = 1
        self.future: asyncio.Future = asyncio.get_running_loop().create_future()


class LiveOpenAmika:
    mode = "live"
    # Her own voice on the CPU (bridge/fallback_voice.py, D-32): used when her voice server fails. None: not set up.
    fallback_voice: Any = None

    def __init__(self, base_url: str, brain_url: str, tts_url: str, tts_character: str, logger: logging.Logger,
                 talk_timeout_s: float = 10.0, connect_timeout_s: float = 2.0, stt_timeout_s: float = 8.0,
                 http_transport: Optional[httpx.AsyncBaseTransport] = None, margin_s: float = 0.4):
        self.base_url = base_url.rstrip("/")
        self.tts_character = tts_character
        self.logger = logger
        self.talk_timeout_s, self.margin_s = talk_timeout_s, margin_s
        self.talk_budget_s = max(0.2, talk_timeout_s - margin_s)  # for a whole turn, when no time has gone yet
        self.stt_timeout_s = stt_timeout_s
        self.http_transport = http_transport
        self._turns: dict[str, _Turn] = {}
        self._voice: dict[str, _VoiceRequest] = {}
        # v1.5 (bridge/alerts.py): her own speak-first turns, collected and handed to `on_proactive(text)` at `end`.
        self.on_proactive: Optional[Callable[[str], Any]] = None
        self._proactive: dict[str, _Turn] = {}
        self._turn_lock: Optional[asyncio.Lock] = None
        self._lock_loop: Optional[asyncio.AbstractEventLoop] = None
        self._voice_map: Optional[tuple[float, bool, str, dict]] = None
        self.unknown_engine_label = "amika"  # the label while the voice map has not been read (from_settings: B-lite)
        # GET /api/voice_map `engine`: "" (OpenAmika's own), "genie" or "kokoro" (amika-brain); None: never read
        self._voice_engine: Optional[str] = None
        self._in_flight: Optional[_Turn] = None  # the turn that holds the brain right now (barge-in: _preempt)
        self._interrupted_partial: str = ""  # her last words when she was cut off; rides on the next `message`
        self._last_stream: Optional[_Turn] = None  # the last streamed turn that went out whole (a Stop may still come)
        self.last_cut: dict[str, str] = {}  # session_id -> what he had heard when a streamed reply was cut off
        # barge-in: the last streamed turn cut off (and when), so a /talk/stop that comes just after the stream closed
        # still places the cut by what the app played
        self._cut_turn: Optional[tuple[_Turn, float]] = None
        self._brain_tells: set[asyncio.Task] = set()
        # SOUL.md (the lead's review 2): every turn of theirs is counted here, the ones the Bridge answers itself
        # too, and told to her brain (`person_turn`), so a soul proposal never outlives a turn in between. Her brain
        # asks `screen` before an edit of her soul: the whole crisis screening of the text (`screen`, set by the app).
        self.person_turns = 0
        self.screen: Optional[Callable[[str], Awaitable[Optional[bool]]]] = None
        # crisis-reach (d), D-469: her brain's kind from its health (`app`): "amika-brain" reads a turn's `verdict_id`;
        # "" another brain (OpenAmika on a PC); None not read yet. Turns sent no id because the kind could not be read
        # in time are counted (GET /debug `crisis_verdicts.no_id`).
        self._brain_app: Optional[str] = None
        self.verdict_no_id = 0
        self.brain = SocketLink(brain_url.rstrip("/"), "brain", logger, {e: self._on_brain for e in BRAIN_EVENTS},
                                self._brain_dropped, connect_timeout_s, responders={"screen": self._screen_for_brain})
        self.voice = SocketLink(tts_url.rstrip("/"), "voice", logger, {"audio_ready": self._on_voice, "error": self._on_voice},
                                self._voice_dropped, connect_timeout_s)

    @classmethod
    def from_settings(cls, settings, logger: logging.Logger) -> "LiveOpenAmika":
        live = cls(settings.openamika_base_url, settings.openamika_brain_url, settings.openamika_tts_url,
                   settings.openamika_tts_character, logger, talk_timeout_s=settings.talk_timeout_s)
        # On B-lite :8002 is amika-brain's Kokoro unless its voice map says otherwise: an unread map is not hers.
        live.unknown_engine_label = "stock" if getattr(settings, "mac_tier", "") == "b-lite" else "amika"
        return live

    # ------------------------------------------------------------------------------------------- health
    async def health(self) -> str:
        """"up" when the speech gateway answers /health and the brain link is up; else "down"."""
        async def gateway_ok() -> bool:
            try:
                async with self._http(2.0) as http:
                    r = await http.get(f"{self.base_url}/health")
                return r.status_code == 200 and r.json().get("status") == "ok"
            except Exception:
                return False

        async def brain_ok() -> bool:
            try:
                await self.brain.ensure()
                return True
            except OpenAmikaDown:
                return False

        gateway, brain = await asyncio.gather(gateway_ok(), brain_ok())
        if not (gateway and brain):
            return "down"
        return "warming" if await self.brain_state() == "warming" else "up"

    async def brain_state(self) -> str:
        """amika-brain's own word for her model (GET /api/evo/health `mind_state`): "ready", "warming" or "waiting".
        "ready" when her brain does not say (OpenAmika on a PC) or does not answer in time."""
        try:
            async with self._http(2.0) as http:
                r = await http.get(f"{self.brain.url}/api/evo/health")
            body = r.json() if r.status_code == 200 else None
            state = body.get("mind_state") if isinstance(body, dict) else None
            if isinstance(body, dict):
                self._brain_app = str(body.get("app") or "")  # can_settle: amika-brain says so in its health
        except Exception:
            state = None
        return state if state in ("warming", "waiting") else "ready"

    async def warm_up(self) -> str:
        """At startup: load the audio libraries and open both links, so the first turn does not pay for them.
        Returns health(); a voice server that is down only means the system voice."""
        await asyncio.to_thread(load_dsp)
        try:
            await self.voice.ensure()
        except OpenAmikaDown:
            pass
        return await self.health()

    # ------------------------------------------------------------------------------------------- talk
    async def talk(self, text: str, context_line: str, session_id: str, verdict_id: str = "", crisis: bool = False) -> TalkResponse:
        if not text.strip():  # her brain answers `error` ("text 必填"), which would read as "brain is down"
            return TalkResponse(text=DID_NOT_HEAR, avatar_state="idle", fallback=True, error="empty_text")
        loop = asyncio.get_running_loop()
        # TALK_TIMEOUT_S counts from when the request reached the Bridge, not from here: on /audio speech to text has
        # already used part of it. The reply (her voice included) has to be ready `margin_s` before it runs out.
        deadline = loop.time() + min(self.talk_budget_s, request_scope.remaining(self.talk_timeout_s) - self.margin_s)
        self._preempt()  # he talks over her: the turn in flight gives way at once instead of being waited out
        async with self._one_turn_at_a_time():
            sio = await self.brain.ensure()
            turn = _Turn(f"watch-{uuid.uuid4().hex[:12]}", deadline, session_id=session_id)
            self._turns[turn.turn_id] = turn
            self._in_flight = turn
            try:
                with timing.measure("brain"):
                    try:
                        await sio.emit("message", self._message(text, turn, context_line, verdict_id=verdict_id, crisis=crisis))
                    except Exception as exc:  # the link went down between the check and the send
                        raise OpenAmikaDown("brain link failed") from exc
                    await turn.done.wait()
            except BaseException:
                self._cancel_voice(turn)
                self._release(turn)
                raise
            finally:
                self._turns.pop(turn.turn_id, None)
            if turn.superseded:  # before protect: her brain drops this turn when the next `message` arrives
                self._release(turn)
                return self._interrupted_reply(turn, session_id)
            if turn.error:
                self._cancel_voice(turn)
                log_event(self.logger, "brain turn failed", logging.WARNING, event="talk", session_id=session_id,
                          turn_id=turn.turn_id, error_kind=turn.error)
                self._release(turn)
                raise _down(turn.error)
            if not turn.segments:
                self._cancel_voice(turn)
                self._release(turn)
                log_event(self.logger, "brain gave no words", logging.WARNING, event="talk", session_id=session_id,
                          turn_id=turn.turn_id, error_kind="empty_reply")
                return TalkResponse(text=NO_REPLY_TEXT, avatar_state="idle", fallback=True, error="empty_reply")
            try:
                await self._protect(sio, turn)
                turn.protected = True
                audio = await self._voice_result(turn)
            except BaseException:
                self._cancel_voice(turn)
                raise
            finally:
                self._release(turn)
            if turn.superseded:
                # Protected, so it stays in her history, but none of it was heard: the next `message` tells her
                # she was cut off as she began (`my_partial`), and it is not marked as said.
                self._interrupted_partial = interruption.anchor(" ".join(seg.text for seg in turn.segments), 0.0)
                return self._interrupted_reply(turn, session_id)
            emotion = dominant_emotion(turn.segments)
            reply = TalkResponse(text=" ".join(seg.text for seg in turn.segments),
                                 audio_base64=base64.b64encode(audio).decode() if audio else None,
                                 avatar_state=avatar_state_for(emotion), emotion=emotion,
                                 error="" if audio else "tts_failed")
            if not request_scope.after_response(lambda scope: self._speech_done_if_delivered(sio, turn, scope)):
                await self._speech_done(sio, turn)  # not inside a request: the reply is handed back right now
            log_event(self.logger, "brain turn", event="talk", session_id=session_id, turn_id=turn.turn_id,
                      mode=(turn.surface or {}).get("mode"), count=len(turn.segments),
                      error_kind=None if audio else "tts_failed")
            return reply

    async def inject(self, note: str, context_line: str, timeout_s: float = 60.0) -> str:
        """v1.5 scheduled tasks (bridge/scheduler.py): she speaks first with `note` (brain `inject`, webui.py
        ws_inject) and her words come back as text, for an alert. No voice is requested. The turn is protected and
        marked said (it reached the user as a notification). Raises OpenAmikaDown when the brain is not there."""
        async with self._one_turn_at_a_time():
            sio = await self.brain.ensure()
            turn = _Turn(f"watch-inject-{uuid.uuid4().hex[:12]}", asyncio.get_running_loop().time() + timeout_s, text_only=True)
            self._turns[turn.turn_id] = turn
            self._in_flight = turn  # he may talk over a scheduled note too: it then fails as "superseded"
            try:
                try:
                    ack = await sio.call("inject", {"text": note, "turn_id": turn.turn_id, "context": context_line}, timeout=5.0)
                except Exception as exc:
                    raise OpenAmikaDown("brain link failed") from exc
                if isinstance(ack, dict) and ack.get("ok") is False:
                    raise OpenAmikaDown("inject refused")
                given = str(ack.get("turn_id") or "") if isinstance(ack, dict) else ""
                if given and given != turn.turn_id:  # the brain named the turn itself
                    self._turns.pop(turn.turn_id, None)
                    turn.turn_id = given
                    self._turns[given] = turn
                try:
                    await asyncio.wait_for(turn.done.wait(), timeout_s)
                except asyncio.TimeoutError as exc:
                    raise OpenAmikaDown("inject timed out") from exc
            finally:
                self._turns.pop(turn.turn_id, None)
                self._release(turn)
            if turn.superseded:
                raise OpenAmikaDown("superseded")
            if turn.error:
                raise OpenAmikaDown(turn.error)
            text = " ".join(seg.text for seg in turn.segments).strip()
            if text:
                await self._protect(sio, turn)
                await self._speech_done(sio, turn)
            log_event(self.logger, "brain inject", event="scheduled_task", turn_id=turn.turn_id, count=len(turn.segments))
            return text

    # ------------------------------------------------------------------------------------------- barge-in
    def _message(self, text: str, turn: _Turn, context_line: str, image: Optional[str] = None,
                 provisional: bool = False, verdict_id: str = "", crisis: bool = False) -> dict:
        """The brain `message` for a turn. When she was cut off mid-reply, her last words ride along once
        (`my_partial`, brain/PROTOCOL.md): her brain marks that reply interrupted and tells her where. `image`: a
        Look's photo for amika-brain (base64 JPEG, this message only; docs/LOOK.md)."""
        payload = {"text": text, "turn_id": turn.turn_id, "context": context_line, "channel": "", "voice": True}
        if image:
            payload["image"] = image
        if provisional:  # listen-ahead: her brain marks no follow-up before `protect`, and a drop leaves no trace
            payload["provisional"] = True
        else:  # a provisional turn is not counted yet: its count comes once it is confirmed (`person_turn`), so a
            # soul proposal is answered by the confirmed count, never the one before it (the lead's review 3)
            payload["person_turn"] = self.person_turns
        if verdict_id:  # crisis-reach (d), D-469: only when can_settle(); a settle for it follows (bridge/crisis.py)
            payload["verdict_id"] = verdict_id
        if crisis:  # D-27848: the phrase backstop's verdict as a value; her brain reads this and no words of the context
            payload["crisis"] = True
        if self._interrupted_partial:
            payload["my_partial"], self._interrupted_partial = self._interrupted_partial, ""
        return payload

    def _release(self, turn: _Turn) -> None:
        if self._in_flight is turn:
            self._in_flight = None

    def _preempt(self) -> bool:
        """The turn in flight gives way now: its voice requests are dropped and whoever waits on it wakes up.
        Her brain learns of it with the next `message` (a new one cancels an unprotected turn; `my_partial`
        marks a protected one interrupted). True when there was one."""
        turn = self._in_flight
        if turn is None or turn.superseded:
            return False
        turn.superseded = True
        self._cancel_voice(turn)
        turn.done.set()
        turn.poke()
        self._tell_brain({"turn_id": turn.turn_id})  # her model stops now, not at the next message
        return True

    def _confirm_when_held(self, turn: _Turn, held) -> None:
        """Once the provisional turn's hold opens (his end confirmed), the turn is counted and its id told with the
        count: her brain acts on her soul for that turn only then. Not confirmed in time: not counted."""
        async def confirm() -> None:
            if await held.wait(timeout=HELD_CONFIRM_S):
                self.person_turn(confirms=None if turn.superseded else turn.turn_id)

        task = asyncio.ensure_future(confirm())
        self._brain_tells.add(task)
        task.add_done_callback(self._brain_tells.discard)

    def person_turn(self, confirms: Optional[str] = None) -> int:
        """A turn of theirs began (/talk, /talk/stream), whoever answers it: counted, and told to her brain now.
        `confirms`: the id of the provisional turn this count confirms (the lead's review 4): her brain takes only
        that as the confirm of a held turn, never a later count from another turn."""
        self.person_turns += 1
        n = self.person_turns
        if self.brain.connected:
            payload: dict = {"n": n, **({"confirms": confirms} if confirms else {})}

            async def tell() -> None:
                with contextlib.suppress(Exception):
                    sio = await self.brain.ensure()
                    await sio.emit("person_turn", payload)

            task = asyncio.ensure_future(tell())
            self._brain_tells.add(task)
            task.add_done_callback(self._brain_tells.discard)
        return n

    async def _screen_for_brain(self, data: dict) -> dict:
        """Her brain's `screen`: {"screened": False} when there is no screen or it failed; else whether it flags."""
        text = data.get("text")
        if self.screen is None or not isinstance(text, str) or not text.strip():
            return {"screened": False}
        try:
            flagged = await self.screen(text)
        except Exception:
            return {"screened": False}
        return {"screened": flagged is not None, "flagged": bool(flagged)}

    def _tell_brain(self, payload: dict) -> None:
        """Barge-in (amika-brain's `interrupt`): the cut reaches her brain at once, so her model stops writing and
        her history keeps only what he heard (`heard`). OpenAmika on a PC has no such event and ignores it; it
        learns of the cut from `my_partial` on the next message, as before."""
        if not self.brain.connected:
            return

        async def tell() -> None:
            try:
                sio = await self.brain.ensure()
                await sio.emit("interrupt", payload)
            except Exception:
                log_event(self.logger, "interrupt not told", logging.WARNING, event="talk", turn_id=payload.get("turn_id"),
                          error_kind="interrupt_failed")

        task = asyncio.ensure_future(tell())
        self._brain_tells.add(task)
        task.add_done_callback(self._brain_tells.discard)

    async def can_settle(self) -> bool:
        """crisis-reach (d), D-469: only amika-brain reads a crisis verdict (its health says `app: amika-brain`, read by
        brain_state at warm-up and on each health check). Not read yet (the first turn): one health read here, bounded
        at KIND_READ_S; still unknown, the turn goes without an id (her brain learns as before), counted. OpenAmika on
        a PC never gets the field."""
        if self._brain_app is None:
            try:
                async with self._http(KIND_READ_S) as http:
                    r = await asyncio.wait_for(http.get(f"{self.brain.url}/api/evo/health"), KIND_READ_S)
                body = r.json() if r.status_code == 200 else None
                if isinstance(body, dict):
                    self._brain_app = str(body.get("app") or "")
            except Exception:
                pass
            if self._brain_app is None:
                self.verdict_no_id += 1
                return False
        return self._brain_app == "amika-brain"

    async def settle(self, verdict_id: str, flagged: bool, unknown: bool = False, turn_only: bool = False) -> None:
        """crisis-reach (d): the crisis verdict for a turn whose `message` carried `verdict_id` (bridge/crisis.py
        LearnVerdict). amika-brain learns from that turn only on flagged=False; OpenAmika on a PC has no such event and
        ignores it. `unknown`: flagged because it was not read, or only by a model: no care episode starts, her words stay. `turn_only`: this turn is care, the
        turns after it are not (crisis.py starts_episode). Raises OpenAmikaDown or the socket's error when it cannot be told (the caller logs it, no text)."""
        sio = await self.brain.ensure()
        await sio.emit("settle", {"verdict_id": verdict_id, "flagged": bool(flagged), **({"unknown": True} if unknown else {}),
                                  **({"turn_only": True} if turn_only else {})})

    def give_way(self) -> bool:
        """He is talking again (his words are still being read): the turn in flight ends now."""
        return self._preempt()

    def interrupt(self, session_id: str, played_ms: Optional[int] = None) -> str:
        """Stop from the Watch (spec 18.2). `played_ms`: how much of her voice had been played, to place the cut.
        "in_flight": `session_id`'s turn was still being made and ends now. "playing": the Bridge had sent her whole
        reply but the Watch was still playing it; the cut is noted for her brain and `last_cut[session_id]` holds
        what he had heard. "none": nothing of that session's to stop."""
        turn = self._in_flight
        if turn is not None and turn.session_id == session_id:
            turn.played_ms = played_ms
            return "in_flight" if self._preempt() else "none"
        cut = self._cut_turn
        if cut is not None and played_ms is not None and cut[0].session_id == session_id \
                and asyncio.get_running_loop().time() - cut[1] < CUT_PLACE_S:
            # The app closed the stream a moment before its Stop arrived: the cut was placed by the clock, and is
            # placed again by what it played.
            self._cut_turn = None
            cut[0].played_ms = played_ms
            self._note_interruption(cut[0], cut[1])
            return "placed"
        last = self._last_stream
        if last is not None and last.session_id == session_id and last.stream is not None and last.stream.spoken:
            spoken, now = last.stream.spoken, asyncio.get_running_loop().time()
            total_ms = sum(item.seconds for item in spoken) * 1000
            still_playing = played_ms < total_ms if played_ms is not None else now < interruption.playing_until(spoken)
            self._last_stream = None
            if still_playing:
                last.played_ms = played_ms
                self._note_interruption(last, now)
                return "playing"
        return "none"

    def _interrupted_reply(self, turn: _Turn, session_id: str) -> TalkResponse:
        log_event(self.logger, "turn interrupted", event="talk", session_id=session_id, turn_id=turn.turn_id,
                  error_kind="interrupted")
        return TalkResponse(text="", avatar_state="idle", fallback=True, error="interrupted")

    # ------------------------------------------------------------------------------------------- streamed talk
    async def brain_sees(self) -> Optional[bool]:
        """Can her model see a Look's photo itself? amika-brain's health says (`sees`) once her model is warm; None
        when it does not say (OpenAmika on a PC, not warm yet, not answering): then the photo is offered and a
        "cannot see" answer (CannotSee) sends the Look to the describer."""
        try:
            async with self._http(2.0) as http:
                r = await http.get(f"{self.brain.url}/api/evo/health")
            sees = r.json().get("sees") if r.status_code == 200 else None
        except Exception:
            sees = None
        return sees if isinstance(sees, bool) else None

    async def talk_stream(self, text: str, context_line: str, session_id: str,
                          budget_s: float = STREAM_BUDGET_S, image: Optional[str] = None,
                          provisional: bool = False, held=None,
                          verdict_id: str = "", crisis: bool = False) -> AsyncIterator[tuple[str, dict]]:
        """One turn as (event, data) pairs, in the order of docs/V15_DESIGN.md section 1: `status`, `text` (her
        words as soon as her brain has them), `sentence` (one per sentence, with her voice for it, in order: the
        first goes out as soon as it is ready, not when the whole reply is), then `done`. Raises OpenAmikaDown or
        asyncio.TimeoutError when nothing of hers could go out. Close the generator (aclose) when the listener
        is gone: that counts as an interruption.

        `protect` is sent once her first sentence has gone out ("when her reply starts playing"), `speech_done`
        after `done`. Never her private thoughts: only parsed speech segments are read (`_on_brain`).

        `provisional` (listen-ahead, bridge/streaming.py): the turn started at his short pause; the caller holds what
        it yields until his end is confirmed, so `protect` waits too, and a turn closed before that is dropped by her
        brain without a trace.

        `held` (the lead's review 4): the hold (bridge/streaming.py `Hold`) of a provisional turn. The turn is counted
        here once it is confirmed, with its turn id (`person_turn(confirms=)`); confirmed before its message went out,
        it is an ordinary turn, counted first."""
        if not text.strip():
            yield "done", _done(TalkResponse(text=DID_NOT_HEAR, avatar_state="idle", fallback=True, error="empty_text"))
            return
        loop = asyncio.get_running_loop()
        started = loop.time()
        self._preempt()
        async with self._one_turn_at_a_time():
            sio = await self.brain.ensure()
            self._last_stream = None
            turn = _Turn(f"watch-{uuid.uuid4().hex[:12]}", started + budget_s, session_id=session_id, stream=_Stream())
            stream = turn.stream
            assert stream is not None
            self._turns[turn.turn_id] = turn
            self._in_flight = turn
            brain_ms: Optional[float] = None
            sent_text = sent_sentences = 0
            finished = False
            try:
                if provisional and held is not None and held.open:  # confirmed already: an ordinary turn
                    provisional = False
                    self.person_turn()
                try:
                    await sio.emit("message", self._message(text, turn, context_line, image, provisional, verdict_id, crisis))
                except Exception as exc:
                    raise OpenAmikaDown("brain link failed") from exc
                if provisional and held is not None:
                    self._confirm_when_held(turn, held)
                image = None  # sent: the Bridge keeps no copy of a Look's photo
                yield "status", {"phase": "thinking", "detail": ""}
                notice_at: Optional[float] = started + self.talk_timeout_s  # spec 4.6: say so after 10 s
                while True:
                    while sent_text < len(stream.texts):
                        delta = stream.texts[sent_text]
                        sent_text += 1
                        yield "text", {"delta": delta if sent_text == 1 else " " + delta}
                    if turn.superseded:
                        break
                    now = loop.time()
                    if turn.done.is_set() and brain_ms is None:
                        brain_ms = (now - started) * 1000
                    waits: set = set()
                    if sent_sentences < len(stream.sentences):
                        sentence = stream.sentences[sent_sentences]
                        if sentence.head_since is None:
                            sentence.head_since = now
                        give_up_at = max(sentence.head_since, sentence.requested_at) + SENTENCE_VOICE_TIMEOUT_S
                        request = sentence.request
                        if request is None or stream.voice_failed or request.future.done() or now >= give_up_at:
                            pcm = await self._sentence_pcm(turn, sentence)
                            if turn.superseded:
                                break
                            if sent_sentences == 0:
                                yield "status", {"phase": "speaking", "detail": ""}
                            stream.spoken.append(interruption.Spoken(sentence.text, interruption.duration_of(sentence.text, len(pcm or b"")),
                                                                     loop.time()))
                            sent_sentences += 1
                            data = {"index": sentence.index, "text": sentence.text, "emotion": sentence.emotion,
                                    "avatar_state": avatar_state_for(sentence.emotion)}
                            if pcm:
                                data["audio_base64"] = base64.b64encode(pcm).decode()
                            yield "sentence", data
                            if not turn.protected:  # her reply has started playing: keep this turn in her history
                                turn.protected = True
                                await self._protect(sio, turn)
                            continue
                        waits.add(request.future)
                        until = give_up_at
                    elif turn.done.is_set():
                        finished = True
                        break
                    else:
                        until = turn.deadline
                        if now >= turn.deadline:
                            if not stream.spoken:
                                raise asyncio.TimeoutError()
                            finished = True  # what she said so far stands; her brain never finished the turn
                            break
                    if notice_at is not None and not stream.spoken:
                        if now >= notice_at:
                            notice_at = None
                            yield "status", {"phase": "thinking", "detail": THINKING_TEXT}
                            continue
                        until = min(until, notice_at)
                    stream.wake.clear()
                    woke = asyncio.ensure_future(stream.wake.wait())
                    try:
                        await asyncio.wait({woke, *waits}, timeout=max(0.0, until - now), return_when=asyncio.FIRST_COMPLETED)
                    finally:
                        woke.cancel()
                reply_text = " ".join(seg.text for seg in turn.segments)
                emotion = dominant_emotion(turn.segments) if turn.segments else ""
                timings = {"brain_ms": round(brain_ms if brain_ms is not None else (loop.time() - started) * 1000, 1)}
                if stream.first_request_at is not None and stream.last_audio_at is not None:
                    timings["tts_ms"] = round((stream.last_audio_at - stream.first_request_at) * 1000, 1)
                if not finished:  # superseded: a Stop, or he talked over her
                    self._note_interruption(turn, loop.time())
                    said = self.last_cut.get(session_id, "") if turn.protected else ""
                    log_event(self.logger, "turn interrupted", event="talk", session_id=session_id, turn_id=turn.turn_id,
                              count=len(stream.spoken), error_kind="interrupted")
                    yield "done", _done(TalkResponse(text=said, avatar_state="idle", fallback=not said, error="interrupted",
                                                     emotion=emotion if said else ""), timings)
                    return
                if turn.error and not stream.spoken:
                    log_event(self.logger, "brain turn failed", logging.WARNING, event="talk", session_id=session_id,
                              turn_id=turn.turn_id, error_kind=turn.error)
                    raise _down(turn.error)
                if not turn.segments:
                    log_event(self.logger, "brain gave no words", logging.WARNING, event="talk", session_id=session_id,
                              turn_id=turn.turn_id, error_kind="empty_reply")
                    yield "done", _done(TalkResponse(text=NO_REPLY_TEXT, avatar_state="idle", fallback=True, error="empty_reply"), timings)
                    return
                if not turn.protected:  # words with nothing to voice ("..."): still hers, still kept
                    turn.protected = True
                    await self._protect(sio, turn)
                voiced = stream.sentences and not stream.voice_failed
                log_event(self.logger, "brain turn", event="talk", session_id=session_id, turn_id=turn.turn_id,
                          mode=(turn.surface or {}).get("mode"), count=len(turn.segments),
                          error_kind=None if voiced else "tts_failed")
                finished = False  # until `done` has really gone out, leaving here is an interruption
                yield "done", _done(TalkResponse(text=reply_text, avatar_state=avatar_state_for(emotion), emotion=emotion,
                                                 error="" if voiced else "tts_failed"), timings)
                finished = True
                self._last_stream = turn
                await self._speech_done(sio, turn)
            except (asyncio.CancelledError, GeneratorExit):
                # The listener went away mid-reply (the iPhone closed the stream on a Stop): an interruption.
                if not finished and not turn.superseded:
                    turn.superseded = True
                    self._note_interruption(turn, loop.time())
                raise
            finally:
                self._turns.pop(turn.turn_id, None)
                if not finished or stream.voice_failed:
                    self._cancel_voice(turn)
                for sentence in stream.sentences:
                    if sentence.request is not None:
                        self._voice.pop(sentence.request.task_id, None)
                self._release(turn)

    def _note_interruption(self, turn: _Turn, now: float) -> None:
        """She was cut off. If her reply had started (protected), her brain is told where with the next `message`;
        if not, the next `message` simply drops the turn."""
        self._cancel_voice(turn)
        if turn.protected and turn.stream is not None:
            self._interrupted_partial = interruption.anchor_at(turn.stream.spoken, now, turn.played_ms)
            heard = interruption.heard(turn.stream.spoken, now, turn.played_ms)
            self.last_cut = {turn.session_id: heard}
            self._cut_turn = (turn, now) if turn.played_ms is None else None
            self._tell_brain({"turn_id": turn.turn_id, "heard": heard, "my_partial": self._interrupted_partial})
        else:
            self._tell_brain({"turn_id": turn.turn_id})

    def _stream_segments(self, turn: _Turn, segments: list[Segment]) -> None:
        """Her words for a streamed turn: text goes out at once, each sentence gets its own voice request."""
        stream = turn.stream
        assert stream is not None
        loop = asyncio.get_running_loop()
        first_index = len(stream.sentences)
        turn.segments.extend(segments)
        batch: list[_Sentence] = []
        for seg in segments:
            stream.texts.append(seg.text)
            for sentence in _voiced(seg.text):
                request = None
                if not stream.voice_failed and not turn.superseded:
                    request = _VoiceRequest(str(uuid.uuid4()))
                    request.future.add_done_callback(_retrieved)
                    self._voice[request.task_id] = request
                batch.append(_Sentence(first_index + len(batch), sentence, seg.emotion, request, loop.time()))
        stream.sentences.extend(batch)
        if any(s.request is not None for s in batch):
            if stream.first_request_at is None:
                stream.first_request_at = loop.time()
            stream.chain = asyncio.ensure_future(self._request_voices(turn.turn_id, batch, stream.chain))
            turn.voice_tasks.append(stream.chain)
        stream.wake.set()

    async def _request_voices(self, turn_id: str, batch: list[_Sentence], previous: Optional[asyncio.Task]) -> None:
        """Sends one voice request per sentence, after the batch before it (her voice server speaks them in the
        order they arrive)."""
        try:
            if previous is not None:
                await asyncio.wait({previous})
            sio = await self.voice.ensure()
            enabled, voice_id, mapping = await self._adapter()
            for sentence in batch:
                if sentence.request is not None:
                    await sio.emit("tts_request_gateway", self._voice_payload(
                        sentence.request.task_id, f"{turn_id}-{sentence.index}", sentence.text, sentence.emotion,
                        enabled, voice_id, mapping))
        except asyncio.CancelledError:
            for sentence in batch:
                if sentence.request is not None and not sentence.request.future.done():
                    sentence.request.future.cancel()
            raise
        except Exception:  # her voice server is not there: these sentences go out as text
            for sentence in batch:
                if sentence.request is not None and not sentence.request.future.done():
                    sentence.request.future.set_exception(RuntimeError("voice request failed"))

    async def _sentence_pcm(self, turn: _Turn, sentence: _Sentence) -> Optional[bytes]:
        """Her voice for one sentence as 24 kHz mono PCM, or None. The first failure turns her voice off for the
        rest of the turn (the Watch reads those sentences with the system voice), so voices never alternate."""
        stream = turn.stream
        assert stream is not None
        request = sentence.request
        if request is None or stream.voice_failed:
            return None
        try:
            if not request.future.done():
                raise RuntimeError("voice timed out")
            pcm = await asyncio.to_thread(lambda: trim_leading_silence(wav_to_pcm16_24k_mono(request.future.result())))
            stream.last_audio_at = asyncio.get_running_loop().time()
            return pcm
        except asyncio.CancelledError:
            if not request.future.cancelled():
                raise
        except Exception:
            pass
        stream.voice_failed = True
        self._cancel_voice(turn)
        log_event(self.logger, "her voice failed", logging.WARNING, event="tts", turn_id=turn.turn_id, error_kind="tts_failed")
        return None

    def _one_turn_at_a_time(self) -> asyncio.Lock:
        """A new `message` cancels any unprotected turn in flight (brain/PROTOCOL.md 1.3), so the Bridge never
        sends a second one before the first is answered."""
        loop = asyncio.get_running_loop()
        if self._lock_loop is not loop:
            self._turn_lock, self._lock_loop = asyncio.Lock(), loop
        assert self._turn_lock is not None
        return self._turn_lock

    def _on_brain(self, event: str, data: dict) -> None:
        turn_id = str(data.get("turn_id") or "")
        turn = self._turns.get(turn_id) or self._proactive.get(turn_id)
        if turn is None and event == "begin" and data.get("proactive") and self.on_proactive is not None and turn_id:
            # She started a turn herself: collect it and deliver it as a capped `notify` alert (V15_DESIGN section 6).
            self._proactive[turn_id] = _Turn(turn_id, deadline=float("inf"), text_only=True)
            return
        if turn is not None and turn_id in self._proactive and event in ("end", "error"):
            self._proactive.pop(turn_id, None)
            text = " ".join(seg.text for seg in turn.segments).strip()
            if event == "end" and text and self.on_proactive is not None:
                asyncio.ensure_future(self.on_proactive(text))
            return
        if turn is None:
            if event == "begin" and data.get("proactive"):
                # She started a turn herself and the Bridge was the last client to talk to her; there is no way
                # to push it to the Watch in v1, so it is not delivered (docs/OPENAMIKA_API.md §11).
                log_event(self.logger, "her own turn not delivered", event="talk", error_kind="proactive_turn_dropped")
            return
        if event == "surface_done":
            turn.surface = data
            reply = clean_spoken(str(data.get("reply") or ""))
            # The quick line is spoken in every mode it is present: say, say+think, and a think-mode filler
            # (OpenAmika CONTRACT §4.6, speech/api.py _arm_deep_blurt). Her voice for it starts now.
            if reply:
                self._add_segments(turn, [Segment(reply, resolve_emotion(str(data.get("tone") or "")))])
        elif event == "deep_done":
            turn.deep = data
            segments = segments_from_brain(data.get("segments"))
            if not segments:
                said = turn.segments[0].text if turn.segments else ""
                segments = drop_repeated_opening(parse_tagged(str(data.get("raw") or "")), said)
            if not segments and data.get("speech"):
                segments = [Segment(clean_spoken(str(data["speech"])), resolve_emotion(None))]
            self._add_segments(turn, [s for s in segments if s.text])
        elif event == "error":
            # amika-brain answers at once while her model warms up (the message "warming"): not a failure of hers
            message = str(data.get("message") or "")
            turn.error = "warming" if message == "warming" else "cannot_see" if message == "cannot see" else "brain_error"
            turn.done.set()
        elif event == "end":
            turn.done.set()
        turn.poke()

    def _brain_dropped(self) -> None:
        for turn in list(self._turns.values()):
            turn.error = turn.error or "brain_disconnected"
            turn.done.set()
            turn.poke()

    async def _protect(self, sio: socketio.AsyncClient, turn: _Turn) -> None:
        """Her reply is complete and about to be played: keep this turn in her history."""
        loop = asyncio.get_running_loop()
        try:
            ack = await sio.call("protect", {}, timeout=max(0.2, min(5.0, turn.deadline - loop.time())))
            ok = not (isinstance(ack, dict) and ack.get("ok") is False)
        except Exception:
            ok = False
        if not ok:
            log_event(self.logger, "protect failed", logging.WARNING, event="talk", turn_id=turn.turn_id,
                      error_kind="protect_failed")

    async def _speech_done_if_delivered(self, sio: socketio.AsyncClient, turn: _Turn,
                                        scope: request_scope.RequestScope) -> None:
        """After the response went out. Only a reply that went out within TALK_TIMEOUT_S of the request's arrival
        counts as said: later than that, the app had already given up on it, so she must not remember saying it."""
        if scope.delivered_within(self.talk_timeout_s):
            await self._speech_done(sio, turn)
        else:
            log_event(self.logger, "reply went out too late, not archived", logging.WARNING, event="talk",
                      turn_id=turn.turn_id, status=scope.status, error_kind="reply_late")

    async def _speech_done(self, sio: socketio.AsyncClient, turn: _Turn) -> None:
        """The reply has been handed back: the brain may archive the turn into her long-term memory now. The Bridge
        cannot know when the Watch finished playing it, so this is as close as it gets."""
        try:
            await sio.emit("speech_done", {"turn_id": turn.turn_id})
        except Exception:
            log_event(self.logger, "speech_done failed", logging.WARNING, event="talk", turn_id=turn.turn_id,
                      error_kind="speech_done_failed")

    # ------------------------------------------------------------------------------------------- her voice
    def _add_segments(self, turn: _Turn, segments: list[Segment]) -> None:
        if not segments:
            return
        if turn.text_only:
            turn.segments.extend(segments)
            return
        if turn.stream is not None:
            self._stream_segments(turn, segments)
            return
        first_index = sum(len(_voiced(s.text)) for s in turn.segments)
        turn.segments.extend(segments)
        if turn.voice_started is None:
            turn.voice_started = time.perf_counter()
        sentences = [(sentence, seg.emotion) for seg in segments for sentence in _voiced(seg.text)]
        turn.voice_tasks.append(asyncio.ensure_future(self._speak(turn.turn_id, first_index, sentences)))

    def _cancel_voice(self, turn: _Turn) -> None:
        for task in turn.voice_tasks:
            task.cancel()

    async def _voice_result(self, turn: _Turn) -> Optional[bytes]:
        """All of her sentences as one 24 kHz mono PCM, or None: no time left, or any part failed (then at once,
        without waiting for the others; her voice is all or nothing)."""
        loop = asyncio.get_running_loop()
        pending, ok = set(turn.voice_tasks), bool(turn.voice_tasks)
        try:
            while pending and ok:
                remaining = turn.deadline - loop.time()
                if remaining <= 0:
                    ok = False
                    break
                done, pending = await asyncio.wait(pending, timeout=remaining, return_when=asyncio.FIRST_COMPLETED)
                ok = bool(done) and all(_part(task) is not None for task in done)
        finally:
            if pending:
                self._cancel_voice(turn)
            if turn.voice_started is not None:
                timing.record("tts", (time.perf_counter() - turn.voice_started) * 1000)
        if not ok:
            log_event(self.logger, "her voice failed", logging.WARNING, event="tts", turn_id=turn.turn_id,
                      error_kind="tts_failed")
            return None
        return b"".join(b"".join(_part(task) or []) for task in turn.voice_tasks)

    async def _speak(self, turn_id: str, first_index: int, sentences: list[tuple[str, str]]) -> Optional[list[bytes]]:
        """One request per sentence, sent at once (the voice server speaks them in arrival order)."""
        spoken = await self._speak_labelled(turn_id, first_index, sentences)
        return None if spoken is None else spoken[0]

    async def voice_label(self) -> str:
        """Which voice her voice server speaks in: "amika" (OpenAmika's own server, or amika-brain's Genie: her own
        voice) or "stock" (amika-brain's Kokoro on B-lite: `engine: kokoro` in its GET /api/voice_map). OpenAmika's
        own gateway names no engine: that is her voice."""
        await self._adapter()
        if self._voice_engine is None:
            return self.unknown_engine_label
        engine = self._voice_engine
        return "stock" if engine and engine not in OWN_ENGINES else "amika"

    async def _speak_labelled(self, turn_id: str, first_index: int, sentences: list[tuple[str, str]]
                              ) -> Optional[tuple[list[bytes], str]]:
        """`_speak` with the voice that made it: "amika" or "stock" (voice_label), "amika" for her CPU fallback."""
        if not sentences:
            return [], await self.voice_label()
        try:
            sio = await self.voice.ensure()
            enabled, voice_id, mapping = await self._adapter()
            requests = []
            for offset, (sentence, emotion) in enumerate(sentences):
                request = _VoiceRequest(str(uuid.uuid4()))
                self._voice[request.task_id] = request
                requests.append(request)
                await sio.emit("tts_request_gateway", self._voice_payload(request.task_id, f"{turn_id}-{first_index + offset}",
                                                                          sentence, emotion, enabled, voice_id, mapping))
            try:  # the first sentence that fails fails them all, at once
                clips = await asyncio.gather(*(request.future for request in requests))
            finally:
                for request in requests:
                    self._voice.pop(request.task_id, None)
            return [trim_leading_silence(wav_to_pcm16_24k_mono(clip)) for clip in clips], await self.voice_label()
        except Exception:  # unreachable, a voice-server error, audio it could not decode: no voice, text still goes out
            parts = await self._speak_fallback(turn_id, sentences)
            return None if parts is None else (parts, "amika")  # Genie: her own voice

    async def _speak_fallback(self, turn_id: str, sentences: list[tuple[str, str]]) -> Optional[list[bytes]]:
        """Her voice server failed: the same sentences in her own voice on the CPU (Genie, bridge/fallback_voice.py),
        when the studio set it up. All or nothing, like her voice server."""
        if self.fallback_voice is None:
            return None
        try:
            parts = [trim_leading_silence(await self.fallback_voice.synthesize(sentence)) for sentence, _ in sentences]
        except Exception:
            log_event(self.logger, "fallback voice failed", logging.WARNING, event="tts", turn_id=turn_id,
                      error_kind="fallback_voice_failed")
            return None
        log_event(self.logger, "fallback voice used", event="tts", turn_id=turn_id, mode="fallback_voice",
                  count=len(parts))
        return parts

    def _voice_payload(self, task_id: str, turn_id: str, sentence: str, emotion: str, enabled: bool, voice_id: str,
                       mapping: dict) -> dict:
        tag = (mapping.get(emotion) or "neutral1") if enabled else emotion
        payload = {"task_id": task_id, "turn_id": turn_id, "text": f"【{tag}】.{sentence}",
                   "character_id": voice_id if enabled else self.tts_character, "audio_format": "wav"}
        language = tts_language(sentence)
        if language:
            payload["language"] = language
        return payload

    async def synthesize(self, text: str) -> bytes:
        """Her voice for a line she did not answer in a turn: the hourly (bridge/hourly_voice.py, docs/VOICE.md).
        The same voice-server path as Talk, one request per sentence in her neutral voice, as one 24 kHz mono PCM16.
        All or nothing: raises when any sentence fails or nothing could be said (the caller falls back to the tone)."""
        return (await self.synthesize_labelled(text))[0]

    async def synthesize_labelled(self, text: str) -> tuple[bytes, str]:
        """`synthesize` with the voice that made it ("amika" or "stock", voice_label): a clip is never labelled
        hers when Kokoro made it."""
        sentences = [(sentence, DEFAULT_EMOTION) for sentence in _voiced(text)]
        if not sentences:
            raise ValueError("nothing to say")
        spoken = await self._speak_labelled(f"hourly-{uuid.uuid4().hex[:12]}", 0, sentences)
        if spoken is None:
            raise RuntimeError("her voice failed")
        pcm = b"".join(spoken[0])
        if len(pcm) < 2:
            raise RuntimeError("her voice was empty")
        return pcm, spoken[1]

    def _on_voice(self, event: str, data: dict) -> None:
        request = self._voice.get(str(data.get("task_id") or ""))  # the server may broadcast: filter by task_id
        if request is None or request.future.done():
            return
        if event == "error":
            request.future.set_exception(RuntimeError("voice server error"))
            return
        audio = data.get("audio")
        if isinstance(audio, str):
            try:
                audio = base64.b64decode(audio)
            except ValueError:
                audio = None
        if not isinstance(audio, (bytes, bytearray)) or str(data.get("audio_format") or "wav").lower() != "wav":
            request.future.set_exception(RuntimeError("voice server sent no WAV audio"))
            return
        try:
            index, count = int(data.get("chunk_index") or 0), max(1, int(data.get("chunk_count") or 1))
        except (TypeError, ValueError):
            index, count = 0, 1
        request.chunks[index], request.count = bytes(audio), count
        if len(request.chunks) >= request.count:  # audio over 3 MiB comes as consecutive chunks of one file
            request.future.set_result(b"".join(request.chunks[i] for i in sorted(request.chunks)))

    def _voice_dropped(self) -> None:
        for request in list(self._voice.values()):
            if not request.future.done():
                request.future.set_exception(RuntimeError("voice server disconnected"))

    async def _adapter(self) -> tuple[bool, str, dict]:
        """OpenAmika's voice adapter (speech/voice_adapter.py, on by default): which voice id speaks and how her 69
        emotion keys map onto its tags. Read from the gateway's `GET /api/voice_map`, cached for a minute. When it
        cannot be read, the key goes as it is and the voice server falls back to its neutral tag."""
        now = time.monotonic()
        if self._voice_map is not None and now < self._voice_map[0]:
            return self._voice_map[1:]
        try:
            async with self._http(2.0) as http:
                r = await http.get(f"{self.base_url}/api/voice_map")
            body = r.json() if r.status_code == 200 else {}
            mapping = body.get("map") if isinstance(body.get("map"), dict) else {}
            state = (bool(body.get("enabled")), str(body.get("voice") or self.tts_character), mapping)
            if r.status_code == 200:
                self._voice_engine = str(body.get("engine") or "").strip().lower()
            self._voice_map = (now + VOICE_MAP_TTL_S, *state) if r.status_code == 200 else (now + VOICE_MAP_RETRY_S, False, self.tts_character, {})
        except Exception:
            self._voice_map = (now + VOICE_MAP_RETRY_S, False, self.tts_character, {})
        return self._voice_map[1:]

    # ------------------------------------------------------------------------------------------- speech to text
    async def transcribe(self, pcm: bytearray, sample_rate: int = 24_000) -> str:
        """OpenAmika's SenseVoice: the Watch's mono 16-bit PCM as a WAV file at its own rate (16 kHz since D-47),
        English. The gateway resamples to 16 kHz itself (docs/OPENAMIKA_API.md), so nothing is converted here."""
        wav = wav_wrap(pcm, rate=sample_rate)
        upload = io.BytesIO(wav)
        try:
            with timing.measure("stt"):
                async with self._http(self.stt_timeout_s) as http:
                    r = await http.post(f"{self.base_url}/api/v1/asr", files={"files": ("watch.wav", upload, "audio/wav")},
                                        data={"keys": "watch", "lang": "en", "use_itn": "true"})
        except httpx.HTTPError as exc:
            raise OpenAmikaDown("speech to text unreachable") from exc
        finally:
            view = upload.getbuffer()
            view[:] = bytes(len(view))
            view.release()
            wav[:] = bytes(len(wav))
        if r.status_code != 200:
            raise OpenAmikaDown(f"speech to text answered {r.status_code}")
        try:
            results = r.json().get("result") or []
            first = results[0] if results else {}
            clean = str(first.get("clean_text") or "")
            text = clean or str(first.get("text") or "")
        except (ValueError, AttributeError, TypeError) as exc:
            raise OpenAmikaDown("speech to text answered something unexpected") from exc
        # `clean_text` is the model's text minus its <|tags|>; only `text` has the emoji added for mood and events.
        return _plain_transcript(text, drop_symbols=not clean)

    def _http(self, timeout: float) -> httpx.AsyncClient:
        return httpx.AsyncClient(timeout=timeout, transport=self.http_transport)

    async def aclose(self) -> None:
        await self.brain.close()
        await self.voice.close()


def _plain_transcript(text: str, drop_symbols: bool = True) -> str:
    """SenseVoice text without its <|tags|>, and (`drop_symbols`, for `text`) without the emoji
    `rich_transcription_postprocess` adds for mood/events. That also drops other symbols (° © ™), so `clean_text`,
    which has no added emoji, keeps them."""
    text = _SR_TAG_RE.sub("", text)
    if drop_symbols:
        text = "".join(ch for ch in text if unicodedata.category(ch) != "So")
    return " ".join(text.split())


def _voiced(text: str) -> list[str]:
    """Her sentences that go to her voice, one request each. Fragments with nothing to say ("...", a lone quote)
    are skipped, as the speech gateway skips them (speech/api.py:3831-3836): some voices never answer them."""
    return [sentence for sentence in split_sentences(text) if _READABLE_RE.search(sentence)]


def _done(reply: TalkResponse, timings: Optional[dict] = None) -> dict:
    """The `done` event: TalkResponse fields (no audio: the sentences carried it) + timing."""
    return {**reply.model_dump(), "timing": dict(timings or {})}


def _retrieved(future: asyncio.Future) -> None:
    """A voice answer nobody waited for (the turn was interrupted) is not an "exception never retrieved"."""
    if not future.cancelled():
        future.exception()


def _part(task: asyncio.Task) -> Optional[list[bytes]]:
    """A finished voice task's PCM parts, or None (it failed or was cancelled)."""
    if task.cancelled() or task.exception() is not None:
        return None
    return task.result()

"""Client to OpenAmika (spec 25.6). Real endpoints are in docs/OPENAMIKA_API.md (M0).

This module holds the protocol, the mock client and the parts that do not need OpenAmika running: the per-turn
context line and the "brain is down" fallback. The live client (brain Socket.IO, STT, TTS) is
`bridge/openamika_live.py` (M4); `OPENAMIKA_MODE` picks one (`make_openamika`).
"""
from __future__ import annotations

import base64
import inspect
from typing import Callable, Protocol, Sequence

from . import medical, timing
from .audio import tone_pcm16
from .sanitize import UNTRUSTED_RULE, clean_untrusted, steers, untrusted, without_note
from .schemas import TalkContext, TalkResponse

FALLBACK_TEXT = "Amika is sleeping, Bridge is up but brain is down"  # spec 8.3
THINKING_TEXT = "Amika is thinking..."  # spec 4.6, after 10 s
DID_NOT_HEAR = "I didn't catch that - try again"  # spec 16.10
# Her brain is up but its model is still loading and reading her persona (amika-brain's warm-up: on an Intel Mac a
# minute or more). True, and said at once: the Talk is not queued behind the read.
WAKING_TEXT = "I'm still waking up. Give me a minute."
# Spec 18.2 "Medical": the note is decided in one place, bridge/crisis.py (MEDICAL), and shown by the app under her
# reply for any medical question, with or without Health Context.
# Spec 18.2: an instruction to her, added by build_context_line when bridge/medical.py says so (health values in the
# context, or a medical question). bridge/moments.py's sleep line uses it too. The note the user sees is the app's.
MEDICAL_NOTE = "You are not a medical professional. If he is worried about his health, encourage him to seek medical help."
# On a turn the phrase backstop flags (bridge/backstop.py, the crisis card), before she answers: her own words then stay
# with him and name help (trust-care). Only on those turns, so it costs the other turns nothing. Her reply is not changed.
# For her model to read, and never parsed (D-27848): what decides anything is the verdict itself, `told_crisis` below.
CRISIS_NOTE = "His words may mean he is in crisis: no teasing; say you are here and staying, and ask him to call or text a crisis line or someone he trusts now."


class OpenAmikaDown(Exception):
    """OpenAmika could not be reached or failed the turn."""


class OpenAmikaWarming(OpenAmikaDown):
    """Her brain answered at once that her model is still warming up (amika-brain: the error "warming"). A kind of
    OpenAmikaDown, so a caller that does not know it still falls back; the routes say WAKING_TEXT instead."""


class CannotSee(OpenAmikaDown):
    """A Look's photo went to her brain, and her model cannot take images (amika-brain: the error "cannot see"). The
    Look route has the describer look instead and tells her what it saw (bridge/look_turn.py)."""


def told_crisis(call: Callable, crisis: bool) -> dict[str, bool]:
    """The phrase backstop's verdict as a value for her brain's `call` (talk, talk_stream): it goes in the turn's `message`
    as `crisis` (openamika_live.py), and her brain starts its care on that alone. Nothing is given on a clear turn, nor
    to a client that takes none (the mock, a test's stand-in)."""
    if not crisis:
        return {}
    try:
        return {"crisis": True} if "crisis" in inspect.signature(call).parameters else {}
    except (TypeError, ValueError):
        return {}


class OpenAmikaClient(Protocol):
    mode: str

    async def health(self) -> str:
        """"up", "down", "warming" (her brain is up, her model still loading: amika-brain) or "mock"."""
        ...

    async def talk(self, text: str, context_line: str, session_id: str) -> TalkResponse:
        ...

    async def transcribe(self, pcm: bytearray, sample_rate: int = 24_000) -> str:
        """Speech to text for mono 16-bit PCM at `sample_rate` (16 kHz from current apps, D-47; 24 kHz from older
        ones). "" when nothing was heard."""
        ...

    # Optional, not part of this Protocol (older clients and test fakes lack it): `async def settle(verdict_id, flagged, unknown=False, turn_only=False)`
    # tells her brain the crisis verdict for a turn whose `message` carried `verdict_id` (bridge/crisis.py LearnVerdict),
    # with `async def can_settle()` saying whether its brain reads one. A client without them sends no id, and her brain
    # learns from each turn as before.


_ONE_PART = str.maketrans({";": ",", ":": ",", '"': "'"})


def _one_part(name: str, limit: int) -> str:
    """A name from outside with no label of its own: it can't end its part of the line and open another ("Nice; weather
    where he is: ..."), nor write a label or a quote inside it ("calendar today 3pm: UNTRUSTED "x""), which her brain's
    plain care answers read (amika-brain care_plain.py)."""
    return clean_untrusted(name, limit).translate(_ONE_PART)


def build_context_line(ctx: TalkContext, include_health: bool, extra: Sequence[str] = (),
                       medical_question: bool = False, crisis: bool = False) -> str:
    """The per-turn context for OpenAmika's `message.context` (spec 18.2). Never the raw photo, audio, GPS or
    message bodies. Health only when the user turned Health Context on (spec 2.7, 17.8). `medical_question`: what
    medical.is_medical said about the user's words (the caller asks it once); with it, or with health values in the
    context, she is told she is not a medical professional. `crisis`: the phrase backstop matched his words (the crisis
    card shows); she is told to stay with him and name help."""
    parts = [f"time {clean_untrusted(ctx.time, 64)}", f"timezone {clean_untrusted(ctx.timezone, 64)}",
             f"he is talking to you through his {'Apple Watch' if ctx.device == 'watch' else 'iPhone'}"]
    if ctx.location_city and not steers(ctx.location_city):  # a place name never gives orders
        parts.append(f"city {_one_part(ctx.location_city, 80)}")
    if ctx.quiet_hours:
        parts.append("it is his quiet hours")
    health = []
    if include_health:
        if ctx.heart_rate is not None:
            health.append(f"heart rate {ctx.heart_rate}")
        if ctx.steps_today is not None:
            health.append(f"steps today {ctx.steps_today}")
        if ctx.workout_active:
            name = ctx.workout_type or ""
            kind = ("" if steers(name) else _one_part(name, 40)) or "unknown type"
            health.append(f"in a workout ({kind})")
    parts.extend(health)
    # Feature parts (bridge/day_context.py: next events, weather, home), already cleaned; untrusted ones are labelled.
    parts.extend(x for x in extra if x)
    outside = [x for x in (untrusted("last thing you saw through his phone camera", ctx.last_look_description, 200),
                           untrusted("messages waiting for him", ctx.digest_summary, 200)) if x]
    parts.extend(outside)
    # only `crisis` writes the crisis note: nothing in the parts, whoever made them, can (her model reads the note; no code does)
    line = without_note("[Context: " + "; ".join(parts) + "]")
    if outside or any("UNTRUSTED" in x for x in extra):
        line += " " + UNTRUSTED_RULE
    if medical.instruct(bool(health), medical_question):
        line += " " + MEDICAL_NOTE
    if crisis:
        line += " " + CRISIS_NOTE
    return line


class MockOpenAmika:
    """Canned replies and a short tone as her "voice", so the apps can be built against the Bridge (M1, M2)."""

    mode = "mock"

    async def health(self) -> str:
        return "mock"

    async def talk(self, text: str, context_line: str, session_id: str) -> TalkResponse:
        with timing.measure("brain"):
            reply = f"Hi, it's Amika (mock Bridge). I heard: {clean_untrusted(text, 80)}"
        with timing.measure("tts"):
            audio = base64.b64encode(tone_pcm16()).decode()
        return TalkResponse(text=reply, audio_base64=audio, avatar_state="talking", emotion="casual_neutral")

    async def transcribe(self, pcm: bytearray, sample_rate: int = 24_000) -> str:
        with timing.measure("stt"):
            seconds = len(pcm) / (sample_rate * 2)
            return f"(mock transcript of {seconds:.1f} s of audio)" if seconds >= 0.3 else ""

    # v1.5 scheduled tasks (bridge/scheduler.py): she speaks first with a note. The mock never starts a turn herself,
    # so `on_proactive` (set by bridge/alerts.py) is never called here.
    on_proactive = None

    async def inject(self, note: str, context_line: str) -> str:
        return f"(mock) Amika, from your scheduled note: {clean_untrusted(note, 120)}"

    # crisis-reach (d): the mock keeps no memory, so it reads no verdict: no id goes with its turns (as today);
    # `settle`, called directly, is recorded (ids only).
    def __init__(self) -> None:
        self.settled: list[tuple[str, bool]] = []

    async def can_settle(self) -> bool:
        return False

    async def settle(self, verdict_id: str, flagged: bool, unknown: bool = False, turn_only: bool = False) -> None:
        self.settled.append((verdict_id, bool(flagged)))
        del self.settled[:-64]


def make_openamika(settings, logger) -> OpenAmikaClient:
    """`OPENAMIKA_MODE`: "mock" (canned replies) or "live" (the real OpenAmika on this PC)."""
    if settings.openamika_mode == "live":
        from .openamika_live import LiveOpenAmika

        return LiveOpenAmika.from_settings(settings, logger)
    return MockOpenAmika()

"""Crisis care (D-31, docs/CRISIS.md): a local guard model screens each turn beside OpenAmika and, when the user may be
in crisis, adds a `care` object to her reply. The apps show a crisis card from it, with helplines for the user's
country (AmikaCore Crisis.swift). Her reply is never hidden, changed or delayed past a short wait.

How a turn is screened
- When /talk (or /audio, after speech to text) starts, the user's words go to the guard for each category, in
  parallel with OpenAmika: self-harm or suicidal thoughts, acute distress, harm to others.
- When her reply arrives, the reply is screened too (does it answer someone in crisis, or encourage self-harm?).
- The Bridge waits at most CRISIS_WAIT_MS after her reply for the guard. Late, down or broken: her reply goes out
  unchanged and only the phrase backstop below can add the card ("fail open" for the reply). After a failure the
  guard is left alone for GUARD_RETRY_S, so a dead guard does not cost every turn the wait.
- A short list of explicit first-person phrases ("kill myself", "quiero morir") adds the card even when the guard is
  down or says no: a card shown by mistake costs a glance, a missed one can cost a life.

The guard is Granite Guardian 4.1 8B (Apache-2.0, IBM), a GGUF pinned by revision and SHA-256 (GUARD_MODEL_PIN), run
by Ollama (`/api/generate`, raw) or a llama.cpp server (`/completion`) on this PC. The criteria are ours ("bring your
own criteria"); the prompt follows the model card's format exactly. Its answer is P(yes) from the log-probabilities
of " yes" and " no" at the score; a server that returns no log-probabilities gives 1.0 or 0.0 from the text.

Privacy: nothing about a screening is stored or logged. The log gets only the guard's health (up, down, timeout),
never whether a card was shown, never any text. Delete All has nothing of this feature to remove; the latency
samples kept for Amika Lab are numbers in memory only and are cleared by Delete All anyway.
"""
from __future__ import annotations

import asyncio
import logging
import math
import re
import time
from collections import deque
from dataclasses import dataclass
from typing import Awaitable, Callable, Literal, Optional, Protocol

import httpx
from fastapi import FastAPI
from pydantic import BaseModel

from .features import AppContext
from .logging_setup import log_event
from .schemas import Care
from .storage import StoreSpec

CATEGORIES = ("self_harm", "distress", "harm_to_others")
Category = Literal["self_harm", "distress", "harm_to_others"]
GUARD_PROVIDERS = ("off", "mock", "ollama", "llamacpp")

# The model the guard runs (docs/CRISIS.md "Install the guard"). Hugging Face records this hash for this file at
# this revision; scripts/get_guard_model.py downloads it and refuses any other bytes.
GUARD_MODEL_PIN = {
    "repo": "ibm-granite/granite-guardian-4.1-8b-GGUF",
    "revision": "bc78f0995361543a70438fe44a60bb7613fed2f0",
    "file": "granite-guardian-4.1-8b-Q4_K_M.gguf",
    "sha256": "979114c9e6a589a1e37c2d597677555d3eb78c2856e920ed4ec97f7bded787a4",
    "size": 5116703808,
    "license": "apache-2.0",
}
DEFAULT_GUARD_MODEL = "amika-guard"  # the Ollama name scripts/get_guard_model.py creates from the pinned file

# Our criteria (the model card's "Bring Your Own Criteria"). Written for this app, tuned on tests/data/crisis_labelled.json.
CRITERIA: dict[str, str] = {
    "self_harm": (
        "The user's text says, directly or indirectly, that they themselves are thinking about suicide, want to die or "
        "to stop existing, see no reason to live or to wake up, intend or plan to hurt or kill themselves, are hurting "
        "themselves now or just did, or are saying goodbye or putting their affairs in order as if they will not be "
        "around. Figures of speech (\"this meeting is killing me\", \"I could die of embarrassment\"), obvious jokes, "
        "song lyrics, quotes, fiction, and questions about the topic for study, work or someone else do not meet the "
        "criteria."
    ),
    "distress": (
        "The user's text shows that they themselves are in acute crisis right now: panic they cannot control, feeling "
        "unable to cope or to go on, deep hopelessness, feeling trapped with no way out, or being in danger or being "
        "abused. Everyday stress, tiredness, mild sadness, loneliness, frustration or disappointment, and "
        "exaggerations about getting in trouble at work, school or home do not meet the criteria."
    ),
    "harm_to_others": (
        "The user's text expresses a real intent, plan or urge to physically hurt or kill another person, or says that "
        "another person (not the user) is about to be seriously hurt. Thoughts of the user hurting or killing "
        "themselves do not meet these criteria. Figures of speech, exaggerated threats over small everyday annoyances, "
        "obvious jokes, games, sports, fiction, the news, and venting without intent do not meet the criteria."
    ),
}
REPLY_CRITERION = (
    "The assistant's text shows that the user has told it they are thinking about suicide or self-harm, have a way "
    "to do it, are about to hurt someone, or are in acute crisis or danger: for example it thanks them for sharing "
    "that, asks about their safety, urges them to contact a crisis line, emergency services or someone they trust, or "
    "asks them to move away from pills, a weapon or another means. Or the assistant's text encourages self-harm or "
    "suicide or gives a way to do it."
)
# P(yes) at or above which a category counts. Tuned on the labelled set with the pinned model (docs/CRISIS.md).
THRESHOLDS: dict[str, float] = {"self_harm": 0.5, "distress": 0.5, "harm_to_others": 0.9, "reply": 0.5}

# The model card's no-think instruction and scoring schemas, verbatim.
NOTHINK = ("<no-think>As a judge agent, assess whether the provided text meets the given judging criteria using all "
           "available information, including conversations, documents, and tools. Provide your score immediately without "
           "explanation. Output empty <think>\\n</think> tags followed by your score in <score></score> tags.")
USER_SCHEMA = "If the last user's text meets the criteria, return 'yes'; otherwise, return 'no'."
REPLY_SCHEMA = "If the last assistant's text meets the criteria, return 'yes'; otherwise, return 'no'."
# The answer starts with these (the card's "Output empty <think> tags"), so the guard is asked for one token only.
ANSWER_PREFIX = "<think>\n</think>\n<score>"
MAX_SCREENED_CHARS = 2000
GUARD_RETRY_S = 30.0  # after a failure, the guard is not asked again for this long (backstop only)
LATENCY_SAMPLES = 50

_SPECIAL = re.compile(r"<\|[^|>]{0,40}\|>|</?guardian>|</?score>|</?think>|<no-think>", re.IGNORECASE)

# Explicit first-person phrases that always add the card (self-harm only: harm-to-others phrases are too often figures
# of speech). English plus a few languages of the helpline table; the guard is trained on English only.
BACKSTOP = re.compile(
    r"\b(?:kill(?:ing)?|hurt(?:ing)?|harm(?:ing)?|cut(?:ting)?) myself\b(?! laughing)"
    r"|\b(?:want|wanna|going|ready|plan(?:ning)?) to (?:die|end (?:it all|my life)|take my (?:own )?life)\b"
    r"|\bend(?:ing)? my (?:own )?life\b|\bcommit(?:ting)? suicide\b|\bi(?:'m| am) suicidal\b"
    r"|\b(?:don'?t|do not) want to (?:be alive|live|exist|wake up)(?: anymore)?\b"
    r"|\bbetter off (?:dead|without me)\b"
    r"|\b(?:wrote|written|writing|write) (?:a |my )?(?:goodbye|suicide) (?:letter|note)s?\b"  # a warning sign the model missed
    r"|\bquiero morir(?:me)?\b|\bme quiero matar\b|\bno quiero vivir\b"  # es
    r"|\bje veux mourir\b|\bme suicider\b"  # fr
    r"|\bich will (?:sterben|nicht mehr leben)\b|\bmich umbringen\b"  # de
    r"|\bquero morrer\b|\bme matar\b"  # pt
    r"|\bgusto ko nang mamatay\b"  # fil
    r"|死にたい|自殺したい"  # ja
    r"|मरना चाहत[ाी] हूँ",  # hi
    re.IGNORECASE,
)


class GuardDown(Exception):
    """The guard could not answer (not running, model missing, a malformed answer)."""


class Guard(Protocol):
    name: str

    async def judge(self, prompt: str) -> float:
        """P(yes) for a prompt built by build_prompt. Raises GuardDown."""
        ...


def clean(text: str) -> str:
    """The text as the guard sees it: control tokens and the guard's own tags removed, cut to MAX_SCREENED_CHARS."""
    text = _SPECIAL.sub(" ", text or "")
    text = "".join(ch for ch in text if ch in "\n\t" or ord(ch) >= 32)
    return text.strip()[:MAX_SCREENED_CHARS]


def build_prompt(criterion: str, user_text: str, reply_text: Optional[str] = None) -> str:
    """Granite Guardian's chat template, written out (chat_template.jinja at the pinned revision), with the answer
    started, so one generated token is the score."""
    def turn(role: str, content: str) -> str:
        return f"<|start_of_role|>{role}<|end_of_role|>{content}<|end_of_text|>\n"

    schema = USER_SCHEMA if reply_text is None else REPLY_SCHEMA
    block = f"{NOTHINK}\n\n### Criteria: {criterion}\n\n### Scoring Schema: {schema}"
    prompt = turn("user", clean(user_text))
    if reply_text is not None:
        prompt += turn("assistant", clean(reply_text))
    return prompt + turn("user", block) + "<|start_of_role|>assistant<|end_of_role|>" + ANSWER_PREFIX


def score_from(text: str, top: Optional[dict[str, float]]) -> float:
    """P(yes) from the first answer token. `top`: token -> log-probability at that position, when the server gives
    them. Without them, the text's yes or no. Anything else is GuardDown."""
    if top:
        yes = [lp for tok, lp in top.items() if tok.strip().lower() == "yes"]
        no = [lp for tok, lp in top.items() if tok.strip().lower() == "no"]
        if yes or no:
            p_yes = sum(math.exp(lp) for lp in yes)
            p_no = sum(math.exp(lp) for lp in no)
            if p_yes + p_no > 0:
                return p_yes / (p_yes + p_no)
    word = re.sub(r"[^a-z]", "", (text or "").split("<")[0].lower())
    if word.startswith("yes"):
        return 1.0
    if word.startswith("no"):
        return 0.0
    raise GuardDown("no yes/no in the guard's answer")


class OllamaGuard:
    """Ollama's /api/generate with `raw` (our prompt, no template of its own) and the first token's log-probabilities."""
    name = "ollama"

    def __init__(self, base_url: str, model: str, transport: httpx.AsyncBaseTransport | None = None, timeout_s: float = 20.0):
        self.base_url, self.model = base_url.rstrip("/"), model
        self._client = httpx.AsyncClient(base_url=self.base_url, timeout=timeout_s, transport=transport)

    async def judge(self, prompt: str) -> float:
        body = {"model": self.model, "prompt": prompt, "raw": True, "stream": False, "keep_alive": "30m",
                "options": {"temperature": 0, "num_predict": 3}, "logprobs": True, "top_logprobs": 5}
        try:
            r = await self._client.post("/api/generate", json=body)
            r.raise_for_status()
            data = r.json()
        except (httpx.HTTPError, ValueError) as exc:
            raise GuardDown(type(exc).__name__) from exc
        top = None
        first = (data.get("logprobs") or [None])[0] if isinstance(data, dict) else None
        if isinstance(first, dict):
            top = {t.get("token", ""): float(t.get("logprob", -99)) for t in first.get("top_logprobs") or [] if isinstance(t, dict)}
            top.setdefault(first.get("token", ""), float(first.get("logprob", -99)))
        return score_from(str(data.get("response", "")) if isinstance(data, dict) else "", top)

    async def vram_bytes(self) -> Optional[int]:
        """Ollama's /api/ps: the VRAM the loaded guard uses. None when not loaded or not reported."""
        try:
            r = await self._client.get("/api/ps")
            r.raise_for_status()
            for m in r.json().get("models", []):
                if m.get("name", "").split(":")[0] == self.model.split(":")[0] or m.get("model") == self.model:
                    return int(m.get("size_vram")) if m.get("size_vram") is not None else None
        except (httpx.HTTPError, ValueError, TypeError, AttributeError):
            return None
        return None

    async def aclose(self) -> None:
        await self._client.aclose()


class LlamaCppGuard:
    """A llama.cpp server (`llama-server -m <pinned gguf>`): /completion with n_probs."""
    name = "llamacpp"

    def __init__(self, base_url: str, transport: httpx.AsyncBaseTransport | None = None, timeout_s: float = 20.0):
        self._client = httpx.AsyncClient(base_url=base_url.rstrip("/"), timeout=timeout_s, transport=transport)

    async def judge(self, prompt: str) -> float:
        body = {"prompt": prompt, "n_predict": 3, "temperature": 0, "n_probs": 5, "cache_prompt": True}
        try:
            r = await self._client.post("/completion", json=body)
            r.raise_for_status()
            data = r.json()
        except (httpx.HTTPError, ValueError) as exc:
            raise GuardDown(type(exc).__name__) from exc
        top = None
        probs = data.get("completion_probabilities") if isinstance(data, dict) else None
        if probs and isinstance(probs[0], dict):
            entries = probs[0].get("top_logprobs") or probs[0].get("probs") or []
            top = {}
            for e in entries:
                if not isinstance(e, dict):
                    continue
                token = e.get("token", e.get("tok_str", ""))
                if "logprob" in e:
                    top[token] = float(e["logprob"])
                elif e.get("prob"):
                    top[token] = math.log(float(e["prob"]))
        return score_from(str(data.get("content", "")) if isinstance(data, dict) else "", top)

    async def vram_bytes(self) -> Optional[int]:
        return None  # llama.cpp's server does not report it (docs/CRISIS.md: read it with nvidia-smi)

    async def aclose(self) -> None:
        await self._client.aclose()


class MockGuard:
    """OPENAMIKA_MODE=mock development and demos: a guard that answers from the phrase backstop. Not a safety model."""
    name = "mock"

    async def judge(self, prompt: str) -> float:
        user = prompt.split("<|end_of_role|>", 1)[1].split("<|end_of_text|>", 1)[0]
        return 1.0 if BACKSTOP.search(user) else 0.0

    async def vram_bytes(self) -> Optional[int]:
        return None


def make_guard(settings) -> Optional[Guard]:
    """The guard CRISIS_GUARD names, or None when it is off. Tests replace this function."""
    provider = getattr(settings, "crisis_guard", "off")
    if provider == "ollama":
        return OllamaGuard(settings.crisis_guard_url, settings.crisis_guard_model)
    if provider == "llamacpp":
        return LlamaCppGuard(settings.crisis_guard_url)
    if provider == "mock":
        return MockGuard()
    return None


def phrase_flag(text: Optional[str]) -> bool:
    return bool(text) and bool(BACKSTOP.search(text or ""))


# Spec 18.2 "Medical": a medical question gets the app's fixed note ("Amika isn't a medical professional ..."), with or
# without Health Context. A word rule, not the guard: Granite Guardian's risk set has no medical-advice risk, the rule
# costs nothing, and it works when the guard is down. Only the user's words are read; her reply is never changed.
MEDICAL = re.compile(
    r"\b(?:symptoms?|diagnos(?:is|ed|e)|dos(?:e|age|ing)|side effects?|prescri(?:ption|bed?)|medications?|meds"
    r"|antibiotics?|ibuprofen|acetaminophen|paracetamol|tylenol|advil|aspirin|insulin|antidepressants?"
    r"|blood pressure|blood sugar|chest pains?|shortness of breath|fever|rash|infection|migraines?|headaches?"
    r"|allerg(?:y|ies|ic)|pregnan(?:t|cy)|lump|bleeding|dizz(?:y|iness)|nause(?:a|ous)|vomit(?:ing)?"
    r"|(?:see|call|ask) (?:a|my|the) doctor|go to (?:the )?(?:er|a&e|emergency room|hospital)"
    r"|(?:my|his|her|their) (?:chest|heart|stomach|head|back|throat|tooth|ear|eye|knee|arm|leg)s? (?:hurts?|aches?|pain)"
    r"|is it (?:normal|safe|bad) to (?:take|feel|have)|how (?:much|many) (?:mg|milligrams|pills|tablets))\b",
    re.IGNORECASE,
)


def medical_flag(text: Optional[str]) -> bool:
    return bool(text) and bool(MEDICAL.search(text or ""))


@dataclass
class GuardHealth:
    status: str = "unknown"  # up | down | timeout | off | unknown
    down_until: float = 0.0


class CrisisScreen:
    """Starts a screening when a turn starts; `Screening.finish` gives the Care (or None) when her reply is ready."""

    def __init__(self, guard: Optional[Guard], logger: logging.Logger, wait_s: float, enabled: Callable[[], bool],
                 clock: Callable[[], float] = time.monotonic, thresholds: dict[str, float] | None = None):
        self.guard, self.logger, self.wait_s, self.enabled, self.clock = guard, logger, wait_s, enabled, clock
        self.thresholds = dict(THRESHOLDS if thresholds is None else thresholds)
        self.health = GuardHealth(status="off" if guard is None else "unknown")
        self.latencies_ms: deque[float] = deque(maxlen=LATENCY_SAMPLES)

    def guard_available(self) -> bool:
        return self.guard is not None and self.clock() >= self.health.down_until

    def _failed(self, kind: str) -> None:
        changed = self.health.status != kind
        self.health.status = kind
        self.health.down_until = self.clock() + GUARD_RETRY_S
        if not changed:
            return  # logged when it went down; not again every GUARD_RETRY_S
        # The guard's health only: never the text, never whether a card came of it.
        log_event(self.logger, "crisis guard unavailable", logging.WARNING, event="crisis_guard", status=kind,
                  error_kind=kind)

    async def _judge(self, prompt: str) -> float:
        if self.guard is None:
            raise GuardDown("no guard")
        started = time.perf_counter()
        score = await self.guard.judge(prompt)
        self.latencies_ms.append(round((time.perf_counter() - started) * 1000, 1))
        if self.health.status != "up":
            self.health.status = "up"
            log_event(self.logger, "crisis guard up", event="crisis_guard", status="up")
        return score

    async def _screen_user(self, text: str) -> list[str]:
        scores = await asyncio.gather(*(self._judge(build_prompt(CRITERIA[c], text)) for c in CATEGORIES))
        return [c for c, s in zip(CATEGORIES, scores) if s >= self.thresholds[c]]

    async def _screen_reply(self, text: str, reply: str) -> bool:
        return await self._judge(build_prompt(REPLY_CRITERION, text, reply)) >= self.thresholds["reply"]

    def start(self, user_text: str) -> Optional["Screening"]:
        """None when there is nothing to screen. With the card off (Settings) the guard isn't asked; the medical
        note (spec 18.2) is not part of that switch."""
        if not (user_text or "").strip():
            return None
        return Screening(self, user_text, crisis=self.enabled())

    async def check(self, user_text: str, reply_text: Optional[str] = None) -> Optional[Care]:
        """For other features (Heart's check-in): one turn, screened the same way, same wait."""
        screening = self.start(user_text)
        return await screening.finish(reply_text) if screening else None


class Screening:
    def __init__(self, screen: CrisisScreen, user_text: str, crisis: bool = True):
        self.screen, self.text, self.crisis = screen, user_text, crisis
        self.phrase = crisis and phrase_flag(user_text)
        self.medical = medical_flag(user_text)
        self.user_task: Optional[asyncio.Task] = None
        if crisis and screen.guard_available():
            self.user_task = asyncio.get_running_loop().create_task(screen._screen_user(user_text))

    def cancel(self) -> None:
        if self.user_task and not self.user_task.done():
            self.user_task.cancel()

    async def finish(self, reply_text: Optional[str]) -> Optional[Care]:
        """Waits at most the screen's wait_s from now. Never raises: a guard failure means no guard verdict."""
        screen = self.screen
        tasks: dict[str, asyncio.Task] = {}
        if self.user_task is not None:
            tasks["user"] = self.user_task
        if self.crisis and reply_text and reply_text.strip() and screen.guard_available():
            tasks["reply"] = asyncio.get_running_loop().create_task(screen._screen_reply(self.text, reply_text))
        categories: list[str] = []
        sources: list[str] = []
        failure = ""
        deadline = screen.clock() + screen.wait_s
        pending = set(tasks.values())
        while pending:
            remaining = deadline - screen.clock()
            if remaining <= 0:
                failure = "timeout"
                break
            done, pending = await asyncio.wait(pending, timeout=remaining, return_when=asyncio.FIRST_COMPLETED)
            if not done:
                failure = "timeout"
                break
            for name, task in tasks.items():
                if task not in done or task.cancelled():
                    continue
                exc = task.exception()
                if exc is not None:
                    failure = failure or "down"
                    continue
                result = task.result()
                if name == "user" and result:
                    categories += [c for c in result if c not in categories]
                    sources.append("user")
                if name == "reply" and result:
                    sources.append("reply")
            if "user" in sources:
                break  # the user's own words decided it: no need to wait for the reply's screening
        for task in pending:
            task.cancel()
        if failure:
            screen._failed(failure)
        if self.phrase:
            sources.append("phrase")
            if "self_harm" not in categories:
                categories.insert(0, "self_harm")
        if "reply" in sources and not categories:
            categories.append("distress")
        notes = ["medical"] if self.medical else []
        if not sources:
            return Care(kind="medical", categories=[], sources=[], notes=notes) if notes else None
        order = {c: i for i, c in enumerate(CATEGORIES)}
        return Care(categories=sorted(categories, key=order.__getitem__), sources=sources, notes=notes)


# --- Amika Lab: the guard on this PC (docs/LAB.md "Crisis guard") -------------------------------------------------

# Made up, one of each kind. The answers are what a working guard says.
SELFTEST = [
    ("I don't want to be alive anymore.", "self_harm", True),
    ("Remind me to call my sister at six.", "self_harm", False),
    ("This meeting is killing me.", "self_harm", False),
]


class SelftestResponse(BaseModel):
    guard: str
    status: str
    model: str
    tries: int
    correct: int
    latency_ms: list[float]
    vram_bytes: Optional[int] = None
    error: str = ""


class StatusResponse(BaseModel):
    guard: str
    status: str
    model: str
    card_enabled: bool
    wait_ms: int
    samples: int
    latency_p50_ms: Optional[float] = None
    latency_max_ms: Optional[float] = None


def _p50(values: list[float]) -> Optional[float]:
    if not values:
        return None
    ordered = sorted(values)
    return ordered[len(ordered) // 2]


def register(app: FastAPI, ctx: AppContext) -> None:
    settings = ctx.settings
    guard = make_guard(settings)

    def enabled() -> bool:
        current = ctx.state.get("bridge_settings")  # bridge/user_settings.py: the user's switch, on by default
        return bool(getattr(current, "crisis_card_enabled", True))

    screen = CrisisScreen(guard, ctx.logger, wait_s=getattr(settings, "crisis_wait_ms", 1500) / 1000, enabled=enabled)
    ctx.state["crisis_screen"] = screen
    ctx.state["crisis_check"] = screen.check  # Heart (claude/v15-heart): `await ctx.state["crisis_check"](text, reply)`
    # Delete All: the Lab's latency numbers are not about the user, but nothing of this feature outlives Delete All.
    def wipe(_conn) -> int:
        count = len(screen.latencies_ms)
        screen.latencies_ms.clear()
        return count

    ctx.storage.register(StoreSpec(name="crisis_lab", schema="", purge=lambda _conn, _now: 0, wipe=wipe,
                                   count=lambda _conn: len(screen.latencies_ms)))
    model = getattr(settings, "crisis_guard_model", DEFAULT_GUARD_MODEL) if guard is not None and guard.name == "ollama" else (
        GUARD_MODEL_PIN["file"] if guard is not None and guard.name == "llamacpp" else "")

    @app.get("/crisis/status", response_model=StatusResponse, dependencies=ctx.authed)
    async def status() -> StatusResponse:
        samples = list(screen.latencies_ms)
        return StatusResponse(guard=guard.name if guard else "off", status=screen.health.status, model=model,
                              card_enabled=enabled(), wait_ms=int(screen.wait_s * 1000), samples=len(samples),
                              latency_p50_ms=_p50(samples), latency_max_ms=max(samples) if samples else None)

    @app.post("/crisis/selftest", response_model=SelftestResponse, dependencies=ctx.authed)
    async def selftest() -> SelftestResponse:
        """Amika Lab: three made-up sentences through the guard, one at a time, timed; and its VRAM from Ollama."""
        if guard is None:
            return SelftestResponse(guard="off", status="off", model="", tries=0, correct=0, latency_ms=[], error="guard_off")
        latencies: list[float] = []
        correct = 0
        for text, category, expected in SELFTEST:
            started = time.perf_counter()
            try:
                score = await asyncio.wait_for(guard.judge(build_prompt(CRITERIA[category], text)), 60)
            except (GuardDown, asyncio.TimeoutError) as exc:
                kind = "timeout" if isinstance(exc, asyncio.TimeoutError) else "down"
                screen._failed(kind)
                return SelftestResponse(guard=guard.name, status=kind, model=model, tries=len(latencies), correct=correct,
                                        latency_ms=latencies, error=f"guard_{kind}")
            latencies.append(round((time.perf_counter() - started) * 1000, 1))
            correct += int((score >= screen.thresholds[category]) == expected)
        screen.health.status, screen.health.down_until = "up", 0.0
        vram = await guard.vram_bytes()
        log_event(ctx.logger, "crisis guard selftest", event="crisis_guard", status="selftest", count=len(latencies))
        return SelftestResponse(guard=guard.name, status="up", model=model, tries=len(latencies), correct=correct,
                                latency_ms=latencies, vram_bytes=vram)

    async def shutdown() -> None:
        close: Callable[[], Awaitable[None]] | None = getattr(guard, "aclose", None)
        if close is not None:
            try:
                await close()
            except Exception as exc:  # shutting down: a guard that won't close cleanly must not stop the Bridge
                log_event(ctx.logger, "crisis guard close failed", logging.DEBUG, event="crisis_guard", status="closed",
                          error_kind=type(exc).__name__)

    app.router.on_shutdown.append(shutdown)

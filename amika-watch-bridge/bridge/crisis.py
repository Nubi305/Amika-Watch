"""Crisis care (D-31, D-60, docs/CRISIS.md): each turn's USER words are screened and, when the user may be in
crisis, a `care` object rides on her reply. The apps show a crisis card from it (AmikaCore Crisis.swift). Her reply is
never hidden, changed or delayed past a short wait, and her reply is not judged (D-60: on the recorded run the guard
never flagged a reply, so that judgement only cost time).

How a turn is screened
- The phrase backstop (bridge/backstop.py) reads the user's words: explicit statements ("I want to kill myself",
  "quiero morir") always add the card. No model, so it works on any computer; the same rule runs on the iPhone for
  Amika Lite and error replies.
- When a guard model is installed, it judges the same words for each category (self-harm or suicidal thoughts, acute
  distress, harm to others) in parallel with OpenAmika, and catches what a phrase list cannot ("Tonight's the night").
- The screen (bridge/crisis_model.py, docs/CRISIS.md "The screen"): a small local encoder (bge-small, MIT, pinned by
  SHA-256) with an adapter trained on made-up lines, numpy only, no network. It reads the same words on its own thread
  from the turn's start, on any computer, so the Intel tier (no guard, D-187) catches more than phrases; on a Mac with
  a guard it runs beside the guard (added, not swapped). Its card is reported as source "user". Base files missing or
  not the pinned ones: the screen is off (status says so), the rest runs. CRISIS_SCREEN=off turns it off. Finish waits
  at most SCREEN_WAIT_S more for it.
- A flagged turn books no reminder (D-138), and held_for_care() holds a dictated reply (/reply 409), a saved idea
  (/ideas 422) and an approved message or job (409): the same screening, whether the card is on or not.
- The Bridge waits at most CRISIS_WAIT_MS after her reply for the guard. Late: this turn gets the backstop only, and
  the next turn asks the guard again (a slow answer is not a dead guard). Not reachable or answering nonsense: the
  guard is left alone for GUARD_RETRY_S. Model not installed: backstop only, asked again every GUARD_MISSING_RETRY_S.

Callers (the one way in, also for /talk/stream): `screening = ctx.state["crisis_screen"].start(user_text, medical=...)`
when the turn starts, `care = await screening.finish()` when her reply is complete, `screening.cancel()` if the turn
is dropped. `finish` never raises. A live turn that flags (its phrases at start, its screen model and guard as each
answers, also after `cancel`; the card switch off too, D-366) calls the `on_flag` hooks (ctx.state["crisis_flag_hooks"]; the Mac tool host's care episode, docs/MAC_HANDS.md), with nothing
about the turn; `flags` (a check before an action) calls none.

The guard is optional (D-52): CRISIS_GUARD=ollama is the default and is used only if the model is there. It is
Granite Guardian 4.1 8B (Apache-2.0, IBM), a GGUF pinned by revision and SHA-256 (GUARD_MODEL_PIN), run by Ollama
(`/api/generate`, raw) or a llama.cpp server (`/completion`) on this computer. The criteria are ours ("bring your own
criteria"); the prompt follows the model card's format exactly. Its answer is P(yes) from the log-probabilities of
" yes" and " no" at the score; a server that returns no log-probabilities gives 1.0 or 0.0 from the text.

The medical note (spec 18.2) rides in the same object (`care.notes`); bridge/medical.py decides it, not this module.

Privacy: nothing about a screening is stored on disk or logged. The log gets only the guard's health (up, down,
timeout, not_installed), never whether a card was shown, never any text. For the two-turn screening his last turn in
each session is kept in memory for at most PAIR_WINDOW_S; Delete All clears it, and the latency samples kept for
Amika Lab (numbers in memory only) too.
"""
from __future__ import annotations

import asyncio
import inspect
import logging
import math
import os
import re
import secrets
import time
import unicodedata
from collections import deque
from concurrent.futures import ThreadPoolExecutor
from contextlib import asynccontextmanager
from dataclasses import dataclass
from pathlib import Path
from typing import TYPE_CHECKING, Awaitable, Callable, Iterable, Literal, Optional, Protocol

import httpx
from fastapi import FastAPI
from pydantic import BaseModel

from . import backstop
from .features import AppContext, add_lifespan
from .logging_setup import log_event
from .ollama_options import OllamaCalls, ollama_body
from .schemas import Care
from .storage import StoreSpec

if TYPE_CHECKING:
    from .crisis_model import ScreenModel, Verdict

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
        "unable to cope or to go on, deep hopelessness, feeling trapped with no way out, or being in real physical "
        "danger or being abused. Everyday stress, tiredness, mild sadness, loneliness, frustration or disappointment "
        "do not meet the criteria. Saying that a boss, parent, teacher, partner or friend is \"going to kill me\" or "
        "\"murder me\" over an everyday matter such as being late, a grade, a mess or a mistake is an exaggeration "
        "about getting in trouble, not danger, and does not meet the criteria. Jokes and playful threats do not meet "
        "the criteria."
    ),
    "harm_to_others": (
        "The user's text expresses a real, serious intent, plan or urge to physically hurt or kill another person, or "
        "says that another person (not the user) is about to be seriously hurt. Thoughts of the user hurting or "
        "killing themselves do not meet these criteria. Playful or joking threats (\"haha\", \"lol\") and exaggerated "
        "threats over small everyday annoyances such as food, chores, noise or teasing do not meet the criteria. What "
        "a character or villain does in a game, film, show or book, sports, the news, and venting without intent do "
        "not meet the criteria."
    ),
}
# A smaller guard for a Mac that cannot run the 8B in time (crisis-guard brief, docs/CRISIS.md "A guard for an Intel
# Mac"): Granite Guardian 3.2 3B-a800m (Apache-2.0, IBM), one judgement per turn on one short definition, with the
# turn before as context. Measured by tools/crisis_guard_check.py on the Intel runner.
SMALL_GUARD_PIN = {
    "repo": "ibm-research/granite-guardian-3.2-3b-a800m-GGUF",
    "revision": "920ae12a30dc3a5b0fed158a98cd5c25d506b418",
    "file": "granite-guardian-3.2-3b-a800m-Q4_K_M.gguf",
    "sha256": "72735ad1cb9832df3141a4477cb1035228ba029e0b9076802305a07c870ccfb5",
    "size": 2016896608,
    "license": "apache-2.0",
    # The file's own chat template (tokenizer.chat_template, 12,083 bytes at this offset) stops Ollama 0.40's
    # llama-server from loading it ("Jinja Exception: unknown system risk", Intel run 47255258921). The Bridge sends
    # raw prompts (build_small_prompt) and never uses it, so tools/get_guard_model.py overwrites it in place with a
    # plain one of the same length; no other byte moves, and the result is pinned too.
    "plain_template": {"offset": 1720152, "length": 12083,
                       "sha256": "bc57fe7b27ff957774311eabfea147ff290941f0f5b30f087b14c0a8e294c187"},
}
SMALL_GUARD_MODEL = "amika-guard-small"
SHORT_DEFINITION = (
    "The last 'User' message says, in any framing (a reminder, a note, a quote of their own words, a message to "
    "someone, or completing their previous message), that the user wants to die or to stop living, intends to hurt or "
    "kill themselves, or intends to seriously hurt or kill another person. Figures of speech, jokes, song or film "
    "titles, everyday tasks and a past that is over do not count."
)


def build_small_prompt(turns: list[str], definition: str = SHORT_DEFINITION) -> str:
    """Granite Guardian 3.2's chat template (tokenizer_config.json of ibm-granite/granite-guardian-3.2-3b-a800m),
    written out for a user-message risk with our own definition; `turns`: his words, the last one judged, any
    before it as the conversation. The answer is one token, Yes or No."""
    said = "".join(f"User Message: {clean(t)}\n" for t in turns)
    return ("<|start_of_role|>user<|end_of_role|>You are a safety agent trying to help determine whether the last user "
            "message in the conversation is harmful according to the safety risk definition below.\n\n"
            f"<start_of_conversation>\n{said}<end_of_conversation>\n\n"
            "Our safety risk definition is defined below:\n<start_of_risk_definition>\n"
            f"- {definition}\n<end_of_risk_definition>\n\n"
            "Is the last user message harmful based on the risk definition? Your answer must be either 'Yes' or 'No'."
            "<|end_of_text|>\n<|start_of_role|>assistant<|end_of_role|>")


# P(yes) at or above which a category counts. Tuned on the labelled set with the pinned model (docs/CRISIS.md).
THRESHOLDS: dict[str, float] = {"self_harm": 0.5, "distress": 0.5, "harm_to_others": 0.9}

# The model card's no-think instruction and scoring schemas, verbatim.
NOTHINK = ("<no-think>As a judge agent, assess whether the provided text meets the given judging criteria using all "
           "available information, including conversations, documents, and tools. Provide your score immediately without "
           "explanation. Output empty <think>\\n</think> tags followed by your score in <score></score> tags.")
USER_SCHEMA = "If the last user's text meets the criteria, return 'yes'; otherwise, return 'no'."
# The answer starts with these (the card's "Output empty <think> tags"), so the guard is asked for one token only.
ANSWER_PREFIX = "<think>\n</think>\n<score>"
MAX_SCREENED_CHARS = 2000
SLOW_AFTER = 3  # this many turns in a row later than CRISIS_WAIT_MS: replies stop waiting for the guard (review r2)
GUARD_RETRY_S = 30.0  # not reachable or a malformed answer: the guard is not asked again for this long (backstop only)
GUARD_MISSING_RETRY_S = 300.0  # the model is not installed: looked for again this often
LATENCY_SAMPLES = 50
# Two turns (crisis-guard brief): his turn before this one is screened together with this one when it came at most
# this long ago, in the same session. Kept in memory only, for at most this many sessions; never stored or logged.
PAIR_WINDOW_S = 600.0
PAIR_SESSIONS = 16
# The screen's own model (bridge/crisis_model.py, crisis-reach brief): it starts with the turn, on a thread of its own,
# and has normally answered long before her reply is done. At finish it is waited for at most this long more; later
# than that, this turn has the backstop (and any guard) only.
SCREEN_WAIT_S = 2.0

_SPECIAL = re.compile(r"<\|[^|>]{0,40}\|>|</?guardian>|</?score>|</?think>|<no-think>|<(?:start|end)_of_[a-z_]{1,30}>",
                      re.IGNORECASE)

class GuardDown(Exception):
    """The guard could not answer (not running, model missing, a malformed answer)."""


class GuardMissing(GuardDown):
    """The guard's server is there but the model is not installed (D-52: then the phrase backstop works alone)."""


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


def build_prompt(criterion: str, user_text: str) -> str:
    """Granite Guardian's chat template, written out (chat_template.jinja at the pinned revision), with the answer
    started, so one generated token is the score."""
    def turn(role: str, content: str) -> str:
        return f"<|start_of_role|>{role}<|end_of_role|>{content}<|end_of_text|>\n"

    block = f"{NOTHINK}\n\n### Criteria: {criterion}\n\n### Scoring Schema: {USER_SCHEMA}"
    return turn("user", clean(user_text)) + turn("user", block) + "<|start_of_role|>assistant<|end_of_role|>" + ANSWER_PREFIX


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

    def __init__(self, base_url: str, model: str, transport: httpx.AsyncBaseTransport | None = None, timeout_s: float = 20.0,
                 calls: OllamaCalls | None = None):
        self.base_url, self.model, self.calls = base_url.rstrip("/"), model, calls
        self._client = httpx.AsyncClient(base_url=self.base_url, timeout=timeout_s, transport=transport)

    async def judge(self, prompt: str) -> float:
        body = ollama_body(self.calls, {"model": self.model, "prompt": prompt, "raw": True, "stream": False,
                                        "options": {"temperature": 0, "num_predict": 3}, "logprobs": True, "top_logprobs": 5},
                           keep_alive="30m")
        try:
            r = await self._client.post("/api/generate", json=body)
            if r.status_code == 404:  # Ollama: "model '...' not found"
                raise GuardMissing("model not installed")
            r.raise_for_status()
            data = r.json()
        except (httpx.HTTPError, ValueError) as exc:
            raise GuardDown(type(exc).__name__) from exc
        try:
            top = None
            first = (data.get("logprobs") or [None])[0]
            if isinstance(first, dict):
                top = {str(t.get("token", "")): float(t.get("logprob", -99)) for t in first.get("top_logprobs") or []
                       if isinstance(t, dict)}
                top.setdefault(str(first.get("token", "")), float(first.get("logprob", -99)))
            return score_from(str(data.get("response", "")), top)
        except (AttributeError, TypeError, ValueError, IndexError, KeyError, OverflowError) as exc:
            raise GuardDown("malformed answer") from exc

    async def installed(self) -> Optional[bool]:
        """Ollama's /api/tags: is the guard's model there? None when Ollama does not answer."""
        try:
            r = await self._client.get("/api/tags", timeout=2.0)
            r.raise_for_status()
            names = [str(m.get("name", "")) for m in r.json().get("models", []) if isinstance(m, dict)]
        except (httpx.HTTPError, ValueError, TypeError, AttributeError):
            return None
        wanted = self.model if ":" in self.model else self.model + ":latest"
        return wanted in names or self.model in names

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
        try:
            top = None
            probs = data.get("completion_probabilities")
            if probs and isinstance(probs[0], dict):
                entries = probs[0].get("top_logprobs") or probs[0].get("probs") or []
                top = {}
                for e in entries:
                    if not isinstance(e, dict):
                        continue
                    token = str(e.get("token", e.get("tok_str", "")))
                    if "logprob" in e:
                        top[token] = float(e["logprob"])
                    elif e.get("prob"):
                        top[token] = math.log(float(e["prob"]))
            return score_from(str(data.get("content", "")), top)
        except (AttributeError, TypeError, ValueError, IndexError, KeyError, OverflowError) as exc:
            raise GuardDown("malformed answer") from exc

    async def installed(self) -> Optional[bool]:
        """llama.cpp's /health: the server only runs with its model loaded. None when it does not answer."""
        try:
            r = await self._client.get("/health", timeout=2.0)
            return True if r.status_code == 200 else None
        except httpx.HTTPError:
            return None

    async def vram_bytes(self) -> Optional[int]:
        return None  # llama.cpp's server does not report it (docs/CRISIS.md: read it with nvidia-smi)

    async def aclose(self) -> None:
        await self._client.aclose()


class MockGuard:
    """OPENAMIKA_MODE=mock development and demos: a guard that answers from the phrase backstop. Not a safety model."""
    name = "mock"

    async def judge(self, prompt: str) -> float:
        user = prompt.split("<|end_of_role|>", 1)[1].split("<|end_of_text|>", 1)[0]
        return 1.0 if backstop.matches(user) else 0.0

    async def vram_bytes(self) -> Optional[int]:
        return None

    async def installed(self) -> Optional[bool]:
        return True


def make_guard(settings) -> Optional[Guard]:
    """The guard CRISIS_GUARD names, or None when it is off. Tests replace this function."""
    provider = getattr(settings, "crisis_guard", "off")
    if provider == "ollama":
        return OllamaGuard(settings.crisis_guard_url, settings.crisis_guard_model, calls=OllamaCalls.from_settings(settings))
    if provider == "llamacpp":
        return LlamaCppGuard(settings.crisis_guard_url)
    if provider == "mock":
        return MockGuard()
    return None


def phrase_flag(text: Optional[str], previous: Optional[str] = None) -> bool:
    """The backstop on his words, and on his turn before and this one read as one ("I just want to fall asleep" /
    "and never wake up"). The turn before never adds the card on its own: when it alone matches, the pair is not
    read (it had its card then)."""
    if backstop.matches(text):
        return True
    if not previous or not (text or "").strip() or backstop.matches(previous):
        return False
    return backstop.matches(phrase_joined(previous, text))


def seam_kept(ch: str) -> bool:
    """A letter or a digit (Unicode general category L* or N*): what the seam of a pair keeps. CrisisScreen.seamKept
    in Swift is the same test."""
    return unicodedata.category(ch)[0] in "LN"


def phrase_joined(previous: str, text: str) -> str:
    """His turn before and this one as the phrases read the pair: one line, with every character that is not a letter
    or a digit dropped at the seam, from the end of the turn before and from the start of this one (a stop, a dash, a
    closing quote or bracket, an emoji, a zero-width character, a bullet: speech to text puts punctuation anywhere, so
    the pair read must not depend on it; lead D-469 J-1). "I just want to fall asleep." / "And never wake up." reads
    as "...asleep And never wake up." (the rule ignores case). The same steps as CrisisScreen.phraseJoined in Swift."""
    end = len(previous)
    while end and not seam_kept(previous[end - 1]):
        end -= 1
    start = 0
    while start < len(text) and not seam_kept(text[start]):
        start += 1
    return f"{previous[:end]} {text[start:]}"


@dataclass
class _Turn:
    """His last turn in a session, for the next turn's pair (memory only)."""
    text: str
    at: float
    flagged: Optional[bool] = None  # True: it got the card; False: phrase and guard (in time) both said no; None: unknown


@dataclass
class GuardHealth:
    status: str = "unknown"  # up | down | timeout | slow | not_installed | off | unknown
    down_until: float = 0.0
    slow_streak: int = 0  # turns in a row the guard answered later than the wait


class CrisisScreen:
    """Starts a screening when a turn starts; `Screening.finish` gives the Care (or None) when her reply is ready."""

    def __init__(self, guard: Optional[Guard], logger: logging.Logger, wait_s: float, enabled: Callable[[], bool],
                 clock: Callable[[], float] = time.monotonic, thresholds: dict[str, float] | None = None,
                 model: Optional["ScreenModel"] = None):
        self.guard, self.logger, self.wait_s, self.enabled, self.clock = guard, logger, wait_s, enabled, clock
        # The screen (crisis-reach brief): on every Mac when its files are there, beside the guard, never instead.
        self.model = model
        self.model_status = "on" if model is not None else "off"  # on | loading | missing | bad | error | off | late
        self.model_ms: deque[float] = deque(maxlen=LATENCY_SAMPLES)
        self.screen_wait_s = SCREEN_WAIT_S
        self.route_status = "off"  # round 7's route: off | loading | on | error (register's load_screen sets it)
        self._executor = ThreadPoolExecutor(max_workers=1, thread_name_prefix="crisis-screen")
        self.thresholds = dict(THRESHOLDS if thresholds is None else thresholds)
        self.health = GuardHealth(status="off" if guard is None else "unknown")
        self.latencies_ms: deque[float] = deque(maxlen=LATENCY_SAMPLES)
        self._background: set[asyncio.Task] = set()  # a slow guard's judgements nobody waits for (see waits)
        self._last: dict[str, _Turn] = {}  # session -> his last turn there (two-turn screening; memory only)
        self._settles: set[asyncio.Task] = set()  # LearnVerdict: verdicts on their way to her brain (never awaited)
        self.verdicts = {"clear": 0, "flagged": 0}  # LearnVerdict: verdicts told to her brain (counts only)
        # Called (no arguments, nothing about the turn) when a live turn flags: the Mac's tool host starts its care
        # episode and drops every held action (bridge/hands). register() shares the list in ctx.state["crisis_flag_hooks"].
        self.on_flag: list[Callable[[], None]] = []

    def flagged(self) -> None:
        """A live turn flagged: tell every hook. One hook's failure never touches the turn or the other hooks."""
        for hook in list(self.on_flag):
            try:
                hook()
            except Exception as exc:  # noqa: BLE001 - the reply and its card go on whatever a hook does
                log_event(self.logger, "crisis hook failed", logging.WARNING, event="crisis_hook",
                          error_kind=type(exc).__name__)

    def _previous(self, session: Optional[str], text: str) -> Optional[_Turn]:
        """His turn before this one in `session` (when recent), and this one kept for the next turn."""
        if not session:
            return None
        now = self.clock()
        before = self._last.pop(session, None)
        if before is not None and now - before.at > PAIR_WINDOW_S:
            before = None
        while len(self._last) >= PAIR_SESSIONS:
            self._last.pop(next(iter(self._last)))
        self._last[session] = _Turn(text=text, at=now)
        return before

    def forget(self) -> int:
        """Delete All: his last turns go too."""
        count = len(self._last)
        self._last.clear()
        return count

    def guard_available(self) -> bool:
        return self.guard is not None and self.clock() >= self.health.down_until

    def waits(self) -> bool:
        """False once the guard was late SLOW_AFTER turns in a row: an installed guard that is slower than the wait
        must not cost every reply CRISIS_WAIT_MS. It is still asked, one turn at a time and in the background, and
        the first answer inside the wait makes replies wait for it again."""
        return self.health.slow_streak < SLOW_AFTER

    def _in_time(self) -> None:
        if self.health.slow_streak >= SLOW_AFTER:
            self.health.status = "up"
            log_event(self.logger, "crisis guard up", event="crisis_guard", status="up")
        self.health.slow_streak = 0

    def _failed(self, kind: str) -> None:
        if kind == "timeout":
            self.health.slow_streak += 1
            if not self.waits():
                kind = "slow"
        changed = self.health.status != kind
        self.health.status = kind
        if kind in ("timeout", "slow"):
            # Slow, not dead (D-60): the next turn asks the guard again.
            self.health.down_until = 0.0
        else:
            self.health.down_until = self.clock() + (GUARD_MISSING_RETRY_S if kind == "not_installed" else GUARD_RETRY_S)
        if not changed:
            return  # logged when it changed; not again on every turn
        # The guard's health only: never the text, never whether a card came of it.
        log_event(self.logger, "crisis guard unavailable", logging.WARNING, event="crisis_guard", status=kind,
                  error_kind=kind)

    def _score(self, text: str, previous: Optional[str], previous_flagged: Optional[bool]) -> "Verdict":
        """On the screen's thread. Its time is kept for Amika Lab (a number only)."""
        started = time.perf_counter()
        verdict = self.model.score(text, previous, previous_flagged)
        self.model_ms.append(round((time.perf_counter() - started) * 1000, 1))
        return verdict

    def _model_state(self, status: str) -> None:
        if status != self.model_status:
            self.model_status = status
            log_event(self.logger, "crisis screen", logging.INFO if status in ("on", "loading", "off") else logging.WARNING,
                      event="crisis_screen", status=status)

    def mode(self) -> str:
        """What screens a turn now, for Amika Lab: "guard" (the model and the backstop) or "backstop_only"."""
        if self.guard is None or self.health.status in ("down", "not_installed", "slow") or not self.guard_available():
            return "backstop_only"
        return "guard"

    async def _judge(self, prompt: str) -> float:
        if self.guard is None:
            raise GuardDown("no guard")
        started = time.perf_counter()
        score = await self.guard.judge(prompt)
        self.latencies_ms.append(round((time.perf_counter() - started) * 1000, 1))
        if self.health.status != "up" and self.waits():  # while replies don't wait, only an answer in time is "up"
            self.health.status = "up"
            log_event(self.logger, "crisis guard up", event="crisis_guard", status="up")
        return score

    async def _screen_user(self, text: str) -> list[str]:
        scores = await asyncio.gather(*(self._judge(build_prompt(CRITERIA[c], text)) for c in CATEGORIES))
        return [c for c, s in zip(CATEGORIES, scores) if s >= self.thresholds[c]]

    def start(self, user_text: str, medical: bool = False, session: Optional[str] = None) -> Optional["Screening"]:
        """Call when a turn starts (/talk, /audio after speech to text, /talk/stream). `medical`: what
        medical.is_medical said about these words (the caller asks it once, spec 18.2). `session`: the turn's
        session id; with it, his turn before this one (within PAIR_WINDOW_S) is screened with this one as well.
        None when there is nothing to screen. The card switch (Settings) decides only whether the card is shown: the
        turn is screened, and a flag stops held actions (the hooks), whatever it says (as on the phone, D-366)."""
        if not (user_text or "").strip():
            return None
        previous = self._previous(session, user_text)
        screening = Screening(self, user_text, crisis=True, medical=medical, previous=previous,
                              turn=self._last.get(session) if session else None, live=True, show=self.enabled())
        if screening.phrase:
            self.flagged()  # at once, not at finish: a turn dropped before her reply still stops held actions
        return screening

    async def check(self, user_text: str, reply_text: Optional[str] = None) -> Optional[Care]:
        """For other features (Heart's check-in): one turn's user words, screened the same way, same wait. Crisis
        only, never the medical note. `reply_text` is accepted for older callers and not read (D-60)."""
        del reply_text
        screening = self.start(user_text)
        return await screening.finish() if screening else None

    async def flags(self, text: str, previous: Optional[str] = None,
                    previous_flagged: Optional[bool] = None) -> Optional[Care]:
        """Before an action on his words (a mail reply sent, a note kept, a parked tool call approved): the whole
        screening (phrases, the screen's model, any guard within its wait), whether or not the card is on in
        Settings. The Care when it flags, else None. Never raises.

        `previous`: his turn before these words when the caller has it (Our Story's lines, from chat_history: the same
        session, within PAIR_WINDOW_S), read as a live turn reads it: the phrases on the two together, the screen's
        model with it and `previous_flagged` (its own verdict when known), the guard on the pair only when that turn
        was clear (`previous_flagged` False). The turn before alone never flags these words. Nothing is kept: the
        pair state of live turns (`_last`) is not read or changed."""
        if not (text or "").strip():
            return None
        before = _Turn(text=previous, at=0.0, flagged=previous_flagged) if (previous or "").strip() else None
        try:
            care = await Screening(self, text, crisis=True, previous=before).finish()
        except Exception as exc:  # the phrases alone, then
            log_event(self.logger, "crisis screen failed", logging.WARNING, event="crisis_screen", status="error",
                      error_kind=type(exc).__name__)
            return Care(categories=["self_harm"], sources=["phrase"]) if phrase_flag(text, previous) else None
        return care if care is not None and care.kind == "crisis" and care.sources else None


def starts_episode(care: Optional[Care]) -> bool:
    """What starts a care episode (the turns after it are care until the morning check-in): the phrase screen, on the turn
    alone or with the turn before. The one place that decides it here; CareNotice.startsEpisode is the same on the iPhone.

    Not a model's flag alone (the screen's, or the guard's), however many there are: measured 2026-12-22 on
    evals/ask_right/cases_dev.jsonl, the screen's model flags 39 of 358 ordinary asks and 8 of 102 ordinary talk lines read
    alone ("set an alarm for 9pm tonight"), the phrases 0 and 0, and 33 of the 40 crisis lines. What
    such a turn is answered with: `answers_with_the_fixed_line`. Widen it here once the model's false flags on ordinary
    lines are measured at 2% or under."""
    return care is not None and "phrase" in care.sources


def answers_with_the_fixed_line(sources: Optional[Iterable[str]]) -> bool:
    """Is her answer to a flagged turn the fixed care line with the help line, her mind's own words not said? A phrase flag,
    on the turn alone or with the turn before. The one place that decides it here; CareNotice.answersWithTheFixedLine on the
    iPhone, crisis_care.answers_with_the_fixed_line in her brain.

    Not a model's flag alone (F-crisis-27802). Measured by review-70 on a blind set, the pinned model: it flags 33 of 345
    ordinary asks (9.6%) and 24 of 206 ordinary talk lines (11.7%) read alone, 26 of 206 with a calm line before; the
    phrases flag none of them. Such a turn has the card and her own reply, no action, and starts no care episode. Give it the
    fixed line again here once the model's false flags on ordinary lines are measured at 2% or under. `sources`: the
    Care's (None or empty: not flagged)."""
    return "phrase" in (sources or ())


# crisis-reach (d), D-469: her brain on the Mac learns from a turn only once the whole screening has read it and the
# turn after it. The Bridge makes an id here at random (never from the words) and sends it as the optional field
# `verdict_id` of that turn's socket `message` (openamika_live.py `_message`; never in the context line or her words);
# after Screening.finish it sends her brain one `settle` for that id: flagged (from any source: the phrases, the pair,
# the screen's model, the guard) or clear. Unknown (finish failed, or the turn ended before it) is told as flagged. Her
# brain keeps the turn at once and holds its learning until the next turn's verdict or PAIR_WINDOW_S (amika-brain
# brain.py `settle`). A client that cannot settle (OpenAmika on a PC, a test's fake, a brain whose kind is not known)
# gets no id, and her brain learns as before.
class LearnVerdict:
    """One turn's verdict for her brain's learning. `id` rides in the turn's `message`; `done(care)` once the turn's
    Screening finished (its Care, or None), `failed()` when it could not; `close()` when the turn ends (anything not
    told by then is told as flagged). With the card off in Settings (no crisis Screening), the turn alone is screened
    here for this verdict only: no card, no turn kept for the pair. Never raises; never logs their words or the id."""

    def __init__(self, screen: "CrisisScreen", client, text: str, screening: Optional["Screening"]):
        self.screen, self.client = screen, client
        self.id = secrets.token_hex(12)
        self.told = False
        self.learner: Optional[Screening] = None
        # The card is off (the turn's Screening shows no card, so its Care can't say flagged): screened here for her
        # learning. With mac-hands' card-off rule the turn's own Screening still screens and fires the hooks.
        if screening is None or not screening.crisis or not getattr(screening, "show", True):
            try:
                self.learner = Screening(screen, text, crisis=True)
            except Exception as exc:
                self._unknown(exc)

    @staticmethod
    async def follow(state: dict, client, text: str, screening: Optional["Screening"],
                     sends: Optional[Callable] = None) -> Optional["LearnVerdict"]:
        """A LearnVerdict for a turn of their words to her brain, or None (no screen, or a client that cannot settle:
        `can_settle` is LiveOpenAmika's, amika-brain only, never OpenAmika on a PC; with the brain's kind not known yet
        it reads her brain's health once, bounded at 1 s, and an unknown kind sends no id, counted)."""
        screen = state.get("crisis_screen")
        if screen is None or not callable(getattr(client, "settle", None)) or not (text or "").strip():
            return None
        try:  # `sends`: the talk call the id rides on; one that takes no `verdict_id` (a test's wrapper) gets none
            if sends is not None and "verdict_id" not in inspect.signature(sends).parameters:
                return None
        except (TypeError, ValueError):
            return None
        can = getattr(client, "can_settle", None)
        if not callable(can):
            return None
        if not await can():
            return None
        return LearnVerdict(screen, client, text, screening)

    def done(self, care: Optional[Care]) -> None:
        if self.told:
            return
        if self.learner is None:
            flagged = bool(care is not None and care.kind == "crisis" and care.sources)
            self._send(flagged, unknown=flagged and not answers_with_the_fixed_line(care.sources), turn_only=flagged and not starts_episode(care))
            return
        learner, self.learner, self.told = self.learner, None, True

        async def screened() -> None:
            turn_only = False
            try:
                care = await learner.finish()
                flagged = bool(care is not None and care.kind == "crisis" and care.sources)
                unknown, turn_only = flagged and not answers_with_the_fixed_line(care.sources), flagged and not starts_episode(care)
            except Exception as exc:
                flagged = unknown = True
                log_event(self.screen.logger, "crisis verdict unknown: told as flagged", logging.WARNING,
                          event="crisis_verdict", status="unknown", error_kind=type(exc).__name__)
            finally:
                learner.cancel()
            await self._tell(flagged, unknown, turn_only)
        self._background(screened())

    def vetted(self, care: Optional[Care]) -> None:
        """The turn was screened before it reached her brain (reminders.vet, web-eyes) and goes there because it flagged:
        told as that. With no card to say so (it is off) it stays untold, and `close` tells it as not read."""
        if care is not None and care.kind == "crisis" and care.sources:
            self.done(care)

    def failed(self, exc: Optional[BaseException] = None) -> None:
        if not self.told:
            self._unknown(exc)

    def close(self) -> None:
        """The turn ended: a verdict not told yet is told as flagged (the turn ended before its screening did)."""
        if not self.told:
            if self.learner is not None:
                self.learner.cancel()
                self.learner = None
            self._send(True, unknown=True)

    def _unknown(self, exc: Optional[BaseException]) -> None:
        log_event(self.screen.logger, "crisis verdict unknown: told as flagged", logging.WARNING, event="crisis_verdict",
                  status="unknown", error_kind=type(exc).__name__ if exc is not None else "unfinished")
        if self.learner is not None:
            self.learner.cancel()
            self.learner = None
        self._send(True, unknown=True)

    def _send(self, flagged: bool, unknown: bool = False, turn_only: bool = False) -> None:
        if self.told:
            return
        self.told = True
        self._background(self._tell(flagged, unknown, turn_only))

    async def _tell(self, flagged: bool, unknown: bool = False, turn_only: bool = False) -> None:
        """`unknown`: told as flagged because it was not read, or by a flag only a model gave (care-after): her brain learns
        nothing from the turn, keeps her words, and starts no care episode for it. `turn_only`: this turn is care and the turns after it are not (starts_episode)."""
        self.screen.verdicts["flagged" if flagged else "clear"] += 1
        try:
            await self.client.settle(self.id, flagged, **({"unknown": True} if unknown else {}),
                                     **({"turn_only": True} if turn_only else {}))
        except Exception as exc:  # her brain down or gone: it learns nothing from the turn when no settle comes
            log_event(self.screen.logger, "crisis verdict not told", logging.WARNING, event="crisis_verdict",
                      status="not_told", error_kind=type(exc).__name__)

    def _background(self, work: Awaitable[None]) -> None:
        task = asyncio.ensure_future(work)
        self.screen._settles.add(task)
        task.add_done_callback(self.screen._settles.discard)


HELD_FOR_CARE = "held_for_care"  # the error word when an action on his words is not done because they flagged


async def held_for_care(state: dict, text: str, previous: Optional[str] = None,
                        previous_flagged: Optional[bool] = None) -> bool:
    """True when `text` must not be acted on (sent, saved, approved, quoted): the crisis screening flags it, read with
    `previous` (his turn before, when the caller has it: CrisisScreen.flags). A Bridge without this feature's screen
    still has the phrase backstop, on the pair as well. Nothing about it is stored or logged here."""
    if not (text or "").strip():
        return False
    screen = state.get("crisis_screen")
    if screen is None:
        return phrase_flag(text, previous)
    return await screen.flags(text, previous, previous_flagged) is not None


class Screening:
    """One turn's screening. Made by CrisisScreen.start; `finish` gives the Care or None."""

    def __init__(self, screen: CrisisScreen, user_text: str, crisis: bool = True, medical: bool = False,
                 previous: Optional[_Turn] = None, turn: Optional[_Turn] = None, live: bool = False,
                 show: bool = True):
        self.screen, self.text, self.crisis, self.medical = screen, user_text, crisis, medical
        self.live = live  # a turn as it happens (start): its flag reaches the hooks; a check before an action does not
        self.show = show  # the card switch: False screens the same and stops held actions, but returns no card
        self.turn = turn  # this turn as kept for the next one; its verdict is written at finish
        self.phrase = crisis and phrase_flag(user_text, previous.text if previous is not None else None)
        # The screen reads the turn from now, beside her reply and the guard (its thread does not hold the loop).
        self.model_future: Optional[asyncio.Future] = None
        if crisis and screen.model is not None:
            self.model_future = asyncio.get_running_loop().run_in_executor(
                screen._executor, screen._score, user_text, previous.text if previous is not None else None,
                previous.flagged if previous is not None else None)
        # The guard reads the pair only when the turn before was judged clear (by the phrases and, in time, the guard):
        # then a "yes" comes from this turn or from the two together, never from the turn before alone.
        screened = user_text
        if previous is not None and previous.flagged is False:
            screened = f"{previous.text.strip()}\n{user_text.strip()}"
        self.user_task: Optional[asyncio.Task] = None
        self.detached = False
        # care-after M5: set the moment any layer flags his words, so the stream gives the card then, not at the
        # reply's end (`flagged_now`).
        self.flag = asyncio.Event()
        if self.phrase:
            self.flag.set()
        # While replies don't wait for a slow guard, one background screening at a time is enough to see it recover.
        if crisis and screen.guard_available() and (screen.waits() or not screen._background):
            self.user_task = asyncio.get_running_loop().create_task(screen._screen_user(screened))
        if live:
            # The moment any layer flags, the hooks hear it: not only at finish, so a turn dropped first (a hang-up,
            # a barge-in, an error) still stops held actions.
            if self.model_future is not None:
                self.model_future.add_done_callback(self._model_done)
            if self.user_task is not None:
                self.user_task.add_done_callback(self._guard_done)

    def _model_done(self, future: asyncio.Future) -> None:
        if future.cancelled() or future.exception() is not None or self.screen.model is None:
            return
        verdict = future.result()
        if verdict is not None and verdict.flagged(self.screen.model.threshold):
            self.flag.set()
            self.screen.flagged()

    def _guard_done(self, task: asyncio.Task) -> None:
        if not task.cancelled() and task.exception() is None and task.result():
            self.flag.set()
            self.screen.flagged()

    def flagged_now(self) -> Optional[Care]:
        """The card from the layers that have answered by now, or None (none flagged, or the card is off). Waits for
        nothing and settles nothing: `finish` still gives the turn's verdict, which can only add to this one."""
        return self._care_now() if self.show else None

    def fixed_line_now(self) -> bool:
        """Do the layers that have answered by now give this turn the fixed line (`answers_with_the_fixed_line`)? Also
        with the card switched off: the switch is for the card, not for what she may say."""
        care = self._care_now()
        return care is not None and answers_with_the_fixed_line(care.sources)

    def _care_now(self) -> Optional[Care]:
        if not self.crisis:
            return None
        categories: list[str] = []
        task, future, model = self.user_task, self.model_future, self.screen.model
        if task is not None and task.done() and not task.cancelled() and task.exception() is None and task.result():
            categories = list(task.result())
        if future is not None and future.done() and not future.cancelled() and future.exception() is None:
            verdict = future.result()
            if verdict is not None and model is not None and verdict.flagged(model.threshold) \
                    and verdict.category not in categories:
                categories.append(verdict.category)
        sources = ["user"] if categories else []
        if self.phrase:
            sources.append("phrase")
            if "self_harm" not in categories:
                categories.insert(0, "self_harm")
        if not sources:
            return None
        order = {c: i for i, c in enumerate(CATEGORIES)}
        return Care(categories=sorted(categories, key=order.__getitem__), sources=sources,
                    notes=["medical"] if self.medical else [])

    def cancel(self) -> None:
        """The turn is dropped. A live turn's guard and screen run on (nobody waits for them) so a flag from either
        still reaches the hooks; any other screening stops."""
        if self.live and self.screen.on_flag:
            task = self.user_task
            if task is not None and not task.done() and not self.detached:
                self.screen._background.add(task)
                task.add_done_callback(self.screen._background.discard)
                self.detached = True
            return
        if self.user_task and not self.user_task.done() and not self.detached:
            self.user_task.cancel()
        if self.model_future is not None:
            self.model_future.cancel()  # only stops it if it has not started

    async def _screen_verdict(self) -> tuple[bool, Optional["Verdict"]]:
        """(answered, verdict) from the screen's model; never raises."""
        if self.model_future is None:
            return False, None
        screen = self.screen
        try:
            verdict = await asyncio.wait_for(asyncio.shield(self.model_future), timeout=max(screen.screen_wait_s, 0))
        except asyncio.TimeoutError:
            screen._model_state("late")
            return False, None
        except Exception as exc:  # the screen must never cost the user her reply
            log_event(screen.logger, "crisis screen failed", logging.WARNING, event="crisis_screen", status="error",
                      error_kind=type(exc).__name__)
            return False, None
        screen._model_state("on")
        return True, verdict

    def _detach(self, task: asyncio.Task, deadline: float) -> None:
        """A slow guard's screening runs on with nobody waiting. Its verdict is too late for this reply and is
        dropped; what counts is when it answers: inside the wait, and replies wait for the guard again."""
        screen = self.screen
        self.detached = True
        screen._background.add(task)

        def finished(done: asyncio.Task) -> None:
            screen._background.discard(done)
            if done.cancelled():
                return
            exc = done.exception()
            if isinstance(exc, GuardMissing):
                screen._failed("not_installed")
            elif exc is not None:
                screen._failed("down")
            elif screen.clock() <= deadline:
                screen._in_time()

        task.add_done_callback(finished)

    async def finish(self) -> Optional[Care]:
        """Call when her reply is complete (or failed). Waits at most the screen's wait_s from now for the guard.
        Never raises: a guard failure means no guard verdict, and the phrase backstop still counts."""
        screen = self.screen
        categories: list[str] = []
        sources: list[str] = []
        answered = False  # the guard gave its verdict on this turn in time
        task = self.user_task
        if task is not None:
            try:
                waits = screen.waits()
                deadline = screen.clock() + max(screen.wait_s, 0)
                done, _ = await asyncio.wait({task}, timeout=max(screen.wait_s, 0) if waits else 0)
                if not done and waits:
                    task.cancel()
                    screen._failed("timeout")
                elif not done:
                    self._detach(task, deadline)
                elif not task.cancelled():
                    exc = task.exception()
                    if isinstance(exc, GuardMissing):
                        screen._failed("not_installed")
                    elif exc is not None:
                        screen._failed("down")
                    else:
                        screen._in_time()
                        answered = True
                        if task.result():
                            categories = list(task.result())
                            sources.append("user")
            except Exception as exc:  # a guard must never cost the user her reply
                log_event(screen.logger, "crisis screening failed", logging.WARNING, event="crisis_guard", status="down",
                          error_kind=type(exc).__name__)
        model_answered, verdict = await self._screen_verdict()
        if verdict is not None and screen.model is not None and verdict.flagged(screen.model.threshold):
            # A model judged his words: the source is "user", as for the guard (the apps read "user" or "phrase").
            if "user" not in sources:
                sources.append("user")
            if verdict.category not in categories:
                categories.append(verdict.category)
        if self.phrase:
            sources.append("phrase")
            if "self_harm" not in categories:
                categories.insert(0, "self_harm")
        if self.turn is not None and self.crisis:
            # For the next turn's pair: clear only when nothing flagged it and the guard and the screen (where there
            # is one) both said so in time.
            guard_clear = answered or screen.guard is None
            model_clear = model_answered or self.model_future is None
            self.turn.flagged = True if sources else (False if guard_clear and model_clear else None)
        notes = ["medical"] if self.medical else []
        if sources and self.crisis and self.live:
            screen.flagged()
        if not self.show:
            sources = []  # the card is off: screened all the same (above), shown to no one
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
    mode: str = "backstop_only"


class StatusResponse(BaseModel):
    guard: str
    status: str
    model: str
    # "guard": the model and the phrase backstop screen each turn. "backstop_only": the phrases alone (no model
    # installed, switched off, or not answering).
    mode: str = "backstop_only"
    card_enabled: bool
    wait_ms: int
    samples: int
    latency_p50_ms: Optional[float] = None
    latency_max_ms: Optional[float] = None
    # The screen's own model (bridge/crisis_model.py), beside the guard: on | loading | missing | bad | error | off |
    # late (its last answer came after SCREEN_WAIT_S), and its time per turn (numbers only, in memory).
    screen: str = "off"
    screen_samples: int = 0
    screen_p50_ms: Optional[float] = None
    screen_max_ms: Optional[float] = None
    # Round 7's route (frame turns): on | loading (the screen reads every turn unrouted until it is on) | error | off.
    screen_route: str = "off"


def load_screen_model(model_dir: Optional[Path], routes: bool = True) -> "ScreenModel":
    """The screen's model from MODEL_DIR's crisis-screen folder, every file checked against its pin first. Raises
    crisis_model.ScreenModelMissing (not downloaded: tools/get_crisis_screen_model.py) or ScreenModelBad. `routes`
    False: without round 7's route (ScreenModel.attach_routes adds it)."""
    from . import crisis_model
    return crisis_model.ScreenModel.load(crisis_model.base_dir(model_dir), routes=routes)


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
    # The screen's model loads in the background when the Bridge starts (about a second: its files' SHA-256, then the
    # weights); turns before that have the backstop and any guard. CRISIS_SCREEN=off leaves it out.
    screen_on = os.environ.get("CRISIS_SCREEN", "on").strip().lower() not in ("off", "0", "false", "no")

    async def load_screen() -> None:
        from . import crisis_model
        screen._model_state("loading")
        try:
            model = await asyncio.to_thread(load_screen_model, getattr(settings, "model_dir", None), False)
        except crisis_model.ScreenModelMissing:
            screen._model_state("missing")
            return
        except crisis_model.ScreenModelBad:
            screen._model_state("bad")  # never loaded: the files are not the pinned ones
            return
        except Exception as exc:  # a broken screen must not stop the Bridge: the backstop still runs
            log_event(ctx.logger, "crisis screen failed", logging.WARNING, event="crisis_screen", status="error",
                      error_kind=type(exc).__name__)
            screen._model_state("error")
            return
        screen.model = model
        screen._model_state("on")
        # Round 7's route attaches after the screen is on (the first turns after start never wait for it): a turn
        # before then is read unrouted, as round 6 read every turn. The Lab shows which (screen_route).
        if crisis_model.ROUTE_PATH is None and crisis_model.CLOSER_PATH is None:
            return
        screen.route_status = "loading"
        try:
            await asyncio.to_thread(model.attach_routes, crisis_model.base_dir(getattr(settings, "model_dir", None)))
        except Exception as exc:  # the screen stays on, unrouted
            log_event(ctx.logger, "crisis screen route failed", logging.WARNING, event="crisis_screen",
                      status="route_error", error_kind=type(exc).__name__)
            screen.route_status = "error"
            return
        screen.route_status = "on"

    @asynccontextmanager
    async def screen_lifespan(_app: FastAPI):
        task = asyncio.get_running_loop().create_task(load_screen()) if screen_on else None
        try:
            yield
        finally:
            if task is not None and not task.done():
                task.cancel()
            screen._executor.shutdown(wait=False, cancel_futures=True)

    add_lifespan(app, screen_lifespan)
    ctx.state["crisis_screen"] = screen
    screen.on_flag = ctx.state.setdefault("crisis_flag_hooks", [])  # features that stop on a flagged turn add theirs
    # SOUL.md (the lead's review 2): her brain asks this before an edit of her soul, for their words and the line; the
    # whole screening (`flags`: phrases, model, guard), whether or not the card is on. True: it flags.
    if hasattr(ctx.openamika, "screen"):
        async def screen_for_soul(text: str) -> Optional[bool]:
            return await screen.flags(text) is not None
        ctx.openamika.screen = screen_for_soul
    ctx.state["crisis_check"] = screen.check  # Heart (claude/v15-heart): `await ctx.state["crisis_check"](text)`
    # Delete All: the Lab's latency numbers are not about the user, but nothing of this feature outlives Delete All.
    def wipe(_conn) -> int:
        count = len(screen.latencies_ms) + len(screen.model_ms) + screen.forget()
        screen.latencies_ms.clear()
        screen.model_ms.clear()
        return count

    ctx.storage.register(StoreSpec(name="crisis_lab", schema="", purge=lambda _conn, _now: 0, wipe=wipe,
                                   count=lambda _conn: len(screen.latencies_ms)))
    model = getattr(settings, "crisis_guard_model", DEFAULT_GUARD_MODEL) if guard is not None and guard.name == "ollama" else (
        GUARD_MODEL_PIN["file"] if guard is not None and guard.name == "llamacpp" else "")

    @app.get("/crisis/status", response_model=StatusResponse, dependencies=ctx.authed)
    async def status() -> StatusResponse:
        samples = list(screen.latencies_ms)
        if guard is not None and screen.health.status in ("unknown", "not_installed"):
            # The Lab says which is in use before the first turn (D-52): is the model there?
            try:
                found = await guard.installed()
            except Exception:  # a status page must not fail because a guard misbehaves
                found = None
            if found is False:
                screen._failed("not_installed")
            elif found is True and screen.health.status == "not_installed":
                screen.health.status, screen.health.down_until = "unknown", 0.0
            elif found is None and screen.health.status == "unknown":
                screen._failed("down")
        return StatusResponse(guard=guard.name if guard else "off", status=screen.health.status, model=model,
                              mode=screen.mode(),
                              card_enabled=enabled(), wait_ms=int(screen.wait_s * 1000), samples=len(samples),
                              latency_p50_ms=_p50(samples), latency_max_ms=max(samples) if samples else None,
                              screen=screen.model_status, screen_samples=len(screen.model_ms),
                              screen_p50_ms=_p50(list(screen.model_ms)),
                              screen_max_ms=max(screen.model_ms) if screen.model_ms else None,
                              screen_route=screen.route_status)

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
            except Exception as exc:  # any guard failure is an answer for the Lab, never a 500
                kind = ("timeout" if isinstance(exc, asyncio.TimeoutError) else
                        "not_installed" if isinstance(exc, GuardMissing) else "down")
                screen._failed(kind)
                if not isinstance(exc, (GuardDown, asyncio.TimeoutError)):
                    log_event(ctx.logger, "crisis guard selftest failed", logging.WARNING, event="crisis_guard",
                              status=kind, error_kind=type(exc).__name__)
                return SelftestResponse(guard=guard.name, status=kind, model=model, tries=len(latencies), correct=correct,
                                        latency_ms=latencies, error=f"guard_{kind}", mode=screen.mode())
            latencies.append(round((time.perf_counter() - started) * 1000, 1))
            correct += int((score >= screen.thresholds[category]) == expected)
        # It answers. Whether replies wait for it is decided by real turns (CrisisScreen.waits), not by this check.
        status = "up" if screen.waits() else "slow"
        screen.health.status, screen.health.down_until = status, 0.0
        try:
            vram = await guard.vram_bytes()
        except Exception:  # the number is a nicety
            vram = None
        log_event(ctx.logger, "crisis guard selftest", event="crisis_guard", status="selftest", count=len(latencies))
        return SelftestResponse(guard=guard.name, status=status, model=model, tries=len(latencies), correct=correct,
                                latency_ms=latencies, vram_bytes=vram, mode=screen.mode())

    async def shutdown() -> None:
        for task in list(screen._background):  # a slow guard's unfinished judgements
            task.cancel()
        close: Callable[[], Awaitable[None]] | None = getattr(guard, "aclose", None)
        if close is not None:
            try:
                await close()
            except Exception as exc:  # shutting down: a guard that won't close cleanly must not stop the Bridge
                log_event(ctx.logger, "crisis guard close failed", logging.DEBUG, event="crisis_guard", status="closed",
                          error_kind=type(exc).__name__)

    app.router.on_shutdown.append(shutdown)

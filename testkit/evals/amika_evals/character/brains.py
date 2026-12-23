"""Which brain the character eval scores: `--brain python | python-pipe | swift` (docs/briefs/phone-eval.md).

- `python`: today's path. Her AmikaBrain, MemoryStore, persona and mind in this process, reached over Socket.IO
  as the Bridge reaches her (harness.Talk). The flows hold the real objects.
- `python-pipe`: the same Python brain in a process of its own (`python -m amika_evals.character.brains serve`),
  driven over the channel the Swift brain uses. It exists to prove the channel: the same seed gives the same
  replies and scores as `python`.
- `swift`: the Swift brain, `amika-phone-turn` (AmikaCore, built on Linux), behind the same channel.

The channel: JSON lines on the child's stdin and stdout, one request and one answer at a time:
    -> {"id": 3, "op": "turn", "clock": {"mind": "2026-11-18T19:40:00", "store": 1763523600.0}, "seed": 12345, ...}
    <- {"id": 3, "ok": true, ...}              or  {"id": 3, "ok": false, "error": "..."}
Every request carries her clock (`mind`: the minute her context says; `store`: the time her memory writes, null for
the real time) and the run's seed for her next model call. The ops are in PROTOCOL below; the Swift executable
answers the same ones (AmikaCore/Sources/AmikaPhoneTurnKit/Channel.swift).

Through the pipe the flows get stand-ins with the attributes they already use (brain.honesty_fired, store.recall,
mind.clock_now, talk.turn ...), so week, follow-up, memory-long and the sets run the same code for every brain.
"""
from __future__ import annotations

import asyncio
import json
import os
import shlex
import subprocess
import sys
import time
from dataclasses import dataclass
from datetime import datetime
from pathlib import Path
from types import SimpleNamespace
from typing import Any, Callable, Optional

from . import harness

KINDS = ("python", "python-pipe", "swift")
FIRED = ("honesty", "crisis", "recall", "story", "canon", "day", "name")
# Every op, its arguments and what it answers. The Swift side's test reads this list (test_brains.py checks both).
PROTOCOL = {
    "hello": "-> {brain, protocol, pieces}",
    "open": "persona {user_name, city, folder|null, shipped}, variant {name, options, mind}, model, num_ctx, mind_url, store "
            "(path) -> {}",
    "start": "max_turns, learn, learn_call (Swift: ask her mind what an exchange says; default false, as the app), learn_idle_s, preread, splice|null -> {max_turns}",
    "turn": "text, context, note -> {segments [{text, tone}], error, raw, prompt [{role, content}], stats {...}, "
            "path, acted, acted_by, actions [...]}",
    "route": "text, mac|null, reset -> {path, acted, acted_by, actions [...], line|null} (the app's route, no model; it reads no calendar: a case's calendar reaches the hands only through `turn`'s context)",
    "speaks_first": "kind (morning|follow_up|check_in), fire_at, closed_morning (optional, the closed morning gate), asked (optional: keys already asked) -> {due {key, text}|null, ran, context, raw, segments [{text, tone}], "
                    "joined, gate (pass|drop), reason, booked, booked_by (her|fixed|check_in|none), pick {key, thing ("" when only its day is named, round 5), relation (on_the_day|day_after|open), asks, event_on}|null, prompt [...], stats {...}} "
                    "(her words are the code's: a fixed form around their one thing, no model asked; ran = a line was written) "
                    "kind plan (no fire_at), asked, event_lines (optional, default false as the app: off since round 7, F-rules-01, so the plan books no line about their things) -> {lines [{kind, fire_at, booked, pick, reason, booked_by}], reason}: what the app's write-ahead books at the clock in one call, on an empty ledger (with event_lines true: her next morning, each dated thing's own mornings within 7 days, the evening follow-up), one ask per thing across them "
                    "(Swift only: AmikaCore SpeaksFirstWriter.write, as the app writes her first word ahead)",
    "recall": "text, max_turns, note, mark -> {block}",
    "fired": "-> {honesty, crisis, recall, story, canon, day, name, deed (null: this brain has no deed care)}",
    "archive": "turn_id, user, reply, raw -> {learning}",
    "wait_learning": "-> {}",
    "add_turn": "turn_id, user, reply, raw, kind, at -> {}",
    "learn": "key, kind, text, at -> {}",
    "learn_from": "text, at|null -> {count}",
    "facts": "-> {facts [{key, kind, text, at, event_on, person}]}",
    "profile": "-> {items [{kind, text, person, key, source, event_on}]}: what she knows of them, by kind (knows.py, MemoryKnows)",
    "history": "-> {facts [...]}",
    "threads": "-> {threads [{key, text, said_at, event_on, state, asked_at, settled_at}]}",
    "counts": "-> {counts {...}}",
    "delete_all": "-> {deleted {...}}",
    "close_store": "-> {}",
    "stop": "-> {} (the brain stopped; the store stays open)",
    "bye": "-> {} (then the process exits)",
}
PROTOCOL_VERSION = 1
PIECES: dict = {}  # what the last pipe brain said it ran (Swift: stubs or the real pieces), for the report's meta
DEFAULT_SWIFT = harness.REPO / "AmikaCore" / ".build" / "release" / "amika-phone-turn"


class BrainError(RuntimeError):
    pass


# ------------------------------------------------------------------------------------------------ in this process
class Local:
    """Her Python brain in this process, built as the flows always built it. `python` uses it directly; the
    `python-pipe` server holds one and answers the channel's ops with it."""

    def __init__(self, ollama, model: str, variant: harness.Variant, num_ctx: int, store_path: Path,
                 store_clock: Optional[Callable[[], float]] = None):
        from amika_brain.memory import MemoryStore
        from amika_brain.persona import Persona

        self.persona = Persona(**({"folder": variant.folder} if variant.folder else {}), user_name=harness.USER_NAME,
                               city=harness.CITY)
        self.mind = harness.make_mind(ollama, model, self.persona, variant, num_ctx)
        self.store = MemoryStore(store_path, **({"clock": store_clock} if store_clock else {}))
        self.brain = self.runner = self.talk = None

    async def start(self, *, max_turns: int = 12, learn: bool = False, learn_idle_s: float = 20.0, preread: bool = True,
                    serve: bool = True) -> None:
        """Her brain on this store (it reads the newest turns back as her history, so seed the store first), and,
        with `serve`, the Socket.IO server and the Bridge's side of it."""
        from aiohttp import web

        from amika_brain.brain import AmikaBrain

        kwargs: dict[str, Any] = {"testing": True, "learn": learn, "preread": preread}
        if learn_idle_s != 20.0:
            kwargs["learn_idle_s"] = learn_idle_s
        if max_turns != 12:
            kwargs["max_turns"] = max_turns
        self.brain = AmikaBrain(self.mind, self.store, self.persona, **kwargs)
        if serve:
            self.runner = web.AppRunner(self.brain.app, handle_signals=False, shutdown_timeout=0.2)
            await self.runner.setup()
            port = harness.free_port()
            await web.TCPSite(self.runner, "127.0.0.1", port).start()
            self.talk = harness.Talk(f"http://127.0.0.1:{port}")
            await self.talk.__aenter__()

    async def stop(self) -> None:
        if self.talk is not None:
            await self.talk.__aexit__(None, None, None)
        if self.runner is not None:
            await self.runner.cleanup()
        self.brain = self.runner = self.talk = None

    async def close(self) -> None:
        await self.stop()
        self.store.close()


# ------------------------------------------------------------------------------------------------ through the pipe
class Pipe:
    """A brain process behind the channel. One request at a time; blocking reads (the flows run one turn at a time)."""

    def __init__(self, command: list[str], env: Optional[dict] = None, timeout_s: float = 900.0):
        self.command, self.timeout_s, self.next_id = command, timeout_s, 0
        self.proc = subprocess.Popen(command, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=None, text=True,
                                     encoding="utf-8", bufsize=1, env=env)
        self.clock: Callable[[], dict] = lambda: {}
        self.seed: Callable[[], int] = lambda: 0

    def call(self, op: str, **args) -> dict:
        if self.proc.poll() is not None:
            raise BrainError(f"the brain process ended (exit {self.proc.returncode})")
        self.next_id += 1
        request = {"id": self.next_id, "op": op, "clock": self.clock(), "seed": self.seed(), **args}
        assert self.proc.stdin is not None and self.proc.stdout is not None
        self.proc.stdin.write(json.dumps(request, ensure_ascii=False) + "\n")
        self.proc.stdin.flush()
        line = self.proc.stdout.readline()
        if not line:
            raise BrainError(f"the brain process said nothing to {op!r} (exit {self.proc.poll()})")
        answer = json.loads(line)
        if answer.get("id") != request["id"]:
            raise BrainError(f"answer {answer.get('id')} to request {request['id']}")
        if not answer.get("ok"):
            raise BrainError(f"{op}: {answer.get('error')}")
        return answer

    def close(self) -> None:
        if self.proc.poll() is None:
            try:
                self.call("bye")
            except (BrainError, OSError, ValueError):
                pass
            try:
                self.proc.wait(10)
            except subprocess.TimeoutExpired:
                self.proc.kill()
                self.proc.wait(5)


class PipeMind:
    """Her mind's attributes the flows set and read: clock_now, seed, record."""

    def __init__(self) -> None:
        self.clock_now = datetime.fromisoformat(harness.DEFAULT_NOW)
        self.seed = 0
        self.record: dict = {}


class PipeStore:
    """Her memory's methods the flows call, each one op."""

    def __init__(self, pipe: Pipe):
        self.pipe = pipe
        self.clock: Callable[[], float] = time.time  # the real time, as MemoryStore's default

    def recall(self, message: str, skip_recent: int = 12, note: bool = False, mark: bool = True, calm: bool = True):
        # `calm` (memory.py): the Swift turn decides it from its own crisis screen; a flow's recall is never flagged
        block = self.pipe.call("recall", text=message, max_turns=skip_recent, note=note, mark=mark)["block"]
        return SimpleNamespace(block=lambda: block)

    def add_turn(self, turn_id: str, user_text: str, reply_text: str, reply_raw: str, kind: str = "talk",
                 at: Optional[float] = None) -> None:
        self.pipe.call("add_turn", turn_id=turn_id, user=user_text, reply=reply_text, raw=reply_raw, kind=kind, at=at)

    def learn(self, key: str, kind: str, text: str, at: Optional[float] = None) -> None:
        self.pipe.call("learn", key=key, kind=kind, text=text, at=at)

    def learn_from(self, user_text: str, at: Optional[float] = None) -> int:
        return int(self.pipe.call("learn_from", text=user_text, at=at).get("count") or 0)

    def facts(self) -> list:
        return [SimpleNamespace(**f) for f in self.pipe.call("facts")["facts"]]

    def history(self) -> list:
        return [SimpleNamespace(**f) for f in self.pipe.call("history")["facts"]]

    def threads(self) -> list:
        return [SimpleNamespace(**t) for t in self.pipe.call("threads")["threads"]]

    def counts(self) -> dict:
        return dict(self.pipe.call("counts")["counts"])

    def close(self) -> None:
        self.pipe.call("close_store")


class _Learning:
    """brain._learning through the pipe: awaiting it waits for her idle learn call in the brain process."""

    def __init__(self, pipe: Pipe):
        self.pipe = pipe
        self.result: dict = {}  # the brain's account of its learn calls (calls, kept, each raw answer)

    def __await__(self):
        self.result = dict(self.pipe.call("wait_learning"))
        return iter(())


class PipeBrain:
    """Her brain's counters and archive, through the pipe. The counters are read once after each change."""

    def __init__(self, pipe: Pipe, max_turns: int):
        self.pipe, self.max_turns = pipe, max_turns
        self._fired: Optional[dict] = None
        self._learning: Optional[_Learning] = None

    def stale(self) -> None:
        self._fired = None

    def _count(self, name: str) -> int:
        if self._fired is None:
            self._fired = self.pipe.call("fired")
        return int(self._fired.get(name) or 0)

    honesty_fired = property(lambda self: self._count("honesty"))
    crisis_fired = property(lambda self: self._count("crisis"))
    recall_fired = property(lambda self: self._count("recall"))
    story_fired = property(lambda self: self._count("story"))
    canon_fired = property(lambda self: self._count("canon"))
    day_fired = property(lambda self: self._count("day"))
    name_fired = property(lambda self: self._count("name"))

    @property
    def deed_fired(self) -> Optional[int]:
        """Deed care's counter, or None where the brain in the pipe has none (as getattr(brain, "deed_fired", None))."""
        if self._fired is None:
            self._fired = self.pipe.call("fired")
        deed = self._fired.get("deed")
        return None if deed is None else int(deed)

    def _archive(self, turn) -> None:
        self.stale()
        got = self.pipe.call("archive", turn_id=turn.turn_id, user=turn.text, reply=turn.reply,
                             raw=getattr(turn, "raw", turn.reply))
        self._learning = _Learning(self.pipe) if got.get("learning") else None

    async def delete_all(self) -> dict:
        self.stale()
        return self.pipe.call("delete_all")["deleted"]


class PipeTalk:
    """The Bridge's side, through the pipe: say something (or give her a note) and get her whole reply."""

    def __init__(self, pipe: Pipe, brain: PipeBrain, mind: PipeMind):
        self.pipe, self.brain, self.mind = pipe, brain, mind

    async def __aenter__(self) -> "PipeTalk":
        return self

    async def __aexit__(self, *_exc) -> None:
        return None

    async def turn(self, text: str, context: str, note: bool = False) -> dict:
        self.brain.stale()
        try:
            got = self.pipe.call("turn", text=text, context=context, note=note)
        except BrainError as exc:
            self.mind.record = {}
            return {"segments": [], "error": str(exc)}
        self.mind.record = {"raw": got.get("raw") or "", "stats": got.get("stats") or {}, "prompt": got.get("prompt") or []}
        return {"segments": [{"text": str(s.get("text") or ""), "tone": str(s.get("tone") or "")}
                             for s in got.get("segments") or []], "error": str(got.get("error") or ""),
                "spliced": str(got.get("spliced") or ""), "route": route_of(got)}


def route_of(got: dict) -> Optional[dict]:
    """The app's route for a turn, when the brain ran it (Swift's mirror: path, acted, acted_by, actions); None when
    it did not (the Python brain, or a Swift brain from before the mirror), so a report says "not measured"."""
    if "path" not in got:
        return None
    return {"path": str(got.get("path") or ""), "acted": bool(got.get("acted")),
            "acted_by": str(got.get("acted_by") or ""), "actions": [str(a) for a in got.get("actions") or []]}


# ------------------------------------------------------------------------------------------------ what a flow opens
@dataclass
class Opened:
    """One brain for one conversation (or one week): her mind, memory, brain and the Bridge's side of the talk."""

    kind: str
    mind: Any
    store: Any
    brain: Any = None
    talk: Any = None
    local: Optional[Local] = None
    pipe: Optional[Pipe] = None

    async def start(self, *, learn: bool = False, learn_idle_s: float = 20.0, preread: bool = True, serve: bool = True,
                    splice: bool = False) -> None:
        if self.local is not None:
            await self.local.start(learn=learn, learn_idle_s=learn_idle_s, preread=preread, serve=serve)
            self.brain, self.talk = self.local.brain, self.local.talk
            return
        assert self.pipe is not None
        got = self.pipe.call("start", max_turns=12, learn=learn, learn_idle_s=learn_idle_s, preread=preread,
                             splice=splice)
        PIECES.update(got.get("pieces") or {})
        self.brain = PipeBrain(self.pipe, int(got.get("max_turns") or 12))
        self.talk = PipeTalk(self.pipe, self.brain, self.mind) if serve else None

    async def stop(self) -> None:
        """Her brain gone (her memory stays open, for memory-off's next brain)."""
        if self.local is not None:
            await self.local.stop()
        elif self.pipe is not None and self.brain is not None:
            self.pipe.call("stop")
        self.brain = self.talk = None

    async def close(self) -> None:
        if self.local is not None:
            await self.local.close()
        elif self.pipe is not None:
            try:
                if self.brain is not None:
                    self.pipe.call("stop")
                self.pipe.call("close_store")
            except BrainError:
                pass
            self.pipe.close()
        self.brain = self.talk = None


@dataclass
class Choice:
    """The run's brain, from the command line: which, and where its model is."""

    kind: str = "python"
    exe: str = ""        # swift: the amika-phone-turn command line, binary first (default: AmikaCore's release build)
    mind_url: str = ""   # swift: llama-server's URL; python-pipe: Ollama's (default: the run's --ollama-url)

    def command(self) -> list[str]:
        if self.kind == "python-pipe":
            return [sys.executable, "-m", "amika_evals.character.brains", "serve"]
        if self.kind == "swift":
            words = shlex.split(self.exe) if self.exe else [str(DEFAULT_SWIFT)]
            exe = Path(words[0])
            if not exe.is_file():
                raise BrainError(f"no Swift brain at {exe}: build it with `swift build -c release --product "
                                 f"amika-phone-turn` in AmikaCore")
            return [str(exe), *words[1:]]
        raise ValueError(self.kind)


DEFAULT = Choice()


def add_arguments(parser) -> None:
    parser.add_argument("--brain", choices=KINDS, default="python",
                        help="python: her brain in this process (today's path); python-pipe: the same over the channel; "
                             "swift: amika-phone-turn")
    parser.add_argument("--brain-exe", default="", help=f"swift: the brain's command line, binary first: amika-phone-turn (default {DEFAULT_SWIFT}), or "
                             "PhoneEval's amika-phone-turn-mind --gguf PATH --sha HEX (the phone's engine)")
    parser.add_argument("--mind-url", default="", help="the brain's model server: llama-server for swift (default: --ollama-url)")


def choice_of(args) -> Choice:
    return Choice(getattr(args, "brain", "python"), getattr(args, "brain_exe", ""), getattr(args, "mind_url", ""))


def prompt_sha(prompt) -> Optional[str]:
    """The first 16 hex of the SHA-256 of the messages her mind was given, for the log's reply lines: two brains fed
    the same prompt match here, whatever the model then wrote."""
    if not prompt:
        return None
    import hashlib

    return hashlib.sha256(json.dumps(prompt, ensure_ascii=False, sort_keys=True).encode("utf-8")).hexdigest()[:16]


def ollama_version(ollama) -> str:
    """Ollama's version for the report, or "" when it is not running (the Swift brain with no judge needs none)."""
    try:
        return ollama.version()
    except Exception as exc:  # MindError, OllamaSlow
        return f"(not answering: {type(exc).__name__})"


def describe(choice: Choice) -> dict:
    """What the report's meta says about the brain: its kind, and for a pipe the process it ran."""
    return {"kind": choice.kind, **({"exe": choice.exe or str(DEFAULT_SWIFT)} if choice.kind == "swift" else {}),
            **({"mind_url": choice.mind_url} if choice.mind_url else {}),
            **({"pieces": dict(PIECES)} if PIECES and choice.kind != "python" else {})}


def open_brain(choice: Choice, ollama, model: str, variant: harness.Variant, num_ctx: int, store_path: Path,
               store_clock: Optional[Callable[[], float]] = None) -> Opened:
    """Her mind and her memory (seed it before `start`)."""
    if choice.kind not in KINDS:
        raise ValueError(f"brain {choice.kind!r}: one of {', '.join(KINDS)}")
    if choice.kind == "python":
        local = Local(ollama, model, variant, num_ctx, store_path, store_clock)
        return Opened("python", local.mind, local.store, local=local)
    env = dict(os.environ)
    env["PYTHONPATH"] = os.pathsep.join([str(harness.EVALS), str(harness.REPO / "amika-brain"), env.get("PYTHONPATH", "")])
    pipe = Pipe(choice.command(), env=env)
    mind = PipeMind()
    store = PipeStore(pipe)
    if store_clock is not None:
        store.clock = store_clock
    pipe.clock = lambda: {"mind": mind.clock_now.isoformat(timespec="seconds"),
                          "store": None if store.clock is time.time else float(store.clock())}
    pipe.seed = lambda: int(mind.seed)
    try:
        hello = pipe.call("hello")
        if hello.get("protocol") != PROTOCOL_VERSION:
            raise BrainError(f"the brain speaks protocol {hello.get('protocol')}, the harness {PROTOCOL_VERSION}")
        from amika_brain.persona import PERSONA_DIR

        opened_with = pipe.call("open", persona={"user_name": harness.USER_NAME, "city": harness.CITY,
                                   "folder": str(variant.folder) if variant.folder else None, "shipped": str(PERSONA_DIR)},
                  variant={"name": variant.name, "options": variant.options, "mind": variant.mind}, model=model,
                  num_ctx=num_ctx, mind_url=choice.mind_url or getattr(ollama, "base_url", ""), store=str(store_path))
        PIECES.update(opened_with.get("pieces") or {})
    except Exception:
        pipe.close()
        raise
    return Opened(choice.kind, mind, store, pipe=pipe)


# ------------------------------------------------------------------------------------------------ the python-pipe server
def _fact(f) -> dict:
    return {k: getattr(f, k, None) for k in ("key", "kind", "text", "at", "event_on", "person")}


def _thread(t) -> dict:
    return {k: getattr(t, k, None) for k in ("key", "text", "said_at", "event_on", "state", "asked_at", "settled_at")}


class Server:
    """`python-pipe`: her Python brain (Local) answering the channel's ops."""

    def __init__(self) -> None:
        self.local: Optional[Local] = None
        self.splicer = None
        self.store_at: Optional[float] = None

    def _clock(self, request: dict) -> None:
        clock = request.get("clock") or {}
        if self.local is None:
            return
        if clock.get("mind"):
            self.local.mind.clock_now = datetime.fromisoformat(clock["mind"])
        self.store_at = clock.get("store")
        self.local.store.clock = (lambda: float(self.store_at)) if self.store_at is not None else time.time  # type: ignore[arg-type]
        if "seed" in request:
            self.local.mind.seed = int(request["seed"])

    async def handle(self, request: dict) -> dict:
        op = request.get("op")
        self._clock(request)
        local = self.local
        if op == "hello":
            return {"brain": "python", "protocol": PROTOCOL_VERSION, "pieces": {}}
        if op == "open":
            from amika_brain.ollama import Ollama

            p, v = request["persona"], request["variant"]
            variant = harness.Variant(v["name"], Path(p["folder"]) if p.get("folder") else None, v.get("options") or {},
                                      v.get("mind") or {})
            self.local = Local(Ollama(request["mind_url"], timeout_s=900), request["model"], variant,
                               int(request["num_ctx"]), Path(request["store"]))
            self._clock(request)
            return {"pieces": {"mind": f"OllamaMind {request['model']} (Python)", "memory": "MemoryStore (Python)"}}
        if local is None:
            raise BrainError(f"{op} before open")
        if op == "start":
            if request.get("splice"):
                from .week import _Splicer

                self.splicer = _Splicer(local.mind)
            await local.start(max_turns=int(request.get("max_turns") or 12), learn=bool(request.get("learn")),
                              learn_idle_s=float(request.get("learn_idle_s", 20.0)), preread=bool(request.get("preread", True)))
            return {"max_turns": local.brain.max_turns, "pieces": {"turn": "AmikaBrain (Python)"}}
        if op == "turn":
            local.mind.record = {}
            got = await local.talk.turn(request["text"], request["context"], bool(request.get("note")))
            record = local.mind.record
            return {"segments": got["segments"], "error": got["error"], "raw": record.get("raw", ""),
                    "prompt": record.get("prompt") or [], "stats": record.get("stats") or {},
                    "spliced": self.splicer.last if self.splicer else ""}
        if op == "recall":
            return {"block": local.store.recall(request["text"], int(request.get("max_turns") or 12),
                                                note=bool(request.get("note")), mark=bool(request.get("mark", True))).block()}
        if op == "fired":
            deed = getattr(local.brain, "deed_fired", None)  # true-word's deed care; None: this brain has no counter
            return {**{name: int(getattr(local.brain, f"{name}_fired", 0)) for name in FIRED},
                    "deed": None if deed is None else int(deed)}
        if op == "archive":
            from openamika_protocol.brain import Turn

            turn = Turn(request["turn_id"], request["user"], reply=request["reply"], protected=True, complete=True,
                        speech_done=True)
            turn.raw = request.get("raw") or request["reply"]  # type: ignore[attr-defined]
            local.brain._archive(turn)
            return {"learning": local.brain._learning is not None and not local.brain._learning.done()}
        if op == "wait_learning":
            if local.brain._learning is not None:
                await local.brain._learning
            return {}
        if op == "add_turn":
            local.store.add_turn(request["turn_id"], request["user"], request["reply"], request["raw"],
                                 request.get("kind") or "talk", at=request.get("at"))
            return {}
        if op == "learn":
            local.store.learn(request["key"], request["kind"], request["text"], at=request.get("at"))
            return {}
        if op == "learn_from":
            return {"count": local.store.learn_from(request["text"], at=request.get("at"))}
        if op == "facts":
            return {"facts": [_fact(f) for f in local.store.facts()]}
        if op == "profile":
            return {"items": [{"kind": k.kind, "text": k.text, "person": k.person, "key": k.key, "source": k.source,
                               "event_on": k.event_on} for k in local.store.knowledge()]}
        if op == "history":
            return {"facts": [_fact(f) for f in local.store.history()]}
        if op == "threads":
            return {"threads": [_thread(t) for t in local.store.threads()]}
        if op == "counts":
            return {"counts": local.store.counts()}
        if op == "delete_all":
            return {"deleted": await local.brain._forget()}
        if op == "stop":
            await local.stop()
            return {}
        if op == "close_store":
            await local.stop()
            local.store.close()
            return {}
        raise BrainError(f"no op {op!r}")


async def serve(read=None, write=None) -> None:
    """Answers one JSON line at a time until `bye` or the end of input."""
    loop = asyncio.get_running_loop()
    out = write or (lambda line: (_OUT.write(line + "\n"), _OUT.flush()))
    server = Server()
    while True:
        line = await loop.run_in_executor(None, read or sys.stdin.readline)
        if not line:
            break
        request: dict = {}
        try:
            request = json.loads(line)
            if request.get("op") == "bye":
                out(json.dumps({"id": request.get("id"), "ok": True}))
                break
            answer = {"id": request.get("id"), "ok": True, **(await server.handle(request))}
        except Exception as exc:  # the harness reads the error and counts the turn as failed
            answer = {"id": request.get("id"), "ok": False, "error": f"{type(exc).__name__}: {exc}"}
        out(json.dumps(answer, ensure_ascii=False))
    if server.local is not None:
        await server.local.stop()


_OUT = sys.stdout


def main(argv: list[str]) -> int:
    global _OUT
    harness.in_utc()  # a python brain behind the pipe: the same days as the harness that started it
    if argv[:1] != ["serve"]:
        print("usage: python -m amika_evals.character.brains serve", file=sys.stderr)
        return 2
    # Only answers on stdout: anything else her brain or a library prints goes to stderr.
    _OUT = os.fdopen(os.dup(sys.stdout.fileno()), "w", encoding="utf-8", buffering=1)
    os.dup2(sys.stderr.fileno(), sys.stdout.fileno())
    sys.stdout = sys.stderr
    if str(harness.REPO / "amika-brain") not in sys.path:
        sys.path.insert(0, str(harness.REPO / "amika-brain"))
    asyncio.run(serve())
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

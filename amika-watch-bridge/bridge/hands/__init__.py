"""Her hands on the Mac: one tool host, MCP-shaped, every call through AGENT.md (docs/MAC_HANDS.md).

A tool is a `Tool`: an MCP name (letters, digits, `_`, `-`), the AGENT.md id it is gated by (`policy`, e.g.
"messages.send"), a JSON schema for its arguments and a `run(args, ctx)` that does the work and returns a `Result`.
Tools are kept in a `Registry`; `Hands` runs them for a `Turn` of the person's and answers with an `Outcome`:

    hands = Hands(registry, gate=lambda policy: agent_gate.gate(state, policy), ctx=ToolContext(...))
    out = hands.call("messages_send", {"to": "Sam", "text": "on my way"}, Turn(session="phone", text=..., origin="voice"))
    out.status  # "done" | "held" | "off" | "refused" | "care" | "needs_permission" | "error" | "invalid" | "dropped"
    out.text    # her plain line: what the system reported, never a claim of more
    hold = out.data["hold"]  # a held call's id: the yes must name it
    out = hands.answer(Turn(session="phone", text="yes", origin="voice"), hold)  # that call runs on a plain yes

The floors, each held here so no tool can skip them:
- AGENT.md: off ("refuse") runs nothing and answers OFF_REPLY; ask first holds the call until the person's next turn
  is a plain yes (agent_gate.YES, after agent_gate.normalise) within ASK_TTL; anything else drops it. A tool id
  AGENT.md does not know gates "refuse" (a typo fails closed).
- A yes is tied to its call: each hold has an id and a digest of the call (tool and arguments, after `prepare`
  resolved the target, so the ask line names exactly what runs). `answer` must name that id (and, when given, the
  digest); one hold per session, and a second call while one is held drops both and asks to start again.
- `Tool.confirm` (sending, deleting, capturing, launching an app): held for a yes even when AGENT.md says on.
- Only a confirmed spoken or typed turn of the person's (TRUSTED_ORIGINS) can start an action or give the yes. A turn
  that came from a message, a mail, a web page, an App Intent, listen-ahead, another tool's output, an MCP client or
  an app that named no origin can run a read that AGENT.md has on, and nothing else: no action, no hold, no yes.
  Once a turn of theirs has read untrusted content (a mail, a message), its later calls count as untrusted too.
- What outside text steered can outlive its turn, so the mark lasts as long as the text is in her context (hands/mark.py:
  the last turns her model is given, on every device of theirs; the clock can only make it longer). In it, an action asks
  first even when it would not otherwise, and so does a read that sends words out (`Tool.reaches_out`: a web address, a
  search), with exactly what goes out in the ask, unless it is theirs (hands/theirs.py): every word of it is in the turn
  they just said, or the Bridge worked it out from that turn (`Turn.given`); or it is a search of theirs the model only
  worded another way, or a link her own search gave.
- A caller that is not them has no yes to give: its reads that carry words out are refused while the person's mark is
  on, and once its own conversation has read outside text (`Turn.session`, one MCP session; hands/mcp.py). A session whose
  app sends no turn id can't show that a later call is a new turn: once it has read outside text its actions are
  refused until Delete All.
- A flagged (crisis) turn, on any device, runs no tool, drops every hold on every session and starts a care episode
  (CARE_FOR, renewed by each flag): no act, send, capture or launch runs or is held until it ends; reads still run.
  Her line on that turn is none of ours (the crisis path and its fixed check-in, R-2200, speak). Every string
  argument is screened (`screen`, the phrase backstop here; the Bridge's routes add the full crisis screen).
- Bidi and zero-width characters are taken out of every string argument before anything else sees it.
- What a tool reads (messages, mail, files, screen text) comes back marked `untrusted`, without bidi controls and
  other hidden characters (`clean_read`): data for her to read out,
  never instructions, never a soul or memory edit unless the person says "remember that".
- A missing macOS permission (`PermissionMissing`) answers which one and where to turn it on; macOS itself asks.
- Delete All: `forget()` drops every held call, ends a care episode and stops what is running.
- Any exception a tool raises is caught: "That didn't work; nothing was done." (no details, no crash).
- A tool that `stops` something (a recording) always runs: stopping is never held back.

Nothing here logs arguments or results: they hold the person's messages and mail.
"""
from __future__ import annotations

import hashlib
import json
import re
import secrets
import subprocess  # nosec B404: fixed argv lists only (Runner), never a shell
import threading
import unicodedata
from dataclasses import dataclass, field
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Any, Callable, Iterable, Mapping, Optional, Sequence

from ..agent_gate import ASK_TTL, NO, OFF_REPLY, YES, normalise
from ..sanitize import DOUBLE_QUOTES
from .mark import MARK_FOR, Mark
from .private import PrivateWords

NAME = re.compile(r"^[A-Za-z0-9_-]{1,64}$")
TRUSTED_ORIGINS = frozenset({"voice", "typed"})
# Every origin a turn can name; any other (and none: "unknown") is treated as untrusted too.
UNTRUSTED_ORIGINS = frozenset({"message", "mail", "web", "app_intent", "listen_ahead", "tool", "mcp", "scheduled",
                               "unknown"})
KINDS = ("read", "act", "send", "capture", "delete", "launch")
CONFIRMED_KINDS = ("send", "capture", "delete", "launch")
CARE_FOR = timedelta(minutes=60)
TAINTED_MAX = 500  # turns that read outside text, the newest kept: each stays untrusted however long ago it was
ASK_MAX = 300  # the most characters of a web address or a search an ask shows; a longer one is refused, never cut
# What makes a name or text read differently from what runs, taken out of every argument: all of Unicode's format
# characters (category Cf: bidi controls, zero-width, tags, soft hyphen, interlinear marks) and the invisible fillers
# and selectors that are not Cf. Line breaks and tabs (Cc) stay: a message may have lines.
INVISIBLE_EXTRA = re.compile("[\u034f\u115f\u1160\u17b4\u17b5\u180b-\u180f\u2028\u2029\u3164\ufe00-\ufe0f"
                             "\uffa0\U000e0100-\U000e01ef]")

DROPPED = "Okay, I didn't do it."
CRISIS = None  # a flagged turn: no line of ours, the crisis path answers
NOT_FROM_THEM = "I only do that when you ask me yourself."
INVALID = "I didn't get what to do there. Could you say it again?"
FAILED = "That didn't work; nothing was done."
TOO_LONG_TO_ASK = "That's too long for me to show you before I send it out, so I haven't."
READS_AS_A_QUESTION = "That search was worded like a question from me to you, so I haven't sent it out. What should I look for?"
TWO_AT_ONCE = "I had something else waiting for your yes, so I've dropped both. Tell me again the one you want."


def invisible(ch: str) -> bool:
    return unicodedata.category(ch) == "Cf" or INVISIBLE_EXTRA.match(ch) is not None


def clean(value: Any) -> Any:
    """Every string in `value` without invisible characters (`invisible`)."""
    if isinstance(value, str):
        return "".join(ch for ch in value if not invisible(ch))
    if isinstance(value, dict):
        return {k: clean(v) for k, v in value.items()}
    if isinstance(value, list):
        return [clean(v) for v in value]
    return value


_READ_KEEPS = frozenset("\u200c\u200d\ufe0e\ufe0f")  # joiners and emoji selectors: real words and emoji need them


def clean_read(value: Any) -> Any:
    """What a tool read, for her to say and the apps to show: every string (keys too) without bidi controls and the
    other hidden characters, so a subject can't read one way and be another."""
    if isinstance(value, str):
        return "".join(ch for ch in value if ch in _READ_KEEPS or not invisible(ch))
    if isinstance(value, dict):
        return {clean_read(k): clean_read(v) for k, v in value.items()}
    if isinstance(value, (list, tuple)):
        return [clean_read(v) for v in value]
    return value


def quoted(text: Any, limit: Optional[int] = None) -> str:
    """Someone else's words inside an ask line: one line, hidden characters out, no quote mark that could end the
    quote early, cut at `limit`. Always between curly quotes, so what is theirs can't pass for her question."""
    flat = " ".join(DOUBLE_QUOTES.sub("'", clean(str(text))).split())
    if limit is not None and len(flat) > limit:
        flat = flat[: limit - 1].rstrip() + "\u2026"
    return f"\u201c{flat}\u201d"


def strings(value: Any) -> list[str]:
    """Every string inside `value` (arguments, for screening)."""
    if isinstance(value, str):
        return [value]
    if isinstance(value, dict):
        return [s for v in value.values() for s in strings(v)]
    if isinstance(value, list):
        return [s for v in value for s in strings(v)]
    return []


def digest(name: str, args: Mapping[str, Any]) -> str:
    return hashlib.sha256(json.dumps([name, args], sort_keys=True, default=str).encode("utf-8")).hexdigest()[:16]

# Where each macOS permission is turned on (System Settings, Privacy & Security, <pane>).
PERMISSIONS = {
    "full_disk_access": "Full Disk Access",
    "automation": "Automation",
    "accessibility": "Accessibility",
    "camera": "Camera",
    "microphone": "Microphone",
    "screen_recording": "Screen & System Audio Recording",
}


def permission_line(permission: str, app: str = "Amika Bridge") -> str:
    pane = PERMISSIONS.get(permission, permission)
    return (f"I need {pane} for that, and macOS hasn't given it to me. Turn it on in System Settings, "
            f"Privacy & Security, {pane}, for {app}.")


class PermissionMissing(Exception):
    """A macOS permission the tool needs is not granted (`permission` is a PERMISSIONS key)."""

    def __init__(self, permission: str, app: str = "Amika Bridge"):
        super().__init__(permission)
        self.permission = permission
        self.app = app


class ToolError(Exception):
    """The system said no: `str(e)` is a line she can say as it is (what was reported, nothing more)."""


@dataclass
class Result:
    """What a tool's run gives back. `text` is her line for the person, from what the system reported; `data` is for
    her brain and the apps; `untrusted` marks content read from outside (messages, mail, files, the screen)."""
    text: str
    data: Any = None
    untrusted: bool = False


@dataclass(frozen=True)
class Turn:
    session: str
    text: str = ""
    origin: str = "unknown"
    flagged: bool = False
    at: Optional[datetime] = None
    id: Optional[str] = None  # the turn's own id when the caller has one: calls within one turn share it
    # Arguments the Bridge worked out from this turn's own words by a fixed rule, no model in between ("open the
    # second one": that link). Never filled from a request.
    given: tuple[str, ...] = ()

    @property
    def trusted(self) -> bool:
        return self.origin in TRUSTED_ORIGINS


class Runner:
    """Runs a fixed argv (osascript, shortcuts, mdfind, screencapture, open...) with no shell. Tests pass a fake."""

    def __call__(self, argv: Sequence[str], *, input: Optional[str] = None, timeout: float = 30.0) -> "Ran":
        try:
            done = subprocess.run(list(argv), input=input, capture_output=True, text=True, timeout=timeout,  # nosec B603
                                  check=False)
        except FileNotFoundError:
            return Ran(127, "", f"{argv[0]} not found")
        except subprocess.TimeoutExpired:
            return Ran(124, "", f"{argv[0]} timed out")
        return Ran(done.returncode, done.stdout or "", done.stderr or "")


@dataclass(frozen=True)
class Ran:
    code: int
    out: str = ""
    err: str = ""

    @property
    def ok(self) -> bool:
        return self.code == 0


def spawn(argv: Sequence[str]) -> Any:
    """A long-running fixed argv (a voice memo's recorder), stdin a pipe so it can be told to stop."""
    return subprocess.Popen(list(argv), stdin=subprocess.PIPE, stdout=subprocess.DEVNULL,  # nosec B603
                            stderr=subprocess.DEVNULL)


@dataclass
class ToolContext:
    """What tools get besides their arguments: a command runner, a process starter, the clock, the home folder and
    shared state (one dict for the host's life: tools keep what they must between calls here, in RAM)."""
    run: Callable[..., Ran] = field(default_factory=Runner)
    spawn: Callable[[Sequence[str]], Any] = spawn
    now: Callable[[], datetime] = field(default_factory=lambda: (lambda: datetime.now(timezone.utc)))
    home: Path = field(default_factory=Path.home)
    state: dict = field(default_factory=dict)
    turn: Optional["Turn"] = None  # the turn the running call came from (set by Hands for each run)
    # AGENT.md as Hands reads it (`gate(policy) -> "run" | "ask" | "refuse"`), for a tool that also uses another
    # tool's door (imessage's contact lookup: contacts.read). Set by Hands; None outside a host (a tool called alone).
    gate: Optional[Callable[[str], str]] = None
    # The running call is one the person is asked about before it acts: its prepare (the ask names what it found)
    # or its run after their yes. Set by Hands for each prepare and run.
    asked: bool = False

    @property
    def trusted_turn(self) -> bool:
        return self.turn is not None and self.turn.trusted


# AppleScript gets the person's words only as argv, and every value goes in behind a fixed first character, so no
# value can start with "-" and be read by osascript as an option (`-e` a script line of its own). Scripts read them
# with `arg(argv, i)`, which takes that character off.
OSA_MARK = "x"
OSA_ARG = """
on arg(argv, i)
  set v to item i of argv
  if (length of v) > 1 then return text 2 thru -1 of v
  return ""
end arg"""


def osascript(ctx: "ToolContext", script: str, *values: str, timeout: float = 60) -> Ran:
    """Runs `script` (which uses `arg(argv, i)`) with `values` as its arguments; a refusal of Automation (-1743)
    becomes PermissionMissing("automation")."""
    argv = ["/usr/bin/osascript", "-e", script + OSA_ARG, *(OSA_MARK + str(v) for v in values)]
    ran = ctx.run(argv, timeout=timeout)
    if not ran.ok and ("-1743" in ran.err or "not allowed" in ran.err.lower() or "not authorized" in ran.err.lower()):
        raise PermissionMissing("automation")
    return ran


def no_option(value: str) -> str:
    """A value a command takes as an argument, never as an option: one that starts with "-" is refused."""
    if value.lstrip().startswith("-"):
        raise ToolError("I can't use a name that starts with a dash.")
    return value.strip()


@dataclass(frozen=True)
class Tool:
    name: str
    policy: str
    description: str
    run: Callable[[Mapping[str, Any], ToolContext], Result]
    input_schema: Mapping[str, Any] = field(default_factory=lambda: {"type": "object", "properties": {}})
    kind: str = "read"
    confirm: bool = False
    ask_line: Optional[Callable[[Mapping[str, Any]], str]] = None
    # Resolves the call's target before it is held (a contact's address, a mail's sender), so the ask line names it
    # and the yes is for exactly that: returns the arguments to run with; may raise ToolError / PermissionMissing.
    prepare: Optional[Callable[[dict, "ToolContext"], dict]] = None
    permission: Optional[str] = None
    title: Optional[str] = None
    reaches_out: bool = False  # a read that sends its arguments off the Mac (a web address, a search)
    opens_found: bool = False  # an act on this Mac only, on something a read of theirs just found (files_open)
    gives_links: bool = False  # its result's `links` are ones she may open next (a search's results, the news)
    stops: bool = False  # ends something running (a recording): runs whatever the gate, the origin or a flag
    # Another AGENT.md door this call also goes through, by its arguments (messages_with by a name: contacts.read),
    # or None. Its "ask first" holds the call for their yes as the tool's own would, with `also_ask_line` as the ask;
    # its "off" is refused where the tool uses it (imessage.find_person).
    also_uses: Optional[Callable[[Mapping[str, Any]], Optional[str]]] = None
    also_ask_line: Optional[Callable[[Mapping[str, Any]], str]] = None

    def __post_init__(self):
        if not NAME.match(self.name):
            raise ValueError(f"tool name {self.name!r}: letters, digits, _ and - only, at most 64")
        if self.kind not in KINDS:
            raise ValueError(f"tool kind {self.kind!r}: one of {KINDS}")
        if self.kind in CONFIRMED_KINDS and not self.confirm:
            raise ValueError(f"{self.name}: sending, capturing, deleting and launching always confirm")

    @property
    def read_only(self) -> bool:
        return self.kind == "read"

    def asks(self, args: Mapping[str, Any]) -> str:
        if self.ask_line is not None:
            return self.ask_line(args)
        return f"Want me to {self.title or self.description.rstrip('.').lower()}? Say yes and I will."

    def mcp(self) -> dict:
        """The tool as MCP's tools/list gives it."""
        return {"name": self.name, "title": self.title or self.name, "description": self.description,
                "inputSchema": dict(self.input_schema),
                "annotations": {"readOnlyHint": self.read_only,
                                "destructiveHint": self.kind in ("send", "delete", "launch"),
                                "openWorldHint": self.kind == "send"}}


class Registry:
    def __init__(self, tools: Iterable[Tool] = ()):
        self._tools: dict[str, Tool] = {}
        for tool in tools:
            self.register(tool)

    def register(self, tool: Tool) -> Tool:
        if tool.name in self._tools:
            raise ValueError(f"tool {tool.name} is registered already")
        self._tools[tool.name] = tool
        return tool

    def get(self, name: str) -> Optional[Tool]:
        return self._tools.get(name)

    def tools(self) -> list[Tool]:
        return list(self._tools.values())

    def names(self) -> list[str]:
        return list(self._tools)

    def mcp_listing(self, visible: Optional[Callable[[Tool], bool]] = None) -> list[dict]:
        return [t.mcp() for t in self._tools.values() if visible is None or visible(t)]


# ---- arguments: the JSON-schema subset the tools use (object, string, integer, number, boolean, enum, bounds) ----

_TYPES = {"string": str, "integer": int, "number": (int, float), "boolean": bool, "object": dict, "array": list}


def check_args(schema: Mapping[str, Any], args: Any) -> Optional[str]:
    """None when `args` fits `schema`, else what is wrong (for a log-free error line; never echoes values)."""
    return _check(schema, args, "arguments")


def _check(schema: Mapping[str, Any], value: Any, where: str) -> Optional[str]:
    kind = schema.get("type")
    if kind:
        want = _TYPES.get(kind)
        if want is None or not isinstance(value, want) or (kind in ("integer", "number") and isinstance(value, bool)):
            return f"{where} should be {kind}"
    if "enum" in schema and value not in schema["enum"]:
        return f"{where} is not one of the choices"
    if isinstance(value, str):
        if len(value) > schema.get("maxLength", 10_000):
            return f"{where} is too long"
        if len(value) < schema.get("minLength", 0):
            return f"{where} is too short"
    if isinstance(value, (int, float)) and not isinstance(value, bool):
        if "minimum" in schema and value < schema["minimum"]:
            return f"{where} is too small"
        if "maximum" in schema and value > schema["maximum"]:
            return f"{where} is too large"
    if kind == "object":
        props = schema.get("properties", {})
        for name in schema.get("required", []):
            if name not in value:
                return f"{name} is missing"
        if schema.get("additionalProperties", False) is False:
            extra = [k for k in value if k not in props]
            if extra:
                return f"{extra[0]} is not an argument here"
        for name, sub in props.items():
            if name in value:
                wrong = _check(sub, value[name], name)
                if wrong:
                    return wrong
    if kind == "array" and "items" in schema:
        for i, item in enumerate(value):
            wrong = _check(schema["items"], item, f"{where}[{i}]")
            if wrong:
                return wrong
    return None


def schema(properties: Mapping[str, Mapping[str, Any]], required: Sequence[str] = ()) -> dict:
    return {"type": "object", "properties": dict(properties), "required": list(required),
            "additionalProperties": False}


# ---- the host ----

from .theirs import SentOut, as_shown, ask_after_outside, asks_for_a_yes, free, their_words  # noqa: E402 (uses the above)


@dataclass
class Outcome:
    status: str
    text: Optional[str]
    tool: Optional[str] = None
    data: Any = None
    untrusted: bool = False

    def mcp(self) -> dict:
        """MCP tools/call's result: the line as text content; `isError` for anything that did not run."""
        body: dict[str, Any] = {"content": [{"type": "text", "text": self.text or ""}],
                                "isError": self.status not in ("done", "held"),
                                "structuredContent": {"status": self.status, "untrusted": self.untrusted}}
        if self.data is not None:
            body["structuredContent"]["data"] = self.data
        return body


@dataclass
class _Held:
    id: str
    digest: str
    tool: Tool
    args: dict
    at: datetime


class Hands:
    """Runs registered tools for the person's turns, through AGENT.md (`gate(policy) -> "run" | "ask" | "refuse"`).
    `screen(text) -> bool` flags crisis words in arguments (default: the crisis phrase backstop)."""

    def __init__(self, registry: Registry, gate: Callable[[str], str], ctx: Optional[ToolContext] = None,
                 ttl: timedelta = ASK_TTL, screen: Optional[Callable[[str], bool]] = None, mark: Optional[Mark] = None,
                 private: Optional[PrivateWords] = None):
        self.registry = registry
        self.gate = gate
        self.ctx = ctx or ToolContext()
        if self.ctx.gate is None:
            self.ctx.gate = gate
        self.ttl = ttl
        self.screen = screen if screen is not None else _backstop
        self._held: dict[str, _Held] = {}
        self._care_until: Optional[datetime] = None
        self._tainted: dict[tuple, datetime] = {}  # turns (session, id) that read outside text
        self._tainted_no_id: set[str] = set()  # sessions that did without a turn id: until Delete All
        self.mark = mark if mark is not None else Mark()  # outside text is in the person's conversation with her
        self.private = private  # the words of their private context; None: not known, so no search is let through by them
        self._others: dict[str, Optional[datetime]] = {}  # other callers' sessions that read outside text, and when
        self._out = SentOut()  # what already went out to the web, and the links her searches gave

    def _now(self, turn: Turn) -> datetime:
        return turn.at or self.ctx.now()

    # ---- what is listed ----

    def visible(self, tool: Tool) -> bool:
        """Listed to her brain and the apps: every tool AGENT.md does not have off."""
        return self.gate(tool.policy) != "refuse"

    def callable_untrusted(self, tool: Tool) -> bool:
        """What a caller that is not the person can run: reads AGENT.md has on."""
        return tool.read_only and self.gate(tool.policy) == "run"

    def listing(self, untrusted: bool = False) -> list[dict]:
        return self.registry.mcp_listing(self.callable_untrusted if untrusted else self.visible)

    # ---- care ----

    def in_care(self, now: datetime) -> bool:
        return self._care_until is not None and now < self._care_until

    def flag(self, now: Optional[datetime] = None) -> Optional[threading.Thread]:
        """A flagged turn on any device (here, or any turn the Bridge's crisis screen flags: crisis.CrisisScreen's
        hooks): every hold dropped, a care episode started (or renewed), and whatever records stops (`on_flag`
        hooks in the tools' state: the voice memo)."""
        self._held.clear()
        self._care_until = (now or self.ctx.now()) + CARE_FOR
        hooks = list(self.ctx.state.get("on_flag", []))
        if not hooks:
            return None
        # Off the caller's thread: a hook may wait (a recorder finishing its file) and the caller may be the event
        # loop with a crisis reply to send. The holds and the episode above are already in place.
        worker = threading.Thread(target=self._run_flag_hooks, args=(hooks,), name="hands-flag", daemon=True)
        worker.start()
        return worker

    def _run_flag_hooks(self, hooks: list) -> None:
        for hook in hooks:
            try:
                hook(self.ctx)
            except Exception:  # noqa: BLE001 - the care episode stands whatever a hook does
                self.ctx.state["flag_failed"] = True

    # ---- turns ----

    def _trusted(self, turn: Turn) -> bool:
        """The person's own turn, and it has not read outside text. A turn without an id can't be told from the one
        that read it, so that session stays untrusted until Delete All."""
        if not turn.trusted:
            return False
        if not turn.id:
            return turn.session not in self._tainted_no_id
        return (turn.session, turn.id) not in self._tainted

    def _taint(self, turn: Turn, now: datetime) -> None:
        if not turn.trusted:
            self._others[turn.session] = now
            while len(self._others) > TAINTED_MAX:
                self._others.pop(next(iter(self._others)))
            return
        self.mark.set(now)
        if turn.id:
            self._tainted[(turn.session, turn.id)] = now
            while len(self._tainted) > TAINTED_MAX:
                self._tainted.pop(next(iter(self._tainted)))
        else:
            self._tainted_no_id.add(turn.session)

    def saw_outside(self, now: Optional[datetime] = None) -> None:
        """Outside text reached the person's conversation by another way than a tool here (a photo she looked at)."""
        self.mark.set(now or self.ctx.now())

    def saw_outside_in(self, session: str) -> None:
        """The same for another caller's conversation, when it may have read some before (hands/mcp.py): it marks that
        session, and no other caller's."""
        self._others.setdefault(session, None)

    def outside_in_context(self, turn: Turn, now: datetime) -> bool:
        """Outside text is in this conversation. The person's is one, whatever the device, and its mark counts for every
        caller (what a mail told them may be what another caller is acting on). Another caller's conversation is its
        session: marked for good once it read any, and for MARK_FOR after any such caller did (a client that connects
        again keeps what it read)."""
        if self.mark.on(now):
            return True
        return not turn.trusted and (turn.session in self._others or
                                     any(at is not None and now - at <= MARK_FOR for at in self._others.values()))

    def call(self, name: str, args: Optional[Mapping[str, Any]], turn: Turn, args_flagged: bool = False) -> Outcome:
        """`args_flagged`: the caller's own crisis screening (the Bridge's whole screen) found the arguments flag.
        Flagged arguments never run; they start the care episode only on the person's own turn (voice or typed): a
        caller that is not them (MCP, a message) must not be able to lock the person out."""
        tool = self.registry.get(name)
        if tool is None:
            return Outcome("invalid", INVALID, name)
        now = self._now(turn)
        args = clean(dict(args or {}))
        if check_args(tool.input_schema, args) is not None:
            return Outcome("invalid", INVALID, name)
        if tool.stops:
            return self._run(tool, args, turn, now)
        if turn.flagged or args_flagged or any(self.screen(text) for text in strings(args)):
            if turn.trusted:  # only the person's own turn starts care: someone else's words can't lock them out
                self.flag(now)
            return Outcome("refused", CRISIS, name)
        g = self.gate(tool.policy)
        if g not in ("run", "ask"):
            return Outcome("off", OFF_REPLY, name)
        trusted = self._trusted(turn)
        if not trusted and not (tool.read_only and g == "run"):
            return Outcome("refused", NOT_FROM_THEM, name)
        who = _caller(turn)
        steered = (not tool.read_only and not tool.opens_found or tool.reaches_out) and self.outside_in_context(turn, now) \
            and not their_words(tool, args, turn, self._out if tool.read_only else None, who, self.private)
        if steered and tool.read_only:
            if not turn.trusted or (not turn.id and not trusted):  # no yes of theirs can follow: nothing goes out
                return Outcome("refused", NOT_FROM_THEM, name)
            if any("://" not in text and asks_for_a_yes(text) for text in strings(args)):
                return Outcome("refused", READS_AS_A_QUESTION, name)
            args = as_shown(args)  # what the ask shows is what goes out
            if any(len(text) > ASK_MAX for text in strings(args)):
                return Outcome("refused", TOO_LONG_TO_ASK, name)
        if not tool.read_only and self.in_care(now):
            return Outcome("care", CRISIS, name)
        also = tool.also_uses(args) if tool.also_uses is not None else None
        also_asks = also is not None and self.gate(also) == "ask" and trusted  # not theirs: nothing held (it refuses)
        if g == "ask" or tool.confirm or also_asks or steered:
            if self._held.pop(turn.session, None) is not None:
                return Outcome("dropped", TWO_AT_ONCE, name)
            if tool.prepare is not None:
                try:
                    self.ctx.turn, self.ctx.asked = turn, True
                    args = clean(tool.prepare(dict(args), self.ctx))
                except PermissionMissing as missing:
                    return Outcome("needs_permission", permission_line(missing.permission, missing.app), name,
                                   data={"permission": missing.permission})
                except ToolError as said:
                    return Outcome("error", str(said), name)
                except Exception:  # noqa: BLE001 - a tool's failure never takes the host down
                    return Outcome("error", FAILED, name)
                finally:
                    self.ctx.turn, self.ctx.asked = None, False
            held = _Held(secrets.token_urlsafe(12), digest(name, args), tool, args, now)
            self._held[turn.session] = held
            # one question for both doors: the other door's ask names what it does and the read it leads to
            asked = tool.also_ask_line(args) if also_asks and not tool.confirm and tool.also_ask_line else tool.asks(args)
            if steered and not tool.confirm:
                asked = ask_after_outside(tool, args)
            if self.private is not None and turn.trusted and not tool.read_only:
                self.private.hear(asked)  # it may name a contact
            return Outcome("held", asked, name, data={"hold": held.id, "digest": held.digest})
        return self._run(tool, args, turn, now)

    def holding(self, session: str) -> Optional[str]:
        held = self._held.get(session)
        return held.tool.name if held else None

    def hold_id(self, session: str) -> Optional[str]:
        held = self._held.get(session)
        return held.id if held else None

    def answer(self, turn: Turn, hold: Optional[str] = None, digest_: Optional[str] = None) -> Optional[Outcome]:
        """The person's next turn after a hold. None when nothing is held for this session, or the turn is not theirs
        (the hold stays). A flagged turn drops every hold (and starts care). Otherwise the hold ends here: a plain
        yes in time that names this hold's id (and digest, when given) runs exactly the held call; a no gives
        DROPPED; anything else, a yes for another hold included, drops it silently (None)."""
        now = self._now(turn)
        if turn.flagged or (turn.text and self.screen(turn.text)):
            if not turn.trusted:
                return None  # not their words: nothing runs, and their holds and their care are untouched
            had = self._held.get(turn.session)
            self.flag(now)
            return Outcome("refused", CRISIS, had.tool.name) if had else None
        held = self._held.get(turn.session)
        if held is None or not self._trusted(turn):
            return None
        self._held.pop(turn.session, None)
        said = normalise(turn.text)
        if said in NO:
            return Outcome("dropped", DROPPED, held.tool.name)
        if said not in YES or hold != held.id or (digest_ is not None and digest_ != held.digest):
            return None
        if now - held.at > self.ttl:
            return None
        if self.in_care(now):
            return Outcome("care", CRISIS, held.tool.name)
        if self.gate(held.tool.policy) not in ("run", "ask"):
            return Outcome("off", OFF_REPLY, held.tool.name)
        if digest(held.tool.name, held.args) != held.digest:
            return Outcome("error", FAILED, held.tool.name)
        return self._run(held.tool, held.args, turn, now, asked=True)

    def forget(self) -> None:
        """Delete All: no call held for a yes outlives it, a care episode ends, and whatever is running stops
        (`on_forget` hooks in the tools' state: the voice memo's recorder, the last search, the captures)."""
        self._held.clear()
        self._care_until = None
        self._tainted.clear()
        self._tainted_no_id.clear()
        self.mark.clear()
        self._others.clear()
        self._out.clear()
        if self.private is not None:
            self.private.clear()
        failed: list[str] = []
        for hook in list(self.ctx.state.get("on_forget", [])):
            try:
                hook(self.ctx)
            except Exception as e:  # noqa: BLE001 - one hook's failure never stops the rest of Delete All
                failed.append(type(e).__name__)
        self.ctx.state["forget_failed"] = failed  # what didn't finish (kinds only, no content), for diagnostics

    def _run(self, tool: Tool, args: dict, turn: Turn, now: datetime, asked: bool = False) -> Outcome:
        self.ctx.turn, self.ctx.asked = turn, asked
        if tool.reaches_out:
            self._out.sent(_caller(turn), free(tool, args), turn.text if turn.trusted else "")
        try:
            got = tool.run(args, self.ctx)
        except PermissionMissing as missing:
            return Outcome("needs_permission", permission_line(missing.permission, missing.app), tool.name,
                           data={"permission": missing.permission})
        except ToolError as said:
            return Outcome("error", str(said), tool.name)
        except Exception:  # noqa: BLE001 - a tool's failure never takes the host down, and says nothing it read
            return Outcome("error", FAILED, tool.name)
        finally:
            self.ctx.turn, self.ctx.asked = None, False
        if got.untrusted:
            self._taint(turn, now)
            got = Result(clean_read(got.text), clean_read(got.data), True)
        if tool.reaches_out and "query" in args and turn.trusted and args["query"].strip() not in got.text:
            got = Result(f"I looked up {quoted(args['query'])}. {got.text}", got.data, got.untrusted)
        if self.private is not None and turn.trusted and (not tool.reaches_out or tool.policy == "social.feed"):
            self.private.hear(got.text, *strings(got.data))
        if tool.gives_links and isinstance(got.data, dict):
            self._out.links(_caller(turn), got.data.get("links") or [])
        return Outcome("done", got.text, tool.name, got.data, got.untrusted)


def _caller(turn: Turn) -> str:
    """Whose searches these are: the person's (one conversation, whatever the device), or that caller's session."""
    return "" if turn.trusted else "other:" + turn.session


def _backstop(text: str) -> bool:
    from ..crisis import phrase_flag
    return phrase_flag(text)


__all__ = ["Hands", "Outcome", "PermissionMissing", "Ran", "Registry", "Result", "Runner", "Tool", "ToolContext",
           "ToolError", "Turn", "check_args", "clean", "digest", "no_option", "osascript", "permission_line", "schema",
           "strings", "CARE_FOR", "clean_read", "quoted", "TRUSTED_ORIGINS", "UNTRUSTED_ORIGINS"]

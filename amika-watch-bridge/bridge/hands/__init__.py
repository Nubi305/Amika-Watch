"""Her hands on the Mac: one tool host, MCP-shaped, every call through AGENT.md (docs/MAC_HANDS.md).

A tool is a `Tool`: an MCP name (letters, digits, `_`, `-`), the AGENT.md id it is gated by (`policy`, e.g.
"messages.send"), a JSON schema for its arguments and a `run(args, ctx)` that does the work and returns a `Result`.
Tools are kept in a `Registry`; `Hands` runs them for a `Turn` of the person's and answers with an `Outcome`:

    hands = Hands(registry, gate=lambda policy: agent_gate.gate(state, policy), ctx=ToolContext(...))
    out = hands.call("messages_send", {"to": "Sam", "text": "on my way"}, Turn(session="phone", text=..., origin="voice"))
    out.status  # "done" | "held" | "off" | "refused" | "needs_permission" | "error" | "invalid"
    out.text    # her plain line: what the system reported, never a claim of more
    out = hands.answer(Turn(session="phone", text="yes", origin="voice"))  # the held call runs on a plain yes

The floors, each held here so no tool can skip them:
- AGENT.md: off ("refuse") runs nothing and answers OFF_REPLY; ask first holds the call until the person's next turn
  is a plain yes (agent_gate.YES, after agent_gate.normalise) within ASK_TTL; anything else drops it. A tool id
  AGENT.md does not know gates "refuse" (a typo fails closed).
- `Tool.confirm` (sending, deleting, capturing): held for a yes even when AGENT.md says on, unless the tool's
  `on_skips_confirm` is set (messages.send: Settings warns before it can be set to on).
- Only a confirmed spoken or typed turn of the person's (TRUSTED_ORIGINS) can start an action or give the yes. A turn
  that came from a message, a mail, a web page, an App Intent, listen-ahead, another tool's output or an MCP client
  can run a read that AGENT.md has on, and nothing else: no action, no hold, no yes.
- A flagged (crisis) turn runs no tool at all, and answers with no line of its own (the crisis path speaks).
- What a tool reads (messages, mail, files, screen text) comes back marked `untrusted`: data for her to read out,
  never instructions, never a soul or memory edit unless the person says "remember that".
- A missing macOS permission (`PermissionMissing`) answers which one and where to turn it on; macOS itself asks.
- Delete All: `forget()` drops every held call and stops what is running.
- A tool that `stops` something (a recording) always runs: stopping is never held back.

Nothing here logs arguments or results: they hold the person's messages and mail.
"""
from __future__ import annotations

import re
import subprocess  # nosec B404: fixed argv lists only (Runner), never a shell
from dataclasses import dataclass, field
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Any, Callable, Iterable, Mapping, Optional, Sequence

from ..agent_gate import ASK_TTL, NO, OFF_REPLY, YES, normalise

NAME = re.compile(r"^[A-Za-z0-9_-]{1,64}$")
TRUSTED_ORIGINS = frozenset({"voice", "typed"})
# Every origin a turn can name; any other is treated as untrusted too.
UNTRUSTED_ORIGINS = frozenset({"message", "mail", "web", "app_intent", "listen_ahead", "tool", "mcp", "scheduled"})
KINDS = ("read", "act", "send", "capture", "delete")

DROPPED = "Okay, I didn't do it."
CRISIS = None  # a flagged turn: no line of ours, the crisis path answers
NOT_FROM_THEM = "I only do that when you ask me yourself."
INVALID = "I didn't get what to do there. Could you say it again?"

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


class CareHeld(Exception):
    """A care episode is open (a tool's own check, e.g. bridge/hands/iphone.py `in_care`): nothing runs and no line of
    ours is said, as on the flagged turn itself (the crisis path speaks)."""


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
    origin: str = "voice"
    flagged: bool = False
    at: Optional[datetime] = None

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


@dataclass(frozen=True)
class Tool:
    name: str
    policy: str
    description: str
    run: Callable[[Mapping[str, Any], ToolContext], Result]
    input_schema: Mapping[str, Any] = field(default_factory=lambda: {"type": "object", "properties": {}})
    kind: str = "read"
    confirm: bool = False
    on_skips_confirm: bool = False
    ask_line: Optional[Callable[[Mapping[str, Any]], str]] = None
    permission: Optional[str] = None
    title: Optional[str] = None
    stops: bool = False  # ends something running (a recording): runs whatever the gate, the origin or a flag

    def __post_init__(self):
        if not NAME.match(self.name):
            raise ValueError(f"tool name {self.name!r}: letters, digits, _ and - only, at most 64")
        if self.kind not in KINDS:
            raise ValueError(f"tool kind {self.kind!r}: one of {KINDS}")
        if self.kind in ("send", "capture", "delete") and not self.confirm:
            raise ValueError(f"{self.name}: sending, capturing and deleting always confirm")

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
                "annotations": {"readOnlyHint": self.read_only, "destructiveHint": self.kind in ("send", "delete"),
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
    tool: Tool
    args: dict
    at: datetime


class Hands:
    """Runs registered tools for the person's turns, through AGENT.md (`gate(policy) -> "run" | "ask" | "refuse"`)."""

    def __init__(self, registry: Registry, gate: Callable[[str], str], ctx: Optional[ToolContext] = None,
                 ttl: timedelta = ASK_TTL):
        self.registry = registry
        self.gate = gate
        self.ctx = ctx or ToolContext()
        self.ttl = ttl
        self._held: dict[str, _Held] = {}

    def _now(self, turn: Turn) -> datetime:
        return turn.at or self.ctx.now()

    def visible(self, tool: Tool) -> bool:
        """Listed to MCP clients and her brain: every tool AGENT.md does not have off."""
        return self.gate(tool.policy) != "refuse"

    def listing(self) -> list[dict]:
        return self.registry.mcp_listing(self.visible)

    def call(self, name: str, args: Optional[Mapping[str, Any]], turn: Turn) -> Outcome:
        if turn.flagged:
            self.ctx.state["care_flagged_at"] = self._now(turn)  # a care episode starts (bridge/hands/iphone.py)
        tool = self.registry.get(name)
        if tool is None:
            return Outcome("invalid", INVALID, name)
        if turn.flagged and not tool.stops:
            self._held.pop(turn.session, None)
            return Outcome("refused", CRISIS, name)
        args = dict(args or {})
        if check_args(tool.input_schema, args) is not None:
            return Outcome("invalid", INVALID, name)
        if tool.stops:
            return self._run(tool, args)
        g = self.gate(tool.policy)
        if g not in ("run", "ask"):
            return Outcome("off", OFF_REPLY, name)
        if not turn.trusted and not (tool.read_only and g == "run"):
            return Outcome("refused", NOT_FROM_THEM, name)
        if g == "ask" or (tool.confirm and not tool.on_skips_confirm):
            self._held[turn.session] = _Held(tool, args, self._now(turn))
            return Outcome("held", tool.asks(args), name)
        return self._run(tool, args)

    def holding(self, session: str) -> Optional[str]:
        held = self._held.get(session)
        return held.tool.name if held else None

    def answer(self, turn: Turn) -> Optional[Outcome]:
        """The person's next turn after a hold: None when nothing was held for this session (the turn goes on as
        usual). A plain yes in time from a trusted turn runs the call; a no gives DROPPED; anything else drops the
        hold silently (None, so the turn is answered as itself). A turn not from them leaves the hold alone."""
        if turn.flagged:  # whoever's turn it was, a flag opens the care episode (bridge/hands/iphone.py)
            self.ctx.state["care_flagged_at"] = self._now(turn)
        held = self._held.get(turn.session)
        if held is None:
            return None
        if not turn.trusted:
            return None
        del self._held[turn.session]
        if turn.flagged:
            return Outcome("refused", CRISIS, held.tool.name)
        said = normalise(turn.text)
        if said in YES and self._now(turn) - held.at <= self.ttl:
            if self.gate(held.tool.policy) not in ("run", "ask"):
                return Outcome("off", OFF_REPLY, held.tool.name)
            return self._run(held.tool, held.args)
        if said in NO:
            return Outcome("dropped", DROPPED, held.tool.name)
        return None

    def forget(self) -> None:
        """Delete All: no call held for a yes outlives it, and whatever is running stops (`on_forget` hooks in the
        tools' state, e.g. the voice memo's recorder)."""
        self._held.clear()
        for hook in list(self.ctx.state.get("on_forget", [])):
            hook(self.ctx)

    def _run(self, tool: Tool, args: dict) -> Outcome:
        try:
            got = tool.run(args, self.ctx)
        except PermissionMissing as missing:
            return Outcome("needs_permission", permission_line(missing.permission, missing.app), tool.name,
                           data={"permission": missing.permission})
        except CareHeld:
            return Outcome("refused", CRISIS, tool.name)
        except ToolError as said:
            return Outcome("error", str(said), tool.name)
        return Outcome("done", got.text, tool.name, got.data, got.untrusted)


__all__ = ["CareHeld", "Hands", "Outcome", "PermissionMissing", "Ran", "Registry", "Result", "Runner", "Tool", "ToolContext",
           "ToolError", "Turn", "check_args", "permission_line", "schema", "TRUSTED_ORIGINS", "UNTRUSTED_ORIGINS"]

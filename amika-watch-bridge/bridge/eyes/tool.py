"""The tool shape web-eyes builds on, and the host that runs a call through AGENT.md and the floors.

The shape is the one the mac-hands tool host lists (bridge/hands/): a name, a description, a JSON schema for its
arguments, the AGENT.md id that gates it and a run function. `listing()` gives the Model Context Protocol's
`tools/list` entries; hands_tools.py adapts each to the hands host's own `hands.Tool` (MCP names without dots),
so it serves these beside its own, over stdio and HTTP.

Floors, enforced in `EyesHost.call` and never in her prompt (docs/WEB_EYES.md):
- AGENT.md: "off" never calls the tool; "ask first" holds it for the person's closed yes (`answer`).
- A write tool (post, reply, like, follow, DM) is ask first whatever AGENT.md says, with a preview of exactly what
  will be sent; "off" still refuses it.
- A call starts only from the person's own turn (`origin="person"`). Text read from a page, a feed or a search result
  is untrusted data: it never starts a call, never answers a held one and never edits her soul or memory.
- A turn the crisis screening flags runs nothing (`flagged=True`); the caller asks crisis.held_for_care.
- What she says about a write comes from what the tool reported (`Result.done`), never from what was asked.
"""
from __future__ import annotations

import secrets
from dataclasses import dataclass, field
from datetime import datetime, timedelta
from typing import Any, Awaitable, Callable, Optional

ASK_TTL = timedelta(minutes=2)
TOOL_OFF = "tool_off"
HELD_FOR_CARE = "held_for_care"
NOT_THE_PERSON = "not_the_person"
OFF_REPLY = "I can't do that one: it's switched off in what I may do. You can turn it on in Settings."
CARE_REPLY = "I'll leave that for now. I'm here with you."
DROPPED = "Okay, I left it."


@dataclass(frozen=True)
class Item:
    """One thing read from outside: always untrusted data, with where it came from."""
    title: str
    url: str = ""
    snippet: str = ""
    source: str = ""  # "searxng", "duckduckgo", "x", "reddit", "youtube", "safari", "chrome", "rss", ...
    when: str = ""  # as the source gave it, ISO when known

    def as_dict(self) -> dict[str, Any]:
        return {"title": self.title, "url": self.url, "snippet": self.snippet, "source": self.source,
                "when": self.when, "untrusted": True}


@dataclass
class Result:
    """What a tool did. `said` is her line, built from what happened; `items` are untrusted data; `done` is True
    only when the tool itself reported the deed (a write sent, a page read)."""
    tool: str
    ok: bool
    said: str
    items: list[Item] = field(default_factory=list)
    text: str = ""  # a page's main text (web.read), untrusted
    done: bool = False
    error: str = ""
    preview: Optional[dict[str, Any]] = None

    @property
    def links(self) -> list[str]:
        return [i.url for i in self.items if i.url]

    def as_dict(self) -> dict[str, Any]:
        return {"tool": self.tool, "ok": self.ok, "said": self.said, "items": [i.as_dict() for i in self.items],
                "text": self.text, "done": self.done, "error": self.error, "links": self.links,
                "preview": self.preview, "untrusted": bool(self.items or self.text)}


Run = Callable[[dict[str, Any]], Awaitable[Result]]
Preview = Callable[[dict[str, Any]], dict[str, Any]]


@dataclass(frozen=True)
class Tool:
    name: str
    description: str
    schema: dict[str, Any]
    agent_id: str
    run: Run
    writes: bool = False  # a write: always ask first, with `preview`
    preview: Optional[Preview] = None
    keep: bool = True  # False: what it read is never kept in her notes (history.recent: their browsing stays theirs)

    def listing(self) -> dict[str, Any]:
        """The MCP tools/list entry."""
        return {"name": self.name, "description": self.description, "inputSchema": self.schema,
                "annotations": {"readOnlyHint": not self.writes, "openWorldHint": True,
                                "agentId": self.agent_id}}


def check_arguments(schema: dict[str, Any], args: Any) -> Optional[str]:
    """A small JSON-schema check, enough for these tools: an object, required keys there, each known key of its type,
    strings within maxLength, integers within bounds, enums kept to. None when fine, else what is wrong."""
    if not isinstance(args, dict):
        return "arguments must be an object"
    props = schema.get("properties", {})
    for key in schema.get("required", ()):
        if key not in args or args[key] in (None, ""):
            return f"{key} is required"
    for key, value in args.items():
        spec = props.get(key)
        if spec is None:
            if schema.get("additionalProperties") is False:
                return f"{key} is not an argument"
            continue
        kind = spec.get("type")
        if kind == "string":
            if not isinstance(value, str):
                return f"{key} must be a string"
            if len(value) > spec.get("maxLength", 10_000):
                return f"{key} is too long"
            if "enum" in spec and value not in spec["enum"]:
                return f"{key} must be one of {', '.join(spec['enum'])}"
        elif kind == "integer":
            if isinstance(value, bool) or not isinstance(value, int):
                return f"{key} must be an integer"
            if not spec.get("minimum", value) <= value <= spec.get("maximum", value):
                return f"{key} is out of range"
        elif kind == "boolean" and not isinstance(value, bool):
            return f"{key} must be true or false"
    return None


@dataclass
class Held:
    tool: Tool
    args: dict[str, Any]
    at: datetime
    hold_id: str


class EyesHost:
    """Runs her web-eyes tools. `gate(agent_id)` is AGENT.md's "run" / "ask" / "refuse" (bridge/agent_gate.py);
    `is_yes(text)` the closed yes; `remember(result)` keeps her saved note of what she found (Delete All wipes it)."""

    def __init__(self, tools: list[Tool], gate: Callable[[str], str], is_yes: Callable[[str], bool],
                 remember: Optional[Callable[[Result, datetime], None]] = None):
        self.tools = {t.name: t for t in tools}
        self.gate = gate
        self.is_yes = is_yes
        self.remember = remember
        self.held: dict[str, Held] = {}

    def listing(self) -> list[dict[str, Any]]:
        out = []
        for tool in self.tools.values():
            entry = tool.listing()
            entry["annotations"]["gate"] = "ask" if tool.writes and self.gate(tool.agent_id) == "run" else self.gate(tool.agent_id)
            out.append(entry)
        return out

    async def call(self, session: str, name: str, args: Any, now: datetime, *, origin: str = "person",
                   flagged: bool = False) -> Result:
        tool = self.tools.get(name)
        if tool is None:
            return Result(name, False, "I don't have that tool.", error="unknown_tool")
        if origin != "person":  # a page, a feed, a message or another tool's output never starts a call
            return Result(name, False, "", error=NOT_THE_PERSON)
        if flagged:
            return Result(name, False, CARE_REPLY, error=HELD_FOR_CARE)
        problem = check_arguments(tool.schema, args)
        if problem:
            return Result(name, False, "I couldn't do that one: " + problem + ".", error="bad_arguments")
        gate = self.gate(tool.agent_id)
        if gate == "refuse":
            return Result(name, False, OFF_REPLY, error=TOOL_OFF)
        if gate == "ask" or tool.writes:
            hold_id = secrets.token_urlsafe(9)
            self.held[session] = Held(tool, dict(args), now, hold_id)
            preview = tool.preview(args) if tool.preview is not None else {"tool": name, "arguments": dict(args)}
            preview = {**preview, "hold_id": hold_id}
            return Result(name, True, ask_line(tool, preview), error="ask", preview=preview)
        return await self._run(tool, args, now)

    async def answer(self, session: str, text: str, now: datetime, *, origin: str = "person",
                     flagged: bool = False) -> Optional[Result]:
        """The person's next turn after an ask: a closed yes within ASK_TTL runs the held call once; anything else
        drops it. None when nothing was held. Only the person's own turn answers (a page saying "yes" does not)."""
        if origin != "person":
            return None
        held = self.held.pop(session, None)
        if held is None:
            return None
        if flagged:
            return Result(held.tool.name, False, CARE_REPLY, error=HELD_FOR_CARE)
        if not self.is_yes(text) or now - held.at > ASK_TTL:
            return Result(held.tool.name, False, DROPPED, error="dropped")
        if self.gate(held.tool.agent_id) == "refuse":  # switched off while it waited
            return Result(held.tool.name, False, OFF_REPLY, error=TOOL_OFF)
        return await self._run(held.tool, held.args, now)

    def forget(self) -> int:
        """Delete All: no call held for a yes outlives it."""
        n = len(self.held)
        self.held.clear()
        return n

    async def _run(self, tool: Tool, args: dict[str, Any], now: datetime) -> Result:
        try:
            result = await tool.run(args)
        except Exception:  # noqa: BLE001 - a tool's failure is said plainly, never raised into her turn
            return Result(tool.name, False, "I couldn't reach that just now.", error="tool_failed")
        if tool.writes and not result.done:  # deed rules: never say it was sent when the tool did not report it
            result.said = result.said or "I didn't send it."
        if result.ok and self.remember is not None and tool.keep and not tool.writes:
            self.remember(result, now)
        return result


def ask_line(tool: Tool, preview: dict[str, Any]) -> str:
    if tool.writes:
        what = preview.get("text", "")
        where = preview.get("site", "")
        kind = preview.get("kind", "post")
        quoted = f': "{what}"' if what else ""
        return f"Here's the {kind} for {where}{quoted}. Shall I send it? Say yes and I will."
    return preview.get("ask") or f"Want me to use {tool.name}? Say yes and I will."

"""web-eyes' tools on mac-hands' tool host (bridge/hands): the eight tools as `hands.Tool`s, registered on the one
host the Bridge runs (`hands.routes.hands_of`), so every floor is the host's: AGENT.md, ask first held under a hold
id and a digest of the call, trusted origins only for actions and yeses, every string argument screened, care
episodes after a flagged turn, Delete All. Its MCP server (stdio and POST /mcp), /hands/tools and /hands/call list
and run them beside the Mac's own hands, and the /talk turns (routes.answer_turn) go through the same host.

The host's names are MCP names (no dots): `web_search`, `social_post`, ...; each keeps its AGENT.md id as `policy`.
social.post is a "send" with `confirm`: held for the person's yes, with its preview, whatever AGENT.md says. A
tool's own failure (a page that will not open, a site read a moment ago) comes back as `ToolError` with her line.

Each tool's work is looked up when it runs (`lookup`), so the Bridge (and its tests) can give it other parts
without registering it again; `remember` keeps her note of what a read found (never history.recent's).
"""
from __future__ import annotations

import asyncio
import re
import unicodedata
from concurrent.futures import ThreadPoolExecutor
from typing import Any, Callable, Mapping, Optional

from .. import hands
from .catalog import Parts, build
from .tool import Result
from .tool import Tool as EyesTool
from .tool import ask_line

Lookup = Callable[[], Mapping[str, EyesTool]]
Remember = Callable[[Result], None]
# What gives links she may open next without another question (bridge/hands/theirs.py), and eyes/routes' "the second one".
LINK_TOOLS = ("web.search", "social.trending", "social.feed", "social.search", "news.today")
STAYS_HERE = ("history.recent",)  # read off this Mac's own disk; every other read asks a site something
_STATUS = re.compile(r"^[0-9]{1,25}$")


def _sync(coro):
    """The host's run is synchronous: run the tool's coroutine here, or on a worker thread inside a running loop."""
    try:
        asyncio.get_running_loop()
    except RuntimeError:
        return asyncio.run(coro)
    with ThreadPoolExecutor(max_workers=1) as pool:
        return pool.submit(asyncio.run, coro).result()


def mcp_name(name: str) -> str:
    return name.replace(".", "_")


def visible(text: str) -> str:
    """The text with every format character (Unicode Cf: tags, bidi controls, zero-width, U+206A ...) taken out, so
    what goes out to the site is exactly what the preview shows."""
    return "".join(ch for ch in text if unicodedata.category(ch) != "Cf")


def _prepare_post(args: dict, _ctx: hands.ToolContext) -> dict:
    """A reply names the one post it answers (a status id), so the ask line and the yes are for exactly that post."""
    kind = args.get("kind", "post")
    target = str(args.get("target", "")).strip()
    if kind == "reply" and not _STATUS.match(target):
        raise hands.ToolError("Which post should I reply to? Give me its link.")
    if kind == "post" and target:
        raise hands.ToolError("A new post doesn't answer another one. Tell me again what to post.")
    text = visible(args["text"]).strip()
    if not text:
        raise hands.ToolError("What should it say?")
    return {**args, "kind": kind, "text": text, **({"target": target} if target else {})}


def adapt(tool: EyesTool, lookup: Optional[Lookup] = None, remember: Optional[Remember] = None) -> hands.Tool:
    def current() -> EyesTool:
        found = lookup().get(tool.name) if lookup is not None else None
        return found or tool

    def run(args: Mapping[str, Any], _ctx: hands.ToolContext) -> hands.Result:
        live = current()
        result = _sync(live.run(dict(args)))
        if not result.ok:
            raise hands.ToolError(result.said or "I couldn't do that one.")
        if remember is not None and live.keep and not live.writes:
            remember(result)  # her note of what she found; history.recent (keep=False) is never kept
        data = result.as_dict()
        return hands.Result(text=result.said, data=data, untrusted=bool(data["untrusted"]))

    def asks(args: Mapping[str, Any]) -> str:
        live = current()
        preview = live.preview(dict(args)) if live.preview is not None else {}
        return ask_line(live, preview)

    return hands.Tool(name=mcp_name(tool.name), policy=tool.agent_id, description=tool.description, run=run,
                      input_schema=tool.schema, kind="send" if tool.writes else "read", confirm=tool.writes,
                      ask_line=asks, title=tool.name,
                      reaches_out=not tool.writes and tool.name not in STAYS_HERE,
                      gives_links=tool.name in LINK_TOOLS,
                      prepare=_prepare_post if tool.name == "social.post" else None)


def tools(parts: Parts, lookup: Optional[Lookup] = None, remember: Optional[Remember] = None) -> list[hands.Tool]:
    return [adapt(t, lookup, remember) for t in build(parts)]


def register(registry: hands.Registry, parts: Parts, lookup: Optional[Lookup] = None,
             remember: Optional[Remember] = None) -> list[hands.Tool]:
    """Registers each tool the registry does not have yet (a host is given them once)."""
    return [registry.register(t) for t in tools(parts, lookup, remember) if registry.get(t.name) is None]

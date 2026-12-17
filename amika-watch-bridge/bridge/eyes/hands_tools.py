"""web-eyes' tools in mac-hands' tool host (bridge/hands): the same eight tools, as `hands.Tool`s, so the host's MCP
server (stdio and POST /mcp) and her brain list and run them beside the Mac's hands.

The host's names are MCP names (no dots): `web_search`, `social_post`, ...; each keeps its AGENT.md id as `policy`.
The host holds the floors (AGENT.md, ask first, confirm for a send, trusted origins only for actions, a flagged turn
runs nothing); social.post is a "send" with `confirm`, so it is held for a yes whatever AGENT.md says. A tool's own
failure (a page that will not open, a site read a moment ago) comes back as `ToolError` with her plain line.

    registry = hands.Registry(); register(registry, parts)   # parts: catalog.Parts, as routes.default_parts builds
"""
from __future__ import annotations

import asyncio
from concurrent.futures import ThreadPoolExecutor
from typing import Any, Mapping

from .. import hands
from .catalog import Parts, build
from .tool import Tool as EyesTool
from .tool import ask_line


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


def adapt(tool: EyesTool) -> hands.Tool:
    def run(args: Mapping[str, Any], _ctx: hands.ToolContext) -> hands.Result:
        result = _sync(tool.run(dict(args)))
        if not result.ok:
            raise hands.ToolError(result.said or "I couldn't do that one.")
        data = result.as_dict()
        return hands.Result(text=result.said, data=data, untrusted=bool(data["untrusted"]))

    def asks(args: Mapping[str, Any]) -> str:
        preview = tool.preview(dict(args)) if tool.preview is not None else {}
        return ask_line(tool, preview)

    return hands.Tool(name=mcp_name(tool.name), policy=tool.agent_id, description=tool.description, run=run,
                      input_schema=tool.schema, kind="send" if tool.writes else "read", confirm=tool.writes,
                      ask_line=asks if tool.writes else None, title=tool.name)


def tools(parts: Parts) -> list[hands.Tool]:
    return [adapt(t) for t in build(parts)]


def register(registry: hands.Registry, parts: Parts) -> list[hands.Tool]:
    return [registry.register(t) for t in tools(parts)]

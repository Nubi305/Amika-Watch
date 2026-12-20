"""Every Mac tool in one registry, and the host built on the Bridge's state (bridge/hands/routes.py, __main__.py).

Other packages (web-eyes' search and site tools) add theirs with `extra` or `registry.register(...)`: the gates,
floors and MCP listing are the host's, the same for every tool.
"""
from __future__ import annotations

from typing import Iterable, Optional

from .. import agent_gate
from . import Hands, Registry, Tool, ToolContext
from . import capture, imessage, iphone, macapps, mailapp, whereabouts

MAC_TOOLS: tuple[Tool, ...] = (*imessage.TOOLS, *mailapp.TOOLS, *macapps.TOOLS, *capture.TOOLS, *whereabouts.TOOLS,
                               *iphone.TOOLS)


def mac_registry(extra: Iterable[Tool] = ()) -> Registry:
    return Registry([*MAC_TOOLS, *extra])


def build(state: dict, ctx: Optional[ToolContext] = None, extra: Iterable[Tool] = ()) -> Hands:
    """The host for the Bridge: gated by AGENT.md as the Bridge reads it (agent_gate.gate on `state`)."""
    ctx = ctx or ToolContext()
    hooks = ctx.state.setdefault("on_forget", [])
    hooks += [capture.forget, macapps.forget_found, iphone.forget]  # Delete All: the recording, the captures, the last
    # search, the iPhone's last reading
    # A flagged turn: a recording stops, and the iPhone's eyes note it for their own 2-hour care hold (iphone.in_care)
    ctx.state.setdefault("on_flag", []).extend([capture.stop_memo, iphone.note_flag])
    whereabouts.keeper(ctx)
    return Hands(mac_registry(extra), gate=lambda policy: agent_gate.gate(state, policy), ctx=ctx)

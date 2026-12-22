"""Every Mac tool in one registry, and the host built on the Bridge's state (bridge/hands/routes.py, __main__.py).

Other packages (web-eyes' search and site tools) add theirs with `extra` or `registry.register(...)`: the gates,
floors and MCP listing are the host's, the same for every tool.
"""
from __future__ import annotations

from typing import Iterable, Optional

from .. import agent_gate
from . import Hands, Registry, Tool, ToolContext
from . import capture, imessage, macapps, mailapp, whereabouts
from .mark import OthersMark

MAC_TOOLS: tuple[Tool, ...] = (*imessage.TOOLS, *mailapp.TOOLS, *macapps.TOOLS, *capture.TOOLS, *whereabouts.TOOLS)
OTHERS_FILE = "hands-others-read-outside"  # beside AGENT.md; bridge/hands/mark.py OthersMark


def mac_registry(extra: Iterable[Tool] = ()) -> Registry:
    return Registry([*MAC_TOOLS, *extra])


def build(state: dict, ctx: Optional[ToolContext] = None, extra: Iterable[Tool] = ()) -> Hands:
    """The host for the Bridge: gated by AGENT.md as the Bridge reads it (agent_gate.gate on `state`)."""
    ctx = ctx or ToolContext()
    hooks = ctx.state.setdefault("on_forget", [])
    hooks += [capture.forget, macapps.forget_found]  # Delete All: the recording, the captures, the last search
    ctx.state.setdefault("on_flag", []).append(capture.stop_memo)  # a flagged turn: a recording stops
    whereabouts.keeper(ctx)
    return Hands(mac_registry(extra), gate=lambda policy: agent_gate.gate(state, policy), ctx=ctx,
                 mark=state.get("outside_mark"), private=state.get("private_words"),
                 others=OthersMark(lambda: agent_gate.home_of(state) / OTHERS_FILE))  # bridge/outside_turns.py: the one her turns set too

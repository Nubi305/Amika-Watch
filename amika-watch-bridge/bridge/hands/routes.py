"""The tool host on the Bridge (docs/MAC_HANDS.md). All routes need X-API-Key; MCP over HTTP answers localhost only.

  GET  /hands/tools                       the tools AGENT.md does not have off, as MCP lists them
  POST /hands/call     {name, arguments, session, text, origin, flagged}   -> outcome
  POST /hands/answer   {session, text, origin, flagged}                    -> outcome, or {"status": "none"}
  POST /hands/presence {device, app?, locked?, on_wrist?, raised?}         -> {"on", "deliver_to"}
  GET  /hands/presence                                                      -> {"on", "deliver_to"}
  POST /mcp            one JSON-RPC message or a batch (MCP's HTTP transport, JSON answers), from 127.0.0.1 / ::1

The iPhone and Watch apps send the person's turn with its origin ("voice" or "typed" for their own words; anything
else, such as "app_intent" or "listen_ahead", is not theirs). The Bridge screens the turn's words itself, and a
send's words too (crisis.held_for_care): a flagged turn runs nothing, whatever the app said. Arguments, results and
turn text are never logged. Delete All (DELETE /data) calls `forget` (bridge/data_lifecycle.py).
"""
from __future__ import annotations

import asyncio
from typing import Any, Literal, Optional

from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse, Response
from pydantic import BaseModel, Field

from ..features import AppContext
from . import Hands, ToolContext, Turn
from .catalog import build
from .mcp import McpServer

LOCAL = frozenset({"127.0.0.1", "::1"})
SEND_KINDS = ("send",)


class CallBody(BaseModel):
    name: str = Field(max_length=64)
    arguments: dict[str, Any] = Field(default_factory=dict)
    session: str = Field(default="phone", max_length=64)
    text: str = Field(default="", max_length=4000)
    origin: str = Field(default="voice", max_length=32)
    flagged: bool = False


class AnswerBody(BaseModel):
    session: str = Field(default="phone", max_length=64)
    text: str = Field(max_length=4000)
    origin: str = Field(default="voice", max_length=32)
    flagged: bool = False


class PresenceBody(BaseModel):
    device: Literal["phone", "watch", "mac"]
    app: Optional[Literal["foreground", "background"]] = None
    locked: Optional[bool] = None
    on_wrist: Optional[bool] = None
    raised: Optional[bool] = None
    idle_s: Optional[float] = Field(default=None, ge=0)


def hands_of(state: dict) -> Hands:
    found = state.get("hands")
    if found is None:
        from .iphone import describer_from
        found = state["hands"] = build(state, ToolContext(state={
            "iphone_describe": describer_from(state.get("describer"))}))
    return found


def forget(state: dict) -> None:
    """Delete All: holds dropped, a recording stopped, presence forgotten."""
    found = state.get("hands")
    if found is not None:
        found.forget()


def _out(outcome) -> dict:
    return {"status": outcome.status, "text": outcome.text, "tool": outcome.tool, "data": outcome.data,
            "untrusted": outcome.untrusted}


def register(app: FastAPI, ctx: AppContext) -> None:
    from ..crisis import held_for_care

    ctx.state.setdefault("describer", ctx.describer)  # iphone_look's eyes (bridge/hands/iphone.py)

    async def flagged(text: str, *more: str) -> bool:
        for words in (text, *more):
            if words and await held_for_care(ctx.state, words):
                return True
        return False

    @app.get("/hands/tools", dependencies=ctx.authed)
    async def tools():
        return {"tools": hands_of(ctx.state).listing()}

    @app.post("/hands/call", dependencies=ctx.authed)
    async def call(body: CallBody):
        hands = hands_of(ctx.state)
        tool = hands.registry.get(body.name)
        sent_words = [v for k, v in body.arguments.items() if k in ("text", "body") and isinstance(v, str)] \
            if tool is not None and tool.kind in SEND_KINDS + ("act",) else []
        flag = body.flagged or await flagged(body.text, *sent_words)
        turn = Turn(session=body.session, text=body.text, origin=body.origin, flagged=flag, at=ctx.now())
        outcome = await asyncio.to_thread(hands.call, body.name, body.arguments, turn)
        return _out(outcome)

    @app.post("/hands/answer", dependencies=ctx.authed)
    async def answer(body: AnswerBody):
        flag = body.flagged or await flagged(body.text)
        turn = Turn(session=body.session, text=body.text, origin=body.origin, flagged=flag, at=ctx.now())
        outcome = await asyncio.to_thread(hands_of(ctx.state).answer, turn)
        return {"status": "none"} if outcome is None else _out(outcome)

    @app.post("/hands/presence", dependencies=ctx.authed)
    async def presence(body: PresenceBody):
        from .whereabouts import keeper
        keep = keeper(hands_of(ctx.state).ctx)
        now = ctx.now()
        keep.update(body.device, body.model_dump(exclude_none=True), now)
        return {"on": keep.on(now), "deliver_to": keep.deliver_to(now)}

    @app.get("/hands/presence", dependencies=ctx.authed)
    async def presence_now():
        from .whereabouts import keeper
        keep = keeper(hands_of(ctx.state).ctx)
        now = ctx.now()
        return {"on": keep.on(now), "deliver_to": keep.deliver_to(now)}

    @app.post("/mcp", dependencies=ctx.authed)
    async def mcp(request: Request):
        peer = request.client.host if request.client else ""
        if peer not in LOCAL:
            return JSONResponse({"error": "localhost_only"}, status_code=403)
        server = ctx.state.get("hands_mcp")
        if server is None:
            server = ctx.state["hands_mcp"] = McpServer(hands_of(ctx.state))
        raw = await request.body()
        answer = await asyncio.to_thread(server.handle_text, raw.decode("utf-8", "replace"))
        if answer is None:
            return Response(status_code=202)
        return Response(answer, media_type="application/json")


__all__ = ["register", "forget", "hands_of"]

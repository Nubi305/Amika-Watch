"""The tool host on the Bridge (docs/MAC_HANDS.md).

The apps' routes need X-API-Key (the paired iPhone and Watch apps' key):
  GET  /hands/tools                       the tools AGENT.md does not have off, as MCP lists them
  POST /hands/call     {name, arguments, session, text, origin, flagged, turn_id}   -> outcome (a hold's id in data)
  POST /hands/answer   {session, text, origin, flagged, hold, digest, turn_id}      -> outcome, or {"status": "none"}
  POST /hands/presence {device, app?, locked?, on_wrist?, raised?}                  -> {"on", "deliver_to"}
  GET  /hands/presence                                                               -> {"on", "deliver_to"}
  POST /hands/desk     {sources, previews}       -> {"care", "sources"}: what is new for her desk bubbles on the Mac
                       (bridge/hands/desk.py: reads AGENT.md has on, counts and Contacts names, no content)

MCP over HTTP has a key of its own, X-MCP-Key (the file `hands-mcp.key` beside AGENT.md, made on first start, 0600),
which reaches /mcp and nothing else, and X-API-Key does not reach /mcp:
  POST /mcp            one JSON-RPC message or a batch (MCP's HTTP transport, JSON answers): from this Mac only
                       (the socket's peer is loopback, no forwarding header, a local Host, no Origin: pairing's
                       local_browser_problem, which also answers MCP's rule that Origin is checked)

A turn's origin is what the app's own turn path says: "voice" or "typed" for the person's own words. A request that
names no origin is "unknown", which is not theirs: it runs reads AGENT.md has on and nothing else. The Bridge screens
the turn's words and every string argument itself (crisis.held_for_care): a flagged turn runs nothing and starts a
care episode on every device, whatever the app said; so does any turn the crisis screen flags elsewhere (/talk and the
rest, through crisis.CrisisScreen's hooks). Flagged arguments on a turn that is not the person's run nothing and start
no episode. The app sends `turn_id` with each turn; without it, what a turn read marks the whole session as not
theirs for two minutes. Arguments, results and turn text are never logged. Delete All
(DELETE /data) calls `forget` (bridge/data_lifecycle.py).
"""
from __future__ import annotations

import asyncio
import hmac
import os
import secrets
from pathlib import Path
from typing import Any, Literal, Optional

from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse, Response
from pydantic import BaseModel, Field

from .. import agent_gate
from ..features import AppContext
from . import Hands, ToolContext, Turn, strings
from .catalog import build
from .mcp import McpServer

MCP_KEY_FILE = "hands-mcp.key"
MCP_HEADER = "X-MCP-Key"


class CallBody(BaseModel):
    name: str = Field(max_length=64)
    arguments: dict[str, Any] = Field(default_factory=dict)
    session: str = Field(default="phone", max_length=64)
    text: str = Field(default="", max_length=4000)
    origin: str = Field(default="unknown", max_length=32)
    flagged: bool = False
    turn_id: Optional[str] = Field(default=None, max_length=64)


class AnswerBody(BaseModel):
    session: str = Field(default="phone", max_length=64)
    text: str = Field(max_length=4000)
    origin: str = Field(default="unknown", max_length=32)
    flagged: bool = False
    hold: Optional[str] = Field(default=None, max_length=64)
    digest: Optional[str] = Field(default=None, max_length=64)
    turn_id: Optional[str] = Field(default=None, max_length=64)


class DeskBody(BaseModel):
    sources: list[str] = Field(default_factory=list, max_length=8)
    previews: bool = False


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
        found = state["hands"] = build(state, ToolContext(state={}))
    return found


def forget(state: dict) -> list[str]:
    """Delete All: holds dropped, care ended, a recording stopped, captures and the last search deleted, presence
    forgotten. The host is made if no call has made it since the Bridge started, so captures an earlier run left on
    disk go too. What didn't finish (kinds of error only), for Delete All to report."""
    found = hands_of(state)
    found.forget()
    return list(found.ctx.state.get("forget_failed", []))


def mcp_key(state: dict) -> str:
    """MCP's own key, kept beside AGENT.md (0600): made once, read after."""
    given = state.get("hands_mcp_key")
    if given:
        return given
    home = Path(state["agent_home"]) if state.get("agent_home") is not None else agent_gate.brain_home()
    path = home / MCP_KEY_FILE
    try:
        key = path.read_text(encoding="utf-8").strip()
    except OSError:
        key = ""
    if len(key) < 32:
        key = secrets.token_urlsafe(32)
        home.mkdir(parents=True, exist_ok=True)
        tmp = path.with_name(path.name + ".tmp")
        tmp.write_text(key + "\n", encoding="utf-8")
        os.chmod(tmp, 0o600)
        os.replace(tmp, path)
    state["hands_mcp_key"] = key
    return key


def _out(outcome) -> dict:
    return {"status": outcome.status, "text": outcome.text, "tool": outcome.tool, "data": outcome.data,
            "untrusted": outcome.untrusted}


def register(app: FastAPI, ctx: AppContext) -> None:
    from ..crisis import held_for_care
    from ..pairing import local_browser_problem

    # Any turn the Bridge's crisis screen flags (/talk, /talk/stream, /live, /audio, the phone's /brain/screen) starts
    # the care episode here and drops every held call: one hook in bridge/crisis.py, not one per route.
    ctx.state.setdefault("crisis_flag_hooks", []).append(lambda: hands_of(ctx.state).flag(ctx.now()))

    async def flagged(*texts: str) -> bool:
        for words in texts:
            if words and words.strip() and await held_for_care(ctx.state, words):
                return True
        return False

    @app.get("/hands/tools", dependencies=ctx.authed)
    async def tools():
        return {"tools": hands_of(ctx.state).listing()}

    @app.post("/hands/call", dependencies=ctx.authed)
    async def call(body: CallBody):
        hands = hands_of(ctx.state)
        flag = body.flagged or await flagged(body.text)
        args_flag = await flagged(*strings(body.arguments))
        turn = Turn(session=body.session, text=body.text, origin=body.origin, flagged=flag, at=ctx.now(),
                    id=body.turn_id)
        outcome = await asyncio.to_thread(hands.call, body.name, body.arguments, turn, args_flag)
        return _out(outcome)

    @app.post("/hands/answer", dependencies=ctx.authed)
    async def answer(body: AnswerBody):
        flag = body.flagged or await flagged(body.text)
        turn = Turn(session=body.session, text=body.text, origin=body.origin, flagged=flag, at=ctx.now(),
                    id=body.turn_id)
        outcome = await asyncio.to_thread(hands_of(ctx.state).answer, turn, body.hold, body.digest)
        return {"status": "none"} if outcome is None else _out(outcome)

    @app.post("/hands/desk", dependencies=ctx.authed)
    async def desk_check(body: DeskBody):
        from . import desk
        hands = hands_of(ctx.state)
        return await asyncio.to_thread(desk.check, ctx.state, hands, body.sources, body.previews, ctx.now())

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

    @app.post("/mcp")
    async def mcp(request: Request):
        given = request.headers.get(MCP_HEADER) or ""  # no key: 401 like every route (spec 20.4)
        if not given or not hmac.compare_digest(given.encode(), mcp_key(ctx.state).encode()):
            return JSONResponse({"error": "unauthorized"}, status_code=401)
        if local_browser_problem(request) is not None:
            return JSONResponse({"error": "localhost_only"}, status_code=403)
        server = ctx.state.get("hands_mcp")
        if server is None:
            server = ctx.state["hands_mcp"] = McpServer(hands_of(ctx.state))
        raw = await request.body()
        answer = await asyncio.to_thread(server.handle_text, raw.decode("utf-8", "replace"))
        if answer is None:
            return Response(status_code=202)
        return Response(answer, media_type="application/json")


__all__ = ["register", "forget", "hands_of", "mcp_key", "MCP_HEADER"]

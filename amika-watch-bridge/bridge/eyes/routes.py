"""web-eyes in the Bridge (feature module): the tool host's routes, her saved notes, and the /talk turn.

    GET  /eyes/tools    the MCP-shaped listing, each with its AGENT.md gate now
    POST /eyes/call     {"session_id", "tool", "arguments", "turn"}: `turn` is the person's own words that asked
                        (screened: a flagged turn runs nothing, 409 held_for_care); off 403 tool_off; ask first and
                        every write 202 with the preview, held for /eyes/answer
    POST /eyes/answer   {"session_id", "text"}: the person's next turn; a closed yes within two minutes runs it

On /talk a turn in the closed grammar (grammar.py) is answered here, after the crisis screening's verdict, the way a
reminder is; a turn with a call held for a yes is that call's answer. Her line cites where it came from and the links
ride on the reply (`eyes`), for the iPhone to show.

Her saved notes (table eyes_notes): what she found (the tool, her line, the links), kept 7 days, wiped by Delete All.
Browsing history is never saved; the person's own browser data and her browser's sign-ins are never touched.
Logs carry the tool's name and outcome only: never a query, a page, a link or a history entry.
"""
from __future__ import annotations

import json
import os
from datetime import datetime, timedelta, timezone
from typing import Any, Optional

from fastapi import Body, FastAPI
from fastapi.responses import JSONResponse

from .. import agent_gate
from ..logging_setup import log_event
from ..storage import StoreSpec
from . import grammar
from .browser import Pace, PlaywrightBrowser
from .catalog import Parts, build
from .fetch import Fetcher
from .history import History
from .news import News
from .page import Reader
from .search import DuckDuckGoHtml, Search, Searxng
from .social import Social
from .tool import DROPPED, HELD_FOR_CARE, TOOL_OFF, EyesHost, Result

KEEP = timedelta(days=7)
SCHEMA = "CREATE TABLE IF NOT EXISTS eyes_notes (at TEXT NOT NULL, tool TEXT NOT NULL, said TEXT NOT NULL, links TEXT NOT NULL);"
STATUS = {TOOL_OFF: 403, HELD_FOR_CARE: 409, "ask": 202, "bad_arguments": 400, "unknown_tool": 404}


def default_parts(now, env=os.environ, fetcher: Optional[Fetcher] = None) -> Parts:
    fetcher = fetcher or Fetcher()
    backends: list = []
    if env.get("SEARXNG", "on").lower() != "off":
        backends.append(Searxng(env.get("SEARXNG_URL", "http://127.0.0.1:8888")))
    backends.append(DuckDuckGoHtml(fetcher))
    return Parts(Search(backends), Reader(fetcher), Social(PlaywrightBrowser(), Pace(now)), History(now), News(fetcher))


def make_host(state: dict, parts: Parts, storage=None) -> EyesHost:
    def remember(result: Result, at: datetime) -> None:
        if storage is None:  # history.recent never gets here (Tool.keep): their browsing is never saved by her
            return
        storage.execute("INSERT INTO eyes_notes (at, tool, said, links) VALUES (?, ?, ?, ?)",
                        (at.astimezone(timezone.utc).isoformat(), result.tool, result.said[:500],
                         json.dumps(result.links[:10])))
    return EyesHost(build(parts), lambda tool: agent_gate.gate(state, tool),
                    lambda text: agent_gate.normalise(text) in agent_gate.YES, remember)


def host(state: dict) -> Optional[EyesHost]:
    return state.get("eyes")


def last_links(state: dict, session: str) -> list[str]:
    return state.setdefault("eyes_links", {}).get(session, [])


def keep_links(state: dict, session: str, result: Result) -> None:
    if result.links and result.tool in ("web.search", "social.trending", "social.feed", "social.search", "news.today"):
        links = state.setdefault("eyes_links", {})
        links.pop(session, None)
        links[session] = result.links[:10]
        while len(links) > 50:
            links.pop(next(iter(links)))


def matches(state: dict, session: str, text: str) -> bool:
    """Whether this turn is web-eyes' to answer: a call is held for this session's yes, or the grammar parses it."""
    h = host(state)
    if h is None:
        return False
    return session in h.held or grammar.parse(text, last_links(state, session)) is not None


async def answer_turn(state: dict, session: str, text: str, screening, now: datetime) -> Optional[tuple[Result, Any]]:
    """The turn's answer from web-eyes and its care (the screening is finished here, and only when a tool may run),
    or None for her brain (the screening untouched). With a call held for this session: a closed yes runs it, a no
    drops it with her line, a new ask in the grammar replaces it, and anything else drops it and goes to her brain."""
    h = host(state)
    if h is None:
        return None
    parsed = grammar.parse(text, last_links(state, session))
    held = session in h.held
    yes_or_no = held and (h.is_yes(text) or agent_gate.says_no(text))
    if held and not yes_or_no:
        h.held.pop(session, None)  # any other turn ends the hold, as AGENT.md's PendingAsk does
    if not yes_or_no and parsed is None:
        return None
    from ..reminders import words_flag
    care = await screening.finish() if screening is not None else None
    flagged = words_flag(text) or (care is not None and care.kind == "crisis" and bool(care.sources))
    if yes_or_no:
        result = await h.answer(session, text, now, flagged=flagged)
    else:
        result = await h.call(session, parsed[0], parsed[1], now, flagged=flagged)
    if result is None:  # the hold ran out between the two reads: nothing to say about it
        result = Result("eyes", False, DROPPED, error="dropped")
    keep_links(state, session, result)
    return result, care


def eyes_json(result: Result) -> dict:
    out = result.as_dict()
    out.pop("text", None)  # a page's text is for her brain's summary on /eyes/call, not the reply's payload
    return out


def register(app: FastAPI, ctx) -> None:
    storage = ctx.storage

    def purge(conn, now: datetime) -> int:
        return conn.execute("DELETE FROM eyes_notes WHERE at < ?", ((now - KEEP).astimezone(timezone.utc).isoformat(),)).rowcount

    def wipe(conn) -> int:
        if (h := host(ctx.state)) is not None:
            h.forget()  # Delete All: no call held for a yes outlives it
        ctx.state.pop("eyes_links", None)
        return conn.execute("DELETE FROM eyes_notes").rowcount

    storage.register(StoreSpec("eyes_notes", SCHEMA, purge=purge, wipe=wipe))
    ctx.state["eyes"] = make_host(ctx.state, default_parts(ctx.now), storage)

    def reply(result: Result) -> JSONResponse:
        log_event(ctx.logger, "eyes", event="eyes", status=result.error or ("done" if result.done else "ok"),
                  action=result.tool, count=len(result.items))
        body = result.as_dict()
        return JSONResponse(body, status_code=STATUS.get(result.error, 200 if result.ok else 502))

    @app.get("/eyes/tools", dependencies=ctx.authed)
    async def eyes_tools():
        return {"tools": ctx.state["eyes"].listing()}

    @app.post("/eyes/call", dependencies=ctx.authed)
    async def eyes_call(body: dict = Body(...)):
        session, name, turn = str(body.get("session_id") or ""), str(body.get("tool") or ""), str(body.get("turn") or "")
        if not session or not name or not turn.strip():
            return JSONResponse({"error": "session_id, tool and turn are required"}, status_code=400)
        from ..crisis import held_for_care
        flagged = await held_for_care(ctx.state, turn)
        result = await ctx.state["eyes"].call(session, name, body.get("arguments") or {}, ctx.now(), flagged=flagged)
        keep_links(ctx.state, session, result)
        return reply(result)

    @app.post("/eyes/answer", dependencies=ctx.authed)
    async def eyes_answer(body: dict = Body(...)):
        session, text = str(body.get("session_id") or ""), str(body.get("text") or "")
        if not session:
            return JSONResponse({"error": "session_id is required"}, status_code=400)
        from ..crisis import held_for_care
        flagged = await held_for_care(ctx.state, text)
        result = await ctx.state["eyes"].answer(session, text, ctx.now(), flagged=flagged)
        if result is None:
            return JSONResponse({"error": "nothing_held"}, status_code=404)
        keep_links(ctx.state, session, result)
        return reply(result)

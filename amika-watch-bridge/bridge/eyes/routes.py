"""web-eyes in the Bridge (feature module): its tools on the Mac's one tool host, her saved notes, and the /talk turn.

Every web-eyes tool is registered on mac-hands' tool host (bridge/hands, `hands_of`): the apps and her brain list and
call them with the Mac's own hands on /hands/tools, /hands/call and /hands/answer, and MCP clients on /mcp. The host
holds the floors (docs/MAC_HANDS.md): AGENT.md; only the person's own spoken or typed turn starts an action or gives
a yes; a held call's yes names its hold id (and digest); a second call while one is held drops both; every string
argument is screened; a flagged turn runs nothing and starts a care episode on every device.

On /talk and /talk/stream a turn in the closed grammar (grammar.py) is answered here, after the crisis screening's
verdict, the way a reminder is; a turn with a call held for this session is that call's answer. The turn is the
person's own (the apps' own turn path: "typed" on /talk, "voice" on a confirmed /talk/stream turn). Its words and
every argument parsed from them are screened (crisis.held_for_care): a flagged turn runs no tool, drops every held
call and starts the host's care episode; her brain and the crisis path answer it. A yes on /talk runs only the call
/talk itself showed this session (its hold id and digest, kept here), never one another caller put on hold.

After any flagged live turn of theirs, on any route and with the card on or off (crisis.CrisisScreen.on_flag, which
the host registers; checks before an action do not count as turns), the host's care episode holds every post and
reply; she says CARE_HOLD, a fixed line no model writes.

Her saved notes (table eyes_notes): what she found (the tool, her line, the links), kept 7 days, wiped by Delete All.
Browsing history is never saved, not in her notes and not in the chat history; the person's own browser data and her
browser's sign-ins are never touched. Logs carry the tool's name and outcome only: never a query, a page, a link or a
history entry.
"""
from __future__ import annotations

import asyncio
import json
import os
import uuid
from dataclasses import dataclass, field
from datetime import datetime, timedelta, timezone
from typing import Any, Callable, Optional

from fastapi import FastAPI

from .. import agent_gate
from ..hands import Turn, strings
from ..hands.routes import hands_of
from ..storage import StoreSpec
from . import grammar
from .browser import Pace, PlaywrightBrowser
from .catalog import Parts, build
from .fetch import Fetcher
from .hands_tools import mcp_name, register as register_tools
from .history import History
from .news import News
from .page import Reader
from .search import DuckDuckGoHtml, Search, Searxng
from .social import Social
from .tool import Result

KEEP = timedelta(days=7)
SCHEMA = "CREATE TABLE IF NOT EXISTS eyes_notes (at TEXT NOT NULL, tool TEXT NOT NULL, said TEXT NOT NULL, links TEXT NOT NULL);"
CARE_HOLD = "I'll leave that for now. I'm here with you."
NOTHING_WAITING = "I didn't have anything waiting for your yes, so I haven't done anything."
X_ONLY = "I can only post on X for now."
HISTORY_KEPT_AS = "(what you've been searching for: not kept)"  # the chat history's line for history.recent's answer
LINK_TOOLS = ("web.search", "social.trending", "social.feed", "social.search", "news.today")


def default_parts(now, env=os.environ, fetcher: Optional[Fetcher] = None) -> Parts:
    fetcher = fetcher or Fetcher()
    backends: list = []
    if env.get("SEARXNG", "on").lower() != "off":
        backends.append(Searxng(env.get("SEARXNG_URL", "http://127.0.0.1:8888")))
    backends.append(DuckDuckGoHtml(fetcher))
    return Parts(Search(backends), Reader(fetcher), Social(PlaywrightBrowser(), Pace(now)), History(now), News(fetcher))


def install(state: dict, parts: Parts, storage=None, now: Optional[Callable[[], datetime]] = None) -> None:
    """These parts do the work from now on (tests give made-up ones); the tools are on the host once."""
    state["eyes_parts"] = parts
    state["eyes_tools"] = {t.name: t for t in build(parts)}

    def remember(result: Result) -> None:
        if storage is None:  # history.recent never gets here (Tool.keep): their browsing is never saved by her
            return
        at = (now or (lambda: datetime.now(timezone.utc)))()
        storage.execute("INSERT INTO eyes_notes (at, tool, said, links) VALUES (?, ?, ?, ?)",
                        (at.astimezone(timezone.utc).isoformat(), result.tool, result.said[:500],
                         json.dumps(result.links[:10])))
    state["eyes_remember"] = remember
    host(state)


def install_act(state: dict, web_act) -> None:
    """Web-act (bridge/eyes/act.py) does its work with this `WebAct` from now on (tests give one on a made-up
    browser); its tools are on the host once."""
    state["web_act"] = web_act
    host(state)


def default_act(state: dict):
    """Her real browser, and the sites the person turned on (WEB_SITES.txt beside AGENT.md, read at each call)."""
    from .. import agent_gate
    from .act import WebAct, allowed_sites
    from .act_browser import PlaywrightActBrowser
    return WebAct(PlaywrightActBrowser(), allowed=lambda: allowed_sites(agent_gate._home(state)))


def install_jobs(state: dict, jobs) -> None:
    """The scripted web jobs (bridge/eyes/jobs.py) answer /talk turns from now on; None takes them off again."""
    old = state.pop("web_jobs", None)
    if old is not None and old is not jobs:
        old.retire()
    if jobs is not None:
        state["web_jobs"] = jobs


def default_jobs(state: dict, now, env=os.environ):
    """Off unless AMIKA_WEB_JOBS=on (docs/WEB_ACT_JOBS.md): the scripted jobs on the Bridge's host, for the sites
    the person turned on and named in WEB_SITES.txt."""
    if env.get("AMIKA_WEB_JOBS", "off").strip().lower() != "on":
        return None
    from .. import agent_gate as gate
    from .act import site_names
    from .jobs import Jobs
    return Jobs(host(state), sites=lambda: site_names(gate._home(state)), now=now)


def host(state: dict):
    """The Bridge's tool host, with web-eyes' tools on it, and web-act's."""
    hands = hands_of(state)
    if "web_act" in state and hands.registry.get("web_open") is None:
        from . import act
        current = lambda: state["web_act"]  # noqa: E731 - the tools reach whichever WebAct is installed now
        act.register(hands.registry, hands.ctx, act.Relay(current))
    if "eyes_parts" in state:
        register_tools(hands.registry, state["eyes_parts"], lookup=lambda: state.get("eyes_tools", {}),
                       remember=lambda result: state.get("eyes_remember", lambda _r: None)(result))
    return hands


JOB_TOOL = "web.job"  # what a scripted job's answer is logged as: no site, no page, no value


def last_links(state: dict, session: str) -> list[str]:
    return state.setdefault("eyes_links", {}).get(session, [])


def keep_links(state: dict, session: str, seen: "Seen") -> None:
    if seen.links and seen.tool in LINK_TOOLS:
        links = state.setdefault("eyes_links", {})
        links.pop(session, None)
        links[session] = seen.links[:10]
        while len(links) > 50:
            links.pop(next(iter(links)))


def _shown(state: dict) -> dict:
    return state.setdefault("eyes_shown", {})


@dataclass
class Seen:
    """A /talk turn web-eyes answered: her line, the tool (AGENT.md id), the host's status and what it read."""
    said: str
    tool: str
    status: str
    data: dict = field(default_factory=dict)
    preview: Optional[dict] = None

    @property
    def items(self) -> list:
        return list(self.data.get("items") or [])

    @property
    def links(self) -> list[str]:
        return list(self.data.get("links") or [])


def matches(state: dict, session: str, text: str) -> bool:
    """Whether this turn is web-eyes' to answer: a call is held for this session, or the grammar parses it."""
    if "eyes_parts" not in state:
        return False
    jobs = state.get("web_jobs")
    if jobs is not None:  # a scripted web job's turn, or one that ends what a job was waiting for (answer_turn)
        if jobs.waiting(session) or jobs.takes(Turn(session=session, text=text, origin="voice")):
            return True
    return host(state).holding(session) is not None or grammar.parse(text, last_links(state, session)) is not None


def note_turn(state: dict, text: str, now: datetime) -> None:
    """Every turn of theirs: the phrase backstop flags it here too, so a care episode starts even where the crisis
    screen is off or missing (the screen's own verdicts come through CrisisScreen.on_flag)."""
    from ..reminders import words_flag
    if "eyes_parts" in state and words_flag(text):
        host(state).flag(now)


async def _flagged(state: dict, text: str, args: dict, screening) -> tuple[bool, Any]:
    from ..crisis import held_for_care
    from ..reminders import words_flag
    care = await screening.finish() if screening is not None else None
    if words_flag(text) or (care is not None and care.kind == "crisis" and bool(care.sources)):
        return True, care
    for words in strings(args):  # every string argument, screened as the turn is (a post's text above all)
        if await held_for_care(state, words):
            return True, care
    return False, care


async def answer_turn(state: dict, session: str, text: str, screening, now: datetime,
                      origin: str = "typed") -> Optional[tuple[Optional[Seen], Any]]:
    """The turn's answer from web-eyes, or None for her brain (the screening untouched). (None, care): the turn was
    flagged, nothing ran and nothing is held; her brain and the crisis path answer it with that care. Otherwise
    (Seen, care), the screening finished here.

    With a call held for this session: a plain yes runs it only if /talk showed it (its hold id and digest); a no
    drops it with her line; any other turn drops it (the host's rule), and a new ask in the grammar is then taken."""
    if "eyes_parts" not in state:
        return None
    hands = host(state)
    shown = _shown(state)
    jobs = state.get("web_jobs")
    if jobs is not None:  # the scripted web jobs first: a job's hold is answered by the job, never as web-eyes' own
        # each /talk request is one turn of theirs, with its own id: the host lets a yes through after a page was
        # read only when it comes in a later turn than the read (hands._trusted)
        turn = Turn(session=session, text=text, origin=origin, at=now, id=uuid.uuid4().hex)
        if not jobs.takes(turn):
            await asyncio.to_thread(jobs.leave, turn)
        else:
            flagged, care = await _flagged(state, text, {}, screening)
            if flagged:
                hands.flag(now)  # every hold and every paused job dropped, a care episode started
                shown.clear()
                return None, care
            said = await asyncio.to_thread(jobs.turn, turn)
            shown.pop(session, None)
            if said is None:  # takes() said yes: not reached; the screening is finished, so the turn ends here
                return Seen(NOTHING_WAITING, JOB_TOOL, "none"), care
            # what a job read is a page's words: the reply says so, as a web-eyes read does
            read = {"text": said.text} if said.status in ("done", "could_not") else {}
            return Seen(said.text, JOB_TOOL, said.status, read, preview=said.card), care
    held = hands.holding(session)
    if held is None:
        shown.pop(session, None)
    said = agent_gate.normalise(text)
    yes_or_no = held is not None and (said in agent_gate.YES or said in agent_gate.NO)
    parsed = None if yes_or_no else grammar.parse(text, last_links(state, session))
    if held is not None and not yes_or_no:
        # any other turn ends the hold, as AGENT.md's PendingAsk does (the host drops it without a word)
        await asyncio.to_thread(hands.answer, Turn(session=session, text=text, origin=origin, at=now))
        shown.pop(session, None)
    if not yes_or_no and parsed is None:
        return None
    flagged, care = await _flagged(state, text, parsed[1] if parsed else {}, screening)
    if flagged:
        hands.flag(now)  # every hold on every device dropped, a care episode started
        shown.clear()
        return None, care
    turn = Turn(session=session, text=text, origin=origin, at=now)
    if yes_or_no:
        hold, digest = shown.pop(session, (None, None))
        if hold is None:  # held by another caller, never shown here: a yes on /talk is not for it
            await asyncio.to_thread(hands.answer, Turn(session=session, text="", origin=origin, at=now))
            return Seen(NOTHING_WAITING, "eyes", "none"), care
        out = await asyncio.to_thread(hands.answer, turn, hold, digest)
        if out is None:
            return Seen(NOTHING_WAITING, "eyes", "none"), care
    else:
        name, args = parsed
        if name == "social.post" and args.get("site") != "x":
            return Seen(X_ONLY, name, "invalid"), care
        out = await asyncio.to_thread(hands.call, mcp_name(name), args, turn)
        if out.status == "held":
            shown[session] = (out.data["hold"], out.data["digest"])
            tool = state.get("eyes_tools", {}).get(name)
            preview = tool.preview(args) if tool is not None and tool.preview is not None else None
            return Seen(out.text or "", name, "held", preview=preview), care
    tool_id = next((t.title for t in hands.registry.tools() if t.name == out.tool), out.tool or "eyes")
    if out.status == "care":
        return Seen(CARE_HOLD, tool_id, "care"), care
    if out.status == "refused" and out.text is None:  # the host's own screen flagged it: as a flagged turn
        shown.clear()
        return None, care
    data = out.data if isinstance(out.data, dict) else {}
    seen = Seen(out.text or "", tool_id, out.status, data)
    keep_links(state, session, seen)
    return seen, care


def eyes_json(seen: Seen) -> dict:
    """What rides on the reply: the tool, the outcome, what it read (untrusted) and its links; a page's text is for
    her brain's summary, not the payload; a hold's id stays on the Bridge."""
    items = seen.items
    out = {"tool": seen.tool, "status": seen.status, "said": seen.said, "items": items, "links": seen.links,
           "done": bool(seen.data.get("done")), "untrusted": bool(items or seen.data.get("text"))}
    if seen.preview is not None:
        out["preview"] = seen.preview
    return out


def history_line(seen: Seen) -> str:
    """Her line as the chat history keeps it: history.recent's answer (their browsing) is never kept."""
    return HISTORY_KEPT_AS if seen.tool == "history.recent" and seen.status == "done" else seen.said


def register(app: FastAPI, ctx) -> None:
    storage = ctx.storage

    def purge(conn, now: datetime) -> int:
        return conn.execute("DELETE FROM eyes_notes WHERE at < ?", ((now - KEEP).astimezone(timezone.utc).isoformat(),)).rowcount

    def wipe(conn) -> int:
        ctx.state.pop("eyes_links", None)  # holds and care go with the host's forget (data_lifecycle)
        ctx.state.pop("eyes_shown", None)
        return conn.execute("DELETE FROM eyes_notes").rowcount

    storage.register(StoreSpec("eyes_notes", SCHEMA, purge=purge, wipe=wipe))
    install(ctx.state, default_parts(ctx.now), storage, ctx.now)
    install_act(ctx.state, default_act(ctx.state))
    install_jobs(ctx.state, default_jobs(ctx.state, ctx.now))
    # A flagged live turn on any route (/talk, /live, /brain/screen ...), card on or off, starts the host's care
    # episode through crisis.CrisisScreen.on_flag, which bridge/hands registers: web-eyes adds no hook of its own.

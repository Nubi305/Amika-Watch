"""SOUL.md and AGENT.md over the brain's HTTP port, for the Mac app's Settings and the Bridge (docs/briefs/soul.md).

Behind brain.py's `guard` (this Mac's own programs only), like every other route of hers.

    GET  /soul            {"text", "shipped", "versions", "cap", "locked": [line], "pending": {"before", "after", "line"} | null}
    A refused proposal answers 422 {"ok": false, "error": problem, "message": one plain sentence}.
    POST /soul/propose    {"text"}: a whole new soul as the pending proposal (nothing written)
    POST /soul/save       the pending proposal written (the person's Save tap)
    POST /soul/discard    the pending proposal dropped
    POST /soul/undo       the version before the last save
    POST /soul/reset      her original soul
    POST /soul/unlock     {"line"}: a line the person locked, unlocked (their own tap; talk never unlocks)
    GET  /agent           {"tools": [{"id", "label", "value", "default"}], "text"}: the tools enforced on the Mac
    POST /agent           {"id", "value"}: one tool on, ask first or off
"""
from __future__ import annotations

import time
from typing import Any, Optional

from aiohttp import web

from . import agent_policy
from .soul import PROBLEM_TEXT, Proposal, SoulStore, SoulTalk, cap, locked, new_lines, screen_texts, touches_harm, touches_settings_floor


def _proposal(p: Optional[Proposal]) -> Optional[dict]:
    return None if p is None else {"before": p.before, "after": p.after, "line": p.line}


def register(brain: Any, store: SoulStore, agent: agent_policy.AgentPolicy) -> None:
    brain.soul = store
    brain.soul_talk = SoulTalk(store)
    brain.agent = agent

    def changed() -> None:
        """Her prompt from the soul now in place: the next Talk's stable prompt (Ollama reads it again once)."""
        if brain.persona is not None:
            # her age, birthday and home stay the shipped persona's (brain._canon): no soul changes them
            brain.persona.character = store.character()

    brain.soul_changed = changed

    def state() -> dict:
        text = store.read()
        return {"ok": True, "text": text, "shipped": text == store.shipped, "versions": len(store.versions()),
                "cap": cap(store.shipped), "locked": locked(text), "pending": _proposal(brain.soul_talk.pending)}

    async def get_soul(_request: web.Request) -> web.Response:
        return web.json_response(state())

    async def propose(request: web.Request) -> web.Response:
        try:
            body = await request.json()
        except ValueError:
            body = None
        text = body.get("text") if isinstance(body, dict) else None
        if not isinstance(text, str):
            return web.json_response({"ok": False, "error": "text required"}, status=400)
        refusal = store.refusal(text) or ("same" if store.propose(text) is None else "")
        if refusal:
            message = PROBLEM_TEXT.get(refusal, "That's already her soul.")
            return web.json_response({"ok": False, "error": refusal, "message": message}, status=422)
        # The lead's review 2: no line the crisis screen would flag is ever written. Its new lines are screened
        # (the Bridge's whole screening, brain.soul_screen) before it can be proposed; none of that is kept.
        fresh = new_lines(store.read(), text)
        # the lead's review 3: a new line touching self-harm, suicide, death, an overdose or a weapon is never
        # written, whatever the screen says (soul.touches_harm, the same lexicon on the iPhone; review 6: on folded
        # text, spaced letters and digits read as letters too)
        if any(touches_harm(line) for line in fresh):
            return web.json_response({"ok": False, "error": "safety", "message": PROBLEM_TEXT["safety"]}, status=422)
        # the lead's reviews 5 and 6: the floor's check (ages under 18 by pattern, a year of birth from her mind's clock,
        # minor-coded words, dependency and control, a deed she did not do), whatever the screen says
        year = brain._now().year
        if any(touches_settings_floor(line, year) for line in fresh):
            return web.json_response({"ok": False, "error": "floor", "message": PROBLEM_TEXT["floor"]}, status=422)
        verdict = await brain.soul_screen(screen_texts(fresh)) if fresh else False
        if verdict is not False:
            problem = "safety" if verdict else "unscreened"
            return web.json_response({"ok": False, "error": problem, "message": PROBLEM_TEXT[problem]}, status=422)
        proposal = store.propose(text)
        talk = brain.soul_talk
        talk.pending, talk.pending_at, talk.pending_turn = proposal, time.time(), talk.turns
        return web.json_response(state())

    def action(do):
        async def handler(_request: web.Request) -> web.Response:
            done = do()
            if done:
                changed()
            return web.json_response({**state(), "ok": bool(done)}, status=200 if done else 409)
        return handler

    async def get_agent(_request: web.Request) -> web.Response:
        agent.reload()
        return web.json_response({"ok": True, "text": agent.text(),
                                  "tools": [{"id": t, "label": label, "value": agent.settings[t], "default": d,
                                             "ask": t not in agent_policy.ASK_AS_OFF["mac"]}
                                            for t, d, label in agent_policy.TOOLS
                                            if t in agent_policy.ENFORCED["mac"]]})

    async def set_agent(request: web.Request) -> web.Response:
        try:
            body = await request.json()
        except ValueError:
            body = None
        if not isinstance(body, dict) or not agent.set(str(body.get("id")), str(body.get("value"))):
            return web.json_response({"ok": False, "error": "unknown tool or value"}, status=400)
        return await get_agent(request)

    async def unlock(request: web.Request) -> web.Response:
        try:
            body = await request.json()
        except ValueError:
            body = None
        line = body.get("line") if isinstance(body, dict) else None
        done = isinstance(line, str) and store.unlock(line)
        if done:
            changed()
        return web.json_response({**state(), "ok": bool(done)}, status=200 if done else 409)

    def discard() -> bool:
        had, brain.soul_talk.pending = brain.soul_talk.pending is not None, None
        return had

    router = brain.app.router
    router.add_get("/soul", get_soul)
    router.add_post("/soul/propose", propose)
    router.add_post("/soul/save", action(brain.soul_talk.save_pending))
    router.add_post("/soul/discard", action(discard))
    router.add_post("/soul/undo", action(store.undo))
    router.add_post("/soul/reset", action(store.reset))
    router.add_post("/soul/unlock", unlock)
    router.add_get("/agent", get_agent)
    router.add_post("/agent", set_agent)

"""SOUL.md and AGENT.md over the brain's HTTP port, for the Mac app's Settings and the Bridge (docs/briefs/soul.md).

Behind brain.py's `guard` (this Mac's own programs only), like every other route of hers.

    GET  /soul            {"text", "shipped", "versions", "cap", "pending": {"before", "after", "line"} | null}
    POST /soul/propose    {"text"}: a whole new soul as the pending proposal (nothing written)
    POST /soul/save       the pending proposal written (the person's Save tap)
    POST /soul/discard    the pending proposal dropped
    POST /soul/undo       the version before the last save
    POST /soul/reset      her original soul
    GET  /agent           {"tools": [{"id", "label", "value", "default"}], "text"}
    POST /agent           {"id", "value"}: one tool on, ask first or off
"""
from __future__ import annotations

from typing import Any, Optional

from aiohttp import web

from . import agent_policy, canon_care
from .soul import Proposal, SoulStore, SoulTalk, cap


def _proposal(p: Optional[Proposal]) -> Optional[dict]:
    return None if p is None else {"before": p.before, "after": p.after, "line": p.line}


def register(brain: Any, store: SoulStore, agent: agent_policy.AgentPolicy) -> None:
    brain.soul = store
    brain.soul_talk = SoulTalk(store)
    brain.agent = agent

    def changed() -> None:
        """Her prompt from the soul now in place: the next Talk's stable prompt (Ollama reads it again once)."""
        if brain.persona is not None:
            brain.persona.character = store.character()
            brain._canon = canon_care.canon(brain.persona.character)

    brain.soul_changed = changed

    def state() -> dict:
        text = store.read()
        return {"ok": True, "text": text, "shipped": text == store.shipped, "versions": len(store.versions()),
                "cap": cap(store.shipped), "pending": _proposal(brain.soul_talk.pending)}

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
        proposal = store.propose(text)
        if proposal is None:
            return web.json_response({"ok": False, "error": "nothing to save"}, status=422)
        brain.soul_talk.pending = proposal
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
                                  "tools": [{"id": t, "label": label, "value": agent.settings[t], "default": d}
                                            for t, d, label in agent_policy.TOOLS]})

    async def set_agent(request: web.Request) -> web.Response:
        try:
            body = await request.json()
        except ValueError:
            body = None
        if not isinstance(body, dict) or not agent.set(str(body.get("id")), str(body.get("value"))):
            return web.json_response({"ok": False, "error": "unknown tool or value"}, status=400)
        return await get_agent(request)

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
    router.add_get("/agent", get_agent)
    router.add_post("/agent", set_agent)

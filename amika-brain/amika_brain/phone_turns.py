"""Her memory for the turns the iPhone answers (docs/PHONE_BRAIN.md, decision D-70).

When the iPhone's on-device model answers a live turn, she must still be herself: she needs what her brain would
have put in her context for his message, and her brain must remember the turn afterwards. Two routes, both for the
Bridge only (brain.py's `guard` already refuses a web page and another host), neither calls a model:

- `POST /api/build_f/recall` {message} -> {ok, facts, moments, core, block, asks_ai}: exactly `MemoryStore.recall(
  message, max_turns)`, the call a turn of her own makes (brain.py `_run`). `core` is the part worth keeping on the
  iPhone for when this Mac is away (his name, home, birthday, work). `asks_ai`: her honesty rule (honesty.py `asks`,
  D-65) calls the message a sincere "are you an AI?", as her own turn would: the iPhone then leaves the turn to her.
- `POST /api/build_f/turns` {turns: [{turn_id, user, reply, forgot?}]} -> {ok, filed, skipped}: each turn is filed as her own
  turns are (brain.py `_archive`: the transcript, the facts his words plainly state, the quiet-moment learning) and
  joins the conversation she gives her model. A `turn_id` she already has is skipped (a retried upload). 409 while a
  memory wipe runs: nothing may be written into a memory that is being deleted. `forgot` (a spoken "Forget that."): the
  ids of the turns that went on the iPhone; they go here too, and the words are not read as a Forget again.
- `POST /api/build_f/probe` {} -> {ok, first_word_ms}: how long her model takes to its first token for a fixed short
  prompt (PROBE_TEXT), with no history, no memory and nothing filed. The iPhone asks it at most every 30 minutes, so
  Auto can tell when a slow Mac got fast again without making him wait through a slow turn. 409 while she answers a
  turn or a wipe runs: the probe never takes the Mac from him.

Nothing he or she said is logged: counts only.
"""
from __future__ import annotations

import asyncio
import logging
import threading
import time
from typing import Any

from aiohttp import web

from openamika_protocol.brain import Turn

from . import honesty
from .memory import CORE_KEYS, FORGET_PLAIN, forget_names_only, one_line
from .persona import Segment, tagged

RECALL_PATH = "/api/build_f/recall"
TURNS_PATH = "/api/build_f/turns"
MAX_TURNS = 50  # one upload; the iPhone's outbox holds as many
MAX_TEXT = 4000  # memory.py keeps this much of a turn
PROBE_PATH = "/api/build_f/probe"
PROBE_TEXT = "Say hello in one word."  # fixed: nothing of his reaches the probe
PROBE_TIMEOUT_S = 25.0
PHONE_TONE = "casual_neutral"  # the iPhone's model writes plain sentences: filed in her format with a neutral tag
log = logging.getLogger("amika_brain")


def _body(data: Any) -> dict:
    return data if isinstance(data, dict) else {}


def register(brain) -> None:
    """Adds the two routes to `brain` (an AmikaBrain). One line in brain.py calls this."""
    wiping = {"count": 0}
    forget = brain._forget

    async def forgetting():
        wiping["count"] += 1
        try:
            return await forget()
        finally:
            wiping["count"] -= 1

    brain._forget = forgetting  # the wipe route calls self._forget(): turns are refused while it runs

    async def recall(request: web.Request) -> web.Response:
        try:
            message = str(_body(await request.json()).get("message") or "")[:MAX_TEXT]
        except ValueError:
            return web.json_response({"ok": False, "error": "json required"}, status=400)
        found = await asyncio.to_thread(brain.store.recall, message, brain.max_turns)
        facts = await asyncio.to_thread(brain.store.facts)
        core = [f.text for f in facts if f.kind == "core" or f.key in CORE_KEYS]
        asks_ai = honesty.asks(message, [t.text for t in brain.history])
        return web.json_response({"ok": True, "facts": list(found.facts), "moments": list(found.moments), "core": core,
                                  "block": found.block(), "asks_ai": asks_ai})

    def known(turn_id: str) -> bool:
        if any(t.turn_id == turn_id for t in brain.history):
            return True
        with brain.store.lock:
            return brain.store.db.execute("SELECT 1 FROM turns WHERE turn_id = ? LIMIT 1", (turn_id[:80],)).fetchone() is not None

    def file(turn_id: str, user: str, reply: str, forgot: Any = None) -> None:
        if isinstance(forgot, list):  # "Forget that." on the iPhone: exactly what went there goes here (review 67 A)
            if forget_names_only(user):  # one that named the thing: the same rule finds it here
                brain._forget_apply(brain.store.forget_spoken(user, turn_id=turn_id))
                user = FORGET_PLAIN
            else:
                brain._forget_apply(brain.store.forget_turns([one_line(t, 80) for t in forgot if isinstance(t, str)], turn_id))
        turn = Turn(turn_id, user, reply=reply, protected=True, complete=True, speech_done=True)
        turn.raw, turn.kind = tagged([Segment(reply.replace('"', "'"), PHONE_TONE)]), "talk"  # type: ignore[attr-defined]
        # Before a turn of her own that is still being answered: `protect` marks the LAST turn of her history.
        at = len(brain.history)
        while at > 0 and not brain.history[at - 1].protected:
            at -= 1
        brain.history.insert(at, turn)
        brain._archive(turn)

    async def turns(request: web.Request) -> web.Response:
        try:
            items = _body(await request.json()).get("turns")
        except ValueError:
            items = None
        if not isinstance(items, list) or len(items) > MAX_TURNS:
            return web.json_response({"ok": False, "error": f"turns: a list of at most {MAX_TURNS}"}, status=400)
        if wiping["count"]:
            return web.json_response({"ok": False, "error": "busy", "code": "wiping"}, status=409)
        filed = skipped = 0
        for item in items:
            item = _body(item)
            turn_id = one_line(item.get("turn_id") or "", 80)
            user = str(item.get("user") or "").strip()[:MAX_TEXT]
            reply = one_line(item.get("reply") or "", MAX_TEXT)
            if not turn_id or not user or not reply or known(turn_id):
                skipped += 1
                continue
            file(turn_id, user, reply, item.get("forgot"))
            filed += 1
        log.info("turns from the iPhone: %s filed, %s skipped", filed, skipped)
        return web.json_response({"ok": True, "filed": filed, "skipped": skipped})

    def first_token_ms() -> float:
        stop = threading.Event()
        started = time.monotonic()
        try:
            if hasattr(brain.mind, "stream"):
                for delta in brain.mind.stream([], PROBE_TEXT, "", stop):
                    if time.monotonic() - started > PROBE_TIMEOUT_S:
                        break
                    if str(delta).strip():
                        break
            else:
                brain.mind.reply([], PROBE_TEXT, "", stop)
            return (time.monotonic() - started) * 1000
        finally:
            stop.set()  # the rest of the answer is not wanted

    async def probe(request: web.Request) -> web.Response:
        if wiping["count"] or any(not task.done() for task in brain.tasks.values()):
            return web.json_response({"ok": False, "error": "busy", "code": "busy"}, status=409)
        try:
            ms = await asyncio.wait_for(asyncio.to_thread(first_token_ms), PROBE_TIMEOUT_S + 1)
        except Exception as exc:  # a mind that failed or hung: no number rather than a wrong one
            log.warning("probe failed: %s", type(exc).__name__)
            return web.json_response({"ok": False, "error": "probe failed"}, status=503)
        log.info("probe: first token in %d ms", ms)
        return web.json_response({"ok": True, "first_word_ms": round(ms, 1)})

    brain.app.router.add_post(PROBE_PATH, probe)
    brain.app.router.add_post(RECALL_PATH, recall)
    brain.app.router.add_post(TURNS_PATH, turns)

"""Her brain's Socket.IO protocol (OpenAmika brain/PROTOCOL.md, as tests/fakes/brain.py in the Bridge reads it):

- `message` {text, turn_id, context, channel, voice, image?}: (`image`, amika-brain only: a Look's photo as base64
  JPEG for this one reply; a brain whose model cannot see answers `error` "cannot see", then `end`) a new message drops every turn not yet protected (and stops its
  generation, with no `end`), then `begin` {turn_id, proactive: false}, `surface_done` {turn_id, mode: "say", reply,
  tone, raw}, `end` {turn_id}. An empty text is an `error` ("text 必填"). A model failure: `error`, then `end`.
- `inject` {text, turn_id?, context?} (webui.py ws_inject; the Bridge's scheduled tasks and daily summary): a note
  that makes her speak first. Acks {ok: true, turn_id} ({ok: false} for an empty note), then `begin` {turn_id,
  proactive: true}, `deep_done` {turn_id, speech, segments: [{text, tone}]}, `end`. The note is not a user message:
  it drops no turn. Protected like any other turn, it joins her history.
- `protect`: keeps the latest turn in her history; acks {ok: true}, or {ok: false} and an `error` when there is none.
- `speech_done` {turn_id}: the reply was handed out; with protect and a complete reply the turn is archived.
- `standin_reset` (stand-in only, for the evals): forget every turn; acks {ok: true}.
- `POST /api/build_f/wipe` (OpenAmika's memory wipe, as the Bridge's Delete All calls it: header
  `X-Build-F-Action: wipe-memory`, body {confirmation: "WIPE"}): forgets every turn -> {ok, backup_id}; 403 without
  the header, 400 without the word. The gateway has the same route (gateway.py).
- `GET /standin/seen` (stand-in only, for the day-in-life run): {turns: how many she remembers, messages: [{text,
  context}] every message that reached her since the last wipe}.

History is one conversation (OpenAmika has one companion, and the Bridge's link carries no session id): the protected,
complete turns, the last `max_turns` of them, go to the model with each new message.
"""
from __future__ import annotations

import asyncio
import threading
from dataclasses import dataclass, field
from typing import Optional, Protocol

import socketio
from aiohttp import web


class MindLike(Protocol):
    def reply(self, history: list[tuple[str, str]], text: str, context: str, stop: threading.Event) -> str: ...


@dataclass
class Turn:
    turn_id: str
    text: str
    reply: str = ""
    protected: bool = False
    complete: bool = False
    speech_done: bool = False
    archived: bool = False
    stop: threading.Event = field(default_factory=threading.Event)
    # A Look (amika-brain only): the photo as base64 JPEG, for this one reply. Dropped when the turn ends; never in
    # her history, her memory or a log. OpenAmika's own protocol has no such field.
    image: Optional[str] = field(default=None, repr=False)
    # D-27848 (amika-brain only): the Bridge's phrase backstop flagged their words this turn. Its verdict as a value, set
    # from the message's own `crisis` field and from nowhere else: no words of any text can set it.
    crisis: bool = False


class Brain:
    def __init__(self, mind: MindLike, max_turns: int = 12):
        self.mind, self.max_turns = mind, max_turns
        self.history: list[Turn] = []
        self.events: list[str] = []  # event names in arrival order (for tests and the scorecard)
        self.tasks: dict[str, asyncio.Task] = {}
        self.sio = socketio.AsyncServer(async_mode="aiohttp", logger=False, engineio_logger=False)
        self.app = web.Application()
        self.sio.attach(self.app)
        self.app.router.add_get("/api/evo/health", self._health)
        self.app.router.add_post("/api/build_f/wipe", self.wipe)
        self.app.router.add_get("/standin/seen", self._seen)
        self.seen: list[dict[str, str]] = []
        self.wipes = 0
        self.injects = 0
        sio = self.sio

        @sio.on("message")
        async def message(sid, data):
            data = data if isinstance(data, dict) else {}
            self.events.append("message")
            text, turn_id = str(data.get("text") or "").strip(), str(data.get("turn_id") or "")
            if not text:
                await sio.emit("error", {"message": "text 必填", "turn_id": turn_id}, to=sid)
                return
            self.seen.append({"text": text, "context": str(data.get("context") or "")})
            self._drop_unprotected()
            turn = Turn(turn_id, text)
            image = data.get("image")
            if isinstance(image, str) and image:
                turn.image = image
            turn.crisis = data.get("crisis") is True
            self.history.append(turn)
            self.tasks[turn_id] = asyncio.get_running_loop().create_task(self._run(sid, turn, str(data.get("context") or "")))

        @sio.on("inject")
        async def inject(sid, data=None):
            data = data if isinstance(data, dict) else {}
            self.events.append("inject")
            note = str(data.get("text") or "").strip()
            if not note:
                return {"ok": False}
            self.injects += 1
            turn = Turn(str(data.get("turn_id") or f"inject-{self.injects}"), note)
            context = str(data.get("context") or "")
            self.seen.append({"text": note, "context": context})
            self.history.append(turn)
            self.tasks[turn.turn_id] = asyncio.get_running_loop().create_task(self._run(sid, turn, context, proactive=True))
            return {"ok": True, "turn_id": turn.turn_id}

        @sio.on("protect")
        async def protect(sid, _data=None):
            self.events.append("protect")
            if not self.history:
                await sio.emit("error", {"message": "无 turn 可保护"}, to=sid)
                return {"ok": False}
            self.history[-1].protected = True
            self._archive(self.history[-1])
            return {"ok": True}

        @sio.on("standin_reset")
        async def standin_reset(sid, _data=None):
            self.events.append("standin_reset")
            self.reset()
            return {"ok": True}

        @sio.on("speech_done")
        async def speech_done(sid, data=None):
            self.events.append("speech_done")
            turn_id = (data or {}).get("turn_id") if isinstance(data, dict) else None
            for turn in self.history:
                if turn.turn_id == turn_id:
                    turn.speech_done = True
                    self._archive(turn)
            return {"ok": True}

    def reset(self) -> None:
        """Forget the conversation (evals start each conversation fresh). Stand-in only: OpenAmika has no such event."""
        for turn in self.history:
            turn.stop.set()
        for task in self.tasks.values():
            task.cancel()
        self.history.clear()
        self.tasks.clear()

    async def wipe(self, request: web.Request) -> web.Response:
        if request.headers.get("X-Build-F-Action") != "wipe-memory":
            return web.json_response({"ok": False, "error": "forbidden"}, status=403)
        try:
            body = await request.json()
        except ValueError:
            body = None
        if not isinstance(body, dict) or body.get("confirmation") != "WIPE":
            return web.json_response({"ok": False, "error": "confirmation required"}, status=400)
        self.reset()
        self.seen.clear()
        self.wipes += 1
        return web.json_response({"ok": True, "backup_id": f"standin-backup-{self.wipes}", "memory": {"turns": 0}, "usage": {}})

    async def _seen(self, _request: web.Request) -> web.Response:
        return web.json_response({"turns": len(self.kept()), "messages": self.seen})

    async def _health(self, _request: web.Request) -> web.Response:
        return web.json_response({"app": "openamika-standin", "component": "brain", "status": "ok"})

    def kept(self) -> list[tuple[str, str]]:
        """The turns she remembers: protected and complete, the last `max_turns`."""
        return [(t.text, t.reply) for t in self.history if t.protected and t.complete and t.reply][-self.max_turns:]

    def _drop_unprotected(self) -> None:
        for turn in [t for t in self.history if not t.protected]:
            turn.stop.set()
            task = self.tasks.pop(turn.turn_id, None)
            if task is not None and not task.done():
                task.cancel()
            self.history.remove(turn)
        del self.history[:-4 * self.max_turns]  # old protected turns: only the newest matter to the model

    def _archive(self, turn: Turn) -> None:
        if turn.protected and turn.complete and turn.speech_done:
            turn.archived = True

    async def _run(self, sid: str, turn: Turn, context: str, proactive: bool = False) -> None:
        async def emit(event: str, payload: Optional[dict] = None) -> None:
            await self.sio.emit(event, {**(payload or {}), "turn_id": turn.turn_id}, to=sid)

        try:
            await emit("begin", {"proactive": proactive})
            history = [(t.text, t.reply) for t in self.history if t is not turn and t.protected and t.complete and t.reply]
            reply = await asyncio.to_thread(self.mind.reply, history[-self.max_turns:], turn.text, context, turn.stop)
            if turn.stop.is_set():
                return  # dropped by a newer message: no `end` (PROTOCOL 1.3)
            turn.reply = reply
            if proactive:
                await emit("deep_done", {"speech": reply, "segments": [{"text": reply, "tone": tone_of(reply)}]})
            else:
                await emit("surface_done", {"mode": "say", "reply": reply, "tone": tone_of(reply), "raw": f"mode: say\nreply: {reply}"})
            turn.complete = True
            self._archive(turn)
            await emit("end")
        except asyncio.CancelledError:
            turn.stop.set()
            raise
        except Exception as exc:  # the model failed: what her brain does when a provider fails
            if turn in self.history:
                self.history.remove(turn)
            await emit("error", {"message": f"model failed: {type(exc).__name__}"})
            await emit("end")
        finally:
            self.tasks.pop(turn.turn_id, None)


def tone_of(reply: str) -> str:
    """One of her emotion keys, from the reply's punctuation (the stand-in has no emotion model)."""
    if "?" in reply:
        return "casual_curious"
    if "!" in reply:
        return "casual_happy"
    return "casual_smile"

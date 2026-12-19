"""A fake of OpenAmika's brain Socket.IO server (brain/PROTOCOL.md; webui.py ws_message / ws_protect;
f_bridge.py speech_done + archive_turn).

What she does depends on the words sent, so a test reads like a conversation:
- "remember <fact>"  -> say mode; the fact goes into her long-term memory only once the turn is protected,
                        complete AND speech_done arrived for it (as f_bridge.archive_turn requires).
- "what ..."         -> say mode; answers with the remembered fact, or says she doesn't know.
- "... think it over" -> think mode: no quick line, the reply comes in deep_done.
- "... say and think" -> say+think: a quick line, then two deep segments with emotions (and a thought).
- "... in pieces"    -> say+think with several deep_done (the protocol allows it; docs/OPENAMIKA_API.md): a quick
                        line, then each later segment as its own deep_done (`piece_s` apart), then end.
- "... raw only"     -> think mode whose deep_done has no `segments`, only `raw` ([tag]"..." text).
- "... silent"       -> think mode with nothing said.
- "... speech only"  -> think mode whose deep_done has only `speech` (no segments, no tags in `raw`).
- "... break"        -> begin, error, end (the turn is dropped, like a model-provider failure).
- "... stall"        -> begin, then nothing (a slow model).
- anything else      -> say mode, echoing the words.
- a message with `image` (a Look, docs/LOOK.md): when `sees` is False, `error` "cannot see" then `end`; else two
  sentences about the photo (its size in bytes), after `look_delay_s`. Every image is kept in `images`.
GET /api/evo/health answers `sees` when it is set (amika-brain's own health).
"""
from __future__ import annotations

import asyncio
import base64
from dataclasses import dataclass, field

import socketio
from aiohttp import web

THOUGHT = "他好像很好奇"  # her inner thought: must never reach the Watch


@dataclass
class BrainTurn:
    turn_id: str
    text: str
    fact: str = ""
    protected: bool = False
    complete: bool = False
    speech_done: bool = False
    archived: bool = False
    image: int = 0  # a Look: the photo's size in bytes (the photo itself is not kept on the turn)


@dataclass
class FakeBrain:
    events: list = field(default_factory=list)  # (event, data) in the order the brain received them
    counts: list = field(default_factory=list)  # the person_turn payloads (SOUL.md), in order
    history: list = field(default_factory=list)  # BrainTurn, like CONVERSATION_HISTORY
    memory: list = field(default_factory=list)  # archived facts (her long-term memory)
    connects: int = 0
    step_s: float = 0.01
    # How long a scheduled note (inject) takes before she speaks it; None: step_s. A test that cuts a note short sets
    # it long, so the note cannot finish before his Talk reaches her on a loaded machine (F-build-32).
    inject_delay_s: float | None = None
    refuse_protect: bool = False  # answer protect with {"ok": False}, as when there is no turn to protect
    sees: bool | None = None  # amika-brain's health `sees`: None leaves it out (OpenAmika's brain does not say)
    blind: bool = False  # answers a photo with "cannot see" whatever its health says
    look_delay_s: float = 0.0  # how long she looks before her first sentence
    images: list = field(default_factory=list)  # every Look photo that reached her (base64)
    piece_s: float = 0.0  # "in pieces": time between her later segments being written

    def __post_init__(self) -> None:
        self.sio = socketio.AsyncServer(async_mode="aiohttp", logger=False, engineio_logger=False)
        self.app = web.Application()
        self.sio.attach(self.app)
        self.app.router.add_get("/api/evo/health", self._health)
        self.sids: set[str] = set()
        self.tasks: dict[str, asyncio.Task] = {}
        sio = self.sio

        @sio.on("connect")
        async def connect(sid, _environ, _auth=None):
            self.sids.add(sid)
            self.connects += 1

        @sio.on("disconnect")
        async def disconnect(sid, *_):
            self.sids.discard(sid)

        @sio.on("message")
        async def message(sid, data):
            data = data or {}
            self.events.append(("message", dict(data)))
            text = str(data.get("text") or "").strip()
            turn_id = str(data.get("turn_id") or "")
            if not text:
                await sio.emit("error", {"message": "text 必填", "turn_id": turn_id}, to=sid)
                return
            self._prune_unprotected()
            turn = BrainTurn(turn_id, text)
            if data.get("image"):
                self.images.append(data["image"])
                turn.image = len(base64.b64decode(data["image"]))
            if text.lower().startswith("remember "):
                turn.fact = text[len("remember "):].strip().rstrip(".")
            self.history.append(turn)
            self.tasks[turn_id] = asyncio.get_running_loop().create_task(self._run(sid, turn))

        @sio.on("interrupt")
        async def interrupt(sid, data=None):
            # amika-brain's barge-in event (amika_brain/barge.py): recorded only; OpenAmika has no such event
            self.events.append(("interrupt", dict(data or {})))
            return {"ok": True}

        @sio.on("person_turn")
        async def person_turn(sid, data=None):
            # amika-brain's count of their turns (SOUL.md): kept apart from `events`, which tests compare whole
            self.counts.append(dict(data or {}))
            return {"ok": True}

        @sio.on("protect")
        async def protect(sid, _data=None):
            self.events.append(("protect", {}))
            if not self.history or self.refuse_protect:
                await sio.emit("error", {"message": "无 turn 可保护"}, to=sid)
                return {"ok": False}
            self.history[-1].protected = True
            self._archive(self.history[-1])
            return {"ok": True}

        @sio.on("speech_done")
        async def speech_done(sid, data=None):
            data = data or {}
            self.events.append(("speech_done", dict(data)))
            for turn in self.history:
                if turn.turn_id == data.get("turn_id"):
                    turn.speech_done = True
                    self._archive(turn)
            return {"ok": True}

        @sio.on("inject")
        async def inject(sid, data=None):
            """v1.5 scheduled tasks: like webui.py ws_inject, a note that makes her speak first (deep layer only, a
            `begin` marked proactive), answered with {ok, turn_id}. Empty note: {ok: False}."""
            data = data or {}
            self.events.append(("inject", dict(data)))
            note = str(data.get("text") or "").strip()
            if not note:
                return {"ok": False}
            turn_id = str(data.get("turn_id") or "inject-1")
            self.history.append(BrainTurn(turn_id, note))

            async def run() -> None:
                await asyncio.sleep(self.step_s if self.inject_delay_s is None else self.inject_delay_s)
                await sio.emit("begin", {"turn_id": turn_id, "proactive": True}, to=sid)
                said = f"About your note: {note}"
                await sio.emit("deep_done", {"turn_id": turn_id, "speech": said, "segments": [{"text": said, "tone": "casual_smile"}]}, to=sid)
                await sio.emit("end", {"turn_id": turn_id}, to=sid)

            self.tasks[turn_id] = asyncio.get_running_loop().create_task(run())
            return {"ok": True, "turn_id": turn_id}

    # --------------------------------------------------------------------------------------- her side
    def _prune_unprotected(self) -> None:
        """A new message drops every unprotected turn and cancels its generation, with no `end` (PROTOCOL 1.3)."""
        for turn in [t for t in self.history if not t.protected]:
            task = self.tasks.pop(turn.turn_id, None)
            if task is not None and not task.done():
                task.cancel()
            self.history.remove(turn)

    def _archive(self, turn: BrainTurn) -> None:
        if turn.protected and turn.complete and turn.speech_done and not turn.archived:
            turn.archived = True
            if turn.fact:
                self.memory.append(turn.fact)

    async def _run(self, sid: str, turn: BrainTurn) -> None:
        async def emit(event: str, payload: dict | None = None) -> None:
            await asyncio.sleep(self.step_s)
            await self.sio.emit(event, {**(payload or {}), "turn_id": turn.turn_id}, to=sid)

        text = turn.text.lower()
        await emit("begin", {"proactive": False})
        if turn.image:
            if self.blind or self.sees is False:
                await emit("error", {"message": "cannot see"})
                self.history.remove(turn)
                await emit("end")
                return
            await asyncio.sleep(self.look_delay_s)
            await emit("surface_done", {"mode": "say+think", "reply": "Ooh, let me see.", "tone": "casual_surprise"})
            await emit("deep_done", {"speech": f"A photo of {turn.image} bytes.", "thought": THOUGHT,
                                     "segments": [{"text": f"A photo of {turn.image} bytes.", "tone": "casual_happy"}]})
            turn.complete = True
            self._archive(turn)
            await emit("end")
            return
        if text.endswith("break"):
            await emit("error", {"message": "OpenRouter (HTTP 402): Insufficient credits"})
            self.history.remove(turn)
            await emit("end")
            return
        if text.endswith("stall"):
            await asyncio.sleep(3600)
            return
        if text.endswith("say and think"):
            await emit("surface_chunk", {"text": "Oh, "})
            await emit("surface_done", {"mode": "say+think", "reply": "Oh, good question.", "tone": "casual_surprise",
                                        "raw": "mode: say+think\nreply: Oh, good question."})
            raw = ('[casual_happy]"Let me tell you about the sea." [intimate_caring]"It is very deep."\n'
                   f"我心想：{THOUGHT}")
            await emit("deep_chunk", {"text": raw[:20]})
            await emit("deep_done", {"speech": "Let me tell you about the sea. It is very deep.", "thought": THOUGHT,
                                     "segments": [{"text": "Let me tell you about the sea.", "tone": "casual_happy"},
                                                  {"text": "It is very deep. 【Laugh】", "tone": "intimate_caring"}],
                                     "raw": raw})
        elif text.endswith("in pieces"):
            await emit("surface_done", {"mode": "say+think", "reply": "Oh, good question.", "tone": "casual_surprise",
                                        "raw": "mode: say+think\nreply: Oh, good question."})
            for said, tone in (("Let me tell you about the sea.", "casual_happy"), ("It is very deep.", "intimate_caring"),
                               ("And very old.", "casual_neutral")):
                await asyncio.sleep(self.piece_s)
                await emit("deep_done", {"speech": said, "segments": [{"text": said, "tone": tone}],
                                         "raw": f'[{tone}]"{said}"'})
        elif text.endswith("raw only"):
            await emit("surface_done", {"mode": "think", "reply": "", "tone": "casual_neutral", "raw": "mode: think"})
            await emit("deep_done", {"speech": "", "thought": THOUGHT,
                                     "raw": f'[sad]"I miss the rain." [whisper_happy] It will come back.\n我心想：{THOUGHT}'})
        elif text.endswith("think it over"):
            # "...with a filler": a think-mode filler line, spoken like a say reply (OpenAmika CONTRACT §4.6)
            filler = "Hmm, let me see." if "filler" in text else ""
            await emit("surface_done", {"mode": "think", "reply": filler, "tone": "casual_neutral", "raw": "mode: think"})
            await emit("deep_done", {"speech": "I thought about it. Yes.", "thought": THOUGHT,
                                     "segments": [{"text": "I thought about it. Yes.", "tone": "serious_neutral"}],
                                     "raw": f'[serious_neutral]"I thought about it. Yes."\n我心想：{THOUGHT}'})
        elif text.endswith("speech only"):
            await emit("surface_done", {"mode": "think", "reply": "", "tone": "casual_neutral", "raw": ""})
            await emit("deep_done", {"speech": "Just plain words.", "thought": "", "raw": "Just plain words."})
        elif text.endswith("silent"):
            await emit("surface_done", {"mode": "think", "reply": "", "tone": "casual_neutral", "raw": ""})
            await emit("deep_done", {"speech": "", "thought": THOUGHT, "segments": [], "raw": f"我心想：{THOUGHT}"})
        elif turn.fact:
            await emit("surface_done", {"mode": "say", "reply": "Okay, I'll remember that.", "tone": "casual_happy"})
        elif text.startswith("what"):
            known = self.memory[-1] if self.memory else ""
            reply = f"You told me: {known}." if known else "Hmm, I don't know that yet."
            await emit("surface_done", {"mode": "say", "reply": reply, "tone": "casual_smile" if known else "casual_worried"})
        else:
            await emit("surface_done", {"mode": "say", "reply": f"Hi! You said: {turn.text}", "tone": "casual_smile"})
        turn.complete = True
        self._archive(turn)
        await emit("end")

    async def _health(self, _request: web.Request) -> web.Response:
        body = {"app": "amika-brain", "status": "ok", "mind_state": "ready"}
        if self.sees is not None:
            body["sees"] = self.sees
        return web.json_response(body)

    async def speak_first(self, text: str) -> None:
        """Her idle reflection makes her speak first: a turn nobody asked for, sent to the last client."""
        for sid in list(self.sids):
            await self.sio.emit("begin", {"turn_id": "open-1", "proactive": True}, to=sid)
            await self.sio.emit("deep_done", {"turn_id": "open-1", "speech": text, "segments": [{"text": text, "tone": "casual_smile"}]}, to=sid)
            await self.sio.emit("end", {"turn_id": "open-1"}, to=sid)

    async def drop_everyone(self) -> None:
        for sid in list(self.sids):
            await self.sio.disconnect(sid)

    def names(self) -> list[str]:
        return [event for event, _ in self.events]

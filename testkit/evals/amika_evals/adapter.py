"""Talks to her brain the way the Bridge does (bridge/openamika_live.py, brain/PROTOCOL.md): `message`, then her
`surface_done` (and `deep_done`) words until `end`, then `protect` and `speech_done`, so she keeps the turn.
Works with the stand-in and with the real OpenAmika; `reset()` only does something on the stand-in."""
from __future__ import annotations

import asyncio
import re
import uuid
from typing import Optional

import socketio

_TAG = re.compile(r"【[^】]*】")


def words_of(event: str, data: dict) -> str:
    """Her spoken words in a brain event: the quick line of `surface_done`, the segments (or speech) of `deep_done`."""
    if event == "surface_done":
        return _TAG.sub("", str(data.get("reply") or "")).strip()
    if event == "deep_done":
        segments = data.get("segments") or []
        if segments:
            return " ".join(_TAG.sub("", str(s.get("text") or "")).strip() for s in segments if isinstance(s, dict))
        return _TAG.sub("", str(data.get("speech") or "")).strip()
    return ""


class BrainDown(RuntimeError):
    pass


class BrainChat:
    def __init__(self, url: str, context: str = "", timeout_s: float = 120.0):
        self.url, self.context, self.timeout_s = url, context, timeout_s
        self.sio = socketio.AsyncClient(reconnection=False)
        self._turn: Optional[dict] = None
        for event in ("surface_done", "deep_done", "end", "error"):
            self.sio.on(event, lambda data=None, _e=event: self._on(_e, data if isinstance(data, dict) else {}))

    def _on(self, event: str, data: dict) -> None:
        turn = self._turn
        if turn is None or data.get("turn_id") != turn["id"]:
            return
        if event == "error":
            turn["error"] = str(data.get("message") or "error")
        words = words_of(event, data)
        if words:
            turn["words"].append(words)
        if event in ("end", "error"):
            turn["done"].set()

    async def __aenter__(self) -> "BrainChat":
        await self.sio.connect(self.url, transports=["websocket"], wait_timeout=10)
        return self

    async def __aexit__(self, *_exc) -> None:
        await self.sio.disconnect()

    async def reset(self) -> bool:
        """Start a fresh conversation (stand-in only). False when the brain does not know the event."""
        try:
            ack = await self.sio.call("standin_reset", {}, timeout=5)
        except Exception:
            return False
        return isinstance(ack, dict) and ack.get("ok") is True

    async def say(self, text: str) -> str:
        turn = {"id": f"eval-{uuid.uuid4().hex[:12]}", "words": [], "done": asyncio.Event(), "error": ""}
        self._turn = turn
        await self.sio.emit("message", {"text": text, "turn_id": turn["id"], "context": self.context, "channel": "",
                                        "voice": True})
        try:
            await asyncio.wait_for(turn["done"].wait(), self.timeout_s)
        except asyncio.TimeoutError as exc:
            raise BrainDown("no answer in time") from exc
        finally:
            self._turn = None
        if turn["error"]:
            raise BrainDown(turn["error"])
        await self.sio.call("protect", {}, timeout=10)
        await self.sio.emit("speech_done", {"turn_id": turn["id"]})
        return " ".join(turn["words"]).strip()

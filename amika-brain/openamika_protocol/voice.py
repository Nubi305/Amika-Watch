"""Her voice server (OpenAmika docs/TTS.md, vendor/tts-engine/main.py): Socket.IO `tts_request_gateway`
{task_id, turn_id, text: "【tag】.sentence", character_id, audio_format, [language]} -> `task_queued`, then
`audio_ready` {task_id, turn_id, audio: <WAV bytes>, audio_format: "wav", audio_duration, sample_rate, is_final,
chunk_index: 0, chunk_count: 1} or `error` {task_id, turn_id, error}. Requests are spoken one at a time, in the
order they arrived, as her server queues them. `GET /ping` -> "ok".
"""
from __future__ import annotations

import asyncio
from typing import Protocol

import numpy as np
import socketio
from aiohttp import web

from .models import VOICE_RATE, wav_bytes


class VoiceLike(Protocol):
    def speak(self, text: str, voice: str = ...) -> np.ndarray: ...


def sentence_of(text: str) -> str:
    """"【neutral1】.Hello there." -> "Hello there."."""
    return text.split("】", 1)[-1].lstrip(".").strip()


def tag_of(text: str) -> str:
    """"【neutral1】.Hello there." -> "neutral1"; no tag -> ""."""
    return text[1:].split("】", 1)[0].strip() if text.startswith("【") and "】" in text else ""


class VoiceServer:
    def __init__(self, voice: VoiceLike, default_voice: str):
        self.voice, self.default_voice = voice, default_voice
        self.requests = 0
        self.sio = socketio.AsyncServer(async_mode="aiohttp", logger=False, engineio_logger=False,
                                        max_http_buffer_size=16 * 1024 * 1024)
        self.app = web.Application()
        self.sio.attach(self.app)
        self.app.router.add_get("/ping", self.ping)
        self.queue: "asyncio.Queue[tuple[str, dict]]" = asyncio.Queue()
        self.app.on_startup.append(self._start)
        self.app.on_cleanup.append(self._stop)

        @self.sio.on("tts_request_gateway")
        async def request(sid, data):
            data = data if isinstance(data, dict) else {}
            self.requests += 1
            ids = {"task_id": data.get("task_id"), "turn_id": data.get("turn_id")}
            await self.sio.emit("task_queued", {**ids, "sentence_count": 1, "queue_position": self.queue.qsize()}, to=sid)
            await self.queue.put((sid, data))

    async def ping(self, _request: web.Request) -> web.Response:
        return web.Response(text="ok")

    async def _start(self, _app: web.Application) -> None:
        self.worker = asyncio.get_running_loop().create_task(self._work())

    async def _stop(self, _app: web.Application) -> None:
        self.worker.cancel()

    async def _work(self) -> None:
        while True:
            sid, data = await self.queue.get()
            ids = {"task_id": data.get("task_id"), "turn_id": data.get("turn_id")}
            sentence = sentence_of(str(data.get("text") or ""))
            # a voice with tones (amika-brain's Kokoro and Genie: `takes_tag`) is given the tag; others are not
            tone = {"tag": tag_of(str(data.get("text") or ""))} if getattr(self.voice, "takes_tag", False) else {}
            voice = str(data.get("character_id") or self.default_voice)
            try:
                if not sentence:
                    raise ValueError("nothing to say")
                audio = await asyncio.to_thread(self.voice.speak, sentence, voice, **tone)
                rate = int(getattr(self.voice, "rate", VOICE_RATE))  # a voice with another rate says so (Genie: 32 kHz)
                wav = wav_bytes(audio, rate)
            except Exception as exc:
                await self.sio.emit("error", {**ids, "error": f"{type(exc).__name__}: could not voice this sentence"}, to=sid)
                continue
            await self.sio.emit("audio_ready", {**ids, "audio": wav, "audio_format": "wav",
                                                "audio_duration": round(len(audio) / rate, 3),
                                                "sample_rate": rate, "is_final": True, "text": data.get("text"),
                                                "character_id": voice, "chunk_index": 0, "chunk_count": 1}, to=sid)

"""A fake of her voice server (docs/TTS.md; vendor/tts-engine/main.py): Socket.IO `tts_request_gateway` ->
`task_queued`, then one `audio_ready` {task_id, turn_id, audio: <WAV bytes>, audio_format, audio_duration,
sample_rate, is_final} or `error` {task_id, turn_id, error}.

Unlike the real server (32 kHz mono), it answers 44.1 kHz STEREO WAV (spec 18.8's worst case), a 440 Hz tone whose
length follows the sentence, optionally after a stretch of silence. Before each answer it sends an `audio_ready`
for somebody else's task_id, as OpenAmika's balancer broadcasts every event.
"""
from __future__ import annotations

import asyncio
import io
import wave
from dataclasses import dataclass, field

import numpy as np
import socketio
from aiohttp import web

RATE = 44_100


def tone_wav(seconds: float, rate: int = RATE, channels: int = 2, freq: float = 440.0, lead_silence_s: float = 0.0,
             amplitude: float = 0.5) -> bytes:
    t = np.arange(int(rate * seconds)) / rate
    tone = amplitude * np.sin(2 * np.pi * freq * t)
    signal = np.concatenate([np.zeros(int(rate * lead_silence_s)), tone])
    pcm = (np.repeat(signal[:, None], channels, axis=1) * 32767).astype("<i2")
    out = io.BytesIO()
    with wave.open(out, "wb") as wav:
        wav.setnchannels(channels)
        wav.setsampwidth(2)
        wav.setframerate(rate)
        wav.writeframes(pcm.tobytes())
    return out.getvalue()


def seconds_for(sentence: str) -> float:
    return 0.2 + 0.02 * len(sentence)


@dataclass
class FakeVoice:
    lead_silence_s: float = 0.0
    fail: bool = False  # answer every request with an `error` event
    fail_when: str = ""  # answer with an `error` at once when the sentence contains this (even when muted)
    mute: bool = False  # never answer (a hung voice server)
    delay_s: float = 0.0
    drop_on_request: bool = False  # hang up on the client when a request arrives (the server crashed mid-line)
    requests: list = field(default_factory=list)
    serial_s: float = 0.0  # > 0: one sentence at a time, each taking this long (as a real voice model does)

    def __post_init__(self) -> None:
        self.sio = socketio.AsyncServer(async_mode="aiohttp", logger=False, engineio_logger=False,
                                        max_http_buffer_size=16 * 1024 * 1024)
        self.app = web.Application()
        self.sio.attach(self.app)
        self.sids: set[str] = set()
        sio = self.sio

        @sio.on("connect")
        async def connect(sid, _environ, _auth=None):
            self.sids.add(sid)

        @sio.on("disconnect")
        async def disconnect(sid, *_):
            self.sids.discard(sid)

        @sio.on("tts_request_gateway")
        async def request(sid, data):
            self.requests.append(dict(data or {}))
            if self.drop_on_request:
                await sio.disconnect(sid)
                return
            asyncio.get_running_loop().create_task(self._answer(sid, dict(data or {})))

    async def _answer(self, sid: str, data: dict) -> None:
        ids = {"task_id": data.get("task_id"), "turn_id": data.get("turn_id")}
        await self.sio.emit("task_queued", {**ids, "sentence_count": 1, "queue_position": 0}, to=sid)
        sentence = str(data.get("text") or "").split("】", 1)[-1].lstrip(".")
        if self.fail_when and self.fail_when in sentence:
            await self.sio.emit("error", {**ids, "error": "RuntimeError: could not voice this sentence"}, to=sid)
            return
        if self.mute:
            return
        await asyncio.sleep(self.delay_s)
        if self.serial_s > 0:
            if getattr(self, "_serial", None) is None:
                self._serial = asyncio.Lock()
            async with self._serial:
                await asyncio.sleep(self.serial_s)
        if self.fail:
            await self.sio.emit("error", {**ids, "error": "RuntimeError: voice engine unavailable: loading"}, to=sid)
            return
        seconds = seconds_for(sentence)
        await self.sio.emit("audio_ready", {"task_id": "someone-else", "turn_id": "x-0", "audio": tone_wav(0.1),
                                            "audio_format": "wav", "is_final": True}, to=sid)
        await self.sio.emit("audio_ready", {**ids, "audio": tone_wav(seconds, lead_silence_s=self.lead_silence_s),
                                            "audio_format": "wav", "audio_duration": seconds + self.lead_silence_s,
                                            "sample_rate": RATE, "is_final": True, "text": data.get("text"),
                                            "character_id": data.get("character_id"), "chunk_index": 0, "chunk_count": 1},
                            to=sid)

    async def drop_everyone(self) -> None:
        for sid in list(self.sids):
            await self.sio.disconnect(sid)

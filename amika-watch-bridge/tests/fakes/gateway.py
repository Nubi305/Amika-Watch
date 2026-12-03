"""A fake of OpenAmika's speech gateway (speech/api.py): GET /health, POST /api/v1/asr, GET /api/voice_map.

The ASR answer has the shape the real route returns: {"result": [{key, text, raw_text, clean_text}], "meta": {...}},
`text` after funasr's rich_transcription_postprocess (emoji for mood), `clean_text` with the <|tags|> removed.
"""
from __future__ import annotations

import asyncio
import io
import wave
from dataclasses import dataclass, field

from aiohttp import web


@dataclass
class FakeGateway:
    transcript: str = "What is my dog's name?"
    asr_status: int = 200
    asr_delay_s: float = 0.0  # how long speech to text takes (how long SenseVoice really takes: not measured)
    healthy: bool = True
    adapter_enabled: bool = True
    voice_map_status: int = 200
    engine: str = ""  # amika-brain's voice map names its engine ("kokoro", "genie"); OpenAmika's names none
    voice_map: dict = field(default_factory=lambda: {"casual_smile": "happy1", "casual_happy": "happy2",
                                                      "casual_surprise": "surprise1", "intimate_caring": "caring3",
                                                      "serious_neutral": "firm1", "casual_neutral": "neutral1"})
    uploads: list = field(default_factory=list)  # what each ASR call received: WAV params + form fields

    def __post_init__(self) -> None:
        self.app = web.Application()
        self.app.router.add_get("/health", self.health)
        self.app.router.add_post("/api/v1/asr", self.asr)
        self.app.router.add_get("/api/voice_map", self.voice)

    async def health(self, _request: web.Request) -> web.Response:
        if not self.healthy:
            return web.json_response({"detail": "starting"}, status=503)
        return web.json_response({"status": "ok", "app": "OpenAmika", "model": "iic/SenseVoiceSmall", "device": "cuda:0",
                                  "cuda_available": True, "gpu_name": "fake"})

    async def asr(self, request: web.Request) -> web.Response:
        form = await request.post()
        await asyncio.sleep(self.asr_delay_s)
        upload = form["files"]
        data = upload.file.read()
        with wave.open(io.BytesIO(data)) as wav:  # raises if the Bridge did not send a real WAV file
            frames = wav.readframes(wav.getnframes())
            self.uploads.append({"rate": wav.getframerate(), "channels": wav.getnchannels(), "width": wav.getsampwidth(),
                                 "frames": wav.getnframes(), "pcm": frames, "lang": form.get("lang"),
                                 "keys": form.get("keys"), "use_itn": form.get("use_itn"), "filename": upload.filename,
                                 "content_type": upload.content_type})
        if self.asr_status != 200:
            return web.json_response({"detail": "Speech recognition failed: CUDA out of memory"}, status=self.asr_status)
        if not self.transcript:
            return web.json_response({"result": [], "meta": {"inference_time": 0.01, "total_time": 0.02}})
        item = {"key": form.get("keys") or "watch", "raw_text": f"<|en|><|NEUTRAL|><|Speech|><|withitn|>{self.transcript}",
                "clean_text": self.transcript, "text": f"{self.transcript}\U0001F60A"}
        return web.json_response({"result": [item], "meta": {"inference_time": 0.05, "total_time": 0.06,
                                                              "audio_duration": round(self.uploads[-1]["frames"] / self.uploads[-1]["rate"], 2)}})

    async def voice(self, _request: web.Request) -> web.Response:
        if self.voice_map_status != 200:
            return web.json_response({"detail": "Internal Server Error"}, status=self.voice_map_status)
        answer = {"ok": True, "enabled": self.adapter_enabled, "voice": "MekaHime_Amika", "map": self.voice_map,
                  "defaults": {}, "v1_ids": [], "native_character": "MekaHime_Amika"}
        if self.engine:
            answer["engine"] = self.engine
        return web.json_response(answer)

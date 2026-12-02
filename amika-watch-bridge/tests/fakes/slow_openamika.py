"""A fake OpenAmika with realistic, configurable delays, for the latency lab (docs/PERF.md).

Every delay here is an ASSUMPTION, not a measurement of OpenAmika: nothing in this repo has timed the real
SenseVoice STT, the brain or GPT-SoVITS yet (docs/OPENAMIKA_API.md says "not measured"). The numbers are
plain inputs, printed next to every simulated result, so a later real measurement can replace them.

The model of one spoken turn:
  STT    = stt_base_ms + stt_ms_per_audio_s * seconds_of_speech
  brain  = brain_first_sentence_ms, then brain_next_sentence_ms per further sentence (her reply streams by sentence)
  TTS    = tts_base_ms + tts_rtf * seconds of voice, per sentence (GPT-SoVITS-like, real-time factor)
`talk()` is the v1 /talk and /audio path: the whole reply text, then the whole voice, then one answer.
`talk_sentences()` yields one sentence at a time with TTS overlapped with the brain, the shape a streaming
route (/talk/stream, docs/V15_DESIGN.md section 1) can use.
"""
from __future__ import annotations

import asyncio
import base64
import math
import struct
import time
from dataclasses import asdict, dataclass
from typing import AsyncIterator

from bridge.schemas import TalkResponse

SAMPLE_RATE = 24_000


@dataclass(frozen=True)
class Delays:
    stt_base_ms: float = 150.0
    stt_ms_per_audio_s: float = 40.0
    brain_first_sentence_ms: float = 700.0
    brain_next_sentence_ms: float = 450.0
    tts_base_ms: float = 120.0
    tts_rtf: float = 0.15
    reply_sentences: int = 3
    sentence_voice_s: float = 2.0

    def describe(self) -> str:
        return (f"STT {self.stt_base_ms:.0f} ms + {self.stt_ms_per_audio_s:.0f} ms/s of speech; "
                f"brain first sentence {self.brain_first_sentence_ms:.0f} ms, +{self.brain_next_sentence_ms:.0f} ms/sentence; "
                f"TTS {self.tts_base_ms:.0f} ms + RTF {self.tts_rtf} per sentence; "
                f"reply {self.reply_sentences} sentences x {self.sentence_voice_s} s of voice")

    def stt_s(self, audio_s: float) -> float:
        return (self.stt_base_ms + self.stt_ms_per_audio_s * audio_s) / 1000

    def brain_s(self, sentence: int) -> float:
        return (self.brain_first_sentence_ms if sentence == 0 else self.brain_next_sentence_ms) / 1000

    def tts_s(self) -> float:
        return (self.tts_base_ms + self.tts_rtf * self.sentence_voice_s * 1000) / 1000


def voice_pcm(seconds: float, freq_hz: float = 220.0) -> bytes:
    """Seconds of 24 kHz mono PCM16 (a quiet tone), so payload sizes are those of real speech."""
    count = int(SAMPLE_RATE * seconds)
    step = 2 * math.pi * freq_hz / SAMPLE_RATE
    one_cycle = int(SAMPLE_RATE / freq_hz)
    cycle = struct.pack(f"<{one_cycle}h", *(int(3000 * math.sin(step * i)) for i in range(one_cycle)))
    data = cycle * (count // one_cycle + 1)
    return data[: count * 2]


@dataclass
class TurnTiming:
    stt_ms: float = 0.0
    brain_ms: float = 0.0
    tts_ms: float = 0.0


class SlowOpenAmika:
    """Implements bridge.openamika.OpenAmikaClient with the delays above (real asyncio sleeps)."""

    mode = "sim"

    def __init__(self, delays: Delays | None = None, sleep=asyncio.sleep, clock=time.perf_counter) -> None:
        self.delays = delays or Delays()
        self._sleep = sleep
        self._clock = clock
        self.last = TurnTiming()
        self._pcm_cache: dict[float, bytes] = {}

    async def health(self) -> str:
        return "up"

    async def transcribe(self, pcm: bytearray, sample_rate: int = SAMPLE_RATE) -> str:
        seconds = len(pcm) / (sample_rate * 2)
        self.last = TurnTiming()
        started = self._clock()
        await self._sleep(self.delays.stt_s(seconds))
        self.last.stt_ms = (self._clock() - started) * 1000
        return f"simulated transcript of {seconds:.1f} s" if seconds >= 0.3 else ""

    def _sentence(self, index: int) -> str:
        return f"Sentence {index + 1} of her simulated reply."

    def _voice(self) -> bytes:
        key = self.delays.sentence_voice_s
        if key not in self._pcm_cache:
            self._pcm_cache[key] = voice_pcm(key)
        return self._pcm_cache[key]

    async def talk(self, text: str, context_line: str, session_id: str) -> TalkResponse:
        """v1 shape: the whole reply, then all its voice, in one answer."""
        d = self.delays
        started = self._clock()
        for i in range(d.reply_sentences):
            await self._sleep(d.brain_s(i))
        brain_done = self._clock()
        self.last.brain_ms = (brain_done - started) * 1000
        for _ in range(d.reply_sentences):
            await self._sleep(d.tts_s())
        self.last.tts_ms = (self._clock() - brain_done) * 1000
        audio = base64.b64encode(self._voice() * d.reply_sentences).decode()
        reply = " ".join(self._sentence(i) for i in range(d.reply_sentences))
        return TalkResponse(text=reply, audio_base64=audio, avatar_state="talking")

    async def talk_sentences(self, text: str, context_line: str, session_id: str) -> AsyncIterator[tuple[int, str, bytes]]:
        """Sentence by sentence: the brain keeps writing while the previous sentence is synthesised."""
        d = self.delays
        loop_started = self._clock()
        brain_ready: list[float] = []
        t = 0.0
        for i in range(d.reply_sentences):
            t += d.brain_s(i)
            brain_ready.append(t)
        tts_free = 0.0
        for i in range(d.reply_sentences):
            done = max(tts_free, brain_ready[i]) + d.tts_s()
            tts_free = done
            wait = loop_started + done - self._clock()
            if wait > 0:
                await self._sleep(wait)
            if i == 0:  # what the lab reports for a streamed turn: the first sentence's brain and TTS time
                self.last.brain_ms = brain_ready[0] * 1000
                self.last.tts_ms = (done - brain_ready[0]) * 1000
            yield i, self._sentence(i), self._voice()

    def timing(self) -> dict:
        return {**asdict(self.last), "delays": asdict(self.delays), "assumed": self.delays.describe()}

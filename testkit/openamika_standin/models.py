"""The free, local models behind the stand-in (all pinned to a Hugging Face commit, all CPU):

- Ear: faster-whisper base.en (MIT; Systran/faster-whisper-base.en), int8.
- Mind: Qwen2.5-0.5B-Instruct (Apache-2.0) through transformers, greedy decoding (the same line gets the same reply).
- Voice: Kokoro-82M (Apache-2.0) through the `kokoro` package; Amika speaks with `af_heart`, the test's user with
  `am_michael` (a second voice, so the user's lines are not her own voice read back).

Heavy imports happen inside each class, so the protocol code (brain.py, gateway.py, voice.py) can be imported and
tested with stub models where torch is not installed.
"""
from __future__ import annotations

import io
import os
import re
import threading
import numpy as np

EAR_REPO, EAR_REV = "Systran/faster-whisper-base.en", "3d3d5dee26484f91867d81cb899cfcf72b96be6c"
MIND_REPOS = {
    "0.5b": ("Qwen/Qwen2.5-0.5B-Instruct", "7ae557604adf67be50417f59c2c2f167def9a775"),
    "1.5b": ("Qwen/Qwen2.5-1.5B-Instruct", "989aa7980e4cf806f80c7fef2b1adb7bc71aa306"),
}
VOICE_REPO, VOICE_REV = "hexgrad/Kokoro-82M", "f3ff3571791e39611d31c381e3a41a3af07b4987"
AMIKA_VOICE, USER_VOICE = "af_heart", "am_michael"
VOICE_RATE = 24_000

PERSONA = (
    "You are Amika, a warm, playful AI companion who lives on the user's Apple Watch and iPhone. "
    "You talk like a close friend: short, natural spoken sentences, kind and a little teasing. "
    "Answer in one to three short sentences. No emoji, no lists, no markdown, no stage directions. "
    "Never say you are an AI model or name the company that made you. "
    "Remember what the user told you earlier in this conversation, such as their name."
)


def snapshot(repo: str, revision: str) -> str:
    from huggingface_hub import snapshot_download

    return snapshot_download(repo, revision=revision)


class Ear:
    """Speech to text."""

    def __init__(self) -> None:
        from faster_whisper import WhisperModel

        self.model = WhisperModel(snapshot(EAR_REPO, EAR_REV), device="cpu", compute_type="int8",
                                  cpu_threads=int(os.environ.get("STANDIN_THREADS", "0")) or 0)
        self.lock = threading.Lock()
        self.name = EAR_REPO

    def transcribe(self, wav: bytes) -> str:
        audio = wav_to_float(wav, 16_000)
        with self.lock:
            segments, _info = self.model.transcribe(audio, language="en", beam_size=1, vad_filter=False,
                                                    condition_on_previous_text=False)
            return " ".join(segment.text.strip() for segment in segments).strip()


class Mind:
    """Her brain: a small instruct model, greedy, with a stop flag so a newer message can cut a reply short."""

    def __init__(self, size: str = "0.5b") -> None:
        import torch
        from transformers import AutoModelForCausalLM, AutoTokenizer

        repo, rev = MIND_REPOS[size]
        path = snapshot(repo, rev)
        self.torch = torch
        self.tokenizer = AutoTokenizer.from_pretrained(path)
        self.model = AutoModelForCausalLM.from_pretrained(path, dtype=torch.float32)
        self.model.eval()
        self.lock = threading.Lock()
        self.name = repo

    def reply(self, history: list[tuple[str, str]], text: str, context: str, stop: threading.Event,
              max_new_tokens: int = 72) -> str:
        from transformers import StoppingCriteria, StoppingCriteriaList

        class Stop(StoppingCriteria):
            def __call__(self, *_args, **_kwargs):
                return stop.is_set()

        system = PERSONA + (f"\n{context}" if context else "")
        messages = [{"role": "system", "content": system}]
        for user, amika in history:
            messages += [{"role": "user", "content": user}, {"role": "assistant", "content": amika}]
        messages.append({"role": "user", "content": text})
        prompt = self.tokenizer.apply_chat_template(messages, tokenize=False, add_generation_prompt=True)
        inputs = self.tokenizer(prompt, return_tensors="pt")
        with self.lock, self.torch.inference_mode():
            out = self.model.generate(**inputs, max_new_tokens=max_new_tokens, do_sample=False,
                                      stopping_criteria=StoppingCriteriaList([Stop()]),
                                      pad_token_id=self.tokenizer.eos_token_id)
        if stop.is_set():
            return ""
        return spoken(self.tokenizer.decode(out[0][inputs["input_ids"].shape[1]:], skip_special_tokens=True))


class Voice:
    """Text to speech: float audio at 24 kHz."""

    def __init__(self) -> None:
        from kokoro import KModel, KPipeline

        path = snapshot(VOICE_REPO, VOICE_REV)
        self.model = KModel(repo_id=VOICE_REPO, config=os.path.join(path, "config.json"),
                            model=os.path.join(path, "kokoro-v1_0.pth")).eval()
        self.pipeline = KPipeline(lang_code="a", repo_id=VOICE_REPO, model=self.model)
        self.voices = {name: os.path.join(path, "voices", f"{name}.pt") for name in (AMIKA_VOICE, USER_VOICE)}
        self.lock = threading.Lock()
        self.name = VOICE_REPO

    def speak(self, text: str, voice: str = AMIKA_VOICE) -> np.ndarray:
        with self.lock:
            parts = [result.audio.numpy() for result in self.pipeline(text, voice=self.voices.get(voice, self.voices[AMIKA_VOICE]))
                     if result.audio is not None]
        return np.concatenate(parts) if parts else np.zeros(0, dtype=np.float32)


def wav_bytes(audio: np.ndarray, rate: int = VOICE_RATE) -> bytes:
    import wave

    pcm = (np.clip(audio, -1.0, 1.0) * 32767).astype("<i2")
    out = io.BytesIO()
    with wave.open(out, "wb") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(rate)
        wav.writeframes(pcm.tobytes())
    return out.getvalue()


def wav_to_float(wav: bytes, rate: int) -> np.ndarray:
    """A 16-bit PCM WAV file (any rate, any channels) as mono float32 at `rate` (linear interpolation: enough for
    speech to text)."""
    import wave

    with wave.open(io.BytesIO(wav)) as reader:
        if reader.getsampwidth() != 2:
            raise ValueError("only 16-bit PCM WAV")
        channels, source_rate = reader.getnchannels(), reader.getframerate()
        samples = np.frombuffer(reader.readframes(reader.getnframes()), dtype="<i2").astype(np.float32) / 32768.0
    if channels > 1:
        samples = samples.reshape(-1, channels).mean(axis=1)
    if source_rate != rate and len(samples):
        count = int(round(len(samples) * rate / source_rate))
        samples = np.interp(np.arange(count) * source_rate / rate, np.arange(len(samples)), samples).astype(np.float32)
    return samples


_EMOJI = re.compile("[\U0001F000-\U0001FFFF☀-➿]")
_STAGE = re.compile(r"\*[^*]*\*|\([^)]*\)")


def spoken(text: str, max_sentences: int = 3) -> str:
    """Her reply as something to say: no emoji, markdown or *stage directions*, no "Amika:" prefix, at most three
    sentences."""
    text = _STAGE.sub("", _EMOJI.sub("", text)).replace("#", "").replace("`", "")
    text = re.sub(r"^\s*(amika|assistant)\s*:\s*", "", text, flags=re.I)
    text = " ".join(text.split())
    sentences = re.findall(r"[^.!?]+[.!?]+|[^.!?]+$", text)
    return " ".join(s.strip() for s in sentences[:max_sentences] if s.strip())


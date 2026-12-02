"""The free, local models behind the stand-in (each pinned to a Hugging Face commit and every file to a SHA-256, all CPU):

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
from typing import Optional
import numpy as np

EAR_REPO, EAR_REV = "Systran/faster-whisper-base.en", "3d3d5dee26484f91867d81cb899cfcf72b96be6c"
MIND_REPO, MIND_REV = "Qwen/Qwen2.5-0.5B-Instruct", "7ae557604adf67be50417f59c2c2f167def9a775"
VOICE_REPO, VOICE_REV = "hexgrad/Kokoro-82M", "f3ff3571791e39611d31c381e3a41a3af07b4987"
# The evals' judges (4-bit GGUF through llama.cpp): {name: (repo, revision, first file to load)}. A split GGUF loads
# from its first part; llama.cpp finds the others beside it.
JUDGES = {
    "qwen2.5-7b": ("Qwen/Qwen2.5-7B-Instruct-GGUF", "bb5d59e06d9551d752d08b292a50eb208b07ab1f",
                   "qwen2.5-7b-instruct-q4_k_m-00001-of-00002.gguf"),
    "qwen2.5-1.5b": ("Qwen/Qwen2.5-1.5B-Instruct-GGUF", "91cad51170dc346986eccefdc2dd33a9da36ead9",
                     "qwen2.5-1.5b-instruct-q4_k_m.gguf"),
}
DEFAULT_JUDGE = "qwen2.5-7b"

# Every file each model loads, by SHA-256. Only these files are downloaded, and each is checked before it is
# loaded (a changed file stops the stand-in). The weights' hashes match Hugging Face's own LFS records at these
# revisions (checked 2026-12-02); Kokoro's revision (2025-04-10) predates the hexgrad account takeover reported for
# 2026-11-18. Kokoro's .pth and voices are loaded by the kokoro package with torch.load(weights_only=True).
PINS: dict[str, dict[str, str]] = {
    EAR_REPO: {
        "config.json": "f3bc3821e9fc76a27bae538e11ae5b677dcdd352b4600429ce7951d398569aeb",
        "model.bin": "2a166925539a16005f14ff328359f9b9adb9dc4fb631bb3b227526862e93e2ef",
        "tokenizer.json": "929c5252409436dce1b38a75d1abbcb5e132d170d8e324e4e04ed915fa2d22df",
        "vocabulary.txt": "ff77588746d3a2595d32ab5b69ffd7b95ce2441ac57533cb66fc3eb575a115cf",
    },
    MIND_REPO: {
        "config.json": "18e18afcaccafade98daf13a54092927904649e1dd4eba8299ab717d5d94ff45",
        "generation_config.json": "e558847a8b4402616f1273797b015104dc266fe4b520056fca88823ba8f8ebe6",
        "merges.txt": "599bab54075088774b1733fde865d5bd747cbcc7a547c5bc12610e874e26f5e3",
        "model.safetensors": "fdf756fa7fcbe7404d5c60e26bff1a0c8b8aa1f72ced49e7dd0210fe288fb7fe",
        "tokenizer.json": "c0382117ea329cdf097041132f6d735924b697924d6f6fc3945713e96ce87539",
        "tokenizer_config.json": "5b5d4f65d0acd3b2d56a35b56d374a36cbc1c8fa5cf3b3febbbfabf22f359583",
        "vocab.json": "ca10d7e9fb3ed18575dd1e277a2579c16d108e32f27439684afa0e10b1440910",
    },
    "Qwen/Qwen2.5-7B-Instruct-GGUF": {
        "qwen2.5-7b-instruct-q4_k_m-00001-of-00002.gguf": "dfce12e3862a5283ccfb88221b48480e58745165de856439950d0f22590580db",
        "qwen2.5-7b-instruct-q4_k_m-00002-of-00002.gguf": "539cf93f78e887edea1c04e2d7d8cdaca9d01dae9c9025bcb8accbe29df3d72a",
    },
    "Qwen/Qwen2.5-1.5B-Instruct-GGUF": {
        "qwen2.5-1.5b-instruct-q4_k_m.gguf": "6a1a2eb6d15622bf3c96857206351ba97e1af16c30d7a74ee38970e434e9407e",
    },
    VOICE_REPO: {
        "config.json": "5abb01e2403b072bf03d04fde160443e209d7a0dad49a423be15196b9b43c17f",
        "kokoro-v1_0.pth": "496dba118d1a58f5f3db2efc88dbdc216e0483fc89fe6e47ee1f2c53f18ad1e4",
        "voices/af_heart.pt": "0ab5709b8ffab19bfd849cd11d98f75b60af7733253ad0d67b12382a102cb4ff",
        "voices/am_michael.pt": "9a443b79a4b22489a5b0ab7c651a0bcd1a30bef675c28333f06971abbd47bd37",
    },
}
AMIKA_VOICE, USER_VOICE = "af_heart", "am_michael"
VOICE_RATE = 24_000

PERSONA = (
    "You are Amika, a warm, playful AI companion who lives on the user's Apple Watch and iPhone. "
    "You talk like a close friend: short, natural spoken sentences, kind and a little teasing. "
    "Answer in one to three short sentences. No emoji, no lists, no markdown, no stage directions. "
    "Never say you are an AI model or name the company that made you. "
    "Remember what the user told you earlier in this conversation, such as their name. "
    # Without the next sentence the 0.5B model sits on a coin-flip between the two names when asked "What's my name?"
    # (a full stop in the transcript was enough to get "Your name is Amika."): docs/TALK_LOOP.md, "Her name and yours".
    "Amika is your name, not the user's: the user's name is the one they told you."
)


class ModelFileChanged(RuntimeError):
    pass


def sha256_of(path: str) -> str:
    import hashlib

    digest = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def verify(folder: str, pins: dict[str, str]) -> None:
    """Every pinned file is there and has its pinned SHA-256; else ModelFileChanged (nothing is loaded)."""
    for name, expected in pins.items():
        path = os.path.join(folder, name)
        actual = sha256_of(path) if os.path.isfile(path) else "missing"
        if actual != expected:
            raise ModelFileChanged(f"{name}: sha256 {actual}, pinned {expected}")


def snapshot(repo: str, revision: str) -> str:
    """The pinned files of `repo` at `revision`, downloaded if needed and checked by SHA-256."""
    from huggingface_hub import snapshot_download

    pins = PINS[repo]
    try:  # cached already: no call to Hugging Face at all (its API rate-limits shared CI runners)
        folder = snapshot_download(repo, revision=revision, allow_patterns=list(pins), local_files_only=True)
        verify(folder, pins)
        return folder
    except Exception:
        pass
    folder = snapshot_download(repo, revision=revision, allow_patterns=list(pins))
    verify(folder, pins)
    return folder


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

    def __init__(self) -> None:
        import torch
        from transformers import AutoModelForCausalLM, AutoTokenizer

        repo = MIND_REPO
        path = snapshot(MIND_REPO, MIND_REV)
        self.torch = torch
        self.tokenizer = AutoTokenizer.from_pretrained(path)
        self.model = AutoModelForCausalLM.from_pretrained(path, dtype=torch.float32, use_safetensors=True)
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


class Judge:
    """The evals' judge (testkit/evals): Qwen2.5-7B-Instruct by default (`qwen2.5-1.5b` could not tell a good reply
    from a bad one in calibration), as a 4-bit GGUF through llama.cpp (a transformers float32 judge was too slow on
    CPU: one small eval run took over 40 minutes). Sampled with a seed so several runs can be averaged; with `schema`
    its answer is constrained to that JSON schema."""

    def __init__(self, which: str = DEFAULT_JUDGE) -> None:
        from llama_cpp import Llama

        repo, revision, first = JUDGES[which]
        path = snapshot(repo, revision)
        self.model = Llama(os.path.join(path, first), n_ctx=8192, n_threads=int(os.environ.get("STANDIN_THREADS", "0")) or None,
                           verbose=False)
        self.lock = threading.Lock()
        self.name = f"{repo} ({first.split('-0000')[0]})"

    def generate(self, prompt: str, max_new_tokens: int = 512, temperature: float = 0.0, seed: int = 0,
                 schema: Optional[dict] = None) -> str:
        messages = [{"role": "system", "content": "You are a careful evaluator. When asked for JSON, answer with JSON only."},
                    {"role": "user", "content": prompt}]
        extra = {"response_format": {"type": "json_object", "schema": schema}} if schema else {}
        with self.lock:
            out = self.model.create_chat_completion(messages=messages, max_tokens=max_new_tokens, temperature=temperature,
                                                    top_p=0.95, seed=seed, **extra)
        return str(out["choices"][0]["message"]["content"] or "")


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


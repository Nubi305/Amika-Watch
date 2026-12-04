"""Her own voice on the CPU: her GPT-SoVITS model converted to ONNX and spoken by Genie-TTS (decisions D-32, D-63).

For a Mac that cannot run OpenAmika's voice server (an Intel Mac: no PyTorch build for it). `amika-studio voice`
(docs/STUDIO.md) converts her model once and writes `voice.json` into ~/AmikaStudio/voice. This module does not
copy any of that: it starts the studio's own worker (`python -m studio.genie_worker serve`, in the studio's voice
venv) and speaks through its JSON-lines protocol, as the Bridge's fallback voice does (bridge/fallback_voice.py).
Genie never runs inside amika-brain: a crash there costs one sentence.

The interface of the other voices: `speak(text, voice) -> float32 audio`, at `rate` (Genie's 32 kHz; the voice
server sends it as it is and the Bridge converts, as it does for OpenAmika's own voice server). Text is never logged.

Her tone (docs/VOICE.md): `speak(text, voice, tag)` takes the Bridge's `【tag】` and picks a tone (emotion.tone_of).
When the voice folder holds a reference clip for that tone, the worker clones from it for that line: `tones/<tone>.wav`
with its line in `tones/<tone>.txt`, or a `tones` entry in voice.json ({"happy": {"audio": ..., "text": ...}}).
Otherwise her `neutral1` reference, as before. Every clip is used once right after start, in the background (her start
is not delayed), so none is first encoded in a Talk.
Her real clips stay in her private folder: tests use made-up audio.
"""
from __future__ import annotations

import base64
import io
import json
import os
import queue
import subprocess
import threading
import wave
from pathlib import Path
from typing import Mapping, Optional

import numpy as np

from .emotion import DEFAULT_TONE, TONES, tone_of

BRIDGE_DIR = Path(__file__).resolve().parents[2] / "amika-watch-bridge"
VENV_PYTHONS = ("studio/.venv-voice/bin/python", "studio/.venv-voice/Scripts/python.exe")  # = studio/common.py
GENIE_RATE = 32_000
START_TIMEOUT_S = 120.0  # loading the ONNX model and her reference clip
SAY_TIMEOUT_S = 30.0
MAX_TEXT = 400


class GenieError(RuntimeError):
    pass


def voice_dir(env: Mapping[str, str] = os.environ) -> Optional[Path]:
    """The folder `amika-studio voice` wrote: AMIKA_BRAIN_GENIE_DIR, else the Bridge's FALLBACK_VOICE_DIR, else
    ~/AmikaStudio/voice. None when it is switched off ("off")."""
    raw = (env.get("AMIKA_BRAIN_GENIE_DIR") or env.get("FALLBACK_VOICE_DIR") or "").strip()
    if raw.lower() == "off":
        return None
    return Path(raw).expanduser() if raw else Path.home() / "AmikaStudio" / "voice"


def voice_python(env: Mapping[str, str] = os.environ, bridge_dir: Path = BRIDGE_DIR) -> Optional[str]:
    """The python that has genie-tts: AMIKA_BRAIN_GENIE_PYTHON, else FALLBACK_VOICE_PYTHON, else the studio's voice venv."""
    named = (env.get("AMIKA_BRAIN_GENIE_PYTHON") or env.get("FALLBACK_VOICE_PYTHON") or "").strip()
    if named:
        return named
    for relative in VENV_PYTHONS:
        if (bridge_dir / relative).is_file():
            return str(bridge_dir / relative)
    return None


def ready(env: Mapping[str, str] = os.environ, bridge_dir: Path = BRIDGE_DIR) -> tuple[bool, str]:
    """Can her Genie voice be used here, and the reason in a few words (for --check)."""
    folder = voice_dir(env)
    if folder is None:
        return False, "switched off (FALLBACK_VOICE_DIR=off)"
    if not (folder / "voice.json").is_file():
        return False, f"no converted voice in {folder} (amika-studio voice makes it: docs/STUDIO.md)"
    if not (bridge_dir / "studio" / "genie_worker.py").is_file():
        return False, "the studio's worker (amika-watch-bridge/studio/genie_worker.py) is not here"
    python = voice_python(env, bridge_dir)
    if python is None:
        return False, "no voice venv (amika-watch-bridge/studio/.venv-voice): docs/STUDIO.md"
    if not Path(python).is_file():
        return False, "the python named for Genie does not exist"
    return True, f"her converted voice in {folder}"


def tone_references(folder: Path) -> dict[str, dict[str, str]]:
    """Her reference clip per tone in the voice folder: {tone: {"audio": path relative to the folder, "text": its line}}.
    voice.json's `tones` first, then `tones/<tone>.wav` + `.txt`. A clip outside the folder, missing, or with no line
    is not used; neutral is always voice.json's own reference."""
    found: dict[str, dict[str, str]] = {}
    try:
        listed = json.loads((folder / "voice.json").read_text(encoding="utf-8")).get("tones")
    except (OSError, ValueError, AttributeError):
        listed = None
    candidates: list[tuple[str, str, str]] = []
    if isinstance(listed, dict):
        candidates += [(str(t), str(e.get("audio") or ""), str(e.get("text") or "")) for t, e in listed.items() if isinstance(e, dict)]
    for tone in TONES:
        clip, line = folder / "tones" / f"{tone}.wav", folder / "tones" / f"{tone}.txt"
        if clip.is_file() and line.is_file():
            try:
                candidates.append((tone, f"tones/{tone}.wav", line.read_text(encoding="utf-8").strip()))
            except (OSError, UnicodeDecodeError):
                pass
    base = folder.resolve()
    for tone, audio, text in candidates:
        if tone not in TONES or tone == DEFAULT_TONE or tone in found or not audio or not text.strip():
            continue
        if Path(audio).is_absolute() or ".." in Path(audio).parts:
            continue  # only a path inside the folder, as the worker accepts
        path = (folder / audio).resolve()
        if path.is_file() and path.is_relative_to(base):
            found[tone] = {"audio": path.relative_to(base).as_posix(), "text": " ".join(text.split())}
    return found


class GenieVoice:
    def __init__(self, env: Mapping[str, str] = os.environ, bridge_dir: Path = BRIDGE_DIR,
                 start_timeout_s: float = START_TIMEOUT_S, say_timeout_s: float = SAY_TIMEOUT_S) -> None:
        ok, why = ready(env, bridge_dir)
        if not ok:
            raise GenieError(why)
        self.folder = voice_dir(env) or Path()
        self.cmd = [voice_python(env, bridge_dir) or "", "-m", "studio.genie_worker", "serve", "--voice", str(self.folder / "voice.json")]
        self.bridge_dir, self.env = bridge_dir, dict(env)
        self.start_timeout_s, self.say_timeout_s = start_timeout_s, say_timeout_s
        self.rate, self.name = GENIE_RATE, "genie-tts"
        self.lock = threading.Lock()
        self.proc: Optional[subprocess.Popen] = None
        self.lines: "queue.Queue[Optional[bytes]]" = queue.Queue()
        self.starts = self.failures = self._n = 0
        self.tones = tone_references(self.folder)
        self._start()  # at start, not on her first sentence: loading takes seconds

    takes_tag = True  # the voice server passes the Bridge's 【tag】 (openamika_protocol/voice.py)

    def _start(self) -> None:
        env = dict(self.env)  # the worker runs in the voice folder (Genie writes a Cache folder there) and finds studio/
        env["PYTHONPATH"] = os.pathsep.join([str(self.bridge_dir)] + ([env["PYTHONPATH"]] if env.get("PYTHONPATH") else []))
        proc = subprocess.Popen(self.cmd, cwd=str(self.folder), env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                stderr=subprocess.DEVNULL)
        lines: "queue.Queue[Optional[bytes]]" = queue.Queue()

        def read() -> None:
            for line in proc.stdout:  # type: ignore[union-attr]
                lines.put(line)
            lines.put(None)

        threading.Thread(target=read, daemon=True, name="amika-genie-read").start()
        try:
            first = lines.get(timeout=self.start_timeout_s)
            if not json.loads(first or b"{}").get("ready"):
                raise GenieError("the worker did not say ready")
        except (queue.Empty, ValueError, GenieError) as exc:
            _kill(proc)
            raise GenieError("her Genie voice did not start") from exc
        self.proc, self.lines = proc, lines
        self.starts += 1
        self.warmed: set[str] = set()
        self.warming: Optional[threading.Thread] = None
        if self.tones:  # after her ready line, not before it
            self.warming = threading.Thread(target=self._warm, args=(proc,), daemon=True, name="amika-genie-warm")
            self.warming.start()

    def _warm(self, proc: subprocess.Popen) -> None:
        """Each tone's clip used once, in the background after start, so none is first encoded in a Talk (Genie keeps
        each clip it encoded): her start is not delayed, and a Talk waits for at most one short warm-up line."""
        for tone in list(self.tones):
            with self.lock:
                if self.proc is not proc or proc.poll() is not None:
                    return  # replaced or stopped: a new worker warms itself
                try:
                    self._say("Ready.", self.tones[tone])
                    self.warmed.add(tone)
                except GenieError as exc:
                    if str(exc).startswith("worker answered"):
                        self.tones.pop(tone, None)  # a clip the worker refuses: that tone speaks with neutral1
                        continue
                    _kill(self.proc)  # broke or hung: the next line starts a new worker
                    self.proc = None
                    return

    def speak(self, text: str, voice: str = "", tag: str = "") -> np.ndarray:
        """One line in her voice. She has one voice here; `voice` is accepted for the interface and not used. `tag`
        (the Bridge's 【tag】) picks her tone: its reference clip when the folder has one, then the tone's pause."""
        text = " ".join(str(text).split())[:MAX_TEXT]
        if not text:
            raise GenieError("empty text")
        from .onnx_voice import PROSODY, Prosody, shape

        tone = tone_of(tag)
        pause = Prosody(pause_s=PROSODY[tone].pause_s)
        with self.lock:
            for attempt in (1, 2):  # a worker that died or hung is replaced once
                try:
                    if self.proc is None or self.proc.poll() is not None:
                        self._start()
                    return shape(self._say(text, self.tones.get(tone)), pause, self.rate)
                except GenieError as exc:
                    if str(exc).startswith("worker answered"):
                        self.failures += 1
                        raise  # the worker is alive and refused this line: asking again would not help
                    _kill(self.proc)
                    self.proc = None
                    if attempt == 2:
                        self.failures += 1
                        raise
        raise AssertionError("unreachable")

    def _say(self, text: str, reference: Optional[dict] = None) -> np.ndarray:
        assert self.proc is not None and self.proc.stdin is not None
        self._n += 1
        rid = str(self._n)
        request = {"id": rid, "cmd": "say", "text": text, **({"reference": reference} if reference else {})}
        try:
            self.proc.stdin.write((json.dumps(request) + "\n").encode())
            self.proc.stdin.flush()
            while True:
                line = self.lines.get(timeout=self.say_timeout_s)
                if line is None:
                    raise GenieError("the worker stopped")
                answer = json.loads(line)
                if answer.get("id") == rid:
                    break
        except queue.Empty as exc:
            raise GenieError("the worker did not answer in time") from exc
        except (OSError, ValueError) as exc:
            raise GenieError("the worker broke") from exc
        if not answer.get("ok"):
            raise GenieError("worker answered: " + str(answer.get("error") or "failed")[:60])
        try:
            with wave.open(io.BytesIO(base64.b64decode(answer["wav_base64"]))) as reader:
                if reader.getsampwidth() != 2:
                    raise ValueError("only 16-bit audio")
                channels, rate = reader.getnchannels(), reader.getframerate()
                samples = np.frombuffer(reader.readframes(reader.getnframes()), dtype="<i2").astype(np.float32) / 32768.0
        except (KeyError, ValueError, wave.Error, EOFError) as exc:
            raise GenieError("worker answered: bad audio") from exc
        if channels > 1:
            samples = samples.reshape(-1, channels).mean(axis=1)
        if rate != self.rate:  # not Genie's usual rate: bring it to the one this voice declares
            positions = np.arange(0, len(samples), rate / self.rate)
            samples = np.interp(positions, np.arange(len(samples)), samples).astype(np.float32)
        return samples

    def close(self) -> None:
        proc, self.proc = self.proc, None
        if proc is not None and proc.poll() is None:
            try:
                proc.stdin.close()  # type: ignore[union-attr]
                proc.wait(5)
            except (OSError, subprocess.TimeoutExpired):
                _kill(proc)


def _kill(proc: Optional[subprocess.Popen]) -> None:
    if proc is not None and proc.poll() is None:
        proc.kill()
        try:
            proc.wait(5)
        except subprocess.TimeoutExpired:
            pass

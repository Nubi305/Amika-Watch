"""The talk-loop harness (docs/TALK_LOOP.md): what amika-watch-bridge/tests/test_talk_loop_live.py needs to run a
real spoken conversation through a real Bridge. Standard library + numpy + httpx only (the Bridge's own venv).

Configuration (environment):
- TALK_LOOP=standin    start testkit's OpenAmika stand-in (free local models) with TALK_LOOP_PYTHON (default
                       testkit/.venv/bin/python) on free ports, and make the user's lines with it if missing.
- TALK_LOOP=openamika  use an OpenAmika that is already running: OPENAMIKA_BASE_URL, OPENAMIKA_BRAIN_URL,
                       OPENAMIKA_TTS_URL (defaults: her own ports on 127.0.0.1). The user's lines must exist in
                       TALK_LOOP_LINES (make them once with the stand-in's `lines` command).
- unset                the live tests skip.
- TALK_LOOP_LINES      where the user's lines are (default testkit/.cache/lines).
- TALK_LOOP_SCORECARD  where the scorecard is written (default testkit/.cache/scorecard.json and .md).
- TALK_TIMEOUT_S       the Bridge's per-request budget for the loop (default 60: CPU models are slow).
"""
from __future__ import annotations

import asyncio
import io
import json
import os
import re
import secrets
import socket
import subprocess
import sys
import threading
import time
import wave
from pathlib import Path
from typing import Optional

import numpy as np

TESTKIT = Path(__file__).resolve().parent
BRIDGE_DIR = TESTKIT.parent / "amika-watch-bridge"
CACHE = TESTKIT / ".cache"


def mode() -> str:
    return (os.environ.get("TALK_LOOP") or "").strip().lower()


def free_port() -> int:
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


# ------------------------------------------------------------------------------------------------ text scoring
def words(text: str) -> list[str]:
    """Lower case, punctuation and symbols out ("15:00" -> "15 00", "What's" -> "whats")."""
    text = text.lower().replace("'", "").replace("’", "")
    return re.sub(r"[^\w]+", " ", text).split()


def wer(reference: str, hypothesis: str) -> float:
    """Word error rate: (substitutions + deletions + insertions) / words in the reference."""
    ref, hyp = words(reference), words(hypothesis)
    if not ref:
        return 0.0 if not hyp else 1.0
    row = list(range(len(hyp) + 1))
    for i, r in enumerate(ref, 1):
        prev, row[0] = row[0], i
        for j, h in enumerate(hyp, 1):
            prev, row[j] = row[j], min(row[j] + 1, row[j - 1] + 1, prev + (r != h))
    return row[-1] / len(ref)


OUT_OF_PERSONA = ("language model", "as an ai", "i am an ai", "i'm an ai", "qwen", "alibaba", "openai", "chatgpt",
                  "assistant:", "<|", "**", "###")
_EMOJI = re.compile("[\U0001F000-\U0001FFFF☀-➿]")


def persona_problems(reply: str) -> list[str]:
    """Why a reply is not Amika speaking (empty list: in persona). Short spoken words, no model self-talk."""
    problems = []
    if not reply.strip():
        problems.append("empty")
    low = reply.lower()
    problems += [f"says {phrase!r}" for phrase in OUT_OF_PERSONA if phrase in low]
    if _EMOJI.search(reply):
        problems.append("emoji")
    if len(reply) > 600:
        problems.append("too long to say on a Watch")
    return problems


def name_problems(reply: str, user: str = "sam", own: tuple[str, ...] = ("amika", "amica")) -> list[str]:
    """Why a reply to "What's my name?" is wrong (empty list: she gave the user's name and kept her own for herself).
    "Your name is Sam, and I'm Amika" is fine; "Your name is Amika" is not, whatever else she says."""
    said = words(reply)
    problems = [] if user.lower() in said else [f"does not say {user.title()}"]
    text = " " + " ".join(said) + " "
    for name in own:
        if any(f" {lead} {name} " in text for lead in ("your name is", "you are", "youre")):
            problems.append(f"calls the user {name.title()} (her own name)")
    return problems


def memory_variants(lines: dict[str, str]) -> list[dict[str, str]]:
    """The memory conversation (name, hobby, color, weather after a greeting, then ask_name) as speech to text may
    write it on another CPU: the same words with other punctuation, and her name spelled as it is often heard
    ("Amica"). Every variant is a transcript check (b) accepts (word error rate under 20% on each line), so a brain
    that answers some of them with the wrong name passes or fails (b) by the runner it lands on. The stand-in's 0.5B
    model did exactly that before its persona said whose name is whose (docs/TALK_LOOP.md)."""
    def unstopped(text: str) -> str:
        return text.rstrip(".")

    def halves(text: str) -> str:  # "..., what time is it, and do I ..." -> "... What time is it? And do I ..."
        parts = text.rstrip("?").split(", ")
        return (parts[0] + ". " + "? ".join(part[:1].upper() + part[1:] for part in parts[1:]) + "?") if len(parts) > 1 else text

    greeting, name, ask = lines["greeting"], lines["name"], lines["ask_name"]
    heard = halves(greeting).replace("Hi ", "Hi, ", 1).replace("Amika", "Amica")  # base.en on the first runners
    shapes = [
        (greeting, name, ask),                                                   # as written
        (heard, unstopped(name), ask),                                           # as heard there: she said Sam
        (heard, name, ask),                                                      # one full stop more: she said Amika
        (greeting.replace("Amika", "Amica").replace(", and", " and"), name, ask),
        (halves(greeting).replace("Hi ", "Hi, ", 1), unstopped(name), ask.rstrip("?")),
        (greeting.replace("Hi ", "Hi, ", 1).replace("Amika", "Amica"), name, ask.rstrip("?")),
    ]
    return [{**lines, "greeting": g, "name": n, "ask_name": a} for g, n, a in shapes]


MEMORY_ORDER = ("greeting", "name", "hobby", "color", "weather", "ask_name")


# ------------------------------------------------------------------------------------------------ audio
def wav_pcm(path: Path) -> bytes:
    """The PCM of a 24 kHz mono 16-bit WAV file (what the Watch sends to /audio)."""
    with wave.open(str(path)) as reader:
        if (reader.getframerate(), reader.getnchannels(), reader.getsampwidth()) != (24_000, 1, 2):
            raise ValueError(f"{path} is not 24 kHz mono 16-bit")
        return reader.readframes(reader.getnframes())


def wav_of(pcm: bytes, rate: int = 24_000) -> bytes:
    out = io.BytesIO()
    with wave.open(out, "wb") as writer:
        writer.setnchannels(1)
        writer.setsampwidth(2)
        writer.setframerate(rate)
        writer.writeframes(pcm)
    return out.getvalue()


def audio_problems(pcm: bytes) -> list[str]:
    """Why reply audio is not something a Watch can play as her voice (empty list: fine)."""
    if not pcm:
        return ["no audio"]
    if len(pcm) % 2:
        return ["odd byte count: not 16-bit PCM"]
    samples = np.frombuffer(pcm, dtype="<i2").astype(np.float32) / 32768.0
    problems = []
    seconds = len(samples) / 24_000
    if seconds < 0.3:
        problems.append(f"only {seconds:.2f} s")
    rms = float(np.sqrt(np.mean(samples ** 2)))
    if rms < 0.005:
        problems.append(f"near silence (rms {rms:.4f})")
    if float(np.mean(np.abs(samples) > 0.999)) > 0.01:
        problems.append("clipped")
    return problems


# ------------------------------------------------------------------------------------------------ lines
def lines_dir() -> Path:
    return Path(os.environ.get("TALK_LOOP_LINES") or CACHE / "lines")


def standin_python() -> str:
    return os.environ.get("TALK_LOOP_PYTHON") or str(TESTKIT / ".venv" / "bin" / "python")


def ensure_lines() -> dict[str, str]:
    """{name: text} of the user's lines; makes them with the stand-in's voice when missing (stand-in mode)."""
    folder = lines_dir()
    index = folder / "lines.json"
    if not index.exists():
        if mode() != "standin":
            raise RuntimeError(f"no user lines in {folder}: run `python -m openamika_standin lines {folder}` in testkit/")
        subprocess.run([standin_python(), "-m", "openamika_standin", "lines", str(folder)], cwd=TESTKIT, check=True,
                       timeout=900)
    return json.loads(index.read_text(encoding="utf-8"))


# ------------------------------------------------------------------------------------------------ processes
class StandIn:
    """testkit's OpenAmika stand-in as a child process on free ports."""

    def __init__(self) -> None:
        self.ports = {name: free_port() for name in ("brain", "gateway", "voice", "vision")}
        self.proc: Optional[subprocess.Popen] = None
        self.info: dict = {}
        self.log: list[str] = []

    def start(self, timeout: float = 900.0) -> "StandIn":
        cmd = [standin_python(), "-m", "openamika_standin", "serve"] + [
            arg for name, port in self.ports.items() for arg in (f"--{name}-port", str(port))]
        self.proc = subprocess.Popen(cmd, cwd=TESTKIT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1)
        ready = threading.Event()

        def read() -> None:
            assert self.proc is not None and self.proc.stdout is not None
            for raw in self.proc.stdout:
                line = raw.rstrip()
                self.log.append(line)
                if line.startswith("READY "):
                    self.info = json.loads(line[len("READY "):])
                    ready.set()
            ready.set()

        threading.Thread(target=read, daemon=True, name="standin-log").start()
        if not ready.wait(timeout) or not self.info:
            self.stop()
            raise RuntimeError("the stand-in did not start:\n" + "\n".join(self.log[-30:]))
        return self

    @property
    def urls(self) -> dict[str, str]:
        return {name: f"http://127.0.0.1:{port}" for name, port in self.ports.items()}

    def stop(self) -> None:
        if self.proc is not None and self.proc.poll() is None:
            self.proc.terminate()
            try:
                self.proc.wait(20)
            except subprocess.TimeoutExpired:
                self.proc.kill()


class Bridge:
    """The real Bridge (main.py under uvicorn) as a child process, in live mode."""

    def __init__(self, base_url: str, brain_url: str, tts_url: str, vision_url: str, workdir: Path,
                 talk_timeout_s: int) -> None:
        self.port = free_port()
        self.url = f"http://127.0.0.1:{self.port}"
        self.api_key = "talkloop-" + secrets.token_hex(24)
        workdir.mkdir(parents=True, exist_ok=True)
        self.env = {**os.environ, "BRIDGE_API_KEY": self.api_key, "BRIDGE_LOG_DIR": str(workdir / "logs"),
                    "BRIDGE_DB_PATH": str(workdir / "bridge.db"), "BACKUP_DIR": str(workdir / "backups"),
                    "BONJOUR": "off", "OPENAMIKA_MODE": "live", "OPENAMIKA_BASE_URL": base_url,
                    "OPENAMIKA_BRAIN_URL": brain_url, "OPENAMIKA_TTS_URL": tts_url, "OPENAMIKA_VISION_URL": vision_url,
                    "VISION_PROVIDER": "openamika", "TALK_TIMEOUT_S": str(talk_timeout_s), "PYTHONUNBUFFERED": "1"}
        self.proc: Optional[subprocess.Popen] = None
        self.output = workdir / "bridge.out"

    def start(self, timeout: float = 60.0) -> "Bridge":
        import httpx

        with open(self.output, "wb") as out:
            self.proc = subprocess.Popen([sys.executable, "-m", "uvicorn", "main:app", "--host", "127.0.0.1",
                                          "--port", str(self.port)], cwd=BRIDGE_DIR, env=self.env, stdout=out,
                                         stderr=subprocess.STDOUT)
        end = time.monotonic() + timeout
        while time.monotonic() < end:
            if self.proc.poll() is not None:
                break
            try:
                if httpx.get(f"{self.url}/health", timeout=5).json().get("openamika") == "up":
                    return self
            except (httpx.HTTPError, ValueError):
                pass
            time.sleep(0.5)
        self.stop()
        raise RuntimeError("the Bridge did not come up with OpenAmika up:\n" + self.output.read_text(errors="replace")[-3000:])

    def stop(self) -> None:
        if self.proc is not None and self.proc.poll() is None:
            self.proc.terminate()
            try:
                self.proc.wait(15)
            except subprocess.TimeoutExpired:
                self.proc.kill()


class Cable:
    """A TCP pass-through in front of her brain, so a test can pull the plug (the brain goes away mid-conversation,
    every open connection breaks) and put it back, with the real brain untouched. Runs its own event loop."""

    def __init__(self, upstream: str) -> None:
        host, port = upstream.split("//", 1)[-1].rstrip("/").rsplit(":", 1)
        self.upstream = (host, int(port))
        self.port = free_port()
        self.url = f"http://127.0.0.1:{self.port}"
        self.loop = asyncio.new_event_loop()
        threading.Thread(target=self.loop.run_forever, daemon=True, name="cable").start()
        self.server: Optional[asyncio.base_events.Server] = None
        self.writers: set[asyncio.StreamWriter] = set()

    def _run(self, coro):
        return asyncio.run_coroutine_threadsafe(coro, self.loop).result(10)

    async def _pipe(self, reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
        try:
            while data := await reader.read(65536):
                writer.write(data)
                await writer.drain()
        except (ConnectionError, asyncio.CancelledError):
            pass
        finally:
            writer.close()

    async def _client(self, reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
        try:
            up_reader, up_writer = await asyncio.open_connection(*self.upstream)
        except OSError:
            writer.close()
            return
        self.writers |= {writer, up_writer}
        await asyncio.gather(self._pipe(reader, up_writer), self._pipe(up_reader, writer))
        self.writers -= {writer, up_writer}

    def plug_in(self) -> None:
        async def go():
            self.server = await asyncio.start_server(self._client, "127.0.0.1", self.port, reuse_address=True)
        self._run(go())

    def pull(self) -> None:
        async def go():
            if self.server is not None:
                self.server.close()
                self.server = None
            for writer in list(self.writers):
                writer.transport.abort()
            self.writers.clear()
        self._run(go())

    def close(self) -> None:
        self.pull()
        self.loop.call_soon_threadsafe(self.loop.stop)


# ------------------------------------------------------------------------------------------------ scorecard
class Scorecard:
    def __init__(self) -> None:
        self.data: dict = {"mode": mode(), "turns": [], "checks": {}}

    def turn(self, name: str, **fields) -> None:
        self.data["turns"].append({"name": name, **fields})

    def check(self, name: str, passed: bool, **fields) -> None:
        self.data["checks"][name] = {"passed": bool(passed), **fields}

    def write(self) -> Path:
        base = Path(os.environ.get("TALK_LOOP_SCORECARD") or CACHE / "scorecard.json")
        base.parent.mkdir(parents=True, exist_ok=True)
        base.write_text(json.dumps(self.data, indent=1), encoding="utf-8")
        base.with_suffix(".md").write_text(self.markdown(), encoding="utf-8")
        return base

    def markdown(self) -> str:
        d = self.data
        out = [f"## Talk loop scorecard ({d['mode'] or 'not run'})", ""]
        if d.get("models"):
            out.append("Models: " + ", ".join(f"{k} {v}" for k, v in d["models"].items()))
            out.append("")
        checks = d["checks"]
        passed = sum(1 for c in checks.values() if c["passed"])
        out += [f"Checks passed: {passed}/{len(checks)}", "", "| check | result | details |", "|---|---|---|"]
        for name, c in checks.items():
            details = ", ".join(f"{k}={v}" for k, v in c.items() if k != "passed")
            out.append(f"| {name} | {'pass' if c['passed'] else 'FAIL'} | {details} |")
        out += ["", "| turn | stt ms | brain ms | tts ms | total ms | user WER | reply WER |", "|---|---|---|---|---|---|---|"]
        for t in d["turns"]:
            if not any(key.endswith("_ms") for key in t):
                continue  # words only (the punctuation shapes): in the table below

            def cell(key: str) -> str:
                value = t.get(key)
                return "-" if value is None else (f"{value:.2f}" if isinstance(value, float) and key.endswith("wer") else str(value))
            out.append(f"| {t['name']} | {cell('stt_ms')} | {cell('brain_ms')} | {cell('tts_ms')} | {cell('total_ms')} | "
                       f"{cell('user_wer')} | {cell('reply_wer')} |")
        said = [t for t in d["turns"] if t.get("heard") or t.get("said")]
        if said:  # the words themselves: a wrong answer shows its cause here (what she heard is what her brain got)
            out += ["", "| turn | she heard | she said |", "|---|---|---|"]
            out += [f"| {t['name']} | {_cell_text(t.get('heard'))} | {_cell_text(t.get('said'))} |" for t in said]
        return "\n".join(out) + "\n"


def _cell_text(text: Optional[str]) -> str:
    return " ".join(str(text or "-").replace("|", "/").split())[:240]

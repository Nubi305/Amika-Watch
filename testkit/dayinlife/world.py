"""The world a simulated day runs in: the virtual clock, the real Bridge on it, her services, the mail, the devices."""
from __future__ import annotations

import asyncio
import hashlib
import io
import ipaddress
import json
import os
import re
import secrets
import socket
import subprocess
import threading
import wave
from dataclasses import dataclass, field
from datetime import datetime
from pathlib import Path
from typing import Any, Callable, Optional

import numpy as np

from . import BRIDGE_DIR, TESTKIT

TIMEZONE = "America/New_York"
DRIVER_DIR = TESTKIT / "DayInLifeSwift"


class VirtualClock:
    """The day's time. The Bridge reads it through create_app(now=...), the devices get it with every command."""

    def __init__(self, start: datetime) -> None:
        self._now = start
        self._lock = threading.Lock()

    def now(self) -> datetime:
        with self._lock:
            return self._now

    def set(self, when: datetime) -> None:
        with self._lock:
            if when < self._now:
                raise ValueError("the day does not run backwards")
            self._now = when


class Stepper:
    """Stands in for the scheduler loop's `sleep(20)`: the loop waits here until the scenario says the next minute
    has come, so each `step()` is exactly one pass of the Bridge's own loop (tick, then the work watcher)."""

    def __init__(self) -> None:
        self.idle = threading.Event()
        self._go: Optional[asyncio.Event] = None
        self._loop: Optional[asyncio.AbstractEventLoop] = None

    async def sleep(self, _seconds: float) -> None:
        self._loop, self._go = asyncio.get_running_loop(), asyncio.Event()
        self.idle.set()
        await self._go.wait()

    def step(self, timeout: float = 240.0) -> None:
        if not self.idle.wait(timeout):
            raise RuntimeError("the Bridge's scheduler loop never reached its sleep")
        self.idle.clear()
        assert self._loop is not None and self._go is not None
        self._loop.call_soon_threadsafe(self._go.set)
        if not self.idle.wait(timeout):
            raise RuntimeError("a scheduler tick did not finish")


class NetworkWatch:
    """Every address this process connects to or looks up that is not this machine. The Bridge runs in this process,
    so anything it sends off the PC shows here. (Her stand-in and the Swift driver are other processes: not covered.)"""

    def __init__(self) -> None:
        self.off_pc: list[str] = []
        self._saved: dict[str, Any] = {}

    @staticmethod
    def local(host: Any) -> bool:
        text = str(host or "").strip("[]").lower()
        if text in ("", "localhost"):
            return True
        try:
            return ipaddress.ip_address(text).is_loopback
        except ValueError:
            return False

    def _note(self, address: Any) -> None:
        if isinstance(address, tuple) and address and not self.local(address[0]):
            self.off_pc.append(f"{address[0]}:{address[1] if len(address) > 1 else ''}")

    def __enter__(self) -> "NetworkWatch":
        watch = self
        self._saved = {"connect": socket.socket.connect, "connect_ex": socket.socket.connect_ex, "getaddrinfo": socket.getaddrinfo}

        def connect(sock, address):
            watch._note(address)
            return watch._saved["connect"](sock, address)

        def connect_ex(sock, address):
            watch._note(address)
            return watch._saved["connect_ex"](sock, address)

        def getaddrinfo(host, *args, **kwargs):
            if not watch.local(host.decode() if isinstance(host, bytes) else host):
                watch.off_pc.append(f"lookup {host}")
            return watch._saved["getaddrinfo"](host, *args, **kwargs)

        socket.socket.connect, socket.socket.connect_ex, socket.getaddrinfo = connect, connect_ex, getaddrinfo
        return self

    def __exit__(self, *_exc) -> None:
        socket.socket.connect, socket.socket.connect_ex = self._saved["connect"], self._saved["connect_ex"]
        socket.getaddrinfo = self._saved["getaddrinfo"]


# ------------------------------------------------------------------------------------------------ the mail
class Mail:
    """Sam's inbox: tests/mail_fakes.py's Gmail and Outlook, and a scripted triage model (no Ollama in CI). Threads
    are added while the day runs; the Bridge reads them through its real mail and triage code."""

    def __init__(self) -> None:
        from mail_fakes import FakeGoogle, FakeMicrosoft, FakeOllama

        # D-59: "known" = someone Sam has written to (and the mail is authenticated). Sam writes to Priya and Dana; the
        # newsletter and the injection come from senders he never wrote to. The fakes' default ("everyone in the
        # mailbox is in Sent") would make the attacker a contact.
        sent = ["priya@example.org", "dana@example.net"]
        self.google, self.microsoft = FakeGoogle([], sent_to=sent), FakeMicrosoft([], sent_to=sent)
        self.ollama = FakeOllama(self._triage)

    @staticmethod
    def _triage(prompt: str) -> dict[str, str]:
        if "lunch" in prompt.lower():
            return {"status": "NEEDS_REPLY", "summary": "Priya asks if Thursday lunch works", "urgency": "medium",
                    "suggested_reply": "Thursday at noon works for me."}
        return {"status": "DONE", "summary": "Nothing to do", "urgency": "low", "suggested_reply": ""}

    def deliver(self, thread_id: str, sender: str, subject: str, snippet: str, received: datetime,
                headers: Optional[dict[str, str]] = None) -> None:
        from mail_fakes import gmsg, gthread

        self.google.threads.insert(0, gthread(thread_id, gmsg(f"m-{thread_id}", sender, subject, snippet, received, headers=headers)))


# ------------------------------------------------------------------------------------------------ the Bridge
class BridgeHost:
    """The Bridge's real app (bridge.app.create_app, every feature, OPENAMIKA_MODE=live, DIGEST_MODE=live) under
    uvicorn on 127.0.0.1, with three seams: its clock is the virtual one, its scheduler loop sleeps on the Stepper,
    and its mail feed talks to the fakes. Every request is noted with the virtual time it arrived."""

    def __init__(self, clock: VirtualClock, urls: dict[str, str], workdir: Path, mail: Mail, talk_timeout_s: int = 60) -> None:
        import uvicorn
        from cryptography.fernet import Fernet
        from mail_fakes import record, router

        from bridge.app import create_app
        from bridge.config import load_settings
        from bridge.logging_setup import setup_logging
        from bridge.messages import build_live_feed

        self.clock, self.workdir, self.mail = clock, workdir, mail
        workdir.mkdir(parents=True, exist_ok=True)
        self.port = _free_port()
        self.url = f"http://127.0.0.1:{self.port}"
        self.api_key = "dayinlife-" + secrets.token_hex(24)
        env = {"BRIDGE_API_KEY": self.api_key, "BRIDGE_LOG_DIR": str(workdir / "logs"), "BRIDGE_DB_PATH": str(workdir / "bridge.db"),
               "BACKUP_DIR": str(workdir / "backups"), "BONJOUR": "off", "WATCHDOG_STALL_S": "0", "TIMEZONE": TIMEZONE,
               "OPENAMIKA_MODE": "live", "OPENAMIKA_BASE_URL": urls["gateway"], "OPENAMIKA_BRAIN_URL": urls["brain"],
               "OPENAMIKA_TTS_URL": urls["voice"], "OPENAMIKA_VISION_URL": urls["vision"], "VISION_PROVIDER": "openamika",
               "TALK_TIMEOUT_S": str(talk_timeout_s), "DIGEST_MODE": "live", "BRIDGE_TOKEN_KEY": Fernet.generate_key().decode(),
               "GMAIL_CLIENT_ID": "day-client", "GMAIL_CLIENT_SECRET": "day-secret", "OUTLOOK_CLIENT_ID": "day-outlook"}
        self.settings = load_settings(env)
        logger = setup_logging(self.settings.log_dir, [self.api_key, self.settings.bridge_token_key], to_stdout=False)
        self.app = create_app(self.settings, logger=logger, now=clock.now)
        self.ctx = self.app.state.ctx
        self.stepper = Stepper()
        self.ctx.state["alerts_scheduler_sleep"] = self.stepper.sleep

        async def nap(_seconds: float) -> None:  # the 03:00 purge re-reads the virtual clock four times a second
            await asyncio.sleep(0.25)

        self.ctx.state["scheduler_sleep"] = nap

        async def no_wait(_seconds: float) -> None:
            return None

        feed = build_live_feed(self.ctx, http_transport=router(mail.google, mail.microsoft), ollama_transport=mail.ollama.transport(),
                               sleep=no_wait)
        self.ctx.state["digest_feed"] = feed
        for source in ("gmail", "outlook"):
            feed.tokens.save(source, record(clock.now(), account="sam@example.com", expires_in=7 * 86400))

        self.requests: list[tuple[datetime, str, str, int]] = []
        inner, seen = self.app, self.requests

        async def noting(scope, receive, send):
            if scope["type"] != "http":
                return await inner(scope, receive, send)
            arrived = clock.now()
            if any(name == b"x-day-observer" for name, _ in scope.get("headers", [])):  # the scenario looking, not a device
                return await inner(scope, receive, send)

            async def noted_send(message):
                if message["type"] == "http.response.start":
                    seen.append((arrived, scope["method"], scope["path"], message["status"]))
                await send(message)

            await inner(scope, receive, noted_send)

        self.server = uvicorn.Server(uvicorn.Config(noting, host="127.0.0.1", port=self.port, log_level="warning", lifespan="on"))
        self.thread = threading.Thread(target=self.server.run, daemon=True, name="bridge")

    def start(self, timeout: float = 60.0) -> "BridgeHost":
        import httpx

        self.thread.start()
        end = threading.Event()
        for _ in range(int(timeout * 4)):
            try:
                if httpx.get(f"{self.url}/health", timeout=5).json().get("openamika") == "up":
                    return self
            except (httpx.HTTPError, ValueError):
                pass
            end.wait(0.25)
        self.stop()
        raise RuntimeError("the Bridge did not come up with OpenAmika up")

    def tick(self) -> None:
        """One pass of the Bridge's scheduler loop at the clock's current minute."""
        self.stepper.step()

    def requests_between(self, start: datetime, end: datetime) -> list[tuple[str, str, int]]:
        return [(method, path, status) for at, method, path, status in self.requests if start <= at <= end]

    def files(self) -> list[Path]:
        return sorted(p for p in self.workdir.rglob("*") if p.is_file())

    def stop(self) -> None:
        self.server.should_exit = True
        if self.thread.is_alive():
            self.thread.join(20)


def _free_port() -> int:
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


# ------------------------------------------------------------------------------------------------ her services
# What Sam says through the day. Made up; no real person's data.
LINES = {
    "hi_sam": "Hi Amika, I'm Sam.",
    "still_there": "Amika, are you still there?",
    "back_at_desk": "I'm back at my desk now.",
    "ask_name": "What's my name?",
    "remind_stretch": "Remind me at 4pm to stretch my back.",  # wrist part 4: a reminder set by speech
}


WATCH_MIC_RATE = 16_000  # D-47: the Watch records and uploads 16 kHz mono PCM16 (AmikaCore AudioFormat.uploadSampleRate)


def as_the_watch_records(wav: bytes) -> bytes:
    """A line of Sam's as the Watch's microphone hands it on: 16 kHz mono 16-bit (D-47), whatever rate it was made at."""
    from math import gcd

    from scipy.signal import resample_poly

    with wave.open(io.BytesIO(wav)) as reader:
        rate, channels = reader.getframerate(), reader.getnchannels()
        samples = np.frombuffer(reader.readframes(reader.getnframes()), dtype="<i2").astype(np.float64)
    mono = samples.reshape(-1, channels).mean(axis=1)
    if rate != WATCH_MIC_RATE:
        divisor = gcd(rate, WATCH_MIC_RATE)
        mono = resample_poly(mono, WATCH_MIC_RATE // divisor, rate // divisor)
    out = io.BytesIO()
    with wave.open(out, "wb") as writer:
        writer.setnchannels(1)
        writer.setsampwidth(2)
        writer.setframerate(WATCH_MIC_RATE)
        writer.writeframes(np.clip(mono, -32768, 32767).round().astype("<i2").tobytes())
    return out.getvalue()


def tone_wav(seconds: float, hz: float = 220.0) -> bytes:
    t = np.arange(int(24_000 * seconds)) / 24_000
    pcm = (0.3 * np.sin(2 * np.pi * hz * t) * 32767).astype("<i2").tobytes()
    out = io.BytesIO()
    with wave.open(out, "wb") as writer:
        writer.setnchannels(1)
        writer.setsampwidth(2)
        writer.setframerate(24_000)
        writer.writeframes(pcm)
    return out.getvalue()


class StubEar:
    """Speech to text without a model: each of the day's lines is a tone of its own length, and the ear knows them
    by length (the Bridge may resample on the way, so the bytes are not the same)."""

    name = "stub-ear"

    def __init__(self) -> None:
        self.by_tenths: dict[int, str] = {}

    def transcribe(self, wav: bytes) -> str:
        with wave.open(io.BytesIO(wav)) as reader:
            tenths = round(10 * reader.getnframes() / reader.getframerate())
        return self.by_tenths.get(tenths, "")


class StubMind:
    """Her brain without a model: remembers a name from the history it is given, like the talk loop's stub."""

    name = "stub-mind"

    def reply(self, history, text, context, stop) -> str:
        low = text.lower().replace("’", "'")
        if "what's my name" in low or "what is my name" in low:
            for said, _reply in reversed(history):
                found = re.search(r"\b(?:[Ii]'m|[Ii] am|[Mm]y name is) ([A-Z][a-z]+)", said.replace("’", "'"))
                if found:
                    return f"Your name is {found.group(1)}."
            return "You have not told me your name yet."
        if low.startswith("it is evening"):
            return "You had a full day and you got through it. Have a good evening."
        if "i'm" in low or "my name is" in low:
            return "Hello. It is good to hear your voice."
        return "I am here with you."


class StubVoice:
    name = "stub-voice"

    def speak(self, text: str, voice: str = "af_heart") -> np.ndarray:
        t = np.arange(int(24_000 * (0.3 + 0.02 * len(text)))) / 24_000
        return (0.3 * np.sin(2 * np.pi * 300 * t)).astype(np.float32)


class StubOpenAmika:
    """The talk loop's stand-in (its real protocol code: brain, gateway, voice server, vision) with stub models, in
    this process. For the fast run, where the day's logic is judged and no model is."""

    info = {"models": {"ear": "stub", "mind": "stub", "voice": "stub"}}

    def __init__(self) -> None:
        from fakes.host import ServerHost
        from openamika_standin.brain import Brain
        from openamika_standin.gateway import Gateway
        from openamika_standin.vision import Vision
        from openamika_standin.voice import VoiceServer

        self.ear = StubEar()
        self.host = ServerHost()
        self.brain, vision = Brain(StubMind()), Vision()
        self.urls = {"brain": self.host.start(self.brain.app),
                     "gateway": self.host.start(Gateway(self.ear, "af_heart", vision.frame, self.brain.wipe).app),
                     "voice": self.host.start(VoiceServer(StubVoice(), "af_heart").app),
                     "vision": self.host.start(vision.app)}

    def lines(self, folder: Path) -> dict[str, Path]:
        folder.mkdir(parents=True, exist_ok=True)
        files = {}
        for index, (name, text) in enumerate(LINES.items()):
            seconds = 1.0 + 0.3 * index
            self.ear.by_tenths[round(seconds * 10)] = text
            files[name] = folder / f"{name}.wav"
            files[name].write_bytes(tone_wav(seconds))
        return files

    def stop(self) -> None:
        self.host.close()


class ModelOpenAmika:
    """The talk loop's stand-in as it runs in CI: a child process with the pinned free models (docs/TALK_LOOP.md)."""

    def __init__(self) -> None:
        import talkloop

        self._talkloop = talkloop
        self.standin = talkloop.StandIn().start()
        self.urls, self.info = self.standin.urls, self.standin.info

    def lines(self, _folder: Path) -> dict[str, Path]:
        """Sam's lines in the stand-in's second voice, made once per script (testkit/.cache/dayinlife-lines-<hash>)."""
        talkloop = self._talkloop
        digest = hashlib.sha256(json.dumps(LINES, sort_keys=True).encode()).hexdigest()[:12]
        folder = talkloop.CACHE / f"dayinlife-lines-{digest}"
        if not (folder / "lines.json").exists():
            folder.mkdir(parents=True, exist_ok=True)
            script = folder / "script.json"
            script.write_text(json.dumps(LINES), encoding="utf-8")
            subprocess.run([talkloop.standin_python(), "-m", "openamika_standin", "lines", str(folder), str(script)], cwd=TESTKIT,
                           check=True, timeout=900)
        return {name: folder / f"{name}.wav" for name in LINES}

    def stop(self) -> None:
        self.standin.stop()


# ------------------------------------------------------------------------------------------------ the devices
def driver_binary() -> Path:
    """The built Swift driver: DAY_IN_LIFE_SWIFT, or testkit/DayInLifeSwift/.build/debug/DayInLifeSwift."""
    given = os.environ.get("DAY_IN_LIFE_SWIFT")
    return Path(given) if given else DRIVER_DIR / ".build" / "debug" / "DayInLifeSwift"


class DriverError(RuntimeError):
    pass


class Devices:
    """The virtual Watch and iPhone: testkit/DayInLifeSwift (AmikaCore's logic) as a child process, one JSON command
    per line. `send` returns what the devices did."""

    def __init__(self, bridge_url: str, api_key: str, out_dir: Path, run: str, timeout_s: float = 65.0) -> None:
        binary = driver_binary()
        if not binary.exists():
            raise DriverError(f"the Swift driver is not built: swift build --package-path {DRIVER_DIR} (looked for {binary})")
        out_dir.mkdir(parents=True, exist_ok=True)
        env = {k: v for k, v in os.environ.items() if k.lower() not in ("http_proxy", "https_proxy", "all_proxy")}
        self.proc = subprocess.Popen([str(binary)], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1, env=env)
        self._command({"cmd": "init", "bridge_url": bridge_url, "api_key": api_key, "timezone": TIMEZONE, "timeout": timeout_s,
                       "out_dir": str(out_dir), "run": run, "lite_model": True})

    def _command(self, command: dict[str, Any]) -> list[dict[str, Any]]:
        assert self.proc.stdin is not None and self.proc.stdout is not None
        self.proc.stdin.write(json.dumps(command) + "\n")
        self.proc.stdin.flush()
        events = []
        while True:
            line = self.proc.stdout.readline()
            if not line:
                raise DriverError(f"the Swift driver stopped during {command.get('cmd')}")
            item = json.loads(line)
            if item.get("t") == "done":
                if not item.get("ok"):
                    raise DriverError(f"{command.get('cmd')}: {item.get('error')}")
                return events
            events.append(item)

    def send(self, cmd: str, now: datetime, **fields: Any) -> list[dict[str, Any]]:
        return self._command({"cmd": cmd, "now": now.timestamp(), **fields})

    def stop(self) -> None:
        if self.proc.poll() is None:
            try:
                assert self.proc.stdin is not None
                self.proc.stdin.write('{"cmd":"quit"}\n')
                self.proc.stdin.flush()
                self.proc.wait(10)
            except (OSError, subprocess.TimeoutExpired):
                self.proc.kill()


def photo_jpeg() -> bytes:
    """What the iPhone's camera "takes": a bright made-up picture (a gradient), as JPEG."""
    from PIL import Image

    y, x = np.mgrid[0:240, 0:320]
    pixels = np.stack([120 + x * 0.4, 140 + y * 0.4, 200 - x * 0.2], axis=-1).clip(0, 255).astype("uint8")
    out = io.BytesIO()
    Image.fromarray(pixels, "RGB").save(out, "JPEG", quality=80)
    return out.getvalue()


@dataclass
class Entry:
    """One line of the day's timeline: what a device did, or what happened to it."""

    at: datetime
    device: str  # watch | phone | world | bridge
    kind: str
    data: dict[str, Any] = field(default_factory=dict)


Timeline = list[Entry]
Listener = Callable[[Entry], None]

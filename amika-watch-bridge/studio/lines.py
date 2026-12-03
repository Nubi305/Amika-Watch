"""`amika-studio lines`: fixed lines made ahead of time in her own voice (D-69).

On an Intel Mac her CPU voice (Genie) is slower than speech (measured with a stand-in on GitHub's 4-core Intel runner:
1.5 to 3.8 s of computing per second of audio, about 5.4 GB of memory; docs/STUDIO.md), so live replies use Kokoro
and her own voice is kept for lines whose words are known beforehand. This job renders such lines once, into
`<out>/voice/lines/<sha256 of the text>.wav` (24 kHz mono PCM16) with `lines/index.json`; the Bridge plays a file
when the exact line is asked for (bridge/fallback_voice.py PremadeLines, the hourly clip) and otherwise speaks as
before. Built in: her five short acknowledgments ("Mm.", "Hmm.", "Okay.", "Let me think.", a Look's "Let me see."), made first, then the
hourly time line for every hour, as the iPhone words it in 12-hour and 24-hour form ("It's 3pm.", "It's 15:00.").
More with `--lines FILE` (one line per row: greetings, the wind-down).

Rules it keeps:
- one line at a time, through the same worker the Bridge uses;
- never while a Talk turn is running: the Bridge keeps `<out>/voice/talk.busy` while he talks to her; the job then
  stops the worker at once (a line in the making is dropped and made again later), frees its memory, and waits for
  QUIET_S without Talk before it goes on;
- it does not start, and stops between lines, when memory is short (LINES_MEMORY_GIB available to start; macOS
  memory pressure above normal stops it). `--force-memory` skips the start check only.
Run it again to go on: finished lines are kept. Nothing is uploaded; the files stay beside her voice (D-009).
"""
from __future__ import annotations

import base64
import hashlib
import io
import json
import os
import platform
import re
import shutil
import threading
import time
import wave
from pathlib import Path
from typing import Callable, Optional, Sequence

from .common import Out, StudioError, atomic_write_bytes, atomic_write_json, read_json

LINES_SCHEMA = "amika-premade-lines/1"
LINE_RATE = 24_000  # what the Bridge's clips use
LINES_MEMORY_GIB = 6.0  # to start: the measured 5.4 GB peak of the stand-in voice on the Intel runner, plus a little
TALK_MARKER = "talk.busy"
QUIET_S = 60.0  # no Talk for this long before the voice is loaded again
WAIT_TALK_S = 900.0  # how long the job waits for a quiet minute before it gives up (run it again later)
POLL_S = 0.5
MAX_LINE = 300  # as the hourly clip (bridge/hourly_voice.py MAX_TEXT)
LANGUAGES = ("English", "Japanese", "Chinese")


def normalise(text: str) -> str:
    return " ".join(str(text).split())


def line_key(text: str) -> str:
    """The file name of a line: SHA-256 of its text with runs of white space made one space. The Bridge computes the
    same (bridge/fallback_voice.py line_key)."""
    return hashlib.sha256(normalise(text).encode("utf-8")).hexdigest()


ACK_LINES = ["Mm.", "Hmm.", "Okay.", "Let me think.", "Let me see."]  # her short acknowledgments (the presence piece asks for these
# exact texts first on every turn), so they are made before anything else


def built_in_lines() -> list[str]:
    """What the job makes without being told: the acknowledgments first (heard on every turn), then the hourly lines."""
    return ACK_LINES + hourly_lines()


def hourly_lines() -> list[str]:
    """The hourly time line for each hour, as AmikaCore's TimeText.hourlyAnnouncement words it with no digest:
    "It's 12am." ... "It's 11pm." (12-hour) and "It's 00:00." ... "It's 23:00." (24-hour)."""
    twelve = [f"It's {12 if h % 12 == 0 else h % 12}{'am' if h < 12 else 'pm'}." for h in range(24)]
    return twelve + [f"It's {h:02d}:00." for h in range(24)]


def read_lines_file(path: Path) -> list[str]:
    """One line per row; empty rows and rows starting with # are skipped."""
    try:
        rows = Path(path).read_text(encoding="utf-8-sig").splitlines()
    except OSError as exc:
        raise StudioError(f"cannot read --lines {path}: {exc}") from exc
    lines = [normalise(r) for r in rows if r.strip() and not r.lstrip().startswith("#")]
    long = [line for line in lines if len(line) > MAX_LINE]
    if long:
        raise StudioError(f"--lines {path}: {len(long)} line(s) are longer than {MAX_LINE} characters")
    return lines


def _pid_alive(pid: int) -> bool:
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except (PermissionError, OSError):
        return True
    return True


def talk_running(folder: Path, pid_alive: Callable[[int], bool] = _pid_alive) -> bool:
    """True while the Bridge says a Talk turn is running: `talk.busy` in the voice folder, written by a Bridge
    process that is still alive (a marker left by a Bridge that crashed is ignored)."""
    marker = Path(folder) / TALK_MARKER
    try:
        pid = int(json.loads(marker.read_text(encoding="utf-8")).get("pid"))
    except (OSError, ValueError, TypeError, AttributeError):
        return False
    return pid_alive(pid)


def _run(argv: Sequence[str]) -> str:
    import subprocess

    return subprocess.run(list(argv), check=True, capture_output=True, text=True, timeout=10).stdout


def available_memory_gib(system: Optional[str] = None, run: Callable[[Sequence[str]], str] = _run,
                         meminfo: Path = Path("/proc/meminfo")) -> Optional[float]:
    """Memory a new process could use, in GiB. macOS: free + inactive + speculative + purgeable pages from `vm_stat`
    (what the system can hand out without swapping; an estimate). Linux: MemAvailable. None when it cannot be read."""
    system = system or platform.system()
    try:
        if system == "Darwin":
            text = run(["vm_stat"])
            size = int(re.search(r"page size of (\d+) bytes", text).group(1))  # type: ignore[union-attr]
            pages = sum(int(m.group(1)) for name in ("free", "inactive", "speculative", "purgeable")
                        if (m := re.search(rf"Pages {name}:\s+(\d+)", text)))
            return round(pages * size / (1 << 30), 2)
        if system == "Linux":
            m = re.search(r"MemAvailable:\s+(\d+) kB", Path(meminfo).read_text())
            return round(int(m.group(1)) / (1 << 20), 2) if m else None
    except Exception:  # noqa: BLE001 - no reading is not an error
        return None
    return None


def memory_pressure(system: Optional[str] = None, run: Callable[[Sequence[str]], str] = _run) -> Optional[str]:
    """macOS's own word on memory: normal, warn or critical (as bridge/mac_guard.py reads it). None elsewhere."""
    if (system or platform.system()) != "Darwin":
        return None
    try:
        return {1: "normal", 2: "warn", 4: "critical"}.get(int(run(["sysctl", "-n", "kern.memorystatus_vm_pressure_level"]).strip()))
    except Exception:  # noqa: BLE001
        return None


def to_line_wav(wav: bytes) -> tuple[bytes, float]:
    """The worker's WAV (32 kHz) as 24 kHz mono PCM16 WAV, and its length in seconds."""
    import numpy as np
    from scipy.signal import resample_poly

    with wave.open(io.BytesIO(wav)) as w:
        rate, ch = w.getframerate(), w.getnchannels()
        x = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2").astype(np.float64)
    if ch > 1:
        x = x.reshape(-1, ch).mean(axis=1)
    if rate != LINE_RATE:
        g = np.gcd(rate, LINE_RATE)
        x = resample_poly(x, LINE_RATE // g, rate // g)
    pcm = np.clip(np.round(x), -32768, 32767).astype("<i2").tobytes()
    buf = io.BytesIO()
    with wave.open(buf, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(LINE_RATE)
        w.writeframes(pcm)
    return buf.getvalue(), len(pcm) / 2 / LINE_RATE


def _voice_key(voice: dict, language: str) -> str:
    src = json.dumps([voice.get("source_sha256"), voice.get("genie_tts"), voice.get("reference_text"), language],
                     sort_keys=True, ensure_ascii=False)
    return hashlib.sha256(src.encode("utf-8")).hexdigest()[:16]


def _say_unless_talk(client, text: str, talking: Callable[[], bool], poll_s: float,
                     sleep: Callable[[float], None]) -> Optional[dict]:
    """One line from the worker. None when a Talk turn began meanwhile: the worker is then killed at once."""
    box: dict = {}

    def ask() -> None:
        try:
            box["answer"] = client.ask(cmd="say", text=text)
        except Exception as exc:  # noqa: BLE001 - reported by the caller
            box["error"] = exc

    t = threading.Thread(target=ask, daemon=True)
    t.start()
    while t.is_alive():
        if talking():
            client.proc.kill()
            t.join(10)
            return None
        sleep(poll_s)
    if "error" in box:
        raise box["error"]
    return box["answer"]


def run(out_dir: Path, out: Out, *, texts: Sequence[str], language: str = "English",
        worker_cmd: Optional[Sequence[str]] = None, force_memory: bool = False, dry_run: bool = False,
        quiet_s: float = QUIET_S, wait_talk_s: float = WAIT_TALK_S, poll_s: float = POLL_S,
        memory: Callable[[], Optional[float]] = available_memory_gib,
        pressure: Callable[[], Optional[str]] = memory_pressure,
        talking: Optional[Callable[[], bool]] = None, sleep: Callable[[float], None] = time.sleep,
        clock: Callable[[], float] = time.monotonic, client_factory: Optional[Callable] = None) -> dict:
    from .voice import WorkerClient, default_worker_cmd

    if language not in LANGUAGES:
        raise StudioError(f"--language must be one of {', '.join(LANGUAGES)}")
    folder = Path(out_dir) / "voice"
    voice_json = folder / "voice.json"
    if not voice_json.is_file():
        raise StudioError(f"{voice_json} is missing: run `amika-studio voice` first (her voice as ONNX).")
    voice = read_json(voice_json)
    wanted = list(dict.fromkeys(normalise(t) for t in texts if normalise(t)))
    lines_dir = folder / "lines"
    index_path = lines_dir / "index.json"
    key = _voice_key(voice, language)
    index = {"schema": LINES_SCHEMA, "voice_key": key, "language": language, "sample_rate": LINE_RATE, "lines": {}}
    if index_path.is_file():
        try:
            old = read_json(index_path)
        except (OSError, ValueError):
            old = {}
        if old.get("schema") == LINES_SCHEMA and old.get("voice_key") == key:
            index["lines"] = {k: v for k, v in dict(old.get("lines") or {}).items() if (lines_dir / f"{k}.wav").is_file()}
        elif lines_dir.is_dir():
            out.say("The voice or the language changed since these lines were made: making them again.")
            shutil.rmtree(lines_dir)
    todo = [t for t in wanted if line_key(t) not in index["lines"]]
    report = {"schema": "amika-lines-report/1", "language": language, "wanted": len(wanted),
              "already": len(wanted) - len(todo), "made": 0, "left": len(todo), "stopped": "", "seconds": []}
    out.say(f"Lines in her own voice: {len(wanted)} wanted, {report['already']} already made, {len(todo)} to make "
            f"({language}).")
    if dry_run:
        out.say("dry run: nothing rendered")
        report["stopped"] = "dry_run"
        return report
    if not todo:
        out.say("Nothing to do.")
        return report
    lines_voice = folder / "voice-lines.json"  # the same voice, speaking `language` (the reference keeps its own)
    atomic_write_json(lines_voice, {**voice, "text_language": language})
    is_talking = talking or (lambda: talk_running(folder))
    cmd = list(worker_cmd or default_worker_cmd())
    make_client = client_factory or (lambda: WorkerClient(cmd, lines_voice))
    client = None

    def stop_worker() -> None:
        nonlocal client
        if client is not None:
            client.close()
            client = None

    def totals() -> None:
        audio, took = sum(r["audio_s"] for r in report["seconds"]), sum(r["made_in_s"] for r in report["seconds"])
        report["audio_s"], report["made_in_s"] = round(audio, 1), round(took, 1)
        report["rtf_mean"] = round(took / audio, 2) if audio else None
        atomic_write_json(folder / "lines_report.json", report)

    def stop(reason: str, message: str) -> dict:
        stop_worker()
        report["stopped"], report["left"] = reason, len(todo) - report["made"]
        totals()
        out.say(message + " Run the same command again to go on: finished lines are kept.")
        return report

    try:
        i = 0
        while i < len(todo):
            text = todo[i]
            if is_talking():
                stop_worker()  # her memory and the CPU go back to the conversation at once
                out.say("  Talk is running: waiting for a quiet minute")
                waited_from, quiet_from = clock(), None
                while True:
                    if is_talking():
                        quiet_from = None
                    elif quiet_from is None:
                        quiet_from = clock()
                    elif clock() - quiet_from >= quiet_s:
                        break
                    if clock() - waited_from > wait_talk_s:
                        return stop("talk", "Stopped: Talk kept running.")
                    sleep(poll_s)
            if client is None:
                free = memory()
                if free is not None and free < LINES_MEMORY_GIB and not force_memory:
                    return stop("memory", f"Stopped: {free:.1f} GiB of memory is available and the voice needs about "
                                          f"{LINES_MEMORY_GIB:g} GiB (close other apps, or --force-memory).")
                t0 = clock()
                client = make_client()
                out.say(f"  voice loaded in {clock() - t0:.0f} s")
            else:
                level = pressure()
                if level in ("warn", "critical"):
                    return stop("memory", f"Stopped: macOS reports memory pressure ({level}).")
            t0 = clock()
            answer = _say_unless_talk(client, text, is_talking, poll_s, sleep)
            if answer is None:
                client = None  # killed: a Talk turn began; this line is made again after the quiet minute
                out.say("  Talk began: this line is dropped and made again later")
                continue
            if not answer.get("ok"):
                return stop("worker", f"Stopped: the voice could not say line {i + 1} ({answer.get('error')}).")
            wav, seconds = to_line_wav(base64.b64decode(answer["wav_base64"]))
            atomic_write_bytes(lines_dir / f"{line_key(text)}.wav", wav)
            index["lines"][line_key(text)] = {"seconds": round(seconds, 2)}
            atomic_write_json(index_path, index)
            report["made"] += 1
            report["seconds"].append({"audio_s": round(seconds, 2), "made_in_s": round(clock() - t0, 2)})
            out.say(f"  {report['made'] + report['already']}/{len(wanted)}: {seconds:.1f} s of audio in {clock() - t0:.1f} s")
            i += 1
    except StudioError as exc:
        return stop("worker", f"Stopped: {exc}")
    finally:
        stop_worker()
    report["left"] = 0
    totals()
    out.say(f"Done: {len(index['lines'])} lines in {lines_dir} ({report['audio_s']} s of audio made in "
            f"{report['made_in_s']} s). The Bridge plays them when the exact line is asked for.")
    return report

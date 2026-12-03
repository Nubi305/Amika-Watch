"""Measure a CPU voice on this computer: Genie (her fallback voice, D-32/D-63) and Kokoro ONNX, with stand-ins only.

    python -m studio.measure_voice reference --folder F [--language Japanese]   # synthetic reference clip + voice.json
    python -m studio.measure_voice convert --folder F --ckpt X.ckpt --pth X.pth --python VENV_PYTHON --out r.json
    python -m studio.measure_voice genie --folder F --python VENV_PYTHON --out r.json [--texts hourly]
    python -m studio.measure_voice kokoro --model kokoro.onnx --voices voices.bin --out r.json  # in a kokoro-onnx venv
    (--texts hourly: typical hourly lines instead of replies, with `start_ahead`: how far before its hour to start)
    python -m studio.measure_voice beside --studio-out OUT --model gemma3:4b --out r.json  # lines job beside Ollama

What it reports for two-sentence replies: seconds to load, time to the first audio, real-time factor (seconds of
computing per second of audio: under 1 is faster than speech) and the process's peak memory. .github/workflows/
studio-mac-measure.yml runs it on an Intel macOS runner with an openly licensed base model and a synthetic reference
(source-filter vowels): never the user's voice (D-009). Nothing here is used by the Bridge.
"""
from __future__ import annotations

import argparse
import asyncio
import json
import platform
import re
import shutil
import subprocess
import sys
import time
import wave
from pathlib import Path
from typing import Optional, Sequence

REPLIES = {  # two sentences each, the length of a short spoken reply
    "Japanese": ["おかえり。今日はどうだった？", "大丈夫だよ。ずっとそばにいるからね。", "もうこんな時間だね。そろそろ休もうか。"],
    "English": ["Welcome back. How was your day?", "It's okay. I'm right here with you.",
                "It's getting late. Shall we get some rest?"],
}
# Typical hourly lines (own-voice brief), as the iPhone composes them: the time (TimeText) and the Bridge's digest line
# (bridge/triage.py summary_line). Made-up names: never anyone's real mail.
HOURLY = ["It's 3pm. You have 2 that need you: Sarah about dinner, Mike about the code review.",
          "It's 10am. You have 1 that needs you: Priya about the invoice.",
          "It's 4pm. All caught up. Nothing needs you.",
          "It's 11am. You have 3 that need you: Dana about Friday, Leo about the lease, Sam about lunch."]
REFERENCE_LINES = ["ああああああ。", "いいいいいい。", "ええええええ。"]  # what the synthetic reference "says"
TIME_TOOL = "/usr/bin/time"


def peak_rss_mib(time_output: str) -> Optional[float]:
    """Peak resident memory in MiB from `/usr/bin/time -l` (macOS: bytes) or `/usr/bin/time -v` (GNU: kbytes)."""
    m = re.search(r"Maximum resident set size \(kbytes\):\s*(\d+)", time_output)
    if m:
        return round(int(m.group(1)) / 1024, 1)
    m = re.search(r"(\d+)\s+maximum resident set size", time_output)
    if m:
        return round(int(m.group(1)) / (1 << 20), 1)
    return None


def timed(cmd: Sequence[str], time_file: Path, system: Optional[str] = None) -> list[str]:
    """`cmd` wrapped so the OS writes its peak memory to time_file (the worker's own stderr lands there too).
    Arguments added after the result are passed on to cmd."""
    flag = "-l" if (system or platform.system()) == "Darwin" else "-v"
    if not Path(TIME_TOOL).is_file():
        return list(cmd)
    return ["/bin/sh", "-c", f'exec {TIME_TOOL} {flag} "$@" 2>"{time_file}"', "sh", *cmd]


def summarise(rows: Sequence[dict]) -> dict:
    """Mean and range over the lines that worked; the first line is also given alone (it is the slowest: caches)."""
    good = [r for r in rows if r.get("ok")]
    if not good:
        return {"lines_ok": 0, "lines": len(rows)}
    first = [r["first_audio_s"] for r in good]
    rtf = [r["rtf"] for r in good]
    return {"lines_ok": len(good), "lines": len(rows),
            "first_audio_s": {"first_line": first[0], "mean": round(sum(first) / len(first), 2),
                              "min": min(first), "max": max(first)},
            "rtf": {"mean": round(sum(rtf) / len(rtf), 2), "min": min(rtf), "max": max(rtf)}}


def row(text: str, first_s: float, total_s: float, audio_s: float) -> dict:
    return {"ok": True, "text": text, "first_audio_s": round(first_s, 2), "synth_s": round(total_s, 2),
            "audio_s": round(audio_s, 2), "rtf": round(total_s / audio_s, 2) if audio_s else None}


def machine() -> dict:
    return {"system": platform.system(), "machine": platform.machine(), "python": platform.python_version()}


def write_reference(folder: Path, language: str) -> Path:
    """A synthetic reference clip (not a voice) and the voice.json the worker loads."""
    from .lipsync import synthetic_voice
    from .pins import GENIE_TTS_VERSION
    from .voice import VOICE_SCHEMA

    speak = synthetic_voice()
    with wave.open(str(folder / "reference.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(24_000)
        w.writeframes(b"".join(speak(line) for line in REFERENCE_LINES))
    voice = {"schema": VOICE_SCHEMA, "character": "stand-in", "language": language, "onnx_dir": "onnx",
             "genie_data": "GenieData", "reference_audio": "reference.wav", "reference_text": "".join(REFERENCE_LINES),
             "genie_tts": GENIE_TTS_VERSION, "sample_rate": 32000}
    path = folder / f"voice-{language}.json"
    path.write_text(json.dumps(voice, ensure_ascii=False, indent=1), encoding="utf-8")
    return path


def measure_convert(folder: Path, ckpt: Path, pth: Path, python: str) -> dict:
    from .voice import worker_env

    out_dir, time_file = folder / "onnx", folder / "convert.time.txt"
    if out_dir.exists():
        shutil.rmtree(out_dir)
    t0 = time.perf_counter()
    r = subprocess.run([*timed([python, "-m", "studio.genie_worker"], time_file), "convert", "--ckpt", str(ckpt),
                        "--pth", str(pth), "--out", str(out_dir), "--data", str(folder / "GenieData")],
                       cwd=folder, env=worker_env(), capture_output=True, text=True, encoding="utf-8", errors="replace")
    seconds = time.perf_counter() - t0
    log = time_file.read_text(encoding="utf-8", errors="replace") if time_file.is_file() else r.stderr
    files = {p.name: p.stat().st_size for p in sorted(out_dir.glob("*")) if p.is_file()} if out_dir.is_dir() else {}
    return {"what": "genie convert", **machine(), "ok": r.returncode == 0 and bool(files), "seconds": round(seconds, 1),
            "peak_rss_mib": peak_rss_mib(log), "files": files, "log_tail": log.strip().splitlines()[-25:],
            "stdout_tail": r.stdout.strip().splitlines()[-3:]}


def lines_for(language: str, texts: str = "replies") -> list[str]:
    """The lines to time: two-sentence replies in `language`, or the typical hourly lines (English)."""
    return HOURLY if texts == "hourly" else REPLIES[language]


def ahead(result: dict, margin: float = 1.5) -> Optional[dict]:
    """How far before its hour a line must start to be ready, from the slowest hourly line measured: its whole render
    time (and the worker's load, for a cold start), times `margin` for a runner that varies about twofold (D-69)."""
    good = [r for r in result.get("rows") or [] if r.get("ok")]
    if not good:
        return None
    worst = max(r["synth_s"] for r in good)
    return {"slowest_line_s": worst, "warm_start_s": round(worst * margin, 1),
            "cold_start_s": round((worst + float(result.get("load_s") or 0)) * margin, 1), "margin": margin}


def measure_genie(folder: Path, python: str, language: str, timeout_s: float = 600.0, texts: str = "replies") -> dict:
    from .common import StudioError
    from .voice import WorkerClient

    voice_json = write_reference(folder, language)
    time_file = folder / f"serve-{language}.time.txt"
    result: dict = {"what": "genie speak", "language": language, "texts": texts, **machine()}
    t0 = time.perf_counter()
    try:
        client = WorkerClient(timed([python, "-m", "studio.genie_worker"], time_file), voice_json, timeout_s=timeout_s)
    except StudioError as exc:
        log = time_file.read_text(encoding="utf-8", errors="replace") if time_file.is_file() else ""
        return {**result, "ok": False, "error": str(exc), "log_tail": log.strip().splitlines()[-25:]}
    result["load_s"] = round(time.perf_counter() - t0, 1)
    rows = []
    try:
        for text in lines_for(language, texts):
            a = client.ask(cmd="say", text=text)
            rows.append(row(text, a["first_chunk_ms"] / 1000, a["synth_ms"] / 1000, a["seconds"]) if a.get("ok")
                        else {"ok": False, "text": text, "error": a.get("error")})
    except StudioError as exc:
        result["error"] = str(exc)
    finally:
        client.close()
    log = time_file.read_text(encoding="utf-8", errors="replace") if time_file.is_file() else ""
    out = {**result, "ok": any(r.get("ok") for r in rows), "rows": rows, **summarise(rows),
           "peak_rss_mib": peak_rss_mib(log), "log_tail": log.strip().splitlines()[-8:]}
    if texts == "hourly":
        out["start_ahead"] = ahead(out)
    return out


def measure_kokoro(model: Path, voices: Path, voice: str = "af_heart", texts: str = "replies") -> dict:
    """Runs inside a venv that has kokoro-onnx. Streams, so the first audio is the first sentence."""
    import resource

    from kokoro_onnx import Kokoro

    t0 = time.perf_counter()
    kokoro = Kokoro(str(model), str(voices))
    load_s = time.perf_counter() - t0

    async def say(text: str) -> dict:
        start = time.perf_counter()
        first, samples, rate = None, 0, 24_000
        async for chunk, rate in kokoro.create_stream(text, voice=voice, speed=1.0, lang="en-us"):
            first = first or time.perf_counter()
            samples += len(chunk)
        end = time.perf_counter()
        if not samples or first is None:
            return {"ok": False, "text": text, "error": "no_audio"}
        return row(text, first - start, end - start, samples / rate)

    rows = [asyncio.run(say(text)) for text in lines_for("English", texts)]
    peak = resource.getrusage(resource.RUSAGE_SELF).ru_maxrss
    peak_mib = peak / (1 << 20) if platform.system() == "Darwin" else peak / 1024  # bytes on macOS, kbytes on Linux
    out = {"what": "kokoro-onnx speak", "language": "English", "texts": texts, "voice": voice, "model": model.name,
           "model_bytes": model.stat().st_size, **machine(), "ok": any(r.get("ok") for r in rows),
           "load_s": round(load_s, 1), "rows": rows, **summarise(rows), "peak_rss_mib": round(peak_mib, 1)}
    if texts == "hourly":
        out["start_ahead"] = ahead(out)
    return out


OLLAMA_URL = "http://127.0.0.1:11434"
BESIDE_PROMPT = "Tell me in three sentences how your day was."


def tokens_per_s(answer: dict) -> Optional[float]:
    """Ollama's own count for one answer: tokens made per second of making them (eval_duration is nanoseconds)."""
    try:
        return round(answer["eval_count"] / (answer["eval_duration"] / 1e9), 2)
    except (KeyError, TypeError, ZeroDivisionError):
        return None


def ask_ollama(model: str, url: str = OLLAMA_URL, timeout_s: float = 600.0) -> dict:
    import urllib.request

    body = json.dumps({"model": model, "prompt": BESIDE_PROMPT, "stream": False, "keep_alive": "30m",
                       "options": {"num_predict": 80, "temperature": 0, "seed": 1}}).encode()
    t0 = time.perf_counter()
    req = urllib.request.Request(url + "/api/generate", data=body, headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=timeout_s) as r:
        answer = json.loads(r.read())
    return {"tokens_per_s": tokens_per_s(answer), "tokens": answer.get("eval_count"),
            "wall_s": round(time.perf_counter() - t0, 1)}


def rss_mib(ps_output: str) -> dict:
    """From `ps -axo rss=,command=` (rss in KiB): MiB held by the Genie worker and by Ollama (server and runner)."""
    found = {"genie": 0.0, "ollama": 0.0}
    for line in ps_output.splitlines():
        parts = line.split(None, 1)
        if len(parts) != 2 or not parts[0].isdigit():
            continue
        if "studio.genie_worker" in parts[1]:
            found["genie"] += int(parts[0]) / 1024
        elif "ollama" in parts[1]:
            found["ollama"] += int(parts[0]) / 1024
    return {k: round(v, 1) for k, v in found.items()}


def _mean(values: Sequence[Optional[float]]) -> Optional[float]:
    good = [v for v in values if v is not None]
    return round(sum(good) / len(good), 2) if good else None


def measure_beside(studio_out: Path, model: str, url: str = OLLAMA_URL, job_timeout_s: float = 1500.0) -> dict:
    """Her CPU voice beside the brain's model: `amika-studio lines` runs while the model stays loaded in Ollama.
    Reports whether the job's memory guard stopped it, the peak memory of both, the least memory left, and the
    model's tokens per second without and with the job rendering. No Bridge runs here, so nothing pauses the job:
    this is the contention the talk.busy rule exists to avoid."""
    import subprocess
    import threading

    from . import lines

    folder = Path(studio_out) / "voice"
    result: dict = {"what": "genie beside ollama", "model": model, **machine()}
    alone = [ask_ollama(model, url) for _ in range(3)]  # the first loads the model
    result["ollama_alone"] = {"runs": alone, "tokens_per_s": _mean([a["tokens_per_s"] for a in alone[1:]])}
    result["available_gib_before"] = lines.available_memory_gib()
    result["pressure_before"] = lines.memory_pressure()
    peak = {"genie": 0.0, "ollama": 0.0, "least_available_gib": None, "worst_pressure": None, "swap": ""}
    done = threading.Event()

    def sample() -> None:
        order = {None: 0, "normal": 1, "warn": 2, "critical": 3}
        while not done.wait(1.0):
            try:
                now = rss_mib(subprocess.run(["ps", "-axo", "rss=,command="], capture_output=True, text=True, timeout=10).stdout)
            except Exception:  # noqa: BLE001
                continue
            peak["genie"], peak["ollama"] = max(peak["genie"], now["genie"]), max(peak["ollama"], now["ollama"])
            free, level = lines.available_memory_gib(), lines.memory_pressure()
            if free is not None and (peak["least_available_gib"] is None or free < peak["least_available_gib"]):
                peak["least_available_gib"] = free
            if order.get(level, 0) > order.get(peak["worst_pressure"], 0):
                peak["worst_pressure"] = level
            try:
                peak["swap"] = subprocess.run(["sysctl", "-n", "vm.swapusage"], capture_output=True, text=True, timeout=5).stdout.strip()
            except Exception:  # noqa: BLE001
                pass

    def job(extra: Sequence[str], log: Path) -> tuple[dict, list]:
        during: list = []
        with open(log, "w", encoding="utf-8") as f:
            proc = subprocess.Popen([sys.executable, "-m", "studio", "--out", str(studio_out), *extra, "lines"],
                                    cwd=Path(__file__).resolve().parent.parent, stdout=f, stderr=subprocess.STDOUT)
            t0 = time.perf_counter()
            while proc.poll() is None and time.perf_counter() - t0 < job_timeout_s:
                text = log.read_text(encoding="utf-8", errors="replace")
                if len(during) < 2 and "voice loaded" in text and " s of audio in " in text:
                    during.append(ask_ollama(model, url))  # the model answers while a line is being made
                else:
                    time.sleep(1.0)
            if proc.poll() is None:
                proc.kill()
            proc.wait()
        report = json.loads((folder / "lines_report.json").read_text(encoding="utf-8")) if (folder / "lines_report.json").is_file() else {}
        return report, during

    threading.Thread(target=sample, daemon=True).start()
    try:
        shutil.rmtree(folder / "lines", ignore_errors=True)
        report, during = job([], folder / "beside.log")
        result["guard_stopped_the_job"] = report.get("stopped") == "memory"
        result["first_run"] = {k: report.get(k) for k in ("stopped", "made", "left", "audio_s", "made_in_s", "rtf_mean")}
        if result["guard_stopped_the_job"]:
            report, during = job(["--force-memory"], folder / "beside-forced.log")
            result["forced_run"] = {k: report.get(k) for k in ("stopped", "made", "left", "audio_s", "made_in_s", "rtf_mean")}
    finally:
        done.set()
    result["ollama_during_render"] = {"runs": during, "tokens_per_s": _mean([a["tokens_per_s"] for a in during])}
    result["peak_rss_mib"] = {"genie": peak["genie"], "ollama": peak["ollama"]}
    result["least_available_gib"], result["worst_pressure"], result["swap"] = peak["least_available_gib"], peak["worst_pressure"], peak["swap"]
    result["log_tail"] = (folder / "beside.log").read_text(encoding="utf-8", errors="replace").strip().splitlines()[-6:]
    result["ok"] = bool(during) and peak["genie"] > 0
    return result


def main(argv: Optional[Sequence[str]] = None) -> int:
    p = argparse.ArgumentParser(prog="measure_voice")
    sub = p.add_subparsers(dest="cmd", required=True)
    for name in ("reference", "convert", "genie"):
        s = sub.add_parser(name)
        s.add_argument("--folder", required=True, type=Path)
        s.add_argument("--language", default="Japanese", choices=sorted(REPLIES))
        if name == "genie":
            s.add_argument("--texts", default="replies", choices=("replies", "hourly"))
        if name != "reference":
            s.add_argument("--python", required=True)
            s.add_argument("--out", required=True, type=Path)
        if name == "convert":
            s.add_argument("--ckpt", required=True, type=Path)
            s.add_argument("--pth", required=True, type=Path)
    k = sub.add_parser("kokoro")
    k.add_argument("--model", required=True, type=Path)
    k.add_argument("--voices", required=True, type=Path)
    k.add_argument("--voice", default="af_heart")
    k.add_argument("--texts", default="replies", choices=("replies", "hourly"))
    k.add_argument("--out", required=True, type=Path)
    b = sub.add_parser("beside")
    b.add_argument("--studio-out", required=True, type=Path)
    b.add_argument("--model", default="gemma3:4b")
    b.add_argument("--out", required=True, type=Path)
    args = p.parse_args(argv)
    if args.cmd == "reference":
        print(write_reference(args.folder, args.language))
        return 0
    if args.cmd == "convert":
        result = measure_convert(args.folder, args.ckpt, args.pth, args.python)
    elif args.cmd == "beside":
        result = measure_beside(args.studio_out, args.model)
    elif args.cmd == "genie":
        result = measure_genie(args.folder, args.python, args.language, texts=args.texts)
    else:
        result = measure_kokoro(args.model, args.voices, args.voice, texts=args.texts)
    args.out.write_text(json.dumps(result, ensure_ascii=False, indent=1), encoding="utf-8")
    print(json.dumps(result, ensure_ascii=False, indent=1))
    return 0 if result.get("ok") else 1


if __name__ == "__main__":
    sys.exit(main())

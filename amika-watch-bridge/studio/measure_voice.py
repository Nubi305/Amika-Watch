"""Measure a CPU voice on this computer: Genie (her fallback voice, D-32/D-63) and Kokoro ONNX, with stand-ins only.

    python -m studio.measure_voice reference --folder F [--language Japanese]   # synthetic reference clip + voice.json
    python -m studio.measure_voice convert --folder F --ckpt X.ckpt --pth X.pth --python VENV_PYTHON --out r.json
    python -m studio.measure_voice genie --folder F --python VENV_PYTHON --out r.json
    python -m studio.measure_voice kokoro --model kokoro.onnx --voices voices.bin --out r.json  # in a kokoro-onnx venv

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


def measure_genie(folder: Path, python: str, language: str, timeout_s: float = 600.0) -> dict:
    from .common import StudioError
    from .voice import WorkerClient

    voice_json = write_reference(folder, language)
    time_file = folder / f"serve-{language}.time.txt"
    result: dict = {"what": "genie speak", "language": language, **machine()}
    t0 = time.perf_counter()
    try:
        client = WorkerClient(timed([python, "-m", "studio.genie_worker"], time_file), voice_json, timeout_s=timeout_s)
    except StudioError as exc:
        log = time_file.read_text(encoding="utf-8", errors="replace") if time_file.is_file() else ""
        return {**result, "ok": False, "error": str(exc), "log_tail": log.strip().splitlines()[-25:]}
    result["load_s"] = round(time.perf_counter() - t0, 1)
    rows = []
    try:
        for text in REPLIES[language]:
            a = client.ask(cmd="say", text=text)
            rows.append(row(text, a["first_chunk_ms"] / 1000, a["synth_ms"] / 1000, a["seconds"]) if a.get("ok")
                        else {"ok": False, "text": text, "error": a.get("error")})
    except StudioError as exc:
        result["error"] = str(exc)
    finally:
        client.close()
    log = time_file.read_text(encoding="utf-8", errors="replace") if time_file.is_file() else ""
    return {**result, "ok": any(r.get("ok") for r in rows), "rows": rows, **summarise(rows),
            "peak_rss_mib": peak_rss_mib(log), "log_tail": log.strip().splitlines()[-8:]}


def measure_kokoro(model: Path, voices: Path, voice: str = "af_heart") -> dict:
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

    rows = [asyncio.run(say(text)) for text in REPLIES["English"]]
    peak = resource.getrusage(resource.RUSAGE_SELF).ru_maxrss
    peak_mib = peak / (1 << 20) if platform.system() == "Darwin" else peak / 1024  # bytes on macOS, kbytes on Linux
    return {"what": "kokoro-onnx speak", "language": "English", "voice": voice, "model": model.name,
            "model_bytes": model.stat().st_size, **machine(), "ok": any(r.get("ok") for r in rows),
            "load_s": round(load_s, 1), "rows": rows, **summarise(rows), "peak_rss_mib": round(peak_mib, 1)}


def main(argv: Optional[Sequence[str]] = None) -> int:
    p = argparse.ArgumentParser(prog="measure_voice")
    sub = p.add_subparsers(dest="cmd", required=True)
    for name in ("reference", "convert", "genie"):
        s = sub.add_parser(name)
        s.add_argument("--folder", required=True, type=Path)
        s.add_argument("--language", default="Japanese", choices=sorted(REPLIES))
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
    k.add_argument("--out", required=True, type=Path)
    args = p.parse_args(argv)
    if args.cmd == "reference":
        print(write_reference(args.folder, args.language))
        return 0
    if args.cmd == "convert":
        result = measure_convert(args.folder, args.ckpt, args.pth, args.python)
    elif args.cmd == "genie":
        result = measure_genie(args.folder, args.python, args.language)
    else:
        result = measure_kokoro(args.model, args.voices, args.voice)
    args.out.write_text(json.dumps(result, ensure_ascii=False, indent=1), encoding="utf-8")
    print(json.dumps(result, ensure_ascii=False, indent=1))
    return 0 if result.get("ok") else 1


if __name__ == "__main__":
    sys.exit(main())

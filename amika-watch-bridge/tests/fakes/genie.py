"""A fake of studio/genie_worker.py for tests: same JSON-lines protocol, no genie_tts, no model.

Run as `<python> fake_genie.py [-m studio.genie_worker] convert|serve ...` through `fake_python(tmp_path)`, which
writes an executable that stands in for the voice venv's python. Behaviour switches (environment):
FAKE_GENIE_FAIL=1 every `say` fails; FAKE_GENIE_HANG=1 `say` never answers; FAKE_GENIE_DIE_AFTER=n the process exits
after n answers; FAKE_GENIE_NOT_READY=1 it never says ready; FAKE_GENIE_READY_DELAY=s it loads for s seconds;
FAKE_GENIE_SAY_DELAY=s each `say` takes s seconds (her CPU voice slower than speech); FAKE_GENIE_CONVERT_FAIL=1 conversion fails.
`say` answers a 32 kHz mono tone whose length follows the text (0.1 s + 0.05 s per character); at 220 Hz, or at
330 Hz when the request names its own reference clip (which must be a file in the voice folder, else the answer is
{"ok": false, "error": "ValueError"}).
"""
from __future__ import annotations

import base64
import io
import json
import math
import os
import struct
import sys
import time
import wave
from pathlib import Path

RATE = 32_000


def tone(seconds: float, freq: float = 220.0) -> bytes:
    n = int(RATE * seconds)
    pcm = struct.pack(f"<{n}h", *(int(8000 * math.sin(2 * math.pi * freq * i / RATE)) for i in range(n)))
    buf = io.BytesIO()
    with wave.open(buf, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm)
    return buf.getvalue()


def main(argv: list[str]) -> int:
    if argv[:2] == ["-m", "studio.genie_worker"]:
        argv = argv[2:]
    cmd = argv[0]
    opts = dict(zip(argv[1::2], argv[2::2]))
    if cmd == "convert":
        if os.environ.get("FAKE_GENIE_CONVERT_FAIL"):
            print("Traceback: conversion failed", file=sys.stderr)
            return 1
        out = Path(opts["--out"])
        out.mkdir(parents=True, exist_ok=True)
        for name in ("t2s_encoder_fp32.onnx", "vits_fp32.onnx", "prompt_encoder_fp32.onnx"):
            (out / name).write_bytes(b"fake onnx " + name.encode() + Path(opts["--pth"]).read_bytes()[:16])
        print(json.dumps({"ok": True, "files": sorted(p.name for p in out.iterdir())}), flush=True)
        return 0
    Path("Cache").mkdir(exist_ok=True)  # as Genie does, in its working directory
    voice = json.loads(Path(opts["--voice"]).read_text())
    assert voice["schema"] == "amika-fallback-voice/1"
    if os.environ.get("FAKE_GENIE_NOT_READY"):
        time.sleep(60)
        return 1
    time.sleep(float(os.environ.get("FAKE_GENIE_READY_DELAY") or 0))
    print(json.dumps({"ready": True}), flush=True)
    answered = 0
    die_after = int(os.environ.get("FAKE_GENIE_DIE_AFTER") or 0)
    for line in sys.stdin:
        req = json.loads(line)
        rid = req.get("id")
        if req.get("cmd") == "say":
            if os.environ.get("FAKE_GENIE_HANG"):
                time.sleep(60)
            time.sleep(float(os.environ.get("FAKE_GENIE_SAY_DELAY") or 0))
            ref = req.get("reference")
            if os.environ.get("FAKE_GENIE_FAIL"):
                ans = {"ok": False, "error": "RuntimeError"}
            elif ref is not None and not (isinstance(ref, dict) and Path(str(ref.get("audio") or "")).is_file()):
                ans = {"ok": False, "error": "ValueError"}
            else:
                seconds = 0.1 + 0.05 * len(req["text"])
                ans = {"ok": True, "wav_base64": base64.b64encode(tone(seconds, 330.0 if ref else 220.0)).decode(), "sample_rate": RATE,
                       "first_chunk_ms": 40, "synth_ms": int(seconds * 300), "seconds": seconds}
        elif req.get("cmd") == "embed":
            data = base64.b64decode(req["wav_base64"])
            ans = {"ok": True, "embedding": [1.0, 0.5, (len(data) % 7) / 7.0]}
        else:
            ans = {"ok": True}
        print(json.dumps({"id": rid, **ans}), flush=True)
        answered += 1
        if die_after and answered >= die_after:
            return 0
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))


def fake_python(folder: Path) -> Path:
    """An executable that stands in for the voice venv's python: it runs this fake whatever module it is given."""
    folder.mkdir(parents=True, exist_ok=True)
    exe = folder / "fake-voice-python"
    exe.write_text(f"#!{sys.executable}\nimport runpy, sys\nsys.argv = [{str(Path(__file__))!r}] + sys.argv[1:]\n"
                   f"runpy.run_path({str(Path(__file__))!r}, run_name='__main__')\n")
    exe.chmod(0o755)
    return exe

"""The Genie-TTS worker: the only code that imports genie_tts. It runs in the studio's voice venv (requirements-voice.txt),
never in the Bridge's, so the Bridge gains no onnxruntime/torch dependency and a crash here cannot take it down.

    python -m studio.genie_worker convert --ckpt X.ckpt --pth X.pth --out DIR --data GenieData
    python -m studio.genie_worker serve --voice voice.json

`serve` speaks JSON lines: one request per line on stdin, one answer per line on stdout.
    {"id": "1", "cmd": "say", "text": "...", "language": "ja"}  -> {"id": "1", "ok": true, "wav_base64": ...,
                                                                     "first_chunk_ms": .., "synth_ms": .., "seconds": ..}
    {"id": "2", "cmd": "embed", "wav_base64": ...}              -> {"id": "2", "ok": true, "embedding": [...]}
    {"id": "3", "cmd": "ping"}                                   -> {"id": "3", "ok": true}
It writes {"ready": true} once the model is loaded. Logs go to stderr only.

GENIE_DATA_DIR is set to the pinned resource pack BEFORE genie_tts is imported: unset, genie_tts asks on stdin whether
to download an unpinned copy from Hugging Face (Core/Resources.py), which a worker must never do.
"""
from __future__ import annotations

import argparse
import asyncio
import base64
import io
import json
import os
import sys
import time
import wave
from pathlib import Path

GENIE_RATE = 32_000  # Genie's TTSPlayer: 32 kHz mono PCM16 chunks


def _wav(pcm: bytes, rate: int = GENIE_RATE) -> bytes:
    buf = io.BytesIO()
    with wave.open(buf, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(pcm)
    return buf.getvalue()


def _import_genie(data_dir: str):
    os.environ["GENIE_DATA_DIR"] = str(data_dir)
    os.environ.setdefault("HF_HUB_OFFLINE", "1")  # belt and braces: no hub fetches from inside genie_tts
    import genie_tts  # noqa: PLC0415

    return genie_tts


def convert(args: argparse.Namespace) -> int:
    genie = _import_genie(args.data)
    genie.convert_to_onnx(torch_ckpt_path=args.ckpt, torch_pth_path=args.pth, output_dir=args.out)
    made = sorted(p.name for p in Path(args.out).glob("*") if p.is_file())
    if not made:
        print(json.dumps({"ok": False, "error": "conversion wrote no files"}), flush=True)
        return 1
    print(json.dumps({"ok": True, "files": made}), flush=True)
    return 0


async def serve(args: argparse.Namespace) -> int:
    voice = json.loads(Path(args.voice).read_text(encoding="utf-8"))
    base = Path(args.voice).parent
    genie = _import_genie(str(base / voice["genie_data"]))
    name = "amika"
    # `text_language` (studio/lines.py): what she is to say, when it is not the language of her reference clip.
    genie.load_character(character_name=name, onnx_model_dir=str(base / voice["onnx_dir"]),
                         language=voice.get("text_language") or voice["language"])
    genie.set_reference_audio(character_name=name, audio_path=str(base / voice["reference_audio"]),
                              audio_text=voice["reference_text"], language=voice["language"])
    print(json.dumps({"ready": True}), flush=True)
    loop = asyncio.get_running_loop()
    while True:
        line = await loop.run_in_executor(None, sys.stdin.readline)
        if not line:
            return 0
        try:
            req = json.loads(line)
        except ValueError:
            print(json.dumps({"ok": False, "error": "bad_request"}), flush=True)
            continue
        rid = req.get("id")
        try:
            if req.get("cmd") == "ping":
                answer = {"ok": True}
            elif req.get("cmd") == "say":
                answer = await _say(genie, name, str(req.get("text") or ""))
            elif req.get("cmd") == "embed":
                answer = _embed(base64.b64decode(req["wav_base64"]))
            else:
                answer = {"ok": False, "error": "unknown_cmd"}
        except Exception as exc:  # noqa: BLE001 - one bad line must not end the worker
            answer = {"ok": False, "error": type(exc).__name__}
        print(json.dumps({"id": rid, **answer}), flush=True)


async def _say(genie, name: str, text: str) -> dict:
    if not text.strip():
        return {"ok": False, "error": "empty_text"}
    start = time.perf_counter()
    first = None
    chunks = []
    async for chunk in genie.tts_async(character_name=name, text=text, play=False, split_sentence=True):
        if first is None:
            first = time.perf_counter()
        chunks.append(chunk)
    pcm = b"".join(chunks)
    if not pcm:
        return {"ok": False, "error": "no_audio"}
    end = time.perf_counter()
    return {"ok": True, "wav_base64": base64.b64encode(_wav(pcm)).decode(), "sample_rate": GENIE_RATE,
            "first_chunk_ms": round((first - start) * 1000), "synth_ms": round((end - start) * 1000),
            "seconds": round(len(pcm) / 2 / GENIE_RATE, 3)}


def _embed(wav: bytes) -> dict:
    """Genie's own speaker-verification model (GenieData/speaker_encoder.onnx, the ERes2NetV2 embedding GPT-SoVITS
    v2Pro uses) on 16 kHz audio: the vector the studio compares for speaker similarity."""
    import numpy as np
    import soxr
    from genie_tts.ModelManager import model_manager

    with wave.open(io.BytesIO(wav)) as w:
        rate, ch = w.getframerate(), w.getnchannels()
        x = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2").astype(np.float32) / 32768.0
    if ch > 1:
        x = x.reshape(-1, ch).mean(axis=1)
    x16 = soxr.resample(x, rate, 16000, quality="hq").astype(np.float32)[None, :]
    if not model_manager.load_sv_model():
        return {"ok": False, "error": "sv_model"}
    emb = model_manager.speaker_verification_model.run(None, {"waveform": x16})[0]
    return {"ok": True, "embedding": [float(v) for v in np.asarray(emb).reshape(-1)]}


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(prog="genie_worker")
    sub = p.add_subparsers(dest="cmd", required=True)
    c = sub.add_parser("convert")
    c.add_argument("--ckpt", required=True)
    c.add_argument("--pth", required=True)
    c.add_argument("--out", required=True)
    c.add_argument("--data", required=True)
    s = sub.add_parser("serve")
    s.add_argument("--voice", required=True)
    args = p.parse_args(argv)
    if args.cmd == "convert":
        return convert(args)
    return asyncio.run(serve(args))


if __name__ == "__main__":
    sys.exit(main())

"""python -m openamika_standin serve   -> brain :5202, gateway :53000, voice :8002, vision :8014 (127.0.0.1)
python -m openamika_standin judge   -> the evals' judge model on :8090 (POST /generate)
python -m openamika_standin lines OUT [SCRIPT] -> the test's user lines, spoken by a second voice, as 24 kHz mono
                                        WAV files plus OUT/lines.json ({name: text}). SCRIPT: a JSON file {name: text}
                                        to speak instead of the talk loop's own lines (the day-in-life run's).

`serve` loads every model first, then prints one line `READY {json of URLs and model names}` to stdout.
"""
from __future__ import annotations

import argparse
import asyncio
import json
import os
import sys
import time
from pathlib import Path

from aiohttp import web

# The user's lines for the talk-loop tests. Made up; no real person's data.
LINES = {
    "greeting": "Hi Amika, what time is it, and do I have any messages?",
    "name": "My name is Sam.",
    "hobby": "I like to swim in the sea on Sundays.",
    "color": "My favorite color is green.",
    "weather": "It was rainy this morning.",
    "ask_name": "What's my name?",
    "barge_first": "Tell me a long story about a lighthouse keeper.",
    "barge_second": "Actually, never mind. Just say good night.",
}


async def serve(args: argparse.Namespace) -> None:
    from .brain import Brain
    from .gateway import Gateway
    from .models import AMIKA_VOICE, Ear, Mind, Voice
    from .vision import Vision
    from .voice import VoiceServer

    started = time.perf_counter()
    ear, mind, voice = Ear(), Mind(), Voice()
    voice.speak("Ready.")  # the first call pays for warming up, not the first turn
    vision = Vision()
    brain = Brain(mind)
    services = {"brain": (brain.app, args.brain_port), "gateway": (Gateway(ear, AMIKA_VOICE, vision.frame, brain.wipe).app, args.gateway_port),
                "voice": (VoiceServer(voice, AMIKA_VOICE).app, args.voice_port), "vision": (vision.app, args.vision_port)}
    runners = []
    for app, port in services.values():
        runner = web.AppRunner(app, handle_signals=False, shutdown_timeout=0.5)
        await runner.setup()
        await web.TCPSite(runner, args.host, port, reuse_address=True).start()
        runners.append(runner)
    urls = {name: f"http://{args.host}:{port}" for name, (_app, port) in services.items()}
    print("READY " + json.dumps({**urls, "models": {"ear": ear.name, "mind": mind.name, "voice": voice.name},
                                 "load_s": round(time.perf_counter() - started, 1)}), flush=True)
    try:
        await asyncio.Event().wait()
    finally:
        for runner in runners:
            await runner.cleanup()


async def judge(args: argparse.Namespace) -> None:
    from .judge import JudgeServer
    from .models import Judge

    model = Judge(args.model)
    runner = web.AppRunner(JudgeServer(model).app, handle_signals=False, shutdown_timeout=0.5)
    await runner.setup()
    await web.TCPSite(runner, args.host, args.port, reuse_address=True).start()
    print("READY " + json.dumps({"judge": f"http://{args.host}:{args.port}", "model": model.name}), flush=True)
    try:
        await asyncio.Event().wait()
    finally:
        await runner.cleanup()


def lines(args: argparse.Namespace) -> None:
    from .models import USER_VOICE, VOICE_RATE, Voice, wav_bytes

    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    voice = Voice()
    script = json.loads(Path(args.script).read_text(encoding="utf-8")) if args.script else LINES
    for name, text in script.items():
        (out / f"{name}.wav").write_bytes(wav_bytes(voice.speak(text, USER_VOICE), VOICE_RATE))
    (out / "lines.json").write_text(json.dumps(script, indent=1), encoding="utf-8")
    print(f"wrote {len(script)} lines to {out}")


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(prog="openamika_standin")
    sub = parser.add_subparsers(dest="command", required=True)
    s = sub.add_parser("serve")
    s.add_argument("--host", default="127.0.0.1")
    s.add_argument("--brain-port", type=int, default=5202)
    s.add_argument("--gateway-port", type=int, default=53000)
    s.add_argument("--voice-port", type=int, default=8002)
    s.add_argument("--vision-port", type=int, default=8014)
    j = sub.add_parser("judge")
    j.add_argument("--host", default="127.0.0.1")
    j.add_argument("--port", type=int, default=8090)
    j.add_argument("--model", default=os.environ.get("EVAL_JUDGE", "qwen2.5-7b"), choices=["qwen2.5-7b", "qwen2.5-1.5b"])
    lp = sub.add_parser("lines")
    lp.add_argument("out")
    lp.add_argument("script", nargs="?")
    args = parser.parse_args(argv)
    if args.command in ("serve", "judge"):
        try:
            asyncio.run(serve(args) if args.command == "serve" else judge(args))
        except KeyboardInterrupt:
            pass
    else:
        lines(args)


if __name__ == "__main__":
    sys.exit(main())

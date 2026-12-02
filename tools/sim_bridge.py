"""Runs the REAL Bridge (bridge.app.create_app) on localhost with the slow fake OpenAmika, for the latency lab.

    amika-watch-bridge/.venv/bin/python tools/sim_bridge.py --port 8765 [--delays perf/delays.json]

Only for simulation: the API key is a fixed lab key, storage is in memory, logs go to a temp dir. One extra
route, GET /sim/last, returns the fake's timing of the last turn and the assumed delays (no auth: lab only).
"""
from __future__ import annotations

import argparse
import base64
import json
import sys
import tempfile
from dataclasses import fields
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BRIDGE = ROOT / "amika-watch-bridge"
sys.path.insert(0, str(BRIDGE))
sys.path.insert(0, str(BRIDGE / "tests"))

from fastapi.responses import StreamingResponse  # noqa: E402

from bridge.app import create_app  # noqa: E402
from bridge.schemas import AudioRequest  # noqa: E402
from bridge.config import load_settings  # noqa: E402
from bridge.logging_setup import setup_logging  # noqa: E402
from bridge.storage import Storage  # noqa: E402
from fakes.slow_openamika import Delays, SlowOpenAmika  # noqa: E402

LAB_KEY = "latency-lab-key-" + "0" * 32


def load_delays(path: str | None) -> Delays:
    if not path:
        return Delays()
    raw = json.loads(Path(path).read_text(encoding="utf-8"))
    known = {f.name for f in fields(Delays)}
    return Delays(**{k: v for k, v in raw.items() if k in known})


def sse(event: str, data: dict) -> str:
    return f"event: {event}\ndata: {json.dumps(data)}\n\n"


def build(delays: Delays):
    log_dir = Path(tempfile.mkdtemp(prefix="amika-lab-"))
    settings = load_settings({"BRIDGE_API_KEY": LAB_KEY, "BRIDGE_LOG_DIR": str(log_dir), "TALK_TIMEOUT_S": "30"})
    fake = SlowOpenAmika(delays)
    app = create_app(settings, openamika=fake, logger=setup_logging(log_dir, [LAB_KEY], to_stdout=False), storage=Storage(None))

    @app.get("/sim/last")
    async def sim_last():
        return fake.timing()

    @app.post("/sim/audio-stream", dependencies=app.state.ctx.authed)
    async def sim_audio_stream(body: AudioRequest):
        """LAB PROTOTYPE, not a product route: /audio answered sentence by sentence as server-sent events in the
        shape of docs/V15_DESIGN.md section 1 (`sentence` ... `done`), plus a `transcript` event first. It measures
        what a streaming route for spoken turns would buy. The product route belongs to the streaming piece."""
        pcm = bytearray(base64.b64decode(body.audio_base64))
        transcript = await fake.transcribe(pcm)

        async def events():
            yield sse("transcript", {"text": transcript})
            texts = []
            async for index, text, voice in fake.talk_sentences(transcript, "", body.session_id):
                texts.append(text)
                yield sse("sentence", {"index": index, "text": text, "emotion": "neutral", "avatar_state": "talking",
                                       "audio_base64": base64.b64encode(voice).decode()})
            yield sse("done", {"text": " ".join(texts), "avatar_state": "talking", "fallback": False, "error": ""})

        return StreamingResponse(events(), media_type="text/event-stream")

    return app


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, default=8765)
    parser.add_argument("--delays", help="JSON file with Delays fields (see tests/fakes/slow_openamika.py)")
    args = parser.parse_args()
    import uvicorn

    uvicorn.run(build(load_delays(args.delays)), host="127.0.0.1", port=args.port, log_level="warning")


if __name__ == "__main__":
    main()

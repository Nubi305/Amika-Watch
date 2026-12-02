"""Asks the voice server on this Mac to speak one short test line, and says whether sound came back.
Used by setup-mac.sh for the "Her voice" health line. Run with her brain's Python (it has python-socketio).

    python voice_check.py [URL] [SECONDS]        default http://127.0.0.1:8002, 60 seconds

The protocol is OpenAmika's voice server's (amika-brain/openamika_protocol/voice.py): Socket.IO
`tts_request_gateway` -> `audio_ready` (a WAV) or `error`. Prints one line and nothing else:

    ok SECONDS_IT_TOOK SECONDS_OF_SOUND      a WAV with sound in it came back
    error WHY                                the server answered with an error, or sent something that is not a WAV
    timeout SECONDS                          nothing came back in time
    unreachable                              nothing answers at URL

Exit code 0 only for "ok". The sound is not played and not kept.
"""
from __future__ import annotations

import asyncio
import sys
import time

LINE = "【neutral1】.Hello, this is a test."


async def check(url: str, seconds: float) -> str:
    import socketio

    sio = socketio.AsyncClient(logger=False, engineio_logger=False, reconnection=False)
    done: asyncio.Future = asyncio.get_running_loop().create_future()

    def finish(text: str) -> None:
        if not done.done():
            done.set_result(text)

    @sio.on("audio_ready")
    async def audio_ready(data):
        audio = data.get("audio") if isinstance(data, dict) else None
        if not isinstance(audio, (bytes, bytearray)) or len(audio) <= 44 or bytes(audio[:4]) != b"RIFF":
            finish("error the answer was not a WAV sound")
            return
        try:
            duration = float(data.get("audio_duration") or 0)
        except (TypeError, ValueError):
            duration = 0.0
        if duration <= 0:
            finish("error the sound that came back was empty")
        else:
            finish(f"ok {time.monotonic() - started:.1f} {duration:.1f}")

    @sio.on("error")
    async def error(data):
        why = str(data.get("error") if isinstance(data, dict) else data)[:80].replace("\n", " ")
        finish(f"error {why or 'the voice server refused the line'}")

    try:
        await sio.connect(url, wait_timeout=5)
    except Exception:  # noqa: BLE001 - any failure to connect is "unreachable"
        return "unreachable"
    started = time.monotonic()
    try:
        await sio.emit("tts_request_gateway", {"task_id": "setup-check", "turn_id": "setup-check-0", "text": LINE,
                                               "audio_format": "wav"})
        return await asyncio.wait_for(done, timeout=seconds)
    except asyncio.TimeoutError:
        return f"timeout {seconds:.0f}"
    except Exception:  # noqa: BLE001
        return "error the connection to the voice server broke"
    finally:
        try:
            await sio.disconnect()
        except Exception:  # noqa: BLE001
            pass


def main(argv: list[str]) -> int:
    url = argv[0] if argv else "http://127.0.0.1:8002"
    try:
        seconds = float(argv[1]) if len(argv) > 1 else 60.0
    except ValueError:
        seconds = 60.0
    try:
        result = asyncio.run(check(url, seconds))
    except ImportError:
        result = "error this Python has no python-socketio"
    print(result)
    return 0 if result.startswith("ok ") else 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))

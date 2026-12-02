"""voice_check.py: setup-mac.sh's "Her voice" line asks the voice server for one spoken test line. Here against a
small Socket.IO server that speaks the same protocol (amika-brain/openamika_protocol/voice.py)."""
import asyncio
import socket
import struct
import sys
import threading
from pathlib import Path

import pytest
import socketio
from aiohttp import web

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import voice_check  # noqa: E402

WAV = b"RIFF" + struct.pack("<I", 36 + 3200) + b"WAVEfmt " + b"\0" * 24 + b"\0" * 3200


class Server:
    """Answers `tts_request_gateway` with whatever `answer` says: ("audio_ready", payload), ("error", payload), None."""

    def __init__(self, answer):
        self.answer, self.seen = answer, []
        with socket.socket() as s:
            s.bind(("127.0.0.1", 0))
            self.port = s.getsockname()[1]
        self.ready = threading.Event()
        self.thread = threading.Thread(target=lambda: asyncio.run(self.serve()), daemon=True)

    async def serve(self):
        sio = socketio.AsyncServer(async_mode="aiohttp")
        app = web.Application()
        sio.attach(app)

        @sio.on("tts_request_gateway")
        async def request(sid, data):
            self.seen.append(data)
            if self.answer is not None:
                await sio.emit(self.answer[0], {"task_id": data.get("task_id"), **self.answer[1]}, to=sid)

        runner = web.AppRunner(app)
        await runner.setup()
        await web.TCPSite(runner, "127.0.0.1", self.port).start()
        self.stop = asyncio.Event()
        self.loop = asyncio.get_running_loop()
        self.ready.set()
        await self.stop.wait()
        await runner.cleanup()

    def __enter__(self):
        self.thread.start()
        assert self.ready.wait(10)
        return self

    def __exit__(self, *_):
        self.loop.call_soon_threadsafe(self.stop.set)
        self.thread.join(10)

    @property
    def url(self):
        return f"http://127.0.0.1:{self.port}"


def run(url, seconds=5.0):
    return asyncio.run(voice_check.check(url, seconds))


def test_a_wav_with_sound_is_ok_with_both_times():
    with Server(("audio_ready", {"audio": WAV, "audio_format": "wav", "audio_duration": 1.25})) as server:
        result = run(server.url)
        assert result.startswith("ok ") and result.split()[2] in ("1.2", "1.3")
        assert float(result.split()[1]) < 5
        assert server.seen[0]["text"] == voice_check.LINE and server.seen[0]["audio_format"] == "wav"
        assert "character_id" not in server.seen[0]  # the server's own voice, whichever it is


@pytest.mark.parametrize("answer, says", [
    (("audio_ready", {"audio": b"not sound", "audio_duration": 1.0}), "error the answer was not a WAV sound"),
    (("audio_ready", {"audio": WAV, "audio_duration": 0}), "error the sound that came back was empty"),
    (("audio_ready", {"audio": "text", "audio_duration": 1.0}), "error the answer was not a WAV sound"),
    (("error", {"error": "RuntimeError: could not voice this sentence"}), "error RuntimeError: could not voice this sentence"),
])
def test_what_is_not_sound_is_an_error(answer, says):
    with Server(answer) as server:
        assert run(server.url) == says


def test_silence_is_a_timeout_and_no_server_is_unreachable():
    with Server(None) as server:
        assert run(server.url, 0.5) == "timeout 0"
        port = server.port
    assert run(f"http://127.0.0.1:{port}", 0.5) == "unreachable"


def test_command_line_prints_one_line_and_exits_0_only_for_ok(capsys):
    with Server(("audio_ready", {"audio": WAV, "audio_duration": 0.8})) as server:
        assert voice_check.main([server.url, "5"]) == 0
        assert capsys.readouterr().out.startswith("ok ")
        port = server.port
    assert voice_check.main([f"http://127.0.0.1:{port}", "1"]) == 1
    assert capsys.readouterr().out == "unreachable\n"

"""An OpenAmika stand-in built from free local models (docs/TALK_LOOP.md).

It speaks the protocols the Bridge's live client uses (amika-watch-bridge/bridge/openamika_live.py,
docs/OPENAMIKA_API.md), on OpenAmika's own ports:

- brain (Socket.IO, :5202): `message` -> `begin`, `surface_done` (say mode), `end`; `protect`; `speech_done`.
- speech gateway (HTTP, :53000): `/health`, `POST /api/v1/asr`, `GET /api/voice_map`, `WS /ws/camera`.
- voice server (Socket.IO, :8002): `tts_request_gateway` -> `task_queued`, `audio_ready` (WAV) or `error`.
- vision (HTTP, :8014): `GET /api/latest`, `GET /api/health` (a canned description of the last camera frame).

It is a test fixture, not OpenAmika: one conversation, a short persona, no long-term memory beyond the turns kept.

The protocol code (brain.py, gateway.py, voice.py, vision.py) and the models (models.py) live in
amika-brain/openamika_protocol/, shared with amika-brain (her brain on the user's Mac). This package's search path
includes that folder, so `openamika_standin.brain`, `.gateway`, `.voice`, `.vision` and `.models` still import;
__main__.py (serve, judge, lines) and judge.py are the stand-in's own.
"""
from pathlib import Path

_SHARED = Path(__file__).resolve().parents[2] / "amika-brain" / "openamika_protocol"
if not (_SHARED / "brain.py").is_file():
    raise ImportError(f"the stand-in's protocol code is in {_SHARED}, which is missing (a partial checkout?)")
__path__.append(str(_SHARED))

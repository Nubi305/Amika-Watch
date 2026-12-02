"""An OpenAmika stand-in built from free local models (docs/TALK_LOOP.md).

It speaks the protocols the Bridge's live client uses (amika-watch-bridge/bridge/openamika_live.py,
docs/OPENAMIKA_API.md), on OpenAmika's own ports:

- brain (Socket.IO, :5202): `message` -> `begin`, `surface_done` (say mode), `end`; `protect`; `speech_done`.
- speech gateway (HTTP, :53000): `/health`, `POST /api/v1/asr`, `GET /api/voice_map`, `WS /ws/camera`.
- voice server (Socket.IO, :8002): `tts_request_gateway` -> `task_queued`, `audio_ready` (WAV) or `error`.
- vision (HTTP, :8014): `GET /api/latest`, `GET /api/health` (a canned description of the last camera frame).

It is a test fixture, not OpenAmika: one conversation, a short persona, no long-term memory beyond the turns kept.
"""

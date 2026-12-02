"""OpenAmika's protocols, served: the code shared by amika-brain (her brain on the user's Mac, ../amika_brain) and
the talk loop's stand-in (testkit/openamika_standin, which loads these modules as its own: see its __init__.py).

- brain.py    Socket.IO :5202   `message` -> `begin`, `surface_done`, `end`; `inject`; `protect`; `speech_done`;
                                `POST /api/build_f/wipe` (her memory wipe, the Bridge's Delete All)
- gateway.py  HTTP :53000       `/health`, `POST /api/v1/asr`, `GET /api/voice_map`, `WS /ws/camera`, the wipe route
- voice.py    Socket.IO :8002   `tts_request_gateway` -> `task_queued`, `audio_ready` (WAV) or `error`; `GET /ping`
- vision.py   HTTP :8014        `GET /api/latest`, `GET /api/health` (a canned description)
- models.py   the free local models behind them (faster-whisper, Kokoro; the stand-in's small mind and the judge),
              each pinned by Hugging Face commit and every file by SHA-256

The contract is the one the Bridge's live client speaks (amika-watch-bridge/bridge/openamika_live.py,
docs/OPENAMIKA_API.md), read from OpenAmika's source at commit eaf2a641; none of it ran against a real OpenAmika.
"""

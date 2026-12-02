---
title: Openamika
type: findings
---
# Openamika

## F-openamika-01 OpenAmika has no API key and no user id; Talk goes through brain Socket.IO
Read from source at OpenAmika commit eaf2a641 (not run: needs Windows + NVIDIA). Ports are localhost-only with no auth; API_SERVER_KEY in the spec belongs to Hermes Agent, a helper OpenAmika calls. OpenAmika is single-user (one brain, one memory). Talk = Socket.IO to the brain on :5202, event message {text, turn_id, context, channel, voice}, then protect and speech_done (only speech_done archives the turn into memory). STT = POST :53000/api/v1/asr. TTS /api/tts_say is origin-guarded. Vision has no single-photo endpoint (stream via /ws/camera, read :8014/api/latest; default prompt is Chinese). Details: docs/OPENAMIKA_API.md.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

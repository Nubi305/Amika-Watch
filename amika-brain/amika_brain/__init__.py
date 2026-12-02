"""amika-brain: Amika's brain on the user's Mac (docs/OPENAMIKA_ON_MAC.md, "B-hybrid" and "B-lite").

An OpenAmika-protocol server (the contract in ../openamika_protocol, the one the Bridge's live client speaks, so the
Bridge runs with OPENAMIKA_MODE=live unchanged) with:

- a mind: a free local model through Ollama's native /api/chat on this Mac (ollama.py), picked from the Mac's memory
  (hardware.py). No cloud, no paid API: the only address it will call is a loopback one.
- her persona and reply format, [register_emotion]"sentence" (persona.py, persona/), and her voice-tag map (emotion.py).
- memory that persists: facts and a rolling transcript in SQLite under Application Support (memory.py), recalled into
  her context; the Bridge's Delete All wipes it (POST /api/build_f/wipe).
- her voice: OpenAmika's own voice server on :8002 when it runs (her exact voice), else Kokoro (voice.py); ears:
  faster-whisper small.en (ears.py).

Start it with `python -m amika_brain`; `python -m amika_brain --check` prints what is ready. Nothing here has run on a
Mac: see README.md, "Not measured".
"""
__version__ = "0.1.0"

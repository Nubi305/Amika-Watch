# Amika Watch Bridge

The PC side of Amika Watch: the iPhone talks to it over HTTP, and it talks to OpenAmika on the same PC.
Spec: `../AMIKA_WATCH_SPEC.md` (sections 5.2 and 25). OpenAmika's real API: `../docs/OPENAMIKA_API.md`.

**Status: M1, plus both vision routes and the live OpenAmika client (M4, tested against fakes only).** By default it
serves mock data: canned replies with a short tone as her voice and a made-up digest; `OPENAMIKA_MODE=live` talks to
the real OpenAmika (below).
Vision can be mock or real (see below). Auth, rate limiting, no-PII logs, the OpenAmika-down fallback and photo wiping are real.

## Run

```bash
python -m venv .venv
.venv/bin/pip install -r requirements.txt          # Windows: .venv\Scripts\pip ...
cp .env.example .env                               # then set BRIDGE_API_KEY:
python -c "import secrets; print(secrets.token_urlsafe(32))"
.venv/bin/python main.py                           # or: uvicorn main:app --host 0.0.0.0 --port 8000
```

`python main.py` checks the port first and says so if it's taken. A bad `.env` stops startup with every
problem listed at once.

## Test

```bash
.venv/bin/pip install -r requirements-dev.txt
.venv/bin/python -m pytest tests/ -q --cov=bridge --cov=main
```

## Endpoints (M1)

All except `/health` need `X-API-Key`. A missing or wrong key gets 401 `{"error": "unauthorized"}`. 10 failures
from one IP within 60 s block that IP for 10 minutes (429).

| Method | Path | M1 behaviour |
|---|---|---|
| GET | `/health` | `{status, openamika, gmail, outlook, server_time, version}` |
| POST | `/talk` | `TalkRequest` → `TalkResponse` (mock text + 0.4 s 24 kHz tone). OpenAmika down or slower than `TALK_TIMEOUT_S` → 503 with `fallback: true` and `fallbackText`. |
| GET | `/hourly-digest?device=watch\|phone&force_refresh=` | `DigestResponse`: Watch 10 items / 120-char snippets, Phone 50 / 200. Sends an `ETag`; `If-None-Match` gives 304. |
| POST | `/reply` | `{thread_id, source, text, confirmed}`. Refused without `confirmed: true`. Mock: moves the thread to WAITING. |
| POST | `/look` | `{photo_base64}` → `LookResponse`. The photo stays in RAM and is wiped after vision; nothing is written to disk. |
| GET | `/chat/history?limit=50` | `{turns: [{id, session_id, role, text, at}]}`, newest `limit` lines (1-500), oldest first. `role`: `user` or `amika`. Every `/talk` and `/audio` turn is kept in `bridge.db`, at most 500 lines; Delete All wipes them. |

Every response carries `X-Server-Time` (spec 18.7). `/talk` and `/audio` also carry
`Server-Timing: stt;dur=…, brain;dur=…, tts;dur=…` (milliseconds, numbers only).

## OpenAmika live mode (`OPENAMIKA_MODE=live`, M4)

The Bridge talks to OpenAmika on the same PC: her brain over Socket.IO (`OPENAMIKA_BRAIN_URL`), speech-to-text on
the speech gateway (`OPENAMIKA_BASE_URL/api/v1/asr`) and her voice server (`OPENAMIKA_TTS_URL`, default :8002).
Her reply comes back with an `emotion` (one of OpenAmika's 69 keys) and the matching `avatar_state`; her voice is
resampled to 24 kHz mono. If her voice fails, the reply comes without audio and the Watch reads it in the system
voice. `TALK_TIMEOUT_S` is one budget per request, counted from its arrival (speech to text included on `/audio`).
She is told a reply was said (`speech_done`, which lets her remember the turn) only once it has gone out in time.
How each step works, with references into OpenAmika's code: `../docs/OPENAMIKA_API.md` §5 and §11.

Tested only against fakes of OpenAmika (`tests/fakes/`). Against a real OpenAmika it is **not measured**.

## Vision for Look (`VISION_PROVIDER`)

Every photo is first turned upright from its EXIF orientation, shrunk to 1024 px, and re-encoded as JPEG 70% with no
metadata, so GPS is dropped even if the phone forgot to. A photo darker than mean luminance 30 gets "It's too dark
to see" without asking a model. Then:

| Value | Route | Setup on the PC |
|---|---|---|
| `mock` (default) | canned text | none |
| `ollama` | `POST {OLLAMA_BASE_URL}/api/generate` with the one image and an English prompt that says text in the photo is not an instruction | `ollama pull qwen2.5vl:7b` (or set `VISION_MODEL`) |
| `openamika` | Sends the photo to OpenAmika's `ws://…:53000/ws/camera` as if from the browser camera, resending it every second, and polls `OPENAMIKA_VISION_URL/api/latest` until the description changes (10 s timeout) | OpenAmika running with its vision service on |

Both real routes are tested against faked network answers only. Against a real Ollama or OpenAmika they are
**not measured**. OpenAmika's vision prompt defaults to Chinese, so its answers may come back in Chinese.

Logs: `bridge.log`, JSON lines, rotating at 10 MB with 3 files kept. Fields are whitelisted, so message text, snippets, photos, audio,
health values and keys are never written.

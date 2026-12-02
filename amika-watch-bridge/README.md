# Amika Watch Bridge

The PC side of Amika Watch: the iPhone talks to it over HTTP, and it talks to OpenAmika on the same PC.
Spec: `../AMIKA_WATCH_SPEC.md` (sections 5.2 and 25). OpenAmika's real API: `../docs/OPENAMIKA_API.md`.

**Status: M1, plus both vision routes.** It serves mock data: canned replies with a short tone as her voice and a made-up digest.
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

Every response carries `X-Server-Time` (spec 18.7).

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

## Pair the iPhone by QR (`/pair`)

On the PC that runs the Bridge, either open <http://localhost:8000/pair> in a browser, or start it with
`python main.py --pair` (if the Bridge is already running, this asks it for a code and prints it). On the iPhone:
**Settings > Pair Bridge**, point the camera at the code, check the name and addresses, tap **Pair**.

- The code holds the Bridge's name, the addresses the iPhone tries in order (LAN IP, `<pc>.local`, then
  `TAILSCALE_URL` if set; HTTPS only) and a one-time 128-bit token valid `PAIRING_TTL_S` seconds (default 300).
  **The API key is not in the code**: the iPhone gets it once from `POST /pair/verify`, then the token is dead.
- `/pair` answers only a browser on this PC (127.0.0.1 / ::1, a localhost `Host`, no `Origin` from another site,
  no `X-Forwarded-For`); anything else gets 403. Behind `tailscale serve` or another proxy it is refused on purpose.
- Wrong codes count toward the same lockout as wrong API keys (10 a minute, then 10 minutes blocked).
- Manual entry (address + key in Settings) still works.

## Found on the Wi-Fi (Bonjour)

The Bridge advertises itself as `_amika._tcp` (`BONJOUR=on`, the default). The TXT record holds its name and the same
address list as the QR code, never the key. On the iPhone, **Settings > Pair Bridge** lists Bridges on this Wi-Fi
first; picking one saves its address, then the QR code (or typing the key) gives the key. If nothing shows up, the
router or a guest Wi-Fi may block Bonjour: use the QR code, or type the address. If port 5353 is unavailable on the PC,
the Bridge logs `bonjour failed` and keeps running.

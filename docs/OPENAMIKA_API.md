# OpenAmika API — M0 Discovery (spec 5.3, 18.1)

**Source:** https://github.com/zeekk0/OpenAmika, pinned at commit
`eaf2a641ca4e324a7617e4ee5f0f3e134b306402` (2026-11-29). Do not float on `main` (spec 17.2).

**How this was found:** M0-1 only — by reading the source (`docs/ARCHITECTURE.md`, `brain/PROTOCOL.md`,
`docs/MESSENGERS.md`, `speech/api.py`, `brain/webui.py`, `messengers/service.py`, `vision/vlm_service.py`,
`settings.example.json`). **M0-2 (run it) and M0-4 (test Bridge → OpenAmika) are not done:** OpenAmika needs
Windows + an NVIDIA GPU, which this build container does not have. Every latency or behaviour below that is
not a direct quote of the code is **not measured**. M0-2/M0-4 run on the user's PC at M4.

## 1. What OpenAmika actually is (processes and ports)

From `settings.example.json` and `docs/ARCHITECTURE.md`. All bind to `127.0.0.1` unless the user changes it,
so the Bridge must run **on the same PC** as OpenAmika.

| Process | Port (default) | Framework | What it does |
|---|---|---|---|
| Speech gateway `speech/api.py` | `53000` (`chat_port`; moves to the next free port if Windows reserved it) | FastAPI | Web UI, STT (SenseVoiceSmall), TTS client, avatar, `/ws/dialog`, `/api/*` |
| Brain `brain/webui.py` | `5202` (`brain_port`) | Flask-SocketIO | LLM turns (surface + deep), persona, evidence memory |
| Messengers `messengers/service.py` | `5215` (`messengers_port`) | aiohttp | Discord/Telegram bots + a local text API |
| TTS voice server | `8002` (`tts_url`) | GPT-SoVITS (`vendor/tts-engine`) | Her voice |
| Embedder `embed_server.py` | `8011` | — | bge-m3 embeddings for memory |
| Vision `vision/vlm_service.py` | `8014` | FastAPI | Small local VLM describing the camera feed |
| LLMs | `11434` (`local_model_url`) for Ollama | — | Brain models: OpenRouter, Alibaba, or Ollama (zero-priced) |

`brain/PROTOCOL.md` says the brain defaults to port 5000; `settings.example.json` and the messengers service
say 5202. The settings file wins; the Bridge reads the port from `.env`.

## 2. The spec's assumption that was wrong

The spec (5.3, 18.1 M0-2) says to enable OpenAmika's API with `hermes config set API_SERVER_ENABLED true` +
`API_SERVER_KEY`. **That key belongs to Hermes Agent**, a separate helper program OpenAmika *calls*
(`127.0.0.1:8642`, `config/tools.json` → `HERMES_API_KEY`). It is not an API into Amika.
**OpenAmika's own ports have no authentication**; they are protected by binding to localhost.
So `OPENAMIKA_API_KEY` is not used by the Bridge.

There is also **no `user_id`**: OpenAmika is single-user. One brain, one history, one memory store
(`memory_f/`). The web stage, the Discord/Telegram bots and the Bridge all share it, so the spec's memory test
("Remember my dog is Max" on PC → ask on Watch) should pass by design — **not measured**.

## 3. Talk — brain Socket.IO (the messengers contract)

Connect a Socket.IO client to `http://127.0.0.1:5202` (transport `websocket`). This is exactly what
`messengers/service.py` (`BrainLink`) does; it is the documented contract (`brain/PROTOCOL.md`).

**Client → brain**

| Event | Payload | Notes |
|---|---|---|
| `message` | `{text, turn_id, context, channel, voice}` | `context`: free text woven into her prompt for this turn (`_with_round_context`). `channel`: `""` = he is at home talking to her; `"discord"`/`"telegram"` = text on her phone. `voice: false` = reply will be read, not spoken. A new `message` cancels any unprotected generation in flight (that is the only cancel). |
| `protect` | `{}` (ack `{ok}`) | Send when her reply **starts playing**; keeps the turn in history. |
| `speech_done` | `{turn_id}` | Send when her reply **finished playing**; only then does the brain archive the turn into long-term memory. |
| `inject` | `{text, turn_id?, context?}` | A note that makes her speak first (not needed in v1). |

**Brain → client** (all carry `turn_id`): `begin` · `surface_chunk {text}` · `surface_done {mode, reply, tone, recall, raw}`
· `deep_chunk {text}` · `deep_done {speech, raw}` · `error {message}` · `end`.
`mode` is `say` (reply is `surface_done.reply`, then `end`), `think` (no surface reply; wait for `deep_done.speech`)
or `say+think` (speak `reply` first, then `deep_done.speech`).

**Reply text format:** deep replies are `[emotion]"sentence"` segments (`speech/hane_parser.py`,
`po_contract.py`, 69 emotion keys). The Bridge maps the emotion tag to `avatar_state`.

**Turn timeout:** the messengers service waits up to 150 s for `end` (`TURN_TIMEOUT_S`); the spec wants a
fallback after 10 s (4.6). The Bridge returns a "still thinking" fallback at 10 s and keeps the turn open.

**Shortcut (rejected for Talk):** `POST http://127.0.0.1:5215/api/text {"text": "…"}` →
`{ok, replies: [str], finished}`. It works without Socket.IO, but its context is fixed to "a text message on
her phone" (`turn_context("local")`), so the Bridge could not pass time / heart rate / digest. Useful as a
smoke test only.

## 4. STT — `POST http://127.0.0.1:53000/api/v1/asr`

Multipart form: `files` (one or more audio files that `soundfile` can read, e.g. WAV), `keys`
(comma-separated names), `lang` (`auto` default; v1 sends `en`), `use_itn` (bool). No auth, no origin check.
The Bridge wraps the Watch's raw PCM (24 kHz mono 16-bit) in a WAV header before sending.

## 5. TTS — two routes, decision deferred to M4

- `POST http://127.0.0.1:53000/api/tts_say {text, emotion, raw?}` → `{audio (base64), audio_format, duration,
  spoken, emotion, language}`. Text is limited to 1–400 characters. **It checks that the `Origin` header equals the
  gateway's own origin** ("Use the OpenAmika page for this action"). A server-side client could send that
  header, but that would get around OpenAmika's CSRF guard, so the Bridge will not do it without the user's OK.
- The voice server itself at `http://127.0.0.1:8002` (GPT-SoVITS gateway). Its request shape is in
  `vendor/tts-engine` and the speech gateway's TTS client — **to read at M4**.

The output sample rate is **not measured**; the Bridge resamples to 24 kHz mono either way (spec 18.8).

## 6. Vision — no single-photo endpoint (fallback needs approval)

OpenAmika's vision is a **stream**: the browser sends binary JPEG frames to `ws://127.0.0.1:53000/ws/camera`,
the gateway relays them to the VLM (`/ws/vlm_feed`), and the latest description is read from
`GET http://127.0.0.1:8014/api/latest` → `{description, fps, ok}` (health: `GET /api/health`).
There is no "describe this one image" call. **Its default prompt is Chinese** (`DEFAULT_PROMPT_ZH`), so
descriptions may come back in Chinese — **not measured**.

Both routes are built (the user chose "try both", D-06). `VISION_PROVIDER` picks one; see the Bridge README:

- **V1 (Option C, mimic the camera client):** Bridge opens `/ws/camera`, sends the one JPEG, polls
  `/api/latest` until the description changes (timeout 10 s), then closes. The photo only lives in RAM. Needs
  the user's approval (spec 9 M0), which was given on 2026-12-02. The photo is resent once a second while waiting.
- **V2:** a local vision model through Ollama (`llava`, `qwen2.5vl`) called by the Bridge directly, in English,
  one image per call. Free and local, but a second vision model on the GPU.

## 7. Health

- Speech gateway: `GET http://127.0.0.1:53000/health` → `{status: "ok", app, model, device, cuda_available, gpu_name}`.
- Messengers: `GET http://127.0.0.1:5215/health` → `{app, ok, brain, bots, light}` (`brain` = linked to brain).
- Vision: `GET http://127.0.0.1:8014/api/health` → `{ok, model_loaded, running, feed_connected, ...}`.
- Brain: no HTTP health route found; "up" = the Socket.IO connect succeeds.

## 8. Persona, memory, models

- Persona lives in OpenAmika (`brain/f_persona.py`, `docs/PERSONALITY.md`, `/api/build_f/persona`). The Bridge
  never overrides it; it only adds per-turn `context` (spec 18.2).
- Memory: `memory_f/` (evidence store + vectors), `brain/memories/` (rolling transcript). Wipe/reset:
  `POST /api/build_f/wipe`, `POST /api/build_f/reset` on the gateway — **request shape to read before
  `DELETE /data` is wired (M6/M7)**.
- Models: the brain's roles can run on OpenRouter (paid or free), Alibaba Model Studio, or **Ollama
  (zero-priced in its ledger)**. `brain/PROTOCOL.md` names `groq-qwen3-32b` (surface) and
  `claude-4.6-sonnet` (deep) as defaults; those are paid. Under the project rule "No paid models, only free
  models", OpenAmika's roles should be set to Ollama models on its Setup page. That is the user's
  OpenAmika config, outside this repo.

## 9. Decision (M0-3)

**Option A** for Talk (brain Socket.IO, the same documented contract as OpenAmika's own messengers) and STT
(`/api/v1/asr`). TTS route chosen at M4 (section 5). **Vision has no API → fallback V1 or V2, pending the
user's approval** (section 6). **Option D (fork OpenAmika) is not used.**

**Bridge `.env` keys from M0** (replacing the spec's `OPENAMIKA_API_KEY`): `OPENAMIKA_BASE_URL`
(`http://127.0.0.1:53000`), `OPENAMIKA_BRAIN_URL` (`http://127.0.0.1:5202`), `OPENAMIKA_VISION_URL`
(`http://127.0.0.1:8014`).

## 10. curl / client examples (to run on the PC at M4 — not run here)

```bash
curl http://127.0.0.1:53000/health
curl http://127.0.0.1:5215/health
curl http://127.0.0.1:8014/api/health
curl -X POST http://127.0.0.1:5215/api/text -H 'Content-Type: application/json' -d '{"text":"Hi Amika"}'
curl -X POST http://127.0.0.1:53000/api/v1/asr -F files=@hello.wav -F keys=hello -F lang=en
```

```python
import socketio, uuid
sio = socketio.Client()
sio.connect("http://127.0.0.1:5202", transports=["websocket"])
tid = f"watch-{uuid.uuid4().hex[:12]}"
sio.on("deep_done", lambda d: print(d["speech"]) if d.get("turn_id") == tid else None)
sio.emit("message", {"text": "Hi Amika", "turn_id": tid, "context": "[Context: Time 3pm, on the Watch]", "channel": ""})
```

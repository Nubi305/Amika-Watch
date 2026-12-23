# OpenAmika API — M0 Discovery (spec 5.3, 18.1)

> **Update, 2026-12-02.** Where this document says OpenAmika "needs Windows + an NVIDIA GPU" and that M0-2/M0-4 "run on
> the user's PC", read it with docs/OPENAMIKA_ON_MAC.md: the user has a Mac laptop and no Windows PC (D-52), OpenAmika at
> this same commit has Apple Silicon paths its authors call untested, and `setup-mac.sh` (docs/INSTALL.md) installs
> either real OpenAmika (32 GB or more) or this project's brain speaking the protocol below on the same ports, with
> OpenAmika's own voice server. The protocol, ports and events described here are unchanged. Still not measured: any of
> it against a running OpenAmika, on any machine.

**Source:** https://github.com/zeekk0/OpenAmika, pinned at commit
`eaf2a641ca4e324a7617e4ee5f0f3e134b306402` (2026-11-29). Do not float on `main` (spec 17.2).

**How this was found:** M0-1 only — by reading the source (`docs/ARCHITECTURE.md`, `brain/PROTOCOL.md`,
`docs/MESSENGERS.md`, `speech/api.py`, `brain/webui.py`, `messengers/service.py`, `vision/vlm_service.py`,
`settings.example.json`). **M0-2 (run it) and M0-4 (test Bridge → OpenAmika) are not done:** OpenAmika needs
Windows + an NVIDIA GPU, which this build container does not have. Every latency or behaviour below that is
not a direct quote of the code is **not measured**. M0-2/M0-4 run on the user's PC at M4.

**M4 status (Bridge side):** the live client (`OPENAMIKA_MODE=live`, `amika-watch-bridge/bridge/openamika_live.py`)
is built from this document and tested against fakes of the brain, the speech gateway and the voice server
(`amika-watch-bridge/tests/fakes/`). **None of it has run against a real OpenAmika: every behaviour, latency and
audio format below is not measured against the real thing.** Section 11 says what the Bridge does.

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
| `message` | `{text, turn_id, context, channel, voice}` | `context`: free text woven into her prompt for this turn (`_with_round_context`). `channel`: `""` = he is at home talking to her; `"discord"`/`"telegram"` = text on her phone. `voice: false` = reply will be read, not spoken. A new `message` cancels any unprotected generation in flight (that is the only cancel). `verdict_id` (optional, amika-brain only): the Bridge's crisis verdict for this turn follows as `settle`. `crisis: true` (optional, amika-brain only, D-27848): the phrase backstop flagged their words this turn; her brain starts its care on this value alone, never on words in `context`. |
| `protect` | `{}` (ack `{ok}`) | Send when her reply **starts playing**; keeps the turn in history. |
| `speech_done` | `{turn_id}` | Send when her reply **finished playing**; only then does the brain archive the turn into long-term memory. |
| `inject` | `{text, turn_id?, context?}` | A note that makes her speak first (not needed in v1). |
| `settle` | `{verdict_id, flagged}` (ack `{ok}`) | amika-brain only (crisis-reach (d), D-469; `bridge/crisis.py` `LearnVerdict`): the crisis verdict for a turn whose `message` carried the optional field `verdict_id` (sent only to amika-brain; another brain ignores the field). She learns from that turn only once it and the next turn settle clear, or 10 minutes pass with no flag on the next turn; a missing `flagged` counts as true; none within 30 s counts as flagged. OpenAmika has no such event and ignores it. |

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

**Response** (`speech/api.py:326-409`): `{"result": [{"key", "text", "raw_text", "clean_text", ...}], "meta":
{"inference_time", "total_time", "audio_duration"}}`, one `result` item per file; `[]` when nothing came back.
`text` is after funasr's `rich_transcription_postprocess` (it may carry emoji for mood and events), `clean_text`
is the raw SenseVoice text with its `<|...|>` tags removed (line 392). The Bridge reads `clean_text` (falling back to
`text` without tags and emoji). The gateway resamples to 16 kHz itself (`TARGET_FS`, line 154).

## 5. TTS — the route chosen at M4: her voice server, the way the speech gateway calls it

**Chosen: the voice server directly over Socket.IO**, exactly as the speech gateway's own `TTSClient` does
(`speech/api.py:1576-1648`; contract in `docs/TTS.md` and `vendor/tts-engine/main.py:1-40`):

- Connect a Socket.IO client to `tts_url` (`speech/api.py:1567`, default `http://127.0.0.1:8002`), transport websocket.
- Per sentence, `emit("tts_request_gateway", {task_id, turn_id: "<brain turn>-<index>", text: "【tag】.<sentence>",
  character_id, audio_format: "wav", language?})` (`speech/api.py:1626-1644`). The `.` after the tag is OpenAmika's
  own start anchor (`speech/api.py:3843`, `speech/tts_emotion.py:50`). `language` is `English` / `Japanese` /
  `Chinese` when the sentence is clearly one of them (`speech/api.py:4182-4212` `_detect_lang`), else left out.
- Answer: `audio_ready {task_id, turn_id, audio: <WAV bytes>, audio_format, audio_duration, sample_rate, is_final,
  chunk_index, chunk_count}` or `error {task_id, turn_id, error}`. Events may be broadcast, so the Bridge matches
  `task_id`. A non-empty `turn_id` asks for one audio per request ("turn mode", `vendor/tts-engine/README.md:194`).
- **Tags and voice:** OpenAmika's voice adapter is on by default (`speech/voice_adapter.py:90`); it rewrites the
  leading 69-key tag into the voice's own tag (`casual_happy` → `happy2`) and swaps `character_id`
  (`remap_leading_tag`, line 151; `speech/api.py:1637-1643`). The Bridge reads the adapter's live state from the
  gateway's `GET /api/voice_map` (`speech/api.py:1678`, no origin check; `{enabled, voice, map}`), cached for 60 s,
  and does the same rewrite (a key not in the map → `neutral1`, as the adapter does). With the adapter off it sends
  the 69-key tag and `OPENAMIKA_TTS_CHARACTER` (OpenAmika's `tts_character`). If the map cannot be read it sends the
  69-key tag; the voice server then falls back to its neutral tag (`docs/TTS.md`, "A tag without a recording falls
  back to neutral1").
- **Output:** WAV, 16-bit PCM mono at the model's 32 kHz according to `vendor/tts-engine/README.md:199` (**not
  measured** here). The Bridge decodes any WAV (any rate, channel count, sample width), averages to mono,
  resamples to 24 kHz with `scipy.signal.resample_poly` and cuts a lead-in of silence over 1 s down to 0.1 s
  (spec 18.8). Tested with 44.1 kHz stereo from the fake.
- **Not done the same way:** the gateway also applies the user's word map (`config/word_replace.json`,
  `apply_wordmap(..., "tts")`, e.g. how her voice says his name) and plays 【SFX】 cues from local files. The Bridge
  does neither: it removes 【SFX】 markers, and a name with a pronunciation guide is spoken as written.

**Rejected:** `POST /api/tts_say` (`speech/api.py:1304`). It checks that `Origin` equals the gateway's own origin
(line 1309-1311, "Use the OpenAmika page for this action"); sending that header from the Bridge would get around
OpenAmika's guard against other sites using it, so the Bridge does not. It is also limited to 400 characters and
opens a new Socket.IO connection per call (`_tts_say_once`, line 1264).

Earlier notes on the two candidates (M0):

- `POST http://127.0.0.1:53000/api/tts_say {text, emotion, raw?}` → `{audio (base64), audio_format, duration,
  spoken, emotion, language}`. Text is limited to 1–400 characters. **It checks that the `Origin` header equals the
  gateway's own origin** ("Use the OpenAmika page for this action"). A server-side client could send that
  header, but that would get around OpenAmika's CSRF guard, so the Bridge will not do it without the user's OK.
- The voice server itself at `http://127.0.0.1:8002` (GPT-SoVITS gateway). Its request shape is in
  `vendor/tts-engine` and the speech gateway's TTS client — read at M4, above.

The output sample rate of a real voice server is **not measured**; the Bridge resamples to 24 kHz mono either way
(spec 18.8).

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
- Brain: `GET http://127.0.0.1:5202/api/evo/health` → `{app, component: "brain", status: "ok"}`
  (`brain/webui.py:3651`; missed at M0). The Bridge does not use it: "brain up" = its Socket.IO link is connected
  (or connects now), which is what a turn needs.
- Voice server: `GET http://127.0.0.1:8002/ping` → `ok` (503 `loading` while the model loads).
- **The Bridge's `/health` `openamika`** in live mode: `up` when the gateway's `/health` says `ok` AND the brain link
  is up; else `down`. The voice server is not part of it: without it she still answers, in the system voice.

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
(`/api/v1/asr`). TTS (chosen at M4, section 5): the voice server's Socket.IO contract, as the speech gateway calls it;
not `/api/tts_say`. **Vision has no API → fallback V1 or V2, pending the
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

## 11. What the Bridge does in live mode (M4) — tested against fakes only

`OPENAMIKA_MODE=live`. Keys: `OPENAMIKA_BASE_URL` (gateway), `OPENAMIKA_BRAIN_URL`, `OPENAMIKA_TTS_URL` (her voice
server, OpenAmika's `tts_url`), `OPENAMIKA_TTS_CHARACTER` (OpenAmika's `tts_character`, used when the voice adapter
is off), `TALK_TIMEOUT_S`. Code: `amika-watch-bridge/bridge/openamika_live.py`, `bridge/emotion.py`, `bridge/audio.py`.

**Brain link.** One Socket.IO client, kept open across turns (like `messengers/service.py` BrainLink). It connects
when a call first needs it; after a drop the next call reconnects at once with a fresh client (python-socketio's own
reconnection waits out a back-off, and never reconnects after a server-sent disconnect). If the link drops during a
turn, the turn fails at once (503 "Amika is sleeping…") instead of waiting for the timeout.

**One turn.**
1. `message {text, turn_id: "watch-<12 hex>", context: <the context line>, channel: "", voice: true}`. One turn at a
   time: a second `message` before the first is protected would make the brain drop the first (PROTOCOL 1.3).
2. `surface_done.reply`, when not empty, is spoken in every mode (say, say+think, and a think-mode filler: OpenAmika
   CONTRACT §4.6, `speech/api.py:3665-3684`). `deep_done.segments` (`[{text, tone}]`, already parsed and deduplicated
   by the brain, `brain/webui.py:3188`) follow. A turn may have several `deep_done`, each with the segments after the
   last: amika-brain and OpenAmika's brain send one (sending each later segment as written was measured and not
   shipped: docs/VOICE.md 2e). Every reader appends them in order (openamika_live, the
   eval adapter and the character harness; tests in each). Without `segments`, the Bridge parses `deep_done.raw` itself
   (`[tag]"…"` and `[tag] text`, rules 1-2 of `po_contract.extract_deep`, anywhere in the text: a tagged quote after
   我心想 is speech there too, rule 4 "unless tagged"). `thought` and untagged text after 我心想 are never used.
   【SFX】 and control markers are removed.
3. Her voice for each part starts as soon as the part arrives (the quick line is synthesized while the deep reply
   is still being written). One request per sentence; fragments with no letter or digit ("...", a lone quote) are
   skipped, as the gateway skips them (`speech/api.py:3831-3836`).
4. On `end`: `protect` (with ack, at most 5 s). Then the reply is built: `text`, `audio_base64` (all sentences
   joined, 24 kHz mono 16-bit), `emotion` (the 69-key emotion of most of what she said) and `avatar_state`.
5. `speech_done {turn_id}` once the response has been handed to the server (`bridge/request_scope.py`, a hook that
   runs after the last byte went out), and only if it went out within `TALK_TIMEOUT_S` of the request's arrival.
   OpenAmika archives a turn into long-term memory only when it is protected, complete and speech_done
   (`brain/f_bridge.py:966-993`, `1040-1052`), so a reply that went out after the app had given up is not archived
   (logged as `reply_late`), and the chat history does not keep her line either. The Bridge cannot know when the
   Watch finished playing, so a reply that reached the phone but that the Watch failed to play is still archived.

**One budget per request.** `TALK_TIMEOUT_S` counts from the moment the request reached the Bridge, not from the
call to her brain: on `/audio`, speech to text comes out of the same budget. Her reply (voice included) has to be
ready 0.4 s before it runs out; the app's own timer started even earlier, before the request crossed the network.

**When it goes wrong.** `error` → 503 "Amika is sleeping…" (nothing protected). No words at all → 200 "Amika didn't
say anything - try again" with `fallback: true`. Slower than `TALK_TIMEOUT_S` (from the request's arrival) → the
app's 503 "Amika is thinking…"; that turn was never protected, so the brain drops it at the next `message`. Her
voice failing (any sentence: the reply goes out at once, without waiting for the others), or not ready 0.4 s before
the budget runs out → the text goes out without audio (`error: "tts_failed"`) and the Watch uses the system voice.
Speech-to-text down or answering an error → 503; nothing heard → "I didn't catch that". Typed text that is only
blanks → "I didn't catch that" (`error: "empty_text"`), not sent to her brain (it would answer `error`, which reads
as "brain is down").

**Emotion → avatar (spec 4.5),** by the emotion part of the key: neutral, mumbling, embarrassed → `talking`;
smile, happy, very_happy, playful, laughing, relieved, caring, very_caring, shy, very_shy → `happy`; sad, very_sad,
tearful, disappointed, tired, sleepy, worried → `sad`; angry, very_angry, frustrated, cold, jealous, protective,
fear, anxious → `alert`; surprise → `surprised`. Table test: `tests/test_emotion.py`.

**Timing.** `/talk` and `/audio` answer with `Server-Timing: stt;dur=…, brain;dur=…, tts;dur=…` (ms, numbers
only); `tts` runs from her first voice request to the last audio, so it overlaps `brain`. The same numbers go to
`bridge.log` (`stt_ms`, `brain_ms`, `tts_ms`).

**Known gaps and risks — not measured:**
- Real latency. With OpenAmika's roles on local Ollama models (rule: free models only), a say+think or think turn
  may take longer than 10 s, and then the Watch gets "Amika is thinking…" instead of her reply.
- The brain sends her speak-first turns (idle reflection) to the last client that connected or sent a message
  (`_LAST_SID`, `ws_connect` `brain/webui.py:3543-3547`, `ws_message` `3574-3578`; used by `_maybe_fire_open`
  `1928` and `_idle_check_and_arm` `2892`). The Bridge takes `_LAST_SID` just by connecting, not only by sending a
  turn: it connects at startup (`warm_up`), and `/health` reconnects whenever the link is down. From then on her
  speak-first and idle remarks go to the Bridge, which cannot push them to the Watch in v1, so they are not
  delivered anywhere (logged as `proactive_turn_dropped`) until the PC stage sends a message again. With only the
  Bridge connected, her idle loop runs at all (up to 2 unanswered openings per silence, `IDLE_MAX_UNANSWERED_OPENS`
  `webui.py:2828`), and those model calls are thrown away.
- Voice requests already queued on her voice server for a turn that ran out of time cannot be cancelled; they keep
  her GPU busy and can delay the next turn's voice (the next turn's own deadline still bounds it).
- The app's 503 "Amika is thinking…" goes out at `TALK_TIMEOUT_S` after the request reached the Bridge; the phone's
  own 10 s timer (`BridgeClient`, default timeout 10 s) started earlier, so with `TALK_TIMEOUT_S=10` the phone may
  give up first and show its own "Bridge offline" line instead (not measured).
- A Watch turn cancels a PC-stage turn that is not yet protected, and a PC message cancels a Watch turn in flight
  (which then ends as "Amika is thinking…" at the timeout): one brain, one conversation.
- Her word map (`config/word_replace.json`, e.g. how she pronounces his name) and her 【SFX】 sounds are not applied
  to Watch audio.
- Interrupting her (spec 18.2 Stop → `my_partial`) is built in the Bridge (v1.5 streaming, `bridge/streaming.py`,
  `bridge/interruption.py`), tested against fakes and the stand-in only. Her brain has no stop message: the Bridge
  ends its own turn at once, sends nothing, and puts `my_partial` (her last ~4 words he heard, estimated from what
  was sent and `played_ms`) on the next `message`. A new `message` cancels a turn that is not yet protected. Voice
  already asked of her voice server for later sentences cannot be cancelled; the Bridge drops it.
- Streamed turns: `protect` goes out when her first sentence goes to the client, `speech_done` after `done`. Only
  `surface_done` / `deep_done` are read; `surface_chunk` / `deep_chunk` are not parsed (they can carry thoughts).

## 12. Live dialog — `ws://127.0.0.1:53000/ws/dialog` (read from speech/api.py; relayed by the Bridge's `WS /live`, tested against a stand-in only)

One client at a time, for the whole of OpenAmika (history and voice detection are global). A second client gets
`{"type":"ai_error","code":"pet_session",...}` when her desktop window holds the seat, or
`{"type":"ai_error","message":"OpenAmika is open in another tab. Disconnect it first."}`, then close code 1008.

Client to OpenAmika:

| Frame | Meaning |
|---|---|
| binary | microphone, 16 kHz mono 16-bit PCM (cut into 512-sample frames on the server) |
| `{"type":"text","text"}` | a typed line (at most 12,000 characters); also `inject` |
| `{"type":"stop"}` | commit the utterance in progress now (only while he is speaking or in a short pause) |
| `{"type":"tts_playing","turn_id","idx"}`, `tts_finished` | a sentence started / ended on the speaker; used to work out where she was cut off |
| `{"type":"settings",...}`, `reset`, `timeline_reset` | not used by the Bridge |

OpenAmika to client:

| Message | Meaning | Bridge |
|---|---|---|
| `ready {sample_rate, frame_samples, format, brain, tts}` | brain and voice connected | becomes its own `ready` |
| `speech_start {continuation?}` | he started speaking (`continuation`: new speech joined to a committed turn she has not answered) | passed on |
| `partial {text, trivial?}` | guess at a short pause | passed on (`text` only); Smart Turn asked |
| `cancel` | he spoke again inside the short pause | passed on |
| `commit {text, turn_id}` | his turn, final | `transcript` (empty text: `cancel`) |
| `ai_begin {turn_id}` | her turn starts | `status thinking` |
| `ai_surface_chunk`, `ai_surface_done`, `ai_deep_chunk`, `ai_deep_done` | her brain's text as it comes | dropped (can carry reasoning) |
| `tts_audio {turn_id, idx, text, emotion, kind, pause_after, audio_format, audio_duration, audio_b64}` | one spoken sentence (`audio_format` `wav` unless the server is set to `opus`) | `sentence`, voice as 24 kHz PCM |
| `tts_error {turn_id, idx, error}` | that sentence has no voice | `sentence_failed` |
| `tts_sfx` | a sound effect file on the PC | dropped |
| `stop_audio` | stop playing | passed on |
| `ai_end {turn_id}` | her turn is over | `done` |
| `ai_error {message}` | brain trouble | `error brain_error` (her message is not passed on) |
| `ai_call_receipt`, `ai_timeline`, `ai_timeline_void` | telemetry | dropped |

There is no client message that stops her; she is interrupted by speech (the server's own voice detection and
gate) or by her brain.

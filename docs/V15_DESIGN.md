# v1.5 design — the steal list, built on what OpenAmika already does

Source: `docs/STEAL_LIST.md` (the user's list) and spec section 26. This file is the **contract** every v1.5 piece is
built against, so pieces built in parallel fit together. Change a contract here first, then on both sides.

Everything here was read from OpenAmika's source at commit `eaf2a641` (`/home/user/zeekk0/openamika`). None of
it has run against a real OpenAmika (not measured) until the user's PC test.

## 0. Ground truth from OpenAmika (why most of the list is integration, not invention)

| Steal item | What OpenAmika already has | Where |
|---|---|---|
| #3/#27 approvals | Parked "confirm-policy" tool calls (`pending`) and helper-agent approval requests (`jobs[].pending`) | `brain/f_tools.py` `_PENDING`, `_public_job`, `/api/build_f/tools/approve`, `/dismiss` |
| #9/#10/#25/#32 jobs, stop, steer | Helper jobs (Hermes, nanoMuse) with ask/status/answer/stop | `brain/f_tools.py` `/api/build_f/tools/job` {server, job, action: stop\|answer, text} |
| #15 she texts first | Proactive turns (reflection, a helper reporting back) arrive as `begin` with `proactive` | `messengers/service.py` `Outbox.on_event` |
| #33 scheduled prompts | `inject` makes her speak first with a note | `brain/webui.py` `ws_inject` |
| #2 live, interruptible voice | Speech gateway: VAD, partials, barge-in, per-sentence TTS over `/ws/dialog` | `speech/api.py` `ws_dialog`, `DialogSession` |
| #36 soul | Persona API | `/api/build_f/persona`, `/persona/simple` |

**How the Bridge calls the brain's control API.** The brain's routes accept only server-side calls: no `Origin`
header, and `X-Build-F-Action: <action>` (`brain/f_tools.py` `action_request`). The speech gateway calls them the
same way after its own same-origin check. The Bridge calls the brain directly at `OPENAMIKA_BRAIN_URL`, as a server.
It never fakes an `Origin` header to the gateway.

**What the Bridge must never pass on.** `GET /api/build_f/tools` also returns `config`, the raw `tools.json`, which
holds helper API keys (`HERMES_API_KEY`), plus `log`, which holds tool arguments. The Bridge keeps only `pending`,
`jobs`, server names with `enabled`/`connected`, and `relay_queue`. Everything else is dropped, and a test proves it.

**`/ws/dialog` is single-occupancy.** A second client is refused ("OpenAmika is open in another tab"). So live
voice from the Watch takes over her one dialog slot, the way her desktop pet window does: the PC Use page must
be closed while the Watch is in live mode. This is reported to the user, never hidden.

## 1. Streaming talk (#4, #25)

`POST /talk/stream` (authed, same body as `/talk`) answers `text/event-stream`. Events, one JSON object per `data:` line:

| event | data | notes |
|---|---|---|
| `status` | `{phase: "thinking"\|"tool"\|"speaking", detail}` | `detail` is a short safe line ("Searching Gmail…"). Never her raw private reasoning. |
| `text` | `{delta}` | display text as it streams (emotion tags removed) |
| `sentence` | `{index, text, emotion, avatar_state, audio_base64?}` | one per sentence. Audio is 24 kHz mono PCM16. The Watch starts playing at sentence 0. |
| `tool` | `{job_id, server, state, line}` | a helper job's progress |
| `approval` | an Approval (section 2) | when a turn parks a tool call |
| `care` | the `care` object | care-after M5: once, the moment the crisis screening flags their words (first of all when the phrases do); `done` / `error` still carry it |
| `done` | `TalkResponse` fields + `timing: {stt_ms, brain_ms, tts_ms}` | always last on success |
| `error` | `{error, fallback_text}` | then the stream ends |

The iPhone relays these to the Watch as `talk_reply` messages (spec 22.2): `text` → `text_chunk` (`text_is_final`
false), `sentence` audio → audio chunks in order, `done` → `text_is_final` true. A Stop on the Watch sends
`talk_interrupted`. The iPhone closes the stream, and the Bridge cancels the turn: a new brain `message`, or
`stop` on a helper job.

### 1a. Streaming as built (streaming piece, additive)

- Also `POST /audio/stream` (body of `/audio`; a `transcript {text}` event comes first) and
  `POST /talk/stop {session_id, played_ms?}` → `{stopped, state: "in_flight" | "playing" | "none"}`.
- `done.timing` also has `first_audio_ms`; `done.transcript` on `/audio/stream`; an interrupted turn ends with
  `done` and `error: "interrupted"`. Lines starting with `:` are keep-alives every 5 s of silence.
- Any new turn (`/talk`, `/audio`, either stream, a scheduled note) ends the turn in flight at once; the older
  request gets `error: "interrupted"` (`/talk`: `fallback: true`, empty text). Closing the stream counts as Stop.
- Chat history keeps what he had heard of a cut reply as `"<heard> [User interrupted]"`.
- `tool` and `approval` events come from polling the brain's tools status once a second during a live turn.
- AmikaCore: `BridgeClient.talkStream`, `audioStream` (`AsyncThrowingStream<StreamEvent, Error>`), `stopTalk`;
  `StreamEventParser`; fixtures `talk_stream_*.sse`, `talk_stop_*.json`.
- iPhone relay (AmikaCore `StreamRelay`, `AmikaPhone/Services/StreamingRelay.swift`): `text` → `talk_reply` with
  `text_chunk`, `text_is_final` false; a sentence's voice → 9,600-byte audio chunks numbered across the whole reply,
  `audio_total_chunks` -1; the last chunk of each sentence waits for the next event so that the reply's very last
  message carries `audio_is_final` and `text_is_final` together (and the count in `audio_total_chunks`). No voice:
  one closing message without audio. Stopped: closing message with `error: "interrupted"`. Stream lost after a
  part went out: closing message with `error: "stream_broke"`. Nothing went out: the iPhone answers the old way
  (whole reply, Lite Amika or the error line).
- A Watch asks for a streamed reply with the optional key `streams: true` on `talk_request` / `text_request`; without
  it the iPhone relays the whole reply as before. No Watch build sends it yet (Watch playback is the next step).
- `talk_interrupted` from the Watch → `POST /talk/stop` with the turn's session.
- iPhone Chat: input field, Talk button (answered on the iPhone, her voice sentence by sentence), status bar
  (thinking / tool line / speaking / N queued) with Stop, up to 5 typed messages queued while she is busy (Send Now
  stops her turn, Cancel removes one), "Call interrupted Amika" with Resume on an audio interruption.
- The Watch asks for it: every `talk_request` chunk from this build carries `streams: true`. It plays a streamed
  reply with the code it already had (`ReplyVoiceQueue`: voice chunk by chunk, text shown as it arrives with the
  cursor). Two rules were added to `TalkMachine`: `replyProgress` (part of her text came: the 30 s "taking too long"
  clock counts from the last part, so a long answer without voice is not cut off; 30 s of silence still gives up)
  and `replyCancelled` (the end of a stopped turn, error "interrupted": whatever text had come is kept and shown,
  nothing is spoken, her voice stops, Thinking or Speaking goes to idle; with nothing at all, no empty bubble).
  Stop on the Watch while she is still thinking now ends the turn there (`(.thinking, .stop)` goes to idle). A resent
  `talk_request` chunk carries `streams` too. Watch UI test: `AmikaWatchUITests/StreamingUITests.swift` with `-AmikaSeedStream`
  (seeded text-only parts, no iPhone, no mic). Never run on a real Watch; the audio path of a streamed reply on the
  Watch is the existing chunk player and has no streamed UI test (the simulator test is text only).
- Not built yet: the app side of `WS /live` (1b is the Bridge only; no Watch `LiveVoice.swift`, no iPhone socket).
- Stop on the iPhone: after Stop nothing more of that reply is shown or sent; the Bridge's own end of the turn is
  awaited for 2 seconds (it carries what he had heard), then the turn is closed on the iPhone
  (`StreamRelay.stoppedHere`), also for the Watch: when the 2 seconds run out the iPhone closes the stream itself
  (the Bridge counts a closed stream as Stop), so a failed stop call no longer leaves the status bar busy.
- Stop on the Watch after the stream ended, while the Watch still plays her voice: the iPhone keeps that turn's
  session for the length of her voice plus 10 seconds and sends `POST /talk/stop` (no `played_ms`: the Watch does
  not report how far it had played, so the Bridge's cut of her line is its own estimate).
- Stop in the iPhone's status bar on a Watch turn also sends `talk_interrupted` to the Watch (her voice stops there
  at once). A Watch Stop that arrives before the streamed turn started keeps it from starting. A turn that timed out
  on the iPhone no longer leaves its id marked as streaming.
- When the iPhone speaks a streamed reply and a sentence comes without her voice, the system voice reads that
  sentence in its turn, at the Settings voice speed.
- Chat history: the Bridge writes his line of a streamed turn when her answer starts (or the turn ends), not
  before. A stream that fails with nothing sent leaves no line; the iPhone then asks again through `POST /talk` or
  `/audio`, which writes it (before this, that fallback wrote his line twice).
- Messages typed on the iPhone while a Watch turn streams are sent when that turn ends, oldest first.
- D-57 in a streamed Watch turn: the same per-turn decision as the whole-reply path
  (`PhoneTalkVoice.phoneSpeaks(turnId:)`). While the Watch is on its charger the iPhone says the reply sentence by
  sentence and every `talk_reply` carries `spoken_on_phone`, so the Watch shows it and stays silent.

- Crisis care on the streamed paths (prepared; `bridge/care_hook.py`): when the Bridge has a crisis screen
  (`ctx.state["crisis_screen"]`, from the crisis piece; absent on this branch, and then nothing changes), his words
  of each turn are screened while she answers, as on `/talk`: `start(user_text, medical=...)` at the start,
  `finish()` at the end, `cancel()` when the turn is dropped. The `care` object rides on the last event: on `done`
  and on `error` (her brain down) of `/talk/stream` and `/audio/stream`, and on `done` and the `brain_error` of
  `WS /live` (his words there are the `commit` text). Her reply is never changed, a screen that fails costs nothing,
  and the key is absent when nothing was flagged. AmikaCore reads it as `StreamCare` on `StreamDone` /
  `StreamFailure`, and `StreamRelay.care` keeps it. Tested with a stand-in screen only. Left for the merge with the
  crisis piece: putting it on the Watch's last `talk_reply` and beside the reply on the iPhone (those fields are the
  crisis piece's), the medical instruction in her context line for streamed turns, and `care` on AmikaCore's live
  `done` event.

### 1b. Live voice as built (Bridge side only: `bridge/live_dialog.py`, `bridge/smart_turn.py`)

`WS /live` (header `X-API-Key`, optional `?session_id=`) relays one live conversation to OpenAmika's `/ws/dialog`.
The Bridge closes the client's socket last, after OpenAmika's socket is closed and the seat is free (1000 after
`bye`, 1008 after an `error`), so a client that sees the close can connect again at once. OpenAmika's socket
dropping without a close frame is `openamika_down`, like a clean close.
A client that drops while OpenAmika's socket is slow to close never leaves the seat taken (the handler may be
cancelled in the middle of that close; the seat is freed in a nested `finally`).
Tested against a stand-in for `/ws/dialog` written from its source; never run against a real OpenAmika, and no app
uses it yet. AmikaCore `LiveMessages.swift` holds the messages both ways (`LiveClientMessage`,
`LiveServerEvent`), checked against the Bridge's own output in `Fixtures/bridge/live_*.jsonl`.

Client to Bridge:

| Frame | Meaning |
|---|---|
| binary | his microphone, 24 kHz mono 16-bit PCM, any piece size up to 64 KB (the Bridge makes it 16 kHz) |
| `{"type":"playing","turn_id","index"}` / `finished` | a sentence of hers started / ended on the speaker (OpenAmika uses it to know where she was cut off) |
| `{"type":"end_turn"}` | "I have finished": OpenAmika commits what it heard |
| `{"type":"stop"}` | Stop her: answered with `stop_audio` and `done` (`interrupted: true`); the rest of that turn's voice is dropped |
| `{"type":"text","text"}` | a typed line inside the live conversation |
| `{"type":"ping"}` | keeps the session open (30 s without any frame ends it) |
| `{"type":"bye"}` | end the session |

Bridge to client: `ready {sample_rate: 24000, format, voice, smart_turn, idle_s}`, `speech_start`, `partial {text}`,
`cancel`, `transcript {text, turn_id}`, `status {phase: thinking|speaking, turn_id}`,
`sentence {turn_id, index, text, emotion, avatar_state, sample_rate, duration_ms, pause_after_ms, audio_base64}`
(24 kHz PCM; empty when her voice could not be made or is not WAV), `sentence_failed {turn_id, index}`,
`stop_audio`, `done {turn_id, interrupted}`, `end_of_turn {probability}`, `still_talking`,
`error {error, message, owner?}` followed by close 1008. `error` values: `live_busy` (`owner`: `desktop` her
desktop window, `browser` a tab on the PC, `phone` another /live client, `maintenance`), `openamika_down`, `idle`,
`brain_error` (the session stays open), `live_failed`.

Rules:
- One /live client at a time. OpenAmika's socket is closed the moment the client leaves, says `bye`, goes silent
  for 30 s or errors, so her seat on the PC is free again.
- Her brain's events (`ai_surface_*`, `ai_deep_*`, receipts, timelines) are never passed on: they can carry her
  reasoning. Her words reach the client only as the sentences she speaks.
- Smart Turn v3.2 (optional: `pip install -r requirements-smartturn.txt`, `python -m bridge.smart_turn`; the model
  file is checked against a pinned SHA-256 and is not in git): at each `partial` (a short pause) the model hears the
  last 8 s; above the threshold (0.5) the Bridge sends OpenAmika `{"type":"stop"}` and the client `end_of_turn`. An
  answer that arrives after he spoke again is dropped. When he speaks again within 4 s of such a stop and before her
  voice, the stop was wrong: the client gets `still_talking`, the threshold rises by 0.1 (to 0.9 at most) for the
  session, and OpenAmika joins the new speech to the same turn (its `continuation`). A model error switches Smart
  Turn off for the session. Without the model, OpenAmika's own pause rule ends his turn.
- Measured in the sandbox only (4-core Linux cloud CPU, the real model): 43-70 ms per answer. Not measured: the
  user's computer (a Mac laptop, D-52),
  how often it stops him too early in real speech, anything end to end.
- Changes worth offering OpenAmika: a client message that stops her (today only her brain can; the Bridge tells
  OpenAmika the dropped sentences were played, so her history holds the whole reply although he heard part of it);
  a `kind` on the busy refusal for a browser tab (the Bridge matches the English sentence); a choice of audio format
  per client (the relay needs WAV, the server-wide default).

## 2. Approvals (#3, #27, #29)

```
GET  /approvals                      -> {approvals: [Approval]}
POST /approvals/{id}  {decision: "approve"|"deny", text?}  -> {ok, result}
Approval = {id, source: "bridge"|"openamika_call"|"openamika_job", title, detail, server?, job?,
            risk: "low"|"high", created_at, expires_at?}
```

- `openamika_call`: a `pending` entry. Approve is brain `/api/build_f/tools/approve {id}`; deny is
  `/api/build_f/tools/dismiss {id}`. Title "Let Amika run {server} {tool}?"; detail is every argument whole, who it
  goes to first, each value quoted. One over 4,000 characters says so and can only be denied (409
  `too_long_to_show`). The id ends in a digest of the server, tool and arguments, so an Approve for words that changed
  since decides nothing (409 `card_changed`).
- `openamika_job`: a job whose `pending` is an approval. Approve or deny is `/api/build_f/tools/approve {server, job,
  approved}`.
- `bridge`: Bridge-made actions (e.g. sending a reply that started on the iPhone without a confirmation, or a soul
  change). Ids are prefixed `br-`.
- Never auto-approve. With no decision there is no action. A decision on an unknown or expired id is 404.
- **Watch gesture (#27):** hold the card 0.8 s to approve (a ring fills, haptic on completion); tap × to deny.
  Releasing before the ring is full does nothing. The card leaves the screen after 10 s without a decision. The
  approval stays pending in the inbox until its source expires it.
- Complication: a badge with the pending-approvals count. Notification category `amika-approval` with Approve
  (`.authenticationRequired` on iPhone) and Deny.
- As built (branch claude/v15-approvals, all additive): `GET /approvals` also returns `openamika: "up"|"down"|"mock"`;
  with the brain down it still lists Bridge approvals (200). Ids: `oc-<pending id>`, `oj-<server>-<job>-<pending id>`
  (a decision on a stale job approval is 404), `br-<random>`. Decision errors: 404 `unknown_approval`, 409
  `already_decided` (br-) or `iot_not_accepted`, 502 `openamika_down`/`brain_refused`. A job `pending` of kind
  `question` is not an approval: it shows on the job (`question`) and is answered with `/jobs/.../answer`.
  Bridge approvals: `ctx.state["approvals"].create(kind, title, detail, payload, risk, ttl_s)` with a handler per
  kind (`register_handler`); built in: `reply`. Rows (payload included) are purged after 24 h. AmikaCore
  `ApprovalsSummary` (pending count, badge) is what the complication reads.
- WatchConnectivity (AmikaCore `WCMessage`): `approvals_request` (Watch), `approvals_push` (iPhone: open approvals +
  jobs line), `approval_decision` and `job_stop` (Watch, sent now, never queued), `action_result` (iPhone).
- After review (docs/reviews/v15-approvals.md), still additive: a job approval id that two jobs would share (a "-" in
  both a server and a job name) becomes `oj-h<hash>` for both; other ids are unchanged. More decision errors: 410
  `handler_gone` (br-, its kind has no handler now), a br- handler's own error (`unknown_thread` 410, `empty_reply` 400,
  `handler_failed` or the send's error 502; on 502 the approval is pending again), and 200 `{ok: false, error:
  "tool_failed"}` when an approved call ran and its tool failed (the brain's `is_error`). A brain 400 counts as gone
  (404) only when it says "Unknown"; other brain refusals are 502 `brain_refused`. A malformed brain status is
  `openamika: "down"`. The `reply` kind sends `payload.text` (or the decision's `text`, when given) to
  `payload.thread_id`/`source` through the live `digest_feed`, like `POST /reply`. On the Watch, a decision that did
  not land (not sent, or any error but `unknown_approval`/`already_decided`/`tool_failed`) puts the approval back:
  open, counted, its card can show again (AmikaCore `ApprovalQueue.settle`). `approvals_push` goes only while the
  Watch is reachable; the Watch asks with `approvals_request` when its home appears.

## 3. Jobs (#9, #10, #25, #32)

```
GET  /jobs                               -> {jobs: [Job]}
POST /jobs/{server}/{job}/stop           -> {ok, result}
POST /jobs/{server}/{job}/answer {text}  -> {ok, result}
Job = {id, server, task, state: "running"|"waiting"|"done"|"failed", step, started, updated, result?, error?,
       needs_you: bool}
```

As built: `GET /jobs` also returns `helpers: [{name, enabled, connected, kind}]` (agent helpers only, for the
#8 helpers row) and `openamika`; a `Job` also has `question` (the helper's question when it waits for an answer).
OpenAmika's `stopped` shows as `failed` with error "Stopped.".
Also `POST /jobs/stop {server, job}` and `POST /jobs/answer {server, job, text}` (what the apps use): names in the
body, since the router decodes `%2F` before matching a path. `server` may be the cleaned name `/jobs` shows; the
Bridge maps it back to the brain's exact name. A blank answer is 422 `empty_answer`.

The Bridge maps OpenAmika job states onto the four above. A job is `waiting` with `needs_you` when it has
`pending`. The iPhone's Sparks screen is a board with columns Running / Waiting for you / Done / Failed. The Watch shows "3 jobs,
1 needs you" and a Stop on the current one.

## 4. Pairing by QR (#30)

- `GET /pair`: served **only to 127.0.0.1/::1** (403 otherwise). An HTML page showing a QR code, plus the same QR
  printed as text by `python main.py --pair`.
- QR payload: `amika://pair?v=1&n=<bridge name>&u=<url1>,<url2>&t=<token>`, where the URLs are the LAN URL, the
  `.local` name and the Tailscale URL if set. `t` is a 128-bit one-time token valid 5 minutes. **The API key is
  never in the QR.**
- `POST /pair/verify {token, device_name}` gives `{api_key, bridge_name, urls}` once. Then the token is dead. Wrong
  tokens count toward the same 10-per-minute lockout as wrong keys.
- iPhone: Settings > Pair Bridge opens a QR scanner (AVFoundation metadata output, `.qr`). It parses with
  AmikaCore `PairingLink`, tries each URL, saves the key in the Keychain and syncs to the Watch. Manual entry stays
  as the fallback.

## 5. Alerts when the app is closed (#1, #15) — D-005

`bridge/alerts.py` delivers an `Alert {kind: "call"|"notify"|"passive", title, body, deep_link}` through the
configured channels, in order:

- `app`: queued. The iPhone fetches `GET /alerts?since=` on launch, on background refresh and on the hourly wake.
- `bark` (`BARK_SERVER`, `BARK_DEVICE_KEY`, `BARK_ENCRYPTION_KEY`): POST to a self-hosted bark-server or the
  public `https://api.day.app`. `kind: call` uses Bark's `call=1` (rings about 30 s) and `level=timeSensitive`.
  With `BARK_ENCRYPTION_KEY` set, the payload is AES-encrypted end to end (Bark's `ciphertext`), so neither a public
  server nor APNs reads it. On the public server without encryption, the body is reduced to "Amika: <kind>".
- `apns`: designed, **off**. It needs a paid Apple Developer account (D-005). The PushKit/CallKit call path plugs
  in here.
- Quiet hours (and the iPhone-reported Focus) turn `call` into `notify` and `notify` into `passive`. Proactive
  alerts are capped at 2 per day.

## 6. Scheduled tasks and proactive turns (#15, #22, #33)

`/scheduled-tasks` CRUD with `{id, cron, prompt, enabled, deliver: "call"|"notify"|"digest"}`. Built in: the
hourly digest and a daily summary at 21:00. The runner sends `prompt` to her as an `inject` and delivers her reply
as an Alert. OpenAmika's own proactive turns are captured by the live brain client and delivered as `notify`
alerts, capped at 2 per day.

## 7. Talk modes and hands-free entry (#5, #6, #26)

- `AmikaSettings.talkMode`: `holdToTalk` (default, #26: hold anywhere on Home, release to send, haptic on start and
  release), `tapToTalk`, `voiceChat` (continuous, VAD-ended turns, barge-in: speaking while she talks stops her
  and starts a new turn).
- **No always-on custom wake word.** watchOS gives third-party apps no on-device "Hey Amika" detector, and spec 16.4
  forbids always-on listening. The hands-free ways in are: Siri via an App Intent ("Hey Siri, talk to Amika"), the
  Action Button on Ultra (the same App Intent), Double Tap on the Talk button (`.handGestureShortcut(.primaryAction)`),
  and `voiceChat` mode while the app is open.
- **Exception, D-007 (the user's request, 2026-12-02):** an opt-in **Always Listening** switch ("Hey Amika"), off by
  default, behind a one-time consent screen, started by a tap on the Watch. The Watch's energy VAD sends short
  snippets to the iPhone, whose on-device recognizer checks the phrase; a match starts a turn through TalkModes'
  `.wake` input. Contract, states and limits: `docs/ALWAYS_LISTENING.md`. WC messages: `wake_snippet`, `wake_result`,
  `listening_status` (WCMessage `.listening`). Pet: `AlwaysListeningEngine.shared.isListening` drives
  `listeningForWakeWord`.
- Quick Idea (#17): `POST /ideas {text}`, `GET /ideas?since=` (feature store, purge after 30 days). A Watch
  button dictates and sends, queued offline.
- Send to Phone (#35): WC `send_to_phone {id, text}`. The iPhone adds it to Chat and posts a local notification.

## 8. Amika Pet (#7) — D-006

`PetState`: `idle, listening, thinking, talking, working, waitingForYou, happy, sad, sleeping`. It comes from
AmikaCore `PetState.derive(talk:, jobs:, approvals:, quietHours:, lastOutcome:)`. Precedence: waitingForYou >
talking > listening > thinking > working > the last outcome (happy/sad, for 10 s) > sleeping (quiet hours) > idle.

Added by pet-everywhere (lead accepted): `listeningForWakeWord` (opt-in Always Listening armed, D-007), between the
last outcome and sleeping, so she never looks asleep while the mic is armed.

`AmikaFace` is code-drawn vector art (SwiftUI shapes) with one look per state, breathing, blinking and mouth
movement, and still under Reduce Motion. It appears on the Watch home, the complication (all 4 families plus the
Smart Stack), the iPhone Live Activity (Dynamic Island compact/minimal/expanded, Lock Screen, StandBy) and iPhone
widgets. During quiet hours she sleeps, with no motion.

## 9. Actionable notifications (#29)

| Category | Actions |
|---|---|
| `amika-hourly` | Open Digest · Snooze 1h · Mute Today |
| `amika-digest-item` | Reply (text input; sending = the confirmation) · Mark Done |
| `amika-approval` | Approve (auth required) · Deny |
| `amika-job` | Hear Result · Open |
| `amika-idea` | Open |

## 10. Ownership (parallel build, one branch each)

| Piece | Owns (new files) | Touches (additive, at the end of the file) |
|---|---|---|
| streaming-voice | `bridge/streaming.py`, `bridge/live_dialog.py`, AmikaCore `StreamEvents.swift`, Watch `Streaming*.swift` | `app.py`, `PhoneModel`, `WatchViewModel` |
| approvals-jobs | `bridge/approvals.py`, `bridge/jobs.py`, `bridge/openamika_tools.py`, AmikaCore `Approvals.swift`, `Jobs.swift`, Watch `ApprovalCard.swift`, Phone `SparksView.swift` | `WCMessage.swift` (new cases), the view models |
| pairing-onboarding | `bridge/pairing.py`, AmikaCore `Pairing.swift`, Phone `PairingScanner.swift`, `OnboardingView.swift`, Face ID lock | `PhoneViews` Settings |
| alerts-proactive | `bridge/alerts.py`, `bridge/scheduler.py`, Phone `Notifications.swift`, `HourlyScheduler.swift` | `project.yml` (none), `PhoneModel` |
| pet-everywhere | AmikaCore `Pet.swift`; `AmikaFace.swift` (shared by Watch, complication, iPhone); `AmikaComplication/`; `AmikaWidgets/`; `AmikaLiveActivity/` | `project.yml` (new targets), the Watch home |
| watch-interaction | AmikaCore `TalkModes.swift`, Watch `HoldToTalk.swift`, `AppIntents.swift`, `QuickIdea.swift`, HealthKit and background refresh; `bridge/ideas.py` | `WatchViews`, `Settings.swift` (new fields at the end) |
| crisis (D-31, docs/CRISIS.md) | `bridge/crisis.py`, `tools/get_guard_model.py`, `tools/crisis_eval.py`, AmikaCore `Crisis.swift`, `Shared/CrisisCardView.swift` | `app.py` `/talk` (optional `care`), `PhoneModel`/`PhoneViews` (Chat, Home, Settings), `WatchViewModel`/`WatchViews`, `Settings.swift`, `WCMessage.swift` (`care_categories`), Lab |

## 5a. Alerts as built (alerts piece, additive)

Routes (all with the Bridge token):

- `GET /alerts?since=<ISO time>&limit=50` → `{alerts: [{id, kind, requested_kind, title, body, deep_link, category,
  data, proactive, created_at}], quiet_hours, focus}`. Kept 7 days; Delete All wipes them.
- `POST /alerts/focus {focus, until?}`: the iPhone's Focus (no `until` = 2 h).
- `GET /alerts/channels`, `POST /alerts/test {kind}`.

Categories the Bridge accepts: `amika-digest-item`, `amika-approval`, `amika-job`, `amika-idea`, `amika-look`. Today
only the work watcher sets any (`amika-approval`, `amika-job`); nothing produces `amika-digest-item` or `amika-idea`
alerts yet, and `amika-look` is posted by the iPhone itself. Setup and
encryption: docs/BARK.md. The iPhone registers every category in one place, AmikaPhone `Notifications.swift`
(AmikaCore `NotificationCatalog`), including the hourly's `amika.hourly`.

## 6a. Scheduler API (alerts piece, additive; for heart, story and other features)

HTTP: `GET /scheduled-tasks`, `POST /scheduled-tasks {title, cron, prompt, enabled, deliver}` (201),
`PATCH /scheduled-tasks/{id}`, `DELETE /scheduled-tasks/{id}`, `POST /scheduled-tasks/{id}/run`. `cron` is 5 fields
in the Bridge's `TIMEZONE` (`*`, `*/n`, `a-b`, `a-b/n`, lists; 7 = Sunday). `deliver`: `call`, `notify`, or `digest`
(a `passive` alert). On a DST night a repeated time runs once, a missing time is skipped (D-15); a missed minute is
caught up for 5 minutes only.

In Python, from another feature's `register(app, ctx)` (listed after `bridge.scheduler` in FEATURES):

```python
from bridge.alerts import Alert
from bridge.scheduler import BuiltinTask

scheduler = ctx.state["scheduler"]          # bridge.scheduler.Scheduler
hub = ctx.state["alerts"]                   # bridge.alerts.AlertHub

# A task the user sees in /scheduled-tasks and can turn off or retime, but not delete or re-prompt.
scheduler.register_builtin(BuiltinTask(
    id="builtin-heart-checkin",            # must start with "builtin-"
    title="Heart check-in",
    cron="30 14 * * *",
    deliver="notify",                       # call | notify | digest
    proactive=True,                         # counts against the cap of 2 a day; skipped ("capped") when spent
    prompt="...",                           # sent to her as an inject; her reply becomes the alert
    # or: run=async_fn(now) -> Optional[Alert] to build the alert yourself (None = nothing to send)
    # context=async_fn() -> str            # extra context line for the inject (marked untrusted)
))

# Or deliver directly:
result = await hub.deliver(Alert(kind="notify", title="Amika", body="...", proactive=True))
# result.delivered / .capped / .kind (after any downgrade) / .downgraded_by ("quiet_hours" | "focus") / .channels
hub.proactive_left()                        # 0..2, counted by local day in TIMEZONE
```

Rules: anything she starts herself is `proactive=True` (cap 2 per local day, across midnight and DST as tested);
answers to something the user is waiting for (an approval, a job, a reminder they set) are not proactive. Quiet
hours and Focus downgrade one step (`call`→`notify`→`passive`) and never drop. With OpenAmika down, an inject task
sends its own prompt text titled "(Amika is offline)". The hourly belongs to the devices (`builtin-hourly`,
`runs_on: devices`): it is listed, but the Bridge never fires it.

A task's `last_status` (review r2; Swift reads it as a free string): `sent`, `sent_offline` (OpenAmika down: her
reply replaced by the prompt), `capped` (the day's 2 proactive are spent), `held_quiet_hours` (proactive at night: not
sent and, for a prompt task, not injected), `failed` (the task raised; logged with `error_kind`), `nothing_to_send` (a
`run` returned None), `empty_reply`. `POST /scheduled-tasks/{id}/run` while the same task is running answers 409
`already_running`.

Added for heart (2026-12-02):

- `scheduler.claim_proactive(now, kind, *, quiet_exempt=False) -> bool`: takes one of the day's 2 slots for something
  that is not sent as `Alert(proactive=True)` (a Watch moment). False when the cap is spent, in quiet hours (unless
  `quiet_exempt`) or in Focus. Claims and proactive alerts share the one counter; Delete All wipes both. An alert sent
  after a successful claim goes with `proactive=False` (already counted).
- `Alert(..., quiet_exempt=True)`: quiet hours do not lower it (bedtime fires at quiet-hours start); Focus still does.
- `BuiltinTask(cron_from=lambda: "<cron>")`: a schedule that follows settings, asked on every tick and listing; it
  wins over `cron` and the user's cron edit; a bad answer falls back to the stored cron.

Added after the heart review (2026-12-02):

- Each alert in `GET /alerts` carries `expires_at` (`call` 30 min, `notify` 6 h, `passive` 24 h after `created_at`). The
  iPhone (AmikaCore `AlertPostingPolicy`) does not post an expired alert, and posts one fetched more than 10 min late
  while the Bridge reports quiet hours as `passive`.
- Delete All deletes the user's scheduled tasks; every built-in returns to its default (cron, enabled) with no run
  history, at once, without a restart. The store's count is the user's tasks only.
- A sender may set its own earlier expiry with `data["expires_at"]` (ISO-8601 with offset); the earlier of it and the
  kind's window wins, an unreadable one is ignored. Heart's bedtime uses quiet start + 30 min.

After the review of v15-alerts (docs/reviews/v15-alerts.md):

- Corrections to section 5: the iPhone never reports Focus (the Focus status API needs a paid account); quiet hours
  do the downgrading. Proactive alerts in quiet hours are held: not sent, no slot used (`DeliveryResult.held`).
- `deliver` stores the app copy and takes the proactive slot before any await; each channel's failure is its own
  (`"error"`). `BARK_SERVER` must be a URL httpx can post to, checked at startup. Bark gets `isArchive=0`.
- Expiry is from the requested kind; late or expired alerts are posted passive, never dropped.
- The tick isolates each task; a fall-back hour's second pass runs nothing; a brain blip keeps the known approvals.
- The iPhone registers `amika://` and links select a tab (AmikaCore `DeepLink`); Reply needs authentication;
  Approve / Deny failures are reported; only a tap on the Look notification takes the photo.

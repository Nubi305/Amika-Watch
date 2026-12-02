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
| `done` | `TalkResponse` fields + `timing: {stt_ms, brain_ms, tts_ms}` | always last on success |
| `error` | `{error, fallback_text}` | then the stream ends |

The iPhone relays these to the Watch as `talk_reply` messages (spec 22.2): `text` → `text_chunk` (`text_is_final`
false), `sentence` audio → audio chunks in order, `done` → `text_is_final` true. A Stop on the Watch sends
`talk_interrupted`. The iPhone closes the stream, and the Bridge cancels the turn: a new brain `message`, or
`stop` on a helper job.

## 2. Approvals (#3, #27, #29)

```
GET  /approvals                      -> {approvals: [Approval]}
POST /approvals/{id}  {decision: "approve"|"deny", text?}  -> {ok, result}
Approval = {id, source: "bridge"|"openamika_call"|"openamika_job", title, detail, server?, job?,
            risk: "low"|"high", created_at, expires_at?}
```

- `openamika_call`: a `pending` entry. Approve is brain `/api/build_f/tools/approve {id}`; deny is
  `/api/build_f/tools/dismiss {id}`. Title "Let Amika run {server} {tool}?"; detail is the arguments, sanitized and
  cut to 160 characters.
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

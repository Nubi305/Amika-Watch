# Continuations (2026-12-02, after the Opus sessions hit the account's weekly usage limit)

The original sessions stopped mid-work; some had fixes committed locally that never reached GitHub. Each section below
is a new session's task: start from the named base, work on the named branch, and do the list. Read your piece's brief
(docs/briefs/<piece>.md) and its reviews (docs/reviews/v15-<piece>*.md) on claude/epic-brown-wgr4lg first: they say
what was built and what is wrong. Everything in the briefs still applies (rules R-001..R-006, D-009 privacy, tests red
before / green after, "not measured" for anything unmeasured, push only to your branch, never force-push, no PR, one
report to the lead with send_message at the end: session_01E2Fzvjg9MPV57DYBrUApSA).

CI DISCIPLINE (stricter than before): macOS runners queue for hours. Your judges are the Linux ones: Bridge pytest,
`swift test` for AmikaCore, `swiftc -parse` on every app Swift file you touch, and careful reading for Swift 6 errors
(statements inside @ViewBuilder closures, memberwise inits of AmikaCore types used from apps (internal: add public
init), @MainActor declarations called from nonisolated test code, non-Sendable statics). Push app or CI code at most
once every 2 hours, batched; the lead's CI run compiles your branch once merged and is the real Apple judge. Docs,
notes and Bridge-only pushes are cheap.

## perf-b  (base origin/claude/v15-perf, branch claude/v15-perf-b)
The old session's D-47 work and the r2 fixes were never pushed; redo them on top of f2bf14a.
1. docs/reviews/v15-perf-r2.md BLOCKING: PlaybackBuffer.takePlayable's 1 s skip clock starts when a gap shows, not when
   her queued voice runs out, so in-time resends are dropped. Start the clock only once the player is dry (pass
   playsUntil in); add a "voice skipped" count to the lab and a test; first-voice p50/p95 must not move.
2. Same review: N1 move Talk to .speaking on the first audio that plays; N2 ignore text after textIsFinal for a talkId;
   N3 reset replyHasAudio/replyFallback per turn; N4 stop draining after Stop; N8; the spec citation 18.8 comment.
3. D-47 (docs/DECISIONS.md): uploads 16 kHz 16-bit mono PCM, replies stay 24 kHz. Split AudioFormat into upload and
   reply formats and move every caller; the Watch records at the hardware rate and converts with AVAudioConverter
   (sample-rate conversion only); the rate rides in the existing `audio_format` string ("pcm16_16k_mono") on
   talk_request and POST /audio, a missing value meaning 24 kHz; the Bridge passes the rate to transcribe(); a test
   posts 16 kHz audio end to end; fixture audio_request_16k.json decoded by AmikaCore; lab re-run, PERF.md cites D-47.

## voice-b  (base origin/claude/v15-voice, branch claude/v15-voice-b)
Read docs/reviews/v15-voice.md and docs/SPEC_STATUS.md section 2.1. Check what the branch's last code commit already
did, then:
1. BLOCKING B1: while her hourly line plays into an open Always Listening mic, pause wake detection for the playback
   plus a short tail (a line containing the wake phrase must start nothing; test).
2. BLOCKING B2: every planned hour is recorded as spoken, late or missed when the app next runs ("She spoke at :00").
3. BLOCKING B3: the smart alarm re-checks the hour (muted, snoozed, quiet hours, voice off, VoiceOver) at fire time and
   disarms on those changes.
4. N1 WKApplicationDelegate handle(extendedRuntimeSession:); N2 re-arm after an early invalidation; N3 never speak over
   a Talk turn; N4 deactivate the audio session after each hour; N9 Delete All covers HourVoice and the smart alarm's
   keys (red team's DeleteAll is on the lead: use it); N13 real DeviceConditions; N11 check or reword the Health claims.
5. Her voice at :00 for real (audit 2.1, H): LiveOpenAmika.synthesize() over the voice-server path Talk uses (24 kHz),
   wired as /hourly/clip's provider in live mode; test with a fake voice server. Watch off the wrist or charging: the
   iPhone plays her clip. AirPods lost mid-speech: pause and ask "continue on Watch speaker?"; reuse watch-interaction's
   AudioDisruptionPolicy (AmikaCore) rather than a second policy. iPhone speech outside Always Listening; the hourly
   notification sound and Haptics Only patterns (spec 19.2, 18.9).
6. Heart is merged on the lead: add `HealthKitManager.shared.companionActive = { CompanionMode.shared.isActive }` in
   wireVoiceRoutes(), and keep the HealthKit entitlement identical in shape to the lead's.

## alive-b  (base origin/claude/v15-alive, branch claude/v15-alive-b)
docs/reviews/v15-alive.md and v15-artpack.md. The old session fixed these locally and never pushed; redo them:
1. Live2D: Live2DScheme.bridgePath accepts and drops a query on /live2d/files/ (OpenAmika serves '<file>?v=<hash>'),
   still refuses one on /live2d/models and /live2d/runtime; tests with ?v= and traversal behind a query.
2. iPhone lip-sync: PhoneVoice feeds VoiceMouth (the reply's PCM before play, position = player.currentTime, stop on
   finish); the director uses her voice whenever VoiceMouth is speaking. Docs say only what is wired.
3. Draw the emotion cross-fade (old look under the new, same breath/sway/gaze); Live2D mouth written in
   beforeModelUpdate; HomeAvatar retries after .failed (60 s, toggle, appear); blink and gaze schedules jump forward
   after long gaps (test: a 2-day gap under 20 ms).
4. Art pack B1: a protect hook runs on the root before any write and on every folder and file the store makes
   (staging, next, copies, pack.json, the kept tree); staging is discarded on failure, hash mismatch and 404; "Remove
   Downloaded Art" shows whenever anything is on disk; Delete All bumps a generation so an in-flight sync keeps
   nothing. File-system tests with a recording hook. Bridge: at most 256 files, no empty files, names fullmatch,
   no_art_pack a benign error kind, the art routes redacted in access logs.
5. Show the blink judge (AliveBlinkUITests) passing: report its ALIVE-BLINK lines from a CI run.

## alive-art-b  (base origin/claude/v15-alive-art, branch claude/v15-alive-art-b)
docs/reviews/v15-alive-art.md: (1) _scale_patch applies the feathered mask twice: make the exported patch composite to
exactly the full-size result, with a test bounding the pixel error on synthetic art; (2) --group-offload is a no-op at
See-through's pinned fc4440db: apply group offload yourself after loading or don't preset the pipeline, and fix the
README/help claims ("about 10 GB" is not measured unless you measure it). Then the non-blocking list. D-009 is the hard
rule: no image, reference photo or description of a real person is ever committed.

## context-b  (base origin/claude/v15-context, branch claude/v15-context-b)
docs/reviews/v15-context.md. Check what the branch's last commit already fixed, then all four blocking items: bandit
B105 on home.py's placeholder; DayContextRelay must route every POST /settings through the lead's BridgeSettingsSync
(AmikaCore; PhoneModel.pushSettings) and on a 409 call forget() and let it resend; CalendarContext.next ranks timed
upcoming events before all-day ones; the next-event complication and Smart Stack line use .privacySensitive(), and
.github/scripts/test_lockscreen_privacy.py also catches event titles and places. Then N1-N8.

## crisis-b  (base origin/claude/v15-crisis, branch claude/v15-crisis-b)
Finish docs/briefs/crisis.md from where the branch stands (the old session stopped mid-work; read its commits and
docs/CRISIS.md). Add the medical note: a "medical" category beside crisis from the same guard call (or a keyword rule
with tests if the guard has no such category), attaching "Amika isn't a medical professional. For medical advice, talk
to a doctor." in the `care` object; it never changes or hides her reply; exactly one place decides (bridge/openamika.py
today adds it only when health values are present). Tests: a medical question with Health Context off gets the note;
small talk does not. The crisis helplines are for the United States.

## bridge-ops-b  (base origin/claude/v15-bridge-ops, branch claude/v15-bridge-ops-b)
Finish docs/briefs/bridge-ops.md from where the branch stands (the old session stopped mid-work).

## talkloop-b  (base claude/epic-brown-wgr4lg, branch claude/v15-talkloop-b)
On the lead (run 46923076146 at 87c65c9) check (b) fails: test_b_five_turns_and_she_remembers_the_name answers "Your
name is Amika. How can I help you today?". It passed on the talkloop branch and decoding is greedy, so something on the
lead changes what reaches the brain. Dump the exact prompt the stand-in receives on the talkloop branch and on the lead
and find the difference (context lines from persona_cache, moments, alerts, health context, untrusted labels, the
audio path). If the lead's context makes her confuse her own name with the user's, that is a real Bridge bug: fix the
context wording with a test. If it is only the 0.5B stand-in's weakness, make the check robust without loosening it.
Report the finding before pushing a fix.

## heart-b  (base claude/epic-brown-wgr4lg, branch claude/v15-heart-b)
docs/reviews/v15-heart-r5.md: B5 (Health Context turned off while a stress ask is waiting shows two check-ins: don't
present a stress push if the ledger shows one since its ask, or skip the Watch-only branch while an ask is out; test),
then NB1 (ask ids survive a relaunch), NB3 (a resend under the same id must not present the old morning text), the
"at most 2 a day" texts (HeartRelay.swift:53, Moments.swift:8: with Health Context off a Watch-only check-in comes on
top), MorningView's stale "no Delete All" text, and a Watch clock set back must not skip the daily limit.

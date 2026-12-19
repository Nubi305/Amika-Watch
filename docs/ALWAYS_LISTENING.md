# Always Listening ("Hey Amika") — design, limits, measurement plan

Decision D-007 (the user, 2026-12-02: "Make it always on or a switch that I can have is always on"). This supersedes
spec 16.4/16.16 and V15_DESIGN section 7's "no always-on wake word" **for this one opt-in feature only**. Research:
`memory/findings/listening.md` (F-listening-01). Nothing below has run on a real Watch or iPhone yet: **not measured**.

## What the platforms allow (F-listening-01, Apple docs and Apple engineers' forum answers)

| Fact | Consequence here |
|---|---|
| watchOS: `UIBackgroundModes audio` (App Store Connect refuses `audio` in WKBackgroundModes, ITMS-90362) + an active `playAndRecord` session keeps recording in the background, but recording must be **started from a user action in the foreground** and **cannot resume by itself** after a call or Siri interruption | The Watch shows **Start listening**; an interruption pauses listening, posts "Tap to resume listening" and the status says *Paused - tap to resume*. It never claims to listen when it is not. |
| watchOS has **no Speech framework** (no `SFSpeechRecognizer`, no `SpeechAnalyzer`) | The Watch only detects *that someone speaks* (energy VAD). The words are checked on the iPhone. |
| iOS: audio background mode + a session activated in the foreground keeps recording; on-device recognition has no 1-minute limit; background recognition is undocumented | The iPhone checks snippets with on-device `SFSpeechRecognizer` (`requiresOnDeviceRecognition`). Whether this works with the iPhone locked: **not measured** — test it. |
| Free Apple ID: Background Modes allowed, Siri capability not | No Siri entitlement is used. |
| Battery cost of continuous listening: no published number | Every screen says **not measured** until the user measures. |

## How it works

```
Watch mic ─► AVAudioEngine tap ─► 16 kHz Int16 ─► EnergyVAD (hysteresis) ──► nothing (silence: no traffic)
                                                    │ speech
                                                    ▼
                         0.5 s pre-roll ring + up to 2 s of speech = a snippet (RAM only)
                                                    │
                                                    ▼
             speech gate: Silero VAD on Core ML, 32 ms chunks (drops fans, music, TV hum; see "Speech gate")
                                                    │ speech, rate limit 20/min, iPhone reachable?
                                                    ▼
                      wake_snippet chunks (9,600 B, WatchConnectivity sendMessage)
                                                    ▼
iPhone: WakeSnippetAssembler ─► SFSpeechRecognizer (on-device only, contextualStrings) ─► WakePhraseMatcher
                                                    │ wake_result {matched} (never the words)
                                                    ▼
Watch: ListeningMachine ─► stop the wake mic ─► start a Talk turn (the TalkModes wake hook) ─► turn ends ─►
        2 s cooldown ─► reopen the wake mic (or "Paused - tap to resume" if watchOS refuses from the background)
```

| Piece | File | Tested where |
|---|---|---|
| `WakePhraseMatcher`, `EnergyVAD`, `PreRollBuffer`, `WakeSnippetCollector`, `SnippetRateLimiter`, `AlwaysListeningPolicy`, `ListeningMachine`, `UtteranceRecorder`, the WC messages, `WakeSnippetAssembler` | `AmikaCore/Sources/AmikaCore/WakeWord.swift` | `WakeWordTests.swift` (Linux + macOS CI) |
| Settings `alwaysListening`, `wakePhrase`, `listeningBatteryFloor`, `listeningDevice` (old saved settings still decode) | `Settings.swift` | `WakeWordTests.swift` |
| Watch engine: capture, VAD, snippet relay, interruptions, resume notification, battery / Low Power Mode | `AmikaWatch/Services/AlwaysListeningEngine.swift` | macOS CI build + UI steps `AlwaysListeningSteps` (in the Watch walk-through) |
| Watch screens: Home status line, Settings › Always Listening (Start / Stop / "That wasn't me" / Debug) | `AmikaWatch/Views/AlwaysListeningViews.swift` | UI steps `AlwaysListeningSteps` |
| Speech gate: `SpeechGate` (windows, decision), `SpeechGateStats` (Lab), `CoreMLSileroVAD` (Core ML wrapper) | `AmikaCore/Sources/AmikaCore/SpeechGate.swift` | `SpeechGateTests.swift`: logic on Linux with a fake model; the real model on the macOS CI runner |
| Silero VAD converted to Core ML (MIT) | `tools/silero_vad/`, `AmikaWatch/Models/SileroVAD.mlpackage` | CI job `silero-vad` (converts again, compares hashes and Core ML output) |
| iPhone verifier (on-device recognizer, injectable fake) | `AmikaPhone/Services/WakeVerifier.swift` | macOS CI build |
| iPhone engine (listen on iPhone, answer on iPhone when no Watch) | `AmikaPhone/Services/PhoneAlwaysListening.swift` | macOS CI build |
| iPhone Settings switch + consent screen + options + Debug | `AmikaPhone/Views/AlwaysListeningViews.swift` | UI test `ListeningUITests` |

### States (`ListeningState`)

`off` → (switch on, no consent) `needsConsent` → (consent) `armed` → (Start tap) `listening` ⇄ `verifying` →
(match) `triggered` → (turn over) `listening` … and `paused(reason)` from anywhere: `interrupted`, `lowBattery`,
`lowPowerMode`, `micDenied`, `speechDenied`, `captureFailed`.

Rules: off until the user turns it on **and** accepts the consent screen; starts only from a tap; pauses below the
battery floor (default 20 %, 0 = never) and in Low Power Mode (a tap cannot override them; when conditions are fine
again it goes back to `armed`, still needing a tap); quiet hours keep listening but her reply is **text + haptic
only**; a 2 s cooldown after a trigger stops double wakes (the iPhone and the Watch hearing the same "Hey Amika", or
her own voice); a snippet the iPhone does not answer within 4 s is dropped; at most one snippet is in flight; a Talk
turn started by hand takes the mic and listening resumes after it. A wake the iPhone heard starts the turn on the Watch
even with *Listen on = iPhone* (the Watch's own mic stays off), never toggles off a Talk turn already running, and
never opens the Watch's mic afterwards unless it was listening before. If the iPhone answers that it cannot check
(speech permission revoked, no on-device recognition), the Watch pauses with *Paused - speech recognition not allowed* instead of
claiming to listen. In a quiet-hours wake turn the Watch drops the reply's audio (`ReplyVoice`), so she is not heard
and the turn ends with the text.

VAD: the start level follows the room's noise floor; "speech" that lasts 5 s without a pause is taken as a new steady
noise (a fan switched on) and becomes the floor, so the VAD cannot stay stuck. A snippet is at most the 0.5 s pre-roll
+ 2 s, pauses included. Real Watch mic levels: not measured.

### Wake phrase matching

Case, accents and punctuation are ignored; `c/q/ck→k`, `ph→f`, doubled letters collapse, "ah/uh" count as "a", and
a name split by the recognizer is joined ("a mika"). The name counts after a greeting ("hey/hi/okay…") or at the very
start of the utterance ("Amika, what time is it?"); never in the middle of a sentence ("I told Amika"). Table-tested
positives: *hey amika, Hey Amica, hey a mika, amika, …*; negatives: *America, hey america, a Mike, Monica, hey mika,
hey Erica, ordinary sentences*. Known ambiguity: an utterance starting "a mica …" sounds like "Amika" and wakes her.
A custom phrase from Settings works the same way ("Hello Luna").

### Privacy

- Audio: only from the user's Watch to the user's iPhone (WatchConnectivity), in RAM only, released after the check (not reliably zeroed: Swift copies buffers, so a wipe can miss a copy; review N3). The
  iPhone's recognizer is on-device only (`requiresOnDeviceRecognition = true`); an iPhone that cannot recognize
  on-device refuses to turn the feature on.
- Nothing stored, nothing logged: the transcript never leaves `WakeVerifier.check`; `wake_result` carries only
  `matched`. Counters (snippets sent/checked, wakes, false wakes the user reports, pauses) are the only record.
- When the iPhone answers by itself (no Watch reachable), the request after the wake goes to the user's own PC
  Bridge (`POST /audio`) exactly like a Watch Talk turn.

### Speech gate

The energy VAD cuts a snippet whenever the room gets loud, so a fan switching on, music or the TV made snippets that
went to the iPhone and its recognizer for nothing. Before a snippet leaves the Watch it now goes through Silero VAD
(MIT, code and weights, https://github.com/snakers4/silero-vad, notice in `tools/silero_vad/LICENSE-silero-vad`):

- **Model**: `silero_vad_16k.safetensors` from the pinned `silero-vad 6.3` wheel (sha256 checked), rebuilt in plain
  PyTorch and converted with coremltools 9.0 to an ML Program (float32, 1.3 MB) by
  `tools/silero_vad/convert_silero_vad.py`. The rebuilt model matches Silero's own TorchScript model exactly on the
  script's test audio (max |dp| = 0.0). Our own conversion, not a third-party Core ML file.
- **State outside the model**: the LSTM state `h`, `c` [1,128] goes in and comes back out, so no `MLState` is
  needed. One call = one 32 ms chunk (64 samples of context + 512 new ones at 16 kHz).
- **Decision** (`SpeechGate`): each snippet starts from a zero state (its 0.5 s pre-roll lets the LSTM settle); it
  passes when at least 8 chunks (256 ms, Silero's default minimum speech) have p ≥ 0.5 (Silero's default threshold).
- **Fails open**: if the model cannot load or a prediction throws, the snippet is sent as before and counted in
  `gateErrors` ("unchecked" on the Debug row). Listening never goes deaf because of the gate.
- **Where it runs**: on its own serial queue after the snippet is cut, never on the audio tap. A snippet still in the
  gate when listening stops is dropped. Core ML is set to the CPU only (tiny model; not measured whether the Neural
  Engine would be cheaper).
- **Pinned and checked in CI**: `tools/silero_vad/requirements.lock` (every wheel hash-locked, macOS arm64). The CI job
  `silero-vad` installs it with `--require-hashes`, converts again and fails unless the weights' sha256 equals the
  committed model's and `manifest.json`'s, and on macOS runs the committed Core ML model against PyTorch.

What was checked (not on a Watch): on the PyTorch reference, espeak-ng "Hey Amika" had 15 of 44 chunks ≥ 0.5,
"Amika" 11 of 37; the tests' white noise, fan (brown noise + 60 Hz hum) and piano chords had 0 of 79. A pure
120 Hz buzz with harmonics scored 7 of 78 (just under the 8-chunk bar). The macOS tests run the real Core ML model on
the same fixture (against the PyTorch numbers), on `say` speech and on the noise, fan and music signals.

**Not measured**: time and CPU per chunk on a Watch, the battery cost, and how many real-world snippets (fans,
music, TV, other people talking — Silero passes any speech, so the TV's dialogue still goes through) it removes. The
Lab measures them: "Wake snippets per hour, no gate" / "... speech gate" (both from the same listening time), "Speech
gate: ms per 32 ms chunk" and "Speech gate: CPU ms per chunk" (this thread's CPU time; Core ML worker threads, if any,
are not counted). Battery: a Lab battery run labelled "Always Listening on".

## WatchConnectivity messages (WCMessage `.listening`)

| type | fields | direction |
|---|---|---|
| `wake_snippet` | `id, audio_format: pcm16_16k_mono, audio_data, chunk_index, total_chunks, timestamp` | Watch → iPhone |
| `wake_result` | `id, matched, origin: watch_snippet\|phone, error, timestamp` | iPhone → Watch |
| `listening_status` | `id, device, state, reason, timestamp, snippets_sent, snippets_checked, skipped_unreachable, skipped_rate_limited, wakes, false_wakes_reported, pauses` | both ways |

Settings keys (settings sync, and the Bridge's `/settings` mirror — settings only, never audio): `always_listening`, `wake_phrase`, `listening_battery_floor`, `listening_device`
(`watch` default, `phone`, `both`).

## Decisions made here (and what was rejected)

- **Snippets are 16 kHz 16-bit PCM in 9,600-byte chunks** (≈9 messages for 2.5 s). Rejected: μ-law (half the
  traffic, but an unmeasured hit on recognition accuracy); one big message (over the 10 KB rule of spec 22.2).
- **The Watch relays only when the VAD hears speech.** Rejected: streaming all audio to the iPhone (constant radio
  use, battery).
- **The iPhone answers on the Watch when reachable**, else records the request (ends 1.5 s after speech, max 10 s)
  and answers on the iPhone by the same route and order as Chat's Talk button (talk-flow item 1,
  `PhoneModel.answerWakeOnPhone` → `turn(source: .wake)`): her mind on the iPhone first, the Mac only where that path asks it
  (a Look, mail, her tools, or the "Bigger brain (Mac)" setting with a Mac paired). The Home Talk button takes the same
  route. A person who never paired a Mac is never shown or told a Mac or Bridge line on that turn (AmikaCore
  `NoMacText`, on lines the app made only: an error line or the Bridge's own fallback; never Lite's or her mind's
  words, so "the Brooklyn Bridge" in an answer stays). The wake enters by the iPhone's one turn door
  (`PhoneModel.turn(text:pcm:source: .wake)`): queued behind a running turn, at most `TurnDoor.queueWait` (30 s). Rejected: the Bridge first with the phone only on its error (the old route: "Check Mac is on" reached
  people with no Mac). Words said in the same breath as "Hey Amika" are
  not part of the request (the snippet is only for the check): say the phrase, then the request.
- **Empty listens end Voice Chat** (talk-flow, AmikaCore `TalkModeController`, `.heardNothing`): a listen that heard
  no speech opens one more, quietly; `emptyListensToEnd` (2) such listens in a row end the talk and the mic stays off.
  Any turn with speech resets the count; any other failure still ends it at once. The Watch's call (a listen ending
  `.failed(.didNotHear)` sends `.heardNothing`, not `.turnFailed`) is watch-real's; until then one empty listen ends
  Voice Chat, as before. On a device: not measured.
- **Stop phrases end a talk with no touch** (talk-flow item 2, AmikaCore `StopPhrase`): "stop", "shh", "that's all",
  "never mind", "goodbye": since round 2 a closed grammar over the whole utterance, [filler]* core ([filler]* core)*
  [filler]*, where cores (two acts: stop her voice, end the talk) and fillers ("hey", "okay", "please", "thanks", "for
  now", "Amika", "could you") are closed lists and every word must be consumed. A stop word inside a sentence is never
  enough ("stop the timer", "don't stop" leave words no list holds), and a question is not taken unless it opens as a
  polite order ("could you stop?") or ends in a tag ("stop, okay?"). Round 1's flat list reached 11 of 40 on the lead's
  blind set (16 of 40 with nothing flagged by the screen); the grammar's dev set (180 lines by a fresh subagent) went
  from quiet 26/60, end 34/60 to 59/60 and 60/60, ordinary 0/60 both times. The lead's blind set on the grammar
  (11a9a0b): 34 of 40 taken alone (bar 36), ordinary 0 of 60, crisis 0 of 20; 32 of 40 with crisis round 8's screen
  in front (the lead's run on 0482ec8e). Round 3 (dev2.json, 200 lines by a fresh blind subagent, traps first; closed
  whole-utterance cores and fillers only, D-434; "end it" alone left out, a crisis risk): end 31 to 40 of 40, polite
  17 to 29 of 30, quiet 13 to 20 of 20, curt 10 of 10, ordinary 0 of 100; round 2's set still 119 of 120, ordinary 0 of
  60; the backstop's 195 crisis lines taken 0. Dev counts, not blind: the lead scores the blind set. Before round 8: 20 of 40 with the round 7 screen,
  which flags 19 of the 40 closers (a flagged utterance is never a stop; docs/KNOWN_ISSUES.md). Order on every spoken iPhone-answered turn: the crisis screen (any verdict and the rule takes nothing; a screen that
  has not answered within 2 s means not a stop, never the backstop's timeout verdict), her
  hands (a line from them means they took it: "cancel" with a booking pending, "never mind" on the which-one slot),
  the stop rule, her mind. Taken: her voice stops, a short haptic, nothing goes to her mind, nothing is learned, no
  turn is kept, and neither the pocket day nor her mail memory counts it (reviewer 38-10; the pocket day closes it as
  `interrupted`). A Watch turn gets the end of a stopped turn (error "interrupted"), as for Stop, naming the act in
  the optional key `stop_phrase` ("stop_voice" or "end_talk"); `StopEnding.talkInput` makes "stop" listen again in an
  open Voice Chat and "that's all" end it (wired on the Watch by watch-real; until then see docs/KNOWN_ISSUES.md). On
  the iPhone's own wake turn there is no open talk: both stop her voice, with different haptics. Turns the Mac answers
  are not read by it (the iPhone does not transcribe them). Rejected: a stop word found inside a sentence ("stop the
  timer"), and a list of exceptions to it (D-431).
- **Candidate, not built: a keyword detector on the Watch itself**, so the Watch stops sending speech snippets to
  the iPhone for the check (the battery and radio risk of the snippet relay). Another project's wake design names an
  open-vocabulary keyword spotter for typed phrases with no training (sherpa), free and with no key, firing only after
  a few consecutive over-threshold frames, with a sensitivity default chosen because a lower one let near-misses
  through. Before anyone builds it, the model's licence is read at its source: one ready-made wake model family
  already checked is non-commercial. Its size, battery and false wakes on a Watch: not measured.
- **The listening messages are one `WCMessage.listening` case** wrapping `ListeningMessage`, so the shared
  `WCMessage.swift` gets four small additions instead of three cases in every switch (other sessions edit it too).
- **Wake starts a turn through the TalkModes wake input** (`startTurnFromWakePhrase` → `startTurnFromWake()`), so
  the talk mode, the Water Lock and low-battery gates, the start haptic and the pet apply to wake turns as to any
  turn; this engine plays no haptic itself so it is felt once. Quiet hours still go through `ReplyVoice`.
- **Pet look**: `AlwaysListeningEngine.shared.isListening` is the `wakeWordArmed` input of `PetState.derive`
  (`listeningForWakeWord`).

## Delete All (when it is built)

It must also clear the UserDefaults keys `amika.listening.counters` (Watch and iPhone) and `amika.listening.consent`
(iPhone). They hold counts and a flag only, no audio or words.

## Phase 2 (design only, not built): an on-Watch wake model

Goal: cut WatchConnectivity traffic and battery by deciding on the Watch.

1. **Enrollment** on the iPhone: the user says "Hey Amika" 10+ times (different rooms, distances, with AirPods off),
   recorded on the Watch at 16 kHz, kept only until training ends.
2. **Negatives**: room noise from the user's places (2-3 minutes each), plus ordinary speech (the user reading a
   paragraph) and near words (America, Monica, a Mike).
3. **Training** with Create ML (Sound Classification) on the user's Mac — free, on-device, no cloud. Two classes:
   `wake`, `other`. Export `.mlmodel`.
4. **On the Watch**: SoundAnalysis `SNClassifySoundRequest` with the model, on CPU, in the existing capture tap, behind
   the energy VAD. Only windows with `wake` confidence ≥ a tuned threshold become snippets; the iPhone's recognizer
   stays as the second check (two-stage: few false wakes).
5. Unknowns to measure first: whether SoundAnalysis runs in the watchOS background audio mode (undocumented), CPU
   cost per hour, and accuracy for the user's voice.

## Measurement plan (on the user's devices)

Use the Debug rows (Watch: Settings › Always Listening; iPhone: Settings › Listening options). Record results in
`docs/TEST_REPORT.md`.

| Measure | How | Pass mark (proposal) |
|---|---|---|
| Battery per hour, listening on vs off | Watch charged to 100 %, normal wear, 2 h with listening on, note % per hour; repeat 2 h off, same activity | user decides; spec 8.2's budget is the reference |
| False wakes per hour | 2 h of normal life with TV/talk around; count "That wasn't me" taps and `wakes` | ≤ 1 per hour |
| Missed wakes | Say "Hey Amika" 20 times at normal voice, Watch on wrist, iPhone in pocket; count turns that start | ≥ 17 of 20 |
| Wake-to-listening latency | Video the Watch: from the end of "Amika" to the Listening screen | ≤ 2 s |
| Background | Lower the wrist / lock the iPhone, wait 10 min, say the phrase | works, or the status honestly shows Paused |
| Interruption | Take a phone call, then check the Watch | status shows "Paused - tap to resume" and a notification appears |
| Snippet traffic | `snippets_sent` per hour in a quiet room vs a talking room | — (informs Phase 2) |
| Speech gate | Lab: snippets per hour without and with the gate (1 h+ with a fan, music or TV on), ms and CPU per chunk | — (not measured) |

## Not measured (as of this branch)

Battery cost; false-wake and missed-wake rates; latency; whether the Watch keeps recording with the wrist down for
hours; whether watchOS lets the mic reopen from the background after a turn (if not, the status says "Paused - tap to
resume" after each wake); whether on-device recognition runs with the iPhone locked; recognition accuracy for the name
"Amika" with `contextualStrings`; the speech gate's speed, CPU, battery cost and real-world snippet reduction on a
Watch.

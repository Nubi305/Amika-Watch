# Spec status: Amika Watch v1 + v1.5

Checked on 2026-12-02 against the lead branch `claude/epic-brown-wgr4lg`. The auditors worked at 2d101db, 212f467 and eb58c5a. HEAD is now 471ba43, which adds only notes, briefs and decisions D-31..D-38, with no code. The `origin/claude/v15-*` branches were read without changes. Nine auditors each covered a slice of `AMIKA_WATCH_SPEC.md` (sections 1-26), `docs/V15_DESIGN.md` and the P0/P1 items of `docs/STEAL_LIST.md`. The rule: an item is "done" only when it has code and a test. Line numbers point to the lead branch unless a branch is named.

**Fixed by the lead since the audit (2026-12-02, with tests):** the M7 drafts are committed (`README.md`, `PRIVACY.md`,
`CHANGELOG.md`, `docs/KNOWN_ISSUES.md`); the Look route refuses a cloud or remote Ollama (2.11, slice note); Watch
snippets are cut to 120 characters; the iPhone POSTs `/settings` to the Bridge (`BridgeSettingsSync`); the duplicate
`NSSpeechRecognitionUsageDescription` is merged and `lint_plists.py` fails on duplicate keys (2.4); sender names on the
Smart Stack card, complication and iPhone widgets are `.privacySensitive()` with a CI guard (2.8, 20.1 T4); hourly clips
are kept out of device backups and D-39 records them as the one "no audio stored" exception (2.11, 2.19 item 2).

## 1. Scorecard

| Status | Rows | Share |
|---|---:|---:|
| done | 261 | 36.7% |
| done-untested | 43 | 6.0% |
| partial | 200 | 28.1% |
| missing | 59 | 8.3% |
| in-flight | 32 | 4.5% |
| device-only | 74 | 10.4% |
| superseded (by a D-xx) | 43 | 6.0% |
| **total** | **712** | |

Several spec sections restate the same requirement, and slices overlap, so the rows count judgements, not features.

**Tests and CI**
- Bridge pytest: 963 passed, 1 skipped. AmikaCore `swift test`: 506 passed.
- The lead branch is red. The last completed run, 46865233056 at 0de8b3e, failed on 4 iOS UI tests: 3 accessibility audits (including LookUITests, where the "Look Now" text is clipped) and `PairingUITests.testSettingsPairBridgeOpensTheScanner`. The 4 runs after it were cancelled, and 46902844955 at 212f467 is still queued.
- The only fully green run is 46805843172 at 1385435. Under D-19, `main` cannot move until the lead is green.
- The CI `wc-pair` job has never completed a WatchConnectivity round trip; it reports "not measured".
- **Nothing has run on a real Watch, iPhone, or against the real OpenAmika.** OpenAmika M0-2 and M0-4 were never run, and every OpenAmika test uses fakes.

**v1 acceptance criteria (section 13)**

| # | Criterion | State | What is left |
|---|---|---|---|
| 1 | Amika on the complication and in the full-screen Watch app | Built, unverified | No test draws the complication; it needs a check on a device |
| 2 | Every hour the Watch taps and she SPEAKS on the Watch speaker | **Not met** | On the lead she speaks only when the notification is tapped. Companion Mode is in flight on `voice` and has not been measured. Her voice for the hourly clip has no source on any branch, so it plays the system voice at best |
| 3 | Digest shows NEEDS REPLY vs WAITING for Gmail and Outlook | Built (Bridge tested with fakes) | Needs a real account. A disconnected mailbox shows no badge and no Reconnect |
| 4 | Dictate a reply on the Watch and it sends | Built, unverified | No UI test, no device run |
| 5 | Talk: speak on the Watch, hear her on the Watch | Built, unverified | No loop runs the real app code. On the lead, a lost final reply chunk leaves "Speaking..." stuck (`perf` fixes it). Simulated time to her voice is 3.6-4.5 s against a 2.5-3 s target |
| 6 | Look: Watch asks, iPhone takes the photo, Watch speaks; photo deleted | Built, unverified | The locked-iPhone path is on `alerts`. Orientation is not set, so a landscape Look is likely sideways |
| 7 | iPhone shows full Amika, full chat, camera view | **Not met** | D-28 replaces Live2D. Chat holds only this launch's turns (it never fetches history), and there is no camera preview |
| 8 | Watch off the wrist or charging: the iPhone speaks | Partial | The iPhone shows text with the default sound, because her clip never exists. Charging is the only off-wrist signal |
| 9 | Quiet hours respected | Partial | Only the default 23:00-07:00 works: neither app has start/end pickers, and Focus is never detected |
| 10 | No crash when the Bridge, iPhone or internet is down | Built, unverified | Banners and fallbacks exist. No UI test covers an unreachable iPhone, no internet, or a hung Bridge |
| 11 | Battery drain acceptable | Not measured | Lab budgets exist; no run yet |
| 12 | No API keys in git or on the Watch | True by inspection | No automated guard |

**How close v1 + v1.5 is, honestly:**
- **Verified true today: none of the 12 criteria.** Code exists for 7 of them and only needs a device run. Two are partly built (8, 9). Two cannot pass with the merged code: the hourly voice (2) and the full chat (7). One has never been measured (11).
- **The Bridge is the strongest part:** wide pytest coverage, a red-team pass, and an installer tested in CI. Even so, its OpenAmika side has only ever met fakes.
- **The apps have a wiring gap.** AmikaCore holds a lot of tested logic that no screen uses: onboarding, Demo Mode digest, clock drift, the error-matrix texts, mail badges, backoff, debug info, chat history, mark done, snooze and mute.
- **The work went out of order.** Spec section 15 puts "Talk speaks on the Watch" and "Hourly speaks" first. Both are still unverified or in flight, while v1.5 polish (pet, sparks, lab, lite, design system, approvals) was merged. The M2b, M3 and M5 real-device gates of section 9 have not run.
- **v1.5:** the parts the user would feel most are not on the lead. Live, interruptible voice is not started (`streaming`). "Amika calls you when done" is in review on `alerts`. "See what she's doing" is missing.
- **The shortest path to a believable v1:**
  1. Get CI green.
  2. Merge `perf`, then `voice`/`heart`, then `alerts`/`redteam`.
  3. Give the hourly clip her voice.
  4. Wire chat history and mail Reconnect.
  5. Run the section 5 device sitting once.

## 2. Missing or partial, by owner

Owners are ordered by the most user-visible item they hold. Impact:
- **H:** the user can't talk or hear her, can't install, loses data, or privacy is at risk.
- **M:** a feature the user would notice is missing or wrong.
- **L:** polish.

Within each owner, rows run from most to least user-visible. Duplicates across slices are merged, and their spec refs are listed together.

### 2.1 voice (in flight: `origin/claude/v15-voice`). Add to its scope:

| Imp | Spec | Gap | Evidence |
|---|---|---|---|
| H | 12.4, 9/M3, 13.2, 13.8 | Her voice never exists for the hourly. `/hourly/clip` looks for a `synthesize` provider that nothing supplies on any branch, so every clip is the fallback tone: the Watch reads the line in the system voice and the iPhone plays the default sound. Fix: `LiveOpenAmika.synthesize()` over the voice-server path Talk already uses, at 24 kHz | `bridge/hourly_voice.py:6-8,94-97`; `openamika_live.py:178,384`; git grep on every v15 branch finds no provider |
| H | 13.8 | Watch off the wrist or charging: the iPhone hourly is default sound plus text (follows from the row above), and Talk is not redirected to the iPhone | `HourlyRuntime.swift:171-176` |
| M | 16.4-e, 22.4-b | AirPods disconnecting mid-speech: no route-change handling and no "continue on Watch speaker?" prompt. The Talk session omits `.defaultToSpeaker`/`.allowBluetooth`, and no decision says whether watchOS needs them | `AudioManager.swift:131-135` |
| M | (merge) | `voice` and `heart` both add HealthKit to `Config/Entitlements/AmikaWatch.entitlements`; resolve the conflict. Companion Mode's workout must not count as exercise (heart 1cacd2a, `ExerciseSignal`) | both branches |
| M | 22.4-d | No TTS playback on the iPhone outside Always Listening (`voice` adds the hourly only) | `PhoneAlwaysListening.swift:46-47` |
| L | 19.2 sounds, 18.9 Haptics Only | The hourly notification uses `.sound = .default`, a system chime the spec forbids. Haptics Only patterns are decided by policy but never played | `HourlyScheduler.swift:100-102`; `HourlyRuntime.swift:74`; review v15-hourly item 2 |

### 2.2 perf (in flight: `origin/claude/v15-perf`). Review fixes B1 and B2 are pushed in 91e5cd5 and wait for re-review. Add:

| Imp | Spec | Gap | Evidence |
|---|---|---|---|
| H | 22.3-u6 | The "no chunk within 5 s" timeout can never fire, because the Phone creates the assembler on the first chunk. The Watch accepts `talk_timeout` only while thinking, so a lost turn waits the full 30 s | `PhoneModel.swift:186`; `WatchViewModel.swift:272-274` |
| L | 16.11-f, 17.6 Audio, 22.5-c | One `/audio` turn can be 960 KB (budget 100 KB). Chunks go by dictionary `sendMessage`, not `sendMessageData`. There is one retransmit, not 3 with backoff. The 0.3 s gap request is missing from DECISIONS.md (PERF.md says so). WCError payloadTooLarge is not handled at run time | D-18; `AudioChunks.swift:39`; perf `ChunkAssembler.quickGapRequest` |

### 2.3 streaming (not started; waits on perf)

| Imp | Spec | Gap | Evidence |
|---|---|---|---|
| H | S26 #2, 23.5-a | No voice barge-in: the mic is off while she speaks. The Silero VAD gate on the unmerged `lite` and `listening` branches is the place to start | `TalkModes.swift:9-11`; lite d84957d, listening 9771727 |
| H | S26 #4, 16.4-a, 23.2-b | No `POST /talk/stream` (SSE, voice starting at the first sentence). Simulated `/audio` p50 is 3.6-4.5 s; a simulated sentence-first prototype reaches about 1.8 s | `bridge/app.py:100,121`; perf `docs/PERF.md` row 4 |
| M | 18.2 Interruption, V15 §1 | Stop does not cancel the brain turn and records no "User interrupted" line | `OPENAMIKA_API.md:280` |
| M | 16.4-d, 22.4-e | Nothing observes call, Siri or timer interruptions during Talk. `.interrupted` has no sender, the Phone never sends `talk_interrupted`, and there is no Resume button | `TalkMachine.swift:112-113` (tested but unused) |
| M | S26 #9, SL #25 | No status or tool chips ("Searching Gmail...") and no Steer action | `PhoneViews.swift:104-135` |
| M | SL #4, S26 #12, SL #31 | iPhone Chat does not stream replies. There is no composer status bar ("thinking... 2 jobs") and no message queue with Send Now / Cancel | same |

### 2.4 lead: integration

| Imp | Spec | Gap | Evidence |
|---|---|---|---|
| H | 17.16, 24.5, D-19 | Lead CI is red: 3 iOS accessibility audits plus `PairingUITests.testSettingsPairBridgeOpensTheScanner`. Unmerged work on `v15-design` (audit bisect, 13 commits) and `v15-pairing` (Pair screen frames, 7 commits) targets exactly these | run 46865233056 |
| H | 9 (order), 15 | Merge queue. Review fixes are pushed on `perf`, `heart` (a08335e) and `alerts` (714c619). No review exists yet for `redteam`, `voice`, `talkloop`, `story`, `alive`, `context` or `crisis`. Pause new polish until the section 5 device sitting has run once | `docs/reviews/` |
| M | Info.plist | `NSSpeechRecognitionUsageDescription` is declared twice, so the Always Listening text is silently dropped; `lint_plists.py` cannot see it | `AmikaPhone/Info.plist:33,37` |
| M | 8.1 | The WatchConnectivity round trip between CI simulators has never been measured | `ci.yml:166-226` |
| L | 16.1-b | `pick_simulator.py` always takes the newest runtime, so the 26.5 minimum is never tested | `.github/scripts/pick_simulator.py` |

### 2.5 lead: M7 handoff docs

Drafts of `README.md`, `PRIVACY.md`, `CHANGELOG.md` and `KNOWN_ISSUES.md` exist as **uncommitted files at the repo root** of the lead's working tree, written at 14:59-15:00 today. They are on no branch, so every auditor marked them missing.

| Imp | Spec | Gap | Evidence |
|---|---|---|---|
| M | 16.15-a, 16.17-e, 17.12, 20.3, 21.6, 24.4 | Commit the four drafts. The spec puts known issues at `docs/KNOWN_ISSUES.md`. PRIVACY must also cover: the hourly WAV clips (see 2.11), Export (not built), iCloud Backup, the App Store privacy categories, and the recording note | `git status` |
| M | 21.6, 24.4, 9/M7 | `docs/TEST_REPORT.md` is stale: it stops at the first CI compile ("71 Swift tests"; there are now 506). Nothing for M3-M7 or v1.5 | `docs/TEST_REPORT.md` |
| M | 21.2 | No recovery runbook for a dead PC, a reset Watch or corrupted OpenAmika. No iCloud Backup guidance, which must say a restored phone pairs again because of RT-12 ThisDeviceOnly | `amika-watch-bridge/README.md` covers only .env and db restore |
| M | 16.14-d, 17.4, 24.3 | Missing from the docs: the PC must not sleep (check the drafts), VRAM of at least 8 GB, the OpenAmika update procedure (backup, side checkout, M0 tests, re-pin), and retest steps after a model change | `docs/INSTALL.md` |
| L | 3.2, 17.12 | No `docs/API.md`, `docs/TESTING.md` or `docs/ARCHITECTURE.md`. Write them, or record that the README map and the Bridge README stand in | none on any branch |
| L | 17.2, 17.14, 21.3, 21.5, 24.1, 24.2, 20.1 T6, 16.3-f, 16.12-c, 21.4 | Compatibility matrix; Xcode 27 note; update order; maintenance (monthly OpenAmika check, wait before OS updates); her voice (cloned or stock, how to swap); .env "never share or paste"; Tailscale travel guide; Watch Silent Mode note; paid-developer steps; TestFlight and App Store as v2; "iOS + watchOS only, no Android or Vision Pro"; how to send a crash log by hand | grep over the drafts: absent |
| L | 19.5, 21.6, 24.4 | No `docs/screenshots/`. Decode a green run with `.github/scripts/screens_from_log.py`, keeping the private art out (D-009) | `ci.yml:129-155` |

### 2.6 NEW piece `phone-wiring`: show on the iPhone what AmikaCore and the Bridge already do (the client methods exist and are tested; no screen calls them)

| Imp | Spec | Gap | Evidence |
|---|---|---|---|
| H | 13.7b, 4.2, 18.2, 16.8-b, 19.3, US9 | Chat shows only this launch's turns. Nothing calls `chatHistory()`; there is no search, no pull-to-refresh and nothing persisted, so Chat is empty after a relaunch | `PhoneViews.swift:103-136`; `PhoneModel.swift:30`; `BridgeClient.swift:175` |
| H | 16.6-b, 16.10-e, 19.4 Digest Error | A disconnected Gmail or Outlook gets no badge, no Reconnect button and no notification; the Digest error button is always Retry | `MailModels.swift:126-145`; `MailTriageTests.swift:32` says no view shows them |
| M | 4.1, US10, 8.2 | No Quiet Hours start/end pickers, only an on/off toggle. This also blocks the quiet-hours device check | `PhoneViews.swift:342`; `schemas.py:205-207` |
| M | 4.9 | When a reply fails, the iPhone drops the draft and there is no Retry | `PhoneModel.swift:208-213` |
| M | 16.6-f, 16.6-g, 19.2 | No Mark Done, Snooze 1h or Mute Sender (long-press) on iPhone threads | `PhoneViews.swift:223-251`; `BridgeClient.swift:141-155` |
| M | 16.6-a, 20.2 tokens, 4.2 screen 5 | Settings shows only on/off toggles: no account email, no Disconnect (which would revoke). Outlook's token is deleted but not revoked at Microsoft | `mailSources()`/`disconnectMail` unused; `connect.py:126-131` |
| M | 16.12-e, 17.13, 21.1 dashboard, 17.3, 16.14-c | Settings > Debug only links to the Lab. Missing: a `debugInfo()` call, last error, last digest time, WC status, Gmail/Outlook/Health status, Watch and Bridge versions, and Report Bug (copy and share) | `PhoneViews.swift:384-391`; `BridgeClient.swift:237` |
| M | 18.7 | The clock-drift warning is never shown | `ClockDrift.swift:24-73` unused |
| M | 16.2-f, 16.2-c, 16.10-d | No "Bridge moved? Re-scan". The connection-test hints are never shown. OpenAmika down shows the raw status, not the matrix text | `Onboarding.swift:138-153,302-320`; `PhoneModel.swift:91` |
| M | 21.5, 20.3 | No Send Feedback screen (`sendFeedback` exists) and no Export My Data button (needs `/export`, see 2.13) | `BridgeClient.swift:216` |
| L | 4.2 screen 3, 16.6-d, 16.6-i, 23.5-d | No filter by source, no paperclip, no Invite badge, no "Open Gmail to see all" | `PhoneDigestRow` |
| L | 4.1/4.2 sources | The iMessage toggle does nothing and "Requires Mac Bridge" is always shown | `PhoneViews.swift:371-375` |
| L | 4.2 screen 1, 19.4 Chat Empty | No Talk button on the iPhone. Add it, or record the DESIGN.md choice as a decision | `PhoneViews.swift:56-79,112-114` |
| L | 19.4 Home | Home has no 10 s "Tap to retry", and the empty-state text is not the spec's | `PhoneViews.swift:60,70` |
| L | 20.2, 16.8-b | The digest is not persisted (no 50-item, 7-day cache) | `PhoneModel.swift:28` |
| L | 24.1 | No disabled Desk Mode placeholder on the Camera tab | none |

### 2.7 NEW piece `onboarding`: first-run screens on the iPhone (and a Watch Demo Mode), built on the tested `OnboardingFlow`

| Imp | Spec | Gap | Evidence |
|---|---|---|---|
| H | 16.2-a/b/c/e, 19.3 | No onboarding screens: `OnboardingFlow` is used nowhere. Permissions are asked ad hoc (notifications at Watch launch, mic on first Talk, camera on first Look) | `Onboarding.swift:12-299`; `HourlyScheduler.swift:61-63` |
| H | 16.2-d, 16.2-g | Demo Mode is only a banner: the mock digest and mock reply are never shown, and the Watch has no Demo Mode | `Onboarding.swift:337-360`; `PhoneModel.swift:588-591` |
| M | 16.15-b | The disclaimer "AI companion, not a medical professional" is never shown; no terms text | `Onboarding.swift:192` |
| M | 20.3 recording | The mic step does not say audio is processed, deleted and never stored | `Onboarding.swift:28-41` |
| L | 20.2 | Onboarding does not restart after Delete All (with `redteam`) | redteam `PhoneModel.swift:564-605` |

### 2.8 NEW piece `watch-screens`: bring the Watch screens to spec 4.1 and 19 and wire the tested states

| Imp | Spec | Gap | Evidence |
|---|---|---|---|
| H | 20.1 T4 (privacy) | The rectangular complication / Smart Stack card shows the first two sender names on a locked Watch. Nothing uses `.privacySensitive()` | `AmikaComplication.swift:79-80` |
| M | 4.1 screen 3, 4.6, 22.3-d5 | "Tap to replay audio" only changes the label: a tap starts a new listen and nothing replays | `TalkModes.swift:164`; `TalkMachine.swift:90-99` |
| M | 4.1 ThreadDetail | The thread screen has no Mark Done and no Open on iPhone | `WatchViews.swift:203-229` |
| M | 19.4, 16.10-a, 4.9, 16.5-g | No Retry on the Home Bridge-offline banner, on "iPhone not connected", or on a failed reply; no Try Again / Cancel after Look times out | `WatchViews.swift:27,246-247`; `WatchViewModel.swift:192-196,304-306` |
| M | 19.1 | Four glass buttons share one row at about 30 pt wide on 40 mm, under the 44 pt minimum | `WatchViews.swift:49-80` |
| M | 16.10-g | Mic denied: no typed-input fallback, because nothing sends `text_request` | `TalkMachine.swift:54` |
| M | 16.10-n | The Watch Digest skeleton never times out | `WatchViews.swift:159-162` |
| M | 16.8-a, 16.10-l, 20.2 | The last Look description is not kept. No 5 MB cap, no 7-day purge, no "Storage full" | `WatchViewModel.swift:319-343` |
| M | 22.5-e | A reply that arrives while the Watch app is in the background gives no haptic and no notification | ErrorMatrix row only |
| M | 23.5-b | A second tap during the mic-permission wait can reach `startListening` again (a possible double recorder start) | `WatchViewModel.beginListening` |
| L | 4.1 screen 1, 19.2 | Home: avatar 96 pt (spec 120), last text 3 lines (spec 2), Talk 56 pt (spec 60). No swipe gestures (left to Digest, up to Settings, down to cancel Talk); tapping the avatar starts Talk in place | `WatchViews.swift:35`; `DesignTokens.swift:261`; `HoldToTalk.swift:29-33` |
| L | 4.1 screen 2 | Digest row: no initial or app icon, no source badge, NEEDS REPLY not bold, snippet 2 lines | `WatchViews.swift:183-200` |
| L | 4.1 screen 4, 19.4 Look | No "Amika is looking..." stage, and the last Look is lost on relaunch | `WatchViewModel.swift:8-21` |
| L | 4.1 screen 5, 4.1 Volume, 16.4-f | Watch Settings: no Health Context, sources, voice speed, volume slider (`VoicePlayer.volume` is unused) or About rows | `WatchViews.swift:255-278`; `AudioManager.swift:122` |
| L | 4.4 step 7 | "Open Digest" refreshes the digest but does not navigate to it | `WatchViewModel.swift:531` |
| L | 23.5-g, 18.2 session | Low battery disables Talk only; Look and the hourly do not switch to text. Stop does not end the session | `WatchViewModel.swift:122-132,441-448` |

### 2.9 NEW piece `resilience`: make the apps notice network, WatchConnectivity and failure states

_Built on `claude/v15-resilience` (docs/RESILIENCE.md): every row below has code; the rules are tested in AmikaCore, the app side by source scans and by UI tests that run only on the macOS CI; nothing measured on a device._

| Imp | Spec | Gap | Evidence |
|---|---|---|---|
| M | 16.10-b, 16.3-d, 20.1 T7, 21.4 cellular | No `NWPathMonitor`. Nothing shows "No internet" or "Airplane Mode"; the cellular refresh cadence is never applied; the public Wi-Fi warning appears only when the URL is set | `ErrorMatrix.swift:88-90`; `DigestDiff.swift:67-91`; `BackgroundRefreshPlanner.swift:16-21` |
| M | 16.10-c, 16.10-m, 23.5-f, 17.5, 22.5-f, 16.3-e | The backoff policy is never used. These spec texts are never shown: "PC asleep", "Bridge sleeping", "iPhone far/off", "Open iPhone app to reconnect", "Low Power - hourly digest only" | `ErrorMatrix.swift:93` |
| M | 22.1-h, 22.5-a, 17.6 Activation | On the iPhone, a failed WCSession activation is neither logged nor shown, and `isPaired`/`isWatchAppInstalled` never reach the UI | `PhoneServices.swift:68-73` |
| M | 22.5-b, 17.6 Queue | A failed Talk or Look is never retried when the iPhone comes back. Look is not queued, and the queue is lost when the app is killed | `WatchViewModel.swift:206`; `Presentation.swift:109-130` |
| L | 16.12-b, 21.1 logs, 22.5-g, 22.2-h | No `os.Logger` anywhere (the iPhone uses `print`). Three `sendMessage` errorHandlers are empty. A newer `protocol_version` is never logged | `PhoneServices.swift:31`; `WCMessage.swift:470` |
| L | 21.1 crash | No crash marker and no "Amika crashed last time - Send report?" | none |
| L | 16.1-d, 23.5-h | Settings are not re-pushed when WatchConnectivity activates. iPhone storage-full is not detected | `PhoneServices.swift:77-79` |

### 2.10 NEW piece `camera`: Look quality on the iPhone

| Imp | Spec | Gap | Evidence |
|---|---|---|---|
| M | 17.10 Orientation | The capture orientation is never set, so a landscape Look is likely sideways and she describes a rotated scene | no `videoRotationAngle` in AmikaPhone |
| M | 4.2 screen 4, 16.10-f, 17.10 | No camera-permission row and no Open Settings button | `PhoneViews.swift:279-330`; `ErrorMatrix.swift:104` |
| L | 17.10 Lifecycle | If capture throws, `stopRunning` is skipped | `PhoneServices.swift:193` |
| L | 17.10, 16.5-f, 16.11-f | Capture size is not limited (no `maxPhotoDimensions`), nothing checks the 300 KB target, and the Bridge accepts up to 1 MB | `PhoneServices.swift:187-219`; `config.py:96` |
| L | 17.10 Preview, 19.3 | No 1 s preview while the app is in the foreground | `PairingScanner.swift:104` only |
| L | 4.2 screen 4, 20.2 vision | No Save Descriptions toggle; `cameraLog` has no cap and no 7-day rule | `PhoneModel.swift:32,168` |
| L | 4.7 Mode 2, 23.3-c | Auto Look is only a toggle (v1 optional): build it or move it to v2 | `PhoneViews.swift:293` |

### 2.11 redteam (in flight: `origin/claude/v15-redteam`). Add:

| Imp | Spec | Gap | Evidence |
|---|---|---|---|
| H | 2.7, 7 (privacy) | The hourly voice clips are WAV files that name the people who need a reply. They sit in Caches on the Watch and iPhone until their hour passes, against "no audio stored", and no D-xx records it. Fix (play from memory or delete after playing) or decide | `AmikaWatch/Services/HourlyVoiceClips.swift:6-9,24-41` |
| M | 20.1 T4 | No Watch-only wipe, and the Bridge key is never revoked (kept on purpose). Rotating it in .env is the only revocation | redteam `DeleteAllTests.swift:89` |
| M | SL #3, 18.3 v2 | The Bridge does not check that risky OpenAmika tools are confirm-policy, and has no tool allowlist or blocklist | `approvals.py:299-305` |
| M | slice note | Vision's `OLLAMA_BASE_URL` is not checked to be local; only triage is | `messages.py:482` |
| M | 20.2 | Delete All has no XCUITest, and onboarding does not restart after it | redteam branch |
| L | 16.8-e, 16.13-a, 21.7 | The Watch digest cache (UserDefaults) goes into device backups. Mail tokens live on the Bridge, not the iPhone Keychain, with no decision recorded. No "read-only" test for the gmail.send scope | `tokens.py:28` |

### 2.12 alerts (in flight: `origin/claude/v15-alerts`; review fixes in 714c619). Add:

| Imp | Spec | Gap | Evidence |
|---|---|---|---|
| M | 16.3-a, 4.4 step 6 | The iPhone never calls `reportFocus`, so Focus is always false. Check whether a free Apple ID can use INFocusStatusCenter | `DeviceState.swift:17-19`; alerts `BridgeClient.swift:477` |
| M | 21.1 alerts | No iPhone notification when the Bridge is down for more than 1 h, Gmail is disconnected or OpenAmika is down (at most one per issue per day) | none on any branch |
| M | SL #1, SL #15, SL #33 | No "Call Me When Done" setting, no "Proactive Check-ins" setting, and no iPhone Scheduled Tasks screen (the client and fixtures exist) | alerts `config.py:114` |
| L | 16.3-h | Amika notifications are split across several threads instead of one | `IdeaRelay.swift:92`; `AlwaysListeningEngine.swift:380` |

### 2.13 NEW piece `bridge-ops`: Bridge hardening and contract additions

| Imp | Spec | Gap | Evidence |
|---|---|---|---|
| H | 17.3 | Nothing detects an OpenAmika crash: no restart, no 3 tries, no "OpenAmika down" | grep of `bridge/` |
| M | 18.4, 24.1, 24.5 | The contract has no digest `sections` and no Look `mode` (`single`/`continuous`). Adding them after v1 changes the contract | `schemas.py:82-98`; `BridgeModels.swift:276-285` |
| M | 17.4 | No VRAM or temperature guard and no throttle | none |
| M | 20.3 | No `GET /export` (chat, digest marks, settings) | `feedback.py:4-6` only |
| M | 18.2 Medical | The medical note is added only when health values are present, so with Health Context off (the default) a medical question gets no note. The crisis guard (D-31, `v15-crisis`) could host this | `openamika.py:20,67-68` |
| M | 21.2 | No disaster test that deletes and restores .env and bridge.db, then checks `/health`, `/talk` and history | `TEST_REPORT.md` |
| M | 24.3, 17.2 | No run-time check of the OpenAmika version against the pin eaf2a641, and no persona-change detection | `persona_cache.py:1-8` |
| L | 21.1 logs, 25.5 | Log `ts` has no UTC offset and lines have no `component` field; no test checks the request-log fields | `logging_setup.py:40-49`; `app.py:60-68` |
| L | 21.1 dashboard | `/debug` lacks Gmail/Outlook status and PC CPU/RAM/GPU | `ops.py:180-207` |
| L | 16.4-h, 16.4-g | No "I only speak English in v1" reply (TTS can switch to ja/zh) and no low-STT-confidence "It's loud" | `emotion.py:242-256` |
| L | 4.9, 17.9 | No group-thread mention rule; Outlook does not put unread first | `triage_llm.py`; `mail_sources.py:486-489` |
| L | 25.8, 21.3 | No curl run for `/chat/history`, `DELETE /data`, `POST /settings` or `/feedback`. Add a deprecation policy when a route first changes | `TEST_REPORT.md` |

### 2.14 heart (in flight: `origin/claude/v15-heart`; review fixes in a08335e). Add:

| Imp | Spec | Gap | Evidence |
|---|---|---|---|
| M | 22.2-a, US8, 18.2 | The Watch sends an empty `WatchContext()` with every Talk, so heart rate, steps and workout never reach her context, even with heart merged | `WatchViewModel.swift:164,269` |
| M | 4.4 Workout, 17.8, 18.10 #4 | No public API shows another app's workout starting, so voice is suppressed only after it ends and "Am I in a workout?" cannot pass. Record a decision | heart `HealthKitManager.swift:17` |
| L | 17.8 Denied, 16.10-h, 17.8 prompt | "Health denied" is impossible (HealthKit hides read denials): record heart's wording. Sleep never reaches `/talk` | heart branch |

### 2.15 NEW piece `commands`: spoken commands handled on the devices, not sent to her as chat

| Imp | Spec | Gap | Evidence |
|---|---|---|---|
| M | 18.3 v1 timer | "Set a timer for 10 min": no local Watch timer | `TalkModes.swift:330-354` routes only Talk and Look |
| M | 18.3 v1 reminder | "Remind me in 1 hour..." creates nothing; it should become an `alerts` scheduled task, plus an EventKit reminder if wanted | alerts `scheduler.py` |
| L | 18.3 mute, SL #9, 16.7-d | No "Mute hourly for today" by voice, no jobs by voice, no spoken-date formatter | `HourlyNotificationPlan.swift:9-16` |

### 2.16 context (unmerged branch `origin/claude/v15-context`, 4 commits, not on the in-flight list)

It covers weather (D-37, Open-Meteo with a rounded location), calendar in her context plus a next-event complication (D-36), and Home Assistant status (D-38), with tests. Still open:

| Imp | Spec | Gap | Evidence |
|---|---|---|---|
| M | US8, 18.2 | `location_city` is never filled; only rounded coordinates go to weather | context `DayContextRelay.swift:44-51` |
| L | 18.4, SL #19 | No calendar or reminders section in the digest (needs `sections`, see 2.13). The Home widget has no next meeting. Calendar is not refreshed in the background | context `docs/CONTEXT.md` |

### 2.17 Smaller owners

| Owner | Imp | Spec | Gap | Evidence |
|---|---|---|---|---|
| alive / alive-art | L | 19.4 Talk/Digest, 2.6 | No waveform, pulsing mic or spinner. "All caught up" shows a checkmark, not her happy avatar. Measure the Watch app size (under 50 MB) once the art ships | `ScreenStates.swift`; `WatchViews.swift:167` |
| watch-interaction (unmerged, 3 commits) | L | SL #38, SL #19 | No iPhone App Intent, Action Button or Siri phrase (the Watch has them); no Spotlight | `AmikaWatch/Interaction/AppIntents.swift:62` |
| lead (pet/approvals) | L | S26 #3, S26 #8, SL #36 | No approvals badge in the circular or corner complication (`ApprovalsSummary.badge` unused). Helpers show as text, with no portraits, per-bot chat, reorder or group chat. No `/soul` | `AmikaComplication.swift:55-83`; `HelpersRow.swift:6-50` |

### 2.18 NEW piece `ci-guards`: turn "true by inspection" into failing checks, and add the missing UI flows

| Imp | Spec | Gap | Evidence |
|---|---|---|---|
| M | 23.1-e, 24.5 | Swift code coverage is never measured; add a 60% gate | `ci.yml:58` (Bridge only) |
| M | 23.1-j/k, 13.4, 13.10, 19.5, 21.7 | Missing UI tests: Phone Digest → thread → reply (mock); Watch thread open and send; Watch Talk → Stop → Home; Watch with the iPhone unreachable, no internet, or a hung Bridge; largest Dynamic Type; Reduce Motion; VoiceOver order | `AmikaPhoneUITests`, `AmikaWatchUITests` |
| M | 8.1, 9/M3, S26 #7 | No snapshot test draws the complication families, iPhone widgets or the Live Activity | `project.yml:46,78-92` |
| M | 17.1, 18.6, 16.15-c, Info.plist | `lint_plists.py` should catch duplicate keys, App Group and bundle-ID mismatches across the 4 targets, a stray `aps-environment`, and wrong health-disclaimer wording | `.github/scripts/lint_plists.py` |
| L | 23.4-b/c, 23.4-d, 17.2 | No SwiftLint or swift-format step (`v15-lab` adds `.swift-format`), no `black`, no git tags. Commit `Package.resolved` once `lite`'s remote FluidAudio package lands | lab 44e6f9a; lite d84957d |

### 2.19 Decisions the lead should record with the user (each changes a row to "superseded")

1. Lite Amika runs her own on-device prompt, against 18.2 "no own LLM prompts on the Watch or iPhone" (`LiteAmika.swift:60`; only `docs/LITE.md` describes it).
2. Hourly WAV clips cached until their hour, against "no audio stored" (or fix it, see 2.11).
3. Talk timers: "thinking" at 10 s (16.4-b says 5 s, line 276 says 10 s) and give-up at 30 s (22.5-d says 10 s) (`TalkMachine.swift:76-78`).
4. Mail OAuth runs on the PC and tokens live on the Bridge (Fernet), not in the iPhone Keychain (4.2, 16.13-a).
5. No Talk button on the iPhone (`docs/DESIGN.md`) versus 4.2 screen 1 and 19.4.
6. `storage.py` instead of `db.py` (25.1); the Bridge never triggers the camera (25.3).
7. perf's 0.3 s gap request instead of 2 s (22.3).
8. Signals that have no public API (workout start, Theater Mode, wrist detection, possibly Focus on a free Apple ID) mean degraded behaviour is accepted (4.4, 13.8, 16.3-b, 17.8).
9. STEAL_LIST changes made without a D-number: SL #28 demoted to P1/P2, CarPlay out of v1.5, SL #27 became standard notification actions, the Idea notification is Open only (SL #29), and whether `/skills` belongs in the contract.
10. The iMessage toggle with no iMessage source; version 0.1.0 versus the spec's 1.0.0; UserDefaults instead of SwiftData for Watch storage (16.8-a); README and TEST_REPORT standing in for API.md and TESTING.md.

## 3. In flight (do not duplicate)

| Piece | Covers |
|---|---|
| perf | Chunk retransmit both ways (22.3-u5, 22.3-d4). `ReplyRelay` with tests (22.3-d2). A lossy-link latency lab in CI (22.3-tests-a, 23.1-f). The fix for a lost final reply chunk (review B2). The fix for one utterance reaching the Bridge twice (B1). |
| voice | Amika speaks at :00 by herself (D-26: Companion Mode, smart-alarm chain, her voice from the iPhone or AirPods; US3, 9/M3, 13.2). `VoiceRoute` tests. `docs/VOICE.md`. |
| heart | HealthKitManager (read types, ask once, hourly background delivery; 3 HealthKit, 4.8, 9/M6, 17.8). `HeartRelay` sends health updates (2.6). HealthKit entitlements (6.1, 17.1). Morning and bedtime moments, stress check-in, breathing. |
| alerts | Bark in 3 modes with AES (S26 #1). The `app` channel with `GET /alerts`. The notification catalog for approval, digest reply/done, job and idea (S26 #10, S26 #3). The locked-iPhone Look notification (4.7). Quiet hours and Focus downgrade on the Bridge. Scheduled tasks and the 21:00 summary (SL #33, #22). Proactive turns capped at 2 a day (SL #15). Calls when a job finishes. |
| redteam | Delete All on the iPhone, plus the Watch wipe and Bridge backups (16.8-f, 18.2 memory delete, 20.2, D-29). Keychain ThisDeviceOnly (RT-12). Look timeout extended to `waitingForTap`. |
| talkloop | A spoken Talk loop through the live Bridge against a stand-in OpenAmika in CI, with word error rate. A harness for running against the user's own OpenAmika (23.1-i, 24.3, V15 header). |
| story | Nightly journal (`GET /journal`), optional ComfyUI postcard, iPhone "Our Story". |
| alive, alive-art | The living avatar: blink, breathe, lip-sync, emotions (D-27). |
| streaming | **Not started**, waits on perf (see 2.3). |
| *Unmerged, not on the in-flight list (lead to confirm whether live):* | |
| context | Calendar (D-36), weather (D-37), Home Assistant (D-38), the "Your day" settings and the next-event complication. Covers 18.3 weather and part of 18.4. |
| crisis | The D-31 guard and crisis card on the iPhone and Watch, settings rows, UI tests, a Lab check. |
| installer | Follow-up: removes AltStore (fixes 24.2: AltStore cannot install Watch apps), uv-locked environment, WinSW service, loop watchdog, optional Tailscale step (D-34). |
| lite | Lite Amika speaks in a Kokoro voice with lip-sync. A Silero VAD barge-in stops her on the Watch. SpeechAnalyzer wake check. |
| listening | Silero VAD speech gate on the Watch. |
| watch-interaction | Watch voice loop, `TalkIntent`, Talk control widget. |
| design, pairing | Experiments and fixes for the failing iOS accessibility audits and PairingUITests. |
| lab | Pinned XcodeGen with a SHA-256 check; `.swift-format`. |
| lead (working tree) | Uncommitted drafts of README, PRIVACY, CHANGELOG and KNOWN_ISSUES (M7, task #12). |

## 4. Done but untested (needs a test)

| Owner | Spec | What to test |
|---|---|---|
| ci-guards | 2.1, 1.4 | No `AVCapture` in the Watch, complication or Shared targets |
| ci-guards | 2.2, 22.1-a | No URLSession, NWConnection, WebSocket or `http://` in the Watch targets |
| ci-guards | 1.4, 16.16-b, S26 Never list | Guards for non-goals: no extra DM sources, no Desk Mode, no persona split |
| ci-guards | 17.2, 16.12-c | No remote SPM package (until lite pins one) and no analytics or crash SDK |
| ci-guards | 18.6 | No `aps-environment` entitlement |
| ci-guards | 17.1 | Bundle IDs and App Group are identical across the 4 entitlements and plists |
| ci-guards | 2.6 | Built Watch `.app` is under 50 MB |
| ci-guards | 16.13-d | No private API use (a symbol scan is the realistic option) |
| ci-guards | 22.1-d/e, 22.5-g | Each message kind uses the specified WC channel; every `sendMessage` has a non-empty errorHandler |
| redteam | 7, 13.12b, 20.4, 2.7 | No key string, Keychain or `X-API-Key` in the Watch targets; no WC message carries a key or token |
| redteam | 16.13-a | KeychainManager round trip |
| lead (app tests) | 22.1-b/c/g, 17.6 | Activation on launch, reachability guard and queueing, reachability banner, digest by `transferUserInfo`, settings by application context |
| lead (app tests) | 22.3-u3 | Upload chunk fields (total -1 until final) |
| lead (app tests) | 4.7 denied / no phone, 16.5-d, 17.10, 23.3-b, 23.3-f | Camera-denied answer, "Need your phone nearby", single still with flash off, session stopped after the shot, no photo on disk on the iPhone side |
| lead (app tests) | 18.5 | The next refresh is booked before the current one ends |
| lead (app tests) | 19.2 | Tapping a digest row opens the thread |
| lead (app tests) | SL #35 | Send to Phone lands in Chat, the clipboard and a notification |
| lead (app tests) | 9/M3, S26 #7 | Complication, widgets and Live Activity render (see 2.18) |
| lead (Bridge) | 24.1 | `BRIDGE_USER_ID` is read and used |
| lead (Bridge) | 25.5 | Request-log line fields |
| perf | 22.3-d2 | Reply relay (moves into `ReplyRelay` with tests on the branch) |
| talkloop | 16.17-a, 24.4 | `docs/OPENAMIKA_API.md` endpoints and curl calls, against a real OpenAmika (also device-only) |
| heart | 16.15-c | Health-permission strings say "Not medical advice" |
| — | 16.17-f | A process item; nothing to test |

## 5. Device-only checklist (one sitting, about 3 hours, plus long runs)

**Before you sit down**
- [ ] The lead CI is green, and ideally `perf`, `voice`, `heart`, `alerts` and `redteam` are merged. Steps marked *(after X)* are skipped otherwise.
- [ ] PC: OpenAmika is running (Windows + NVIDIA). Bridge is in live mode (`OPENAMIKA_MODE=live`, `DIGEST_MODE=live`). Gmail is connected (`python -m bridge.connect gmail`), and Outlook too if you use it.
- [ ] Send yourself a test email that needs a reply.
- [ ] iPhone and Watch are paired. Watch is at 100%. AirPods are nearby. Plan the sitting so that a :00 falls inside it.

**A. Install (15 min)**
1. [ ] Run `resideload.sh` with the iPhone and Watch attached. Pass: both apps install, and the expiry date is shown (8.2 Sideload, 17.1 Capabilities, 17.16).
2. [ ] Open the Watch app and add the complication to a face. Pass: Amika appears in all 4 families and the Smart Stack card shows the digest. This also shows the App Group works (13.1, 17.7, 8.1).
3. [ ] On the iPhone, pair the Bridge by QR or Bonjour. Pass: the Bridge and OpenAmika rows are green.

**B. OpenAmika on the PC (20 min)**

4. [ ] Run the curl and Socket.IO examples in `docs/OPENAMIKA_API.md` §10 and save the output (18.1 M0-2, 24.4).
5. [ ] Lab "Talk turn timing": "Hi Amika" returns text, audio and avatar state in under 3 s. Send 5 turns: turn 5 remembers turn 1 (M0-4).
6. [ ] On the PC web UI say "Remember my dog is Max"; later ask the Watch "What's my dog's name?" (18.2).
7. [ ] Compare her persona on the PC and the Watch. Ask "What's my PC doing?" (real or invented) and "What time is it in Tokyo?" (18.10 #3, 18.3).

**C. Talk on the Watch (25 min)**

8. [ ] Lab speaker test and mic loopback. Repeat with the Watch in Silent Mode: she must still be heard (22.3-u1, 22.4-c, 16.3-f).
9. [ ] Talk "Hi Amika" 10 times. Pass: you hear her on the **Watch speaker**, at normal speed. The Lab talkTotal mean is under 3 s (under 2.5 s on LAN) and Tap→Listening is under 300 ms (4.6, 9/M2, 16.4-a, 18.10 #5, 23.2-b).
10. [ ] Connect AirPods and Talk: she plays in the AirPods. Disconnect them mid-reply; the prompt is a known gap, so note what happens (16.4-e).
11. [ ] Talk over her (no echo loop, 16.4-j). Double-tap Talk fast: only one session should start (23.5-b).
12. [ ] Phone call during a Talk: known gap, note the behaviour (16.4-d, 22.4-e).
13. [ ] Stop OpenAmika and Talk. Pass: "Amika is sleeping" (system voice) or a Lite reply in under 10 s, with no crash (25.6, 16.10-d). Restart OpenAmika.

**D. Look (20 min)**

14. [ ] Tap Look on the Watch. Pass: she speaks within 5-8 s. No flash, no shutter sound in silent mode, the green camera dot shows, and the Photos library is unchanged (4.7, 8.2 Look, 7, 16.5-d, 23.2-d).
15. [ ] Say "Amika, look" (13.6).
16. [ ] Try a landscape Look (sideways is the known gap, 17.10), a dark room, and "Look at me" with the front camera (17.16 Camera).
17. [ ] Lock the iPhone and Look. *(after alerts)* the iPhone shows "Tap to let her see"; tap it (4.7 Mode 1).
18. [ ] Deny the camera and Look. Pass: "Camera not allowed" is shown and spoken, with no crash. Turn the camera back on (4.7, 16.10-f).

**E. Digest and reply (15 min)**

19. [ ] The test email shows as NEEDS REPLY on the Watch and the iPhone, from Gmail and Outlook (8.2 Digest, 13.3).
20. [ ] Dictate a reply on the Watch and say Yes. Pass: it sends and the thread moves to WAITING (13.4).
21. [ ] Lab digest fetch is under 2 s (23.2-c, 16.11-b). The Crown scrolls the Digest, and the Crown press and side button behave normally (16.1-g, 19.2).

**F. The hourly (around a :00, 15 min)**

22. [ ] At :00 the Watch taps and she speaks on the Watch speaker, then repeat with AirPods. Delivery should be within 1 minute *(after voice)*. Expect the system voice until her clip voice lands (US3, 13.2, 23.2-e).
23. [ ] Put the Watch on its charger before the next :00. The iPhone should speak (13.8; today the default sound is expected).
24. [ ] Feel each haptic pattern (19.2). Turn on Sleep Focus or DND, Theater Mode, and Water Lock: no voice should play (16.3; Focus is a known gap). Run a workout *(after heart)* (4.4).
25. [ ] Quiet hours: only testable if the sitting runs past 23:00 (default hours), until the pickers land (8.2).

**G. Failure cases (20 min)**

26. [ ] iPhone Wi-Fi off. Pass: the Watch shows "Bridge offline - updated Xh ago" with the last digest and does not crash (8.2 Offline).
27. [ ] iPhone Bluetooth off. Pass: "iPhone not connected". Turn it back on: it reconnects by itself (8.2, 16.10-a).
28. [ ] iPhone in Airplane Mode, tap Talk. Pass: a message within 2 s. Then put the Watch in Airplane Mode and refresh on the iPhone; when the Watch is back, the digest arrives (22.3-tests-b/c, 21.4).
29. [ ] Lab WC check in all 4 foreground/background combinations. Kill the iPhone app, then relaunch it: the Watch reconnects (17.6, 22.5-f).
30. [ ] If you own two Watches, switch between them: settings should arrive within 5 minutes (16.1-d).

**H. Screens and accessibility (25 min)**

31. [ ] Raise the wrist: Home in under 500 ms. Time cold launches with Instruments: Watch under 1.5 s, iPhone under 1-2 s (16.1-f, 16.11-a, 18.5, 23.2-a).
32. [ ] Always On: the complication is legible and the avatar visible (16.1-e, 19.1, 19.5).
33. [ ] With the Watch locked, look at the Smart Stack card: names showing is the known privacy gap (20.1 T4).
34. [ ] VoiceOver: every button labelled, order Home, Talk, Digest, Look, Settings. Expect Talk replies to double up with VoiceOver (18.9). Try Switch Control with Talk, and the largest Dynamic Type (19.5, 18.9).
35. [ ] "Hey Siri, talk to Amika"; the Action Button on an Ultra; Double Tap on Series 9+ (S26 #5).
36. [ ] Wake phrase for 30 minutes with a TV on: count misses and false wakes; "America" must not wake it (D-014, 23.5-i).
37. [ ] *(after alerts)* Use Reply, Approve and Mark Done from the Lock Screen and the Watch mirror; confirm the Bark call rings (SL #29, S26 #1, #3).
38. [ ] *(after redteam)* Delete All. Pass: the Watch, iPhone and Bridge are empty and nothing crashes (20.2).

**I. Leave running afterwards**

39. [ ] Lab battery: Watch 4 h with the complication on the face (under 15% extra); iPhone 4 h (under 10%); Watch 8 h idle with hourly on (ends at 20% or more); Talk for 10 min (under 10%); Companion Mode cost *(after voice)* (8.2, 13.11, 16.11-d, 23.2-g, 23.3-d).
40. [ ] Instruments Allocations and Leaks on both apps; Bridge RAM and idle CPU on the PC (16.11-e, 23.3-g).
41. [ ] *(after heart)* An hour later, confirm HealthKit background delivery arrived (17.16 HealthKit).
42. [ ] Reboot the PC without logging in, then `GET /health` from the iPhone (17.16, 21.7).
43. [ ] Away from home: Tailscale on the iPhone and PC, Bridge URL set to the tailnet name, Talk works (21.4, D-34).
44. [ ] Day 6: the expiry warning shows. Day 7+: run `resideload.sh`; the Bridge URL, key and settings survive (17.16, 24.2).
45. [ ] Record the 2-minute demo: Watch speaking, Look, Digest, iPhone avatar (17.16, 21.6). Export the Lab report into `docs/TEST_REPORT.md`.

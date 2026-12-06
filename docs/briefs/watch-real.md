# Task: watch-real (branch claude/v15-watch-real)

## Why

Nothing in the Watch voice path has run on a real Watch, and reading the code against what other Watch voice apps
report found faults that would break it on the wrist (docs/COMPANION_NEXT.md, problems 1 to 3). Your job: make the
Watch talk path correct by construction where code can show it, honest where only a device can, and leave a
ten-minute script the person runs on their Watch that says which is which.

Checked by the lead in code:

- `AmikaWatch/ViewModels/WatchViewModel.swift:127-129`: a 0.5 s timer calls `tick()`, which calls `event(.tick)`.
  In `event(_:)` lines 297-298, `if case .failed = talk.state { finishTalk() }` and `if case .idle = talk.state
  { finishTalk() }`. `finishTalk()` (278-281) is `VoicePlayer.deactivateSession(); lastTurnAt = Date()`. So while
  idle the Watch deactivates the shared audio session twice a second and moves `lastTurnAt` each time.
- Lines 216-217: `try VoicePlayer.activateSession(); try recorder.start()` on the main actor at tap time. The start
  haptic (around 852) plays before the mic is live (857).
- `AmikaWatch/Services/AudioManager.swift`: `MicRecorder` is an `AVAudioEngine` input tap. No check for "no buffers"
  or "all zero", no second path. `AlwaysListeningEngine.swift` uses a tap too, with its own category.
- `AmikaPhone/Services/PhoneServices.swift:60-63`: a reply part is dropped when the Watch is not reachable. Reply
  text parts carry no index (`AmikaCore/Sources/AmikaCore/WCMessage.swift:173-185`). Voice chunks are indexed and
  asked for again inside a turn; nothing covers a suspension.
- `AmikaWatch/Services/HourlyVoiceClips.swift:72-74` switches the shared session to playback while the wake mic may
  be open.

Reported by the reader, for you to confirm: Talk holds no runtime session between the end of recording and her first
voice (`WatchSystem.swift:22-24`); Talk audio is never queued.

## What to build

1. **One owner for the Watch audio session.** A pure type in AmikaCore (testable on Linux) that holds who needs the
   session (talk, wake mic, hour line, clip, Look, Lab) and says when to activate, when to change category and when
   to deactivate: only when the last holder lets go. The Watch calls only that owner. `finishTalk()` runs once when a
   turn ends, never from the idle tick, and never deactivates while another holder is in. `lastTurnAt` moves only
   when a turn ends.
2. **A fast, honest first turn.** Warm the session and engine off the main thread when the Talk screen appears;
   activation and engine start never block the main actor. The start haptic and "Listening" appear when the first
   real buffer arrives, not before.
3. **Mic watchdog.** No buffer within 1 s, or 1.5 s of all-zero samples: stop, say so in plain words on the screen
   ("I can't hear the microphone"), offer typing, and record the cause for the Lab. A second capture path
   (`AVAudioRecorder` to a file that is deleted when the turn ends) is built behind a switch that is **off**: it
   changes the promise in PRIVACY.md ("never written to disk") and waits for the person's yes. Do not edit that
   promise.
4. **Her reply survives a lowered wrist.** Number every reply part per turn (text and voice). The iPhone keeps the
   last reply until the Watch confirms the last part. When the Watch is not reachable, the final text goes by
   `transferUserInfo` and arrives as a notification; when the Watch app resumes inside a turn it asks for what it
   missed from the last number it saw. The Watch never says "taking too long" for a turn the iPhone has answered.
5. **Wrist down is a pause.** Decide from Apple's pages what may hold the app between the end of recording and her
   voice (one extended runtime session type per app: `VoiceRouteTests.swift:801-803` pins that; the smart alarm is
   off for it). If nothing may, say so and rely on item 4.
6. **The hour line and the wake mic.** A tapped hourly clip must not end the wake mic's capture without the wake
   engine knowing; with the owner from item 1 this is one rule.
7. **The device script.** Add to `docs/LAB.md` (and the Lab screen if a check is missing) a script of at most ten
   minutes for the real Watch: mic loopback, first-turn time, watchdog, wrist down while listening, while she
   thinks, while she speaks, hour line while the wake mic is open. Each line ends "pass", "fail" or a number the
   person can read out.

## The judge

- AmikaCore tests for the owner: over a scripted hour of idle ticks, **0** deactivations; with the wake mic in,
  ending a talk never deactivates; every holder order of four holders leaves the session inactive exactly at the end.
- Reply delivery, tested with a fake link in AmikaCore: **30 of 30** scripted drops (unreachable before part 1,
  between parts, before the last part, resume at each point) end with the full reply on the Watch side and no
  "taking too long". No duplicate part is shown.
- Watchdog: a silent tap is reported within 1.5 s in a test with a fake buffer source.
- The lead's gate passes: `bash .github/scripts/check_all.sh`. Compile is green on your head (dispatch
  `compile.yml` on your branch; read it with the amika-ci skill). Watch UI tests stay green.
- Test rule (F-ci-123): a blocking test body runs inside `OffPool.run { }`; awaited work starts with
  `OffPool.start { }`; a test that waits for app work polls with `Task.sleep`; no `DispatchQueue.global(` in tests.
- Everything only the real Watch can show is written "not measured" (R-002). No claim that the tap works or fails on
  a Watch.

## Files

Yours: `AmikaWatch/ViewModels/WatchViewModel.swift`, `AmikaWatch/Services/AudioManager.swift`, `WatchSystem.swift`,
`HourlyVoiceClips.swift`, the session calls in `AlwaysListeningEngine.swift`, `AmikaPhone/Services/PhoneServices.swift`
(reply keep and confirm only), `AmikaCore/Sources/AmikaCore/WCMessage.swift`, `TalkMachine.swift`, new AmikaCore
files and tests, `docs/LAB.md`.

Not yours: what a wake snippet is and how words after the phrase are kept (talk-flow owns that and will ask you for
the hook it needs); `PhoneModel.swift` beyond the reply path; her mind; the crisis screen; PRIVACY.md.

# Review: voice r3 (claude/v15-voice-b @ 687ad02), re-review

Independent reviewer (Fable 5.2, separate cloud session, read-only), 2026-12-02.

**Verdict: merge.** B1 is fixed and no new blocking defect was found. The app code of 333fd7a and 2e815fe was never
compiled before this merge; the lead's CI apple job is the judge.

## Earlier findings

- B1 (a Watch-made Talk reply spoken by the iPhone on a merely old report): fixed. Probe with the r2 case (report not
  charging, 7500 s old): HourlyRuntime.speaker = phone, TalkVoice.phoneSpeaks = false for turnCharging nil and false.
  The Watch sends `charging` on every talk_request chunk (nil when unknown); the iPhone keeps it per turn.
- Carry-overs from claude/v15-voice: AirPods lost while recording ends the turn (probed); pauseAndAsk public hook;
  voice_at_hour and battery_companion in both Lab UI-test lists; the 5 s system-voice watchdog; the missed-hour audit
  with the device's real conditions: done (read; UI tests and devices not run).
- B1 residuals: AirPods pause then Continue re-reports her voice; Watch snippets dropped on the iPhone while its clip
  plays; per-source deafness (overlapping sources): fixed, probed.
- Lab false misses under VoiceOver / Water Lock, the session left active, the 63 s deaf window, the session
  deactivated under a Talk turn, the smart alarm still offered: fixed (read).
- iPhone deaf at every :00 for nothing: mostly fixed (applied only while the iPhone is the hourly speaker; the
  "Her voice on the iPhone" switch is still not consulted).

## Blocking

None.

## Non-blocking

1. Spare clips (12 h ahead) keep the iPhone's clip window open nearly every hour, and `admitsWatchSnippet` doesn't ask
   whether anyone plays the clip: a real "Hey Amika" on the Watch in the first ~7-15 s of an hour is answered "no
   match". Acceptable under D-56; document it or gate it on a device actually speaking.
2. A window opening or closing mid-snippet gives the verifier a partial snippet and the Watch no wake_result (read).
3. D-57 fallback: with no `charging` on the turn (battery state unknown) the last report decides however old it is.
   Reachable only if batteryState reads .unknown with monitoring on: not measured.
4. PhoneTalkVoice has no stop: Stop on the Watch doesn't stop her voice when the iPhone is saying the reply.
5. TalkVoice.phoneSpeaks doesn't consult "Her voice on the iPhone"; the switch's text speaks only of the hourly.
6. A reply said on the iPhone longer than 60 s outruns the D-56 cap.
7. The 5 s watchdog may stop a synthesizer that starts late in the background (not measured).
8. The audit uses conditions at audit time, not at the hour (small Lab inaccuracy).
9. Spare clips: no defect found; the cost on her voice server of up to 3 extra clips per pass is not measured.
10. Rules check: no keys, names, images or personal details; nothing new leaves the user's devices.

## Claims not checked

App code compiled; merged-in lead code (LiteVoice, AmikaVoiceKit) not audited for 26.3+ APIs; everything on a
device; UI tests; VOICE.md still calls the wake-on-her-own-speaker question "moot".

## Merge notes

No conflicts. New optional WC key talk_request.context.charging. ListeningEvent.ownVoice / .ownVoiceEnded carry a
source; AlwaysListeningEngine.ownVoice and PhoneListening.ownVoice require `source:`. PhoneTalkVoice.speaker(now:) is
now hourlySpeaker(now:); the static phoneSpeaks(settings:) is gone (an instance method taking turnId).

## Tests

687ad02: Bridge 1266 passed, 8 skipped; bandit clean; AmikaCore 696 tests. Merged into the lead: Bridge 1266 passed,
AmikaCore 700 tests; 34 changed app and UI-test Swift files parse.

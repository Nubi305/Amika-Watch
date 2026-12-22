# watch-alive: she's alive on the Apple Watch

Branch `claude/v15-watch-alive`, from the lead (51d2b2879). Opus builds; a Fable reviewer reads before the merge.
Push with `[skip ci]`; one Compile per step, when at most one Compile run is in progress. Part of D-27810.

## Why

The person wants her alive and active everywhere, the Watch included ("Amika on iPhone + Apple Watch first").

## What to build (one step each)

1. **Her face on the Watch app is alive.** Breathing, blinking, a glance, her mouth moving when she speaks, a sleepy
   look at night, using the drawn face and life layer at a frame rate the Watch can afford. Pause it in Low Power Mode
   and when the wrist is down.
2. **She taps your wrist.** When she wants attention (the same proactive gate and budget, D-27809), she sends a gentle
   haptic and her face with a short line. One tap answers by voice; the reply goes through the iPhone (watch-link's
   ids and acks, `claude/v15-watch-link`).
3. **Talk from the wrist.** Raise and speak: her answer comes back spoken (if the Watch's sound is on) and shown, with
   honest outcomes when the iPhone isn't reachable (watch-link's states).
4. **Coordinate, don't duplicate.** Complications, Smart Stack and the Watch face are everywhere's
   (`claude/v15-everywhere`); the link protocol is watch-link's. Use their APIs through the lead, and don't edit their
   files.

## Rules

D-27810, R-27801 (no new crash paths; every escaping closure `@Sendable`, F-crash-27800), R-022 crisis first, R-2200,
D-27809, D-009, R-024, R-97200, R-2201, R-28900. Push only to `claude/v15-watch-alive`.

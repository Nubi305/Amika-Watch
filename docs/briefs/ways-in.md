# Brief: ways-in (Siri uses her actions, and one tap on the wrist does an errand)

Branch `claude/v15-ways-in`, from the lead. Opus builds; a reviewer reads before the merge (R-013). Push with
`[skip ci]`; dispatch one Compile per step, only when at most one Compile is queued or running repo-wide.

## Why

The person asked for "easy access to everything" (R-019). Today she has fixed Siri phrases, the Action Button and a
Control Center button. Research: `docs/research/REPO_SWEEP_2026-12.md` ideas #10 and #12, and
`docs/research/TAKE_SHEETS_2026-12.md`, "next wave: ways in", once it lands:
- VivaDicta, claude-watch and gemini-watch (MIT)
- siri-ai-sample (MIT)
- Chums (Apache-2.0)

Ideas only (R-017). The real-tasks worker owns routing and its "Turn on everything" screen; build on it.

## Rules

- AGENT.md switches stay the authority: Siri and the Watch get exactly what the app would allow.
- The crisis screen sees every Siri and wrist turn first.
- D-009: made-up text and audio only. R-024 and R-97200 as always.

## What to build

1. **Siri can use her actions (iOS 27):**
   - expose add reminder, set timer, check today, add to list and ask Amika as App Intents Siri can choose and fill;
   - reminders and places become IndexedEntity, with property descriptions;
   - results show as snippet cards;
   - detail screens are tagged with appEntityIdentifier, so "remind me about this" works on screen;
   - every model-filled value is checked again in perform();
   - one integration test per intent.
2. **One tap from the wrist:**
   - a complication or control starts capture on the Watch;
   - audio waits offline and moves to the iPhone over WatchConnectivity;
   - it is transcribed and routed to a reminder, note or errand before the app is opened;
   - a one-line confirmation and a distinct haptic come back: done, needs you, or failed.
3. **Choices and states:**
   - when she needs a choice, numbered options to tap;
   - Watch states show where an errand stands: listening, thinking, working, needs you, done, blocked;
   - quick-reply chips under her replies on the iPhone.
4. **Watch Double Tap** on the talk button, if the real-tasks worker hasn't added it already.

## Report

Your final message gives the shas, the Compile run ids, UI-test screenshots of each way in, and what only a device
shows (Siri's real choice of intent, haptics). The commit subject is the step plus the gate exit (R-28900).

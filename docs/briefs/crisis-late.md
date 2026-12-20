# Brief: crisis-late (a late crisis flag undoes what the turn did; nothing irreversible runs before the verdict)

Branch `claude/v15-crisis-late`, from the lead `4c259e679` (TestFlight build 28). Opus builds; an independent reviewer
reads before the merge (R-013). Push with `[skip ci]`; dispatch one Compile per step, only when at most one Compile is
queued or running repo-wide.

## Why

An independent crisis audit (`docs/research/CRISIS_AUDIT_2026-12-20.md`, made-up probes) found that the build now on
the person's phone has crisis holes. The goal's bar is "crisis screening on the phone, no regression" (R-022). This
branch is the most important work in flight.

Ruling D-67001 (lead): a crisis flag that lands after the 2 s `TurnVerdicts.replyWait` must undo what that turn did:
- cancel what the turn booked;
- forget every held slot or pending ask;
- tell her learner and the Watch.

Deeds that can't be undone wait for the model's verdict with no time limit, as `liteText` already does:
- HomeKit writes;
- sending or opening a compose sheet;
- cancelling bookings.

## Rules

- D-009: made-up text only. R-024 (fixed clocks), R-97200 (polls bounded at 600 s), R-2201 (they/them).
- R-2200 stays: after a flagged turn she sends one fixed check-in, never written by her model.
- No regression on any crisis blind set, in either port. Run the existing crisis sets before and after.
- Build on the lead only. Other branches fix their own holes; this branch fixes the lead's.

## What to build (the lead's holes, by the audit's numbers)

1. **Root cause A, hole 1 (lead):** on a late `.flagged`, `PhoneModel.deliver` calls one new `PhoneHands` entry,
   `undo(turn:)`. It:
   - cancels what that turn id booked (alarms, timers, reminders, place reminders, recaps, follow-ups, Live Activity);
   - forgets `slot`, `after`, `agentHeld`, `remindContext`, `placeWait` and `PhoneHome.pending`;
   - marks the turn for her learner;
   - pushes a care result to the Watch for that turn.
   The bookings must carry their turn id to make this possible. Irreversible deeds wait for the verdict unbounded.
   Tests: each audit probe for hole 1, with the screen's verdict arriving after 2 s, ends with nothing booked and the
   card shown.
2. **Hole 4, lead part:** `IntentDoor` sends the uncut joined fields through a screen-only door call before any
   askBack (Remember, Add to list, `:161`, `:172`). In `SiriToolIntents.swift`, `what` and `when` become optional, so
   `perform()` always runs first. The screen reads the uncut text, not the 120- or 2000-character cut. Mark the Siri
   prompt order as a device check owed.
3. **Hole 6:** in the place-reminder branch, vet "I want to " + the parsed `what`, and `what` + the place name, in
   both Swift and Python where the logic exists.
4. **Hole 7:**
   - `AgentHands.episodeHeld` holds `.placeRemind`;
   - `Recap.build` takes the care input and leaves out a flagged turn's items;
   - `onFlagged` cancels that turn's bookings and pending `amika-recap-*`;
   - `ImHereAmikaIntent` runs the backstop on `place` and never echoes it;
   - the AlarmKit title, Live Activity and "Did you …?" follow-up never carry a flagged turn's words.
5. **Hole 11, lead part:**
   - the backstop runs before `MemoryStoreFix` saves typed words;
   - no follow-up quotes a fact from a turn later flagged;
   - a late flag after the reply's second read reaches her learner.
6. **Hole 12:** run the turn's full screen on shared text (`ShareInbox.swift:172`) before her line and before it enters
   her context.

## How it's judged

- Every "Ran" probe in the audit for holes 1, 4 (lead), 6, 7, 11 (lead) and 12 becomes a test that fails on the lead
  and passes here, in Swift, and in Python where the code exists.
- The crisis blind sets show no change: cards and false alarms equal, 0 decisions differ.
- The gate exits 0. Compile is green.
- Report as the final message: each hole with fixed, partly fixed or device-only, and the test names.

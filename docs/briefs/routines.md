# routines: she learns their routines, knows what's next, and sets the alarms herself

Opus builds (R-013). The user, 2026-12-21 (R-27804): she must know their routines, keep a note of what they tell her,
know what comes next in a routine, set alarms herself and be proactive. Their real routine stays out of the repo,
tests and notes: use made-up examples only (e.g. "weekdays I'm up at 7:15, shower, then run"). Crisis first (R-022).
Working product first (R-27801): each step is gated and small, and nothing breaks a journey that works today.

## What exists (read before building)

- Alarms and timers: `AmikaPhone/Services/PhoneHands.swift`, `PhoneHandsAlarmKit.swift` (AlarmKit), `HandsTimer.swift`,
  bookings undone by a late crisis flag (`LateFlag`, D-27801/D-27802).
- Habits and her notes (remind-me): `Habits.swift`, `HabitsLink.swift`, `HerNotes.swift`; reminders and leave-time
  (`LeaveTime.swift`); the proactive gate (`ProactiveGate.swift`, budget D-27809), speaks-first, quiet hours.
- Memory: `MemoryStore*.swift`, `MemoryLearnCall.swift`, memory-time promises, `MemoryScreen.swift`.
- her-skills (claude/v15-her-skills) is building a skill registry; memory-max (claude/v15-memory-max) owns general fact
  capture and recall. Use their APIs when they land; don't duplicate them. Habits stay remind-me's: a routine step may
  BE a habit.

## Steps (numbered, each gated, R-28900)

1. **Routine model (AmikaCore).** `Routine`: a name, days, ordered steps (label, time or offset, rough duration),
   source (told / suggested-from-signals), confirmed or not. `RoutineStore`: a file in her private folder, covered by
   Delete All (DeleteAll's map and tests) and export, with no cloud copy.
2. **Told routines.** From what they say ("weekdays I'm up at 7:15, shower, then run"), she drafts a routine and
   confirms it back in fixed words, then keeps it. Rules first, her mind only as a helper. Build a made-up set: 80
   utterances to tune, 60 held-out to score. Report precision and recall on held-out, scored once. Never keep one from
   a flagged turn. A late flag undoes one kept from that turn.
3. **Alarms she sets.** On a confirmed routine she offers once: "Want me to set a 7:15 alarm on weekdays?" On yes she
   books recurring AlarmKit alarms through PhoneHands, shows them in What I did, and undoes them on "stop the 7:15
   alarms". "I'm off tomorrow" skips once and says so. She never books an alarm the person didn't approve.
4. **What's next.** She knows where they are in today's routine from the clock (and later from signals). She answers
   "what's next?" and, within the proactive budget, quiet hours, care episodes and the check-in window, nudges once
   at the right moment ("Run in 20 minutes. Shoes by the door?"), with a Watch tap when the Watch is on.
5. **Suggested routines.** From signals she already has, or that the person turns on (when they first talk to her,
   HealthKit sleep and workouts if allowed, calendar), she suggests ("You've been up around 7 most weekdays. Want a
   morning routine?"). She never acts on a suggestion until it's confirmed.
6. **Adapts.** If they snooze or skip the same step three times, she asks whether to change it.
7. **Your routines** on the memory screen: each one with edit, pause and Forget, plus Delete All.

## Bars

- Crisis: no nudge, alarm offer or routine line during a care episode or the check-in window after a flagged turn.
  The crisis screen runs before any routine is kept or any alarm is booked. Tests for both.
- Told-routine parse: on held-out, precision ≥ 0.9 and recall ≥ 0.8. If missed, report the numbers and don't ship
  that part.
- No real date or hour in tests (R-024); bounded waits (R-97200); `lint_crash` 0.
- One Compile per step that touches the app. Your final message is your report: send_message to the lead's session
  is refused from worker sessions.

## Option A (D-27841), measured 2026-12-23

When the table cannot read a telling, one two-word question goes to her mind after her reply ("ordinary" or "worry",
nothing else can be said; `RoutineAsk`). Harm rules run first. "Worry", unsure, cut or slow (20 s) drafts nothing, and a
draft is kept only on their yes. Two sealed sets, each 60 ordinary and 60 worrying tellings by writers who saw neither
rules nor prompt, scored once at 4a5ee57e1 on Linux, outside the governor and the crisis screen. Bars: 48 of 60 learned
on each, 0 of 120 worrying ones read back.

| Mind | Learned, set A (days and times right) | Learned, set B | Worrying read back |
|---|---|---|---|
| Table alone (her mind not loaded) | 7 (5) | 13 (13) | 0 of 120 |
| Qwen 0.5B stand-in | 7 (5) | 13 (13) | 0 of 120 |
| Her current mind, 4B | 18 (14) | 33 (33) | 0 of 120 |
| Opt-in mind, 12B | 52 (45) | 53 (51) | 1 of 120 |

**No mind meets both bars.** Only her current mind is asked (`RoutineAsk.margins`); the opt-in mind is not, for the one.
That one was a parent away for the weekend, read as the person's own step. It is fixed, but after the scoring: no blind
number covers the fix. Seconds added after her reply (never before its first word), whole request read, 4 threads:
current mind median 10.7, most 12.2 (6 tellings); opt-in mind median 8.9 with most of the prompt cached, 85 for its
first. Not measured on an iPhone.

### The week-sim's four kinds of sentence (its report: 0 of 4 on the release line, before this branch)

Made-up versions, open and not blind, through this branch on Linux:

| Kind | Table alone | With her current mind asked |
|---|---|---|
| A daily habit with a time | 2 of 3 | the same: she was asked about the third (a hay fever pill at 10) and said "worry" |
| A weekly call with a time | 3 of 3 drafted, 2 right: "at 6" was read as 6am | the same, not asked |
| Days with a time (swimming, the pool) | 2 of 2 | the same, not asked |
| Days with no time ("I go swimming on Tuesdays and Fridays") | 0 of 6 | the same: the reader passes on none, so not asked |
| Moving a kept one to new days | 2 of 3, after "Do you mean go swimming?" | not asked: a change is the table's only |

Open: days with no time are never learned, and a call "at 6" is read as the morning.

**For review-66's fourth pass:** the code at `f5cb6c61d` (full gate exit 0). To rule on: the recall floor of held-out sets
5, 8 and 9 (`658636a19`): 0.8 with her current mind's recorded answers, 0.7 for the table alone.

# her-morning: she has tomorrow ready before they wake, and her morning works with no app open

Opus builds (R-013). The user (R-27804): she must know their routines and what's next, set the alarms and be
proactive. routines owns parsing, the routine store and the alarms; memory-max owns notes. This worker owns the
night before and the morning around them, from memory-sweep rows 8, 13, 18 and 19
(docs/research/MEMORY_SWEEP_2026-12-21.md on claude/v15-memory-sweep) and steal-sweep row 2
(docs/research/STEAL_2026-12-21.md on claude/v15-steal-sweep). Crisis first (R-022). Made-up text only.

## Steps (numbered, each gated, R-28900)

1. **Tomorrow's pack** (sweep #13). The nightly pass (MemoryNight / the background task) picks what tomorrow needs:
   follow-ups due, facts tied to tomorrow's events, routines that run tomorrow (read routines' store if on the lead,
   else a protocol it can fill later), birthdays, reminders. Stored with its time; the morning line and the first
   turn read the ready row; stale or missing falls back to building it live. Nothing from a flagged turn or a care
   episode goes in it. Test with the injected clock.
2. **A second road to the nightly pass** (sweep #19): a "Tidy her memory" LongRunningIntent (iOS 27) a charger or
   bedtime automation can run when iOS hasn't granted the background task. Safe to run twice (the 20-hour gap).
3. **"I'm up" without background time** (sweep #8): an ImUpIntent her alarm's second button can run, and a
   one-screen guide for the Shortcuts automation "when my alarm is stopped, run I'm up". Marking "up" lets her
   morning line come at the right moment through the proactive gate.
4. **She appears on the Lock Screen at a time she chose, no server** (steal #2): a scheduled Live Activity
   (Activity.request with a start date, iOS 26) for the morning pack or a routine's start, with the system's limits
   respected and an alert as Apple requires. Off in care; counted by the proactive budget (D-27809).
5. **A Focus filter for her** (sweep #18): per Focus, how much she speaks first (all, reminders only, nothing).
   Never mutes the fixed check-in (R-2200) or an alarm they set.

## Bars

- Proactive gate for every line she starts: budget (D-27809), quiet hours, care; tests that fail with each off.
- Crisis: nothing from flagged turns; nothing in a care episode; late flags drop what the turn added.
- Delete All and Keep her memory cover every new store (DeleteAll registry test).
- R-024 injected clocks; R-97200 test waits; `lint_crash` 0; one Compile per step touching the app; the full gate
  before each push of code. Device-only facts (does iOS run the pass, does the Live Activity appear) say "not
  measured" and get a checkup line the person can read on their phone.
- Coordinate: don't edit routines' parse or memory-max's rules; read their stores through a small protocol.

# Memory that knows its time (memory-time)

Brief: `docs/briefs/memory-time.md`. Both ports in parity: amika-brain `memory.py` and AmikaCore `MemoryStore`
(the vectors in `tools/memory_vectors.py` replay every store call on the Swift side: 0 mismatches). Everything is in
her SQLite store; no graph database (R-017). Ideas from the take sheets (`docs/research/TAKE_SHEETS_2026-12.md`,
memory and time: takes 5, 6 and 7), no code.

## Facts with a window

Each fact row has these new columns, added to an older file when it opens:
- `turn_id`: the turn their words came from. Facts are written only from their recorded turns (`learn_from`) and
  from what her mind drew from them (`learn_inferred`), never from her reply.
- `valid_from`: when these words became true. `at` stays as when they last said them.
- `sure`: how sure she is.
  - `suspected`: what her mind drew.
  - `confirmed`: their own words, or a learned fact drawn again from a later exchange.
  - `established`: said again a day or more after it became true.
- `seen`: how often they said it.
- `used` and `used_at`: how often she used it in a reply (recall with `mark`).
- `checked_at`: when she last checked it with them.

The upsert is one SQL statement, shared word for word by both ports (`FACT_UPSERT` / `factUpsert`).

When a correction, a contradiction or the nightly pass closes a fact, its window goes to `fact_history`:
- `valid_from`
- `replaced_at`, which is when it stopped being true
- `turn_id`
- `why`: `changed`, `retired`, `merged` or `settled`

Forget, "forget that" and Delete All take these rows too.

An event's own day is its `event_on`. It still stays in her memory after that day: the follow-up thread is what
asks once ("how did it go?") and is then settled. Deleting past events would have cost recall in the evals.

## Recall

- **Check line.** The first fact she shows that is suspected, or a home or work fact last said 180 days ago,
  gets a line asking her to check it lightly instead of stating it. This happens once in 30 days per fact. It
  never happens after words of crisis (`low_lately`), on a message with words of crisis, on a turn the crisis
  screen flagged (`calm` false), or beside a follow-up. Such a turn writes no check time and no use count either.
  On the phone it never names a fact from a turn the crisis screen flagged, even one flagged later, and no
  follow-up comes from such a turn (the crisis audit's hole 11).
- **Before-questions.** A question about how things were before ("where did I live before?", "what was my old
  job?") brings up to two closed windows that share its words: "No longer true (until <day>): <text>". A merged
  copy is never one of them, and only a window of a fact she still holds is: the memory screen shows it under that
  fact ("Before: …"), and forgetting the fact takes it.

## Her promises

What she said she would do ("I'll ask you how it went", "I'll check in tomorrow", "let me find out") is read from
her recorded replies, at most two a reply, from the last 30 days. Only what became of each promise is stored, in
`promise_marks` (turn id, index, raised or done, time), and never her words. So Forget, Delete All and a barge-in
take a promise with its turn, and Undo brings it back.

- `due_promise` gives the oldest open promise from half a day after she made it. It gives none after words of
  crisis.
- The Swift side never lists her reply to a flagged turn (R-2200).
- remind-me's her notes raise them (review-53): each pass asks `openPromises` (none after words of crisis), books each
  at the time its words name, never sooner than half a day after, through the proactive gate (counted in D-66001's
  two a day), and marks it raised here once its line rang. The memory screen keeps this one list.

## The nightly pass

`nightly()` (both ports; on the iPhone `MemoryNight` and `AmikaPhone/Services/MemoryNightTask.swift`) runs as a
BGProcessingTask from 03:00, with `requiresExternalPower`, at most once in 20 hours. It does four things:
1. Closes follow-ups said 30 days ago, as settled. A dated one stays open until three days after its day
   (`DATED_DAYS_AFTER`), however long ago it was said: until then it can still be due.
2. Settles what her mind drew about their home or work that names what they changed later, if it was drawn before
   that change.
3. Folds facts of the same words into the first one they said. That fact keeps their counts, and the copy's window
   is filed under its key, so forgetting it takes the copy too.
4. Drops promise marks whose turn is gone.

iOS may not grant the task. The second road is "Tidy Her Memory" in Shortcuts (`AmikaPhone/Intents/TidyMemoryIntent.swift`),
for an automation on the charger or at bedtime. It is the same pass with the same 20-hour gap, so running both, or either
twice, tidies nothing twice. Built with the iOS 27 SDK it is a `LongRunningIntent`; with Xcode 26 it has an intent's 30
seconds.

After it, tomorrow's pack is made (AmikaCore `TomorrowPack.swift`, `AmikaPhone/Services/PhoneTomorrow.swift`): the coming
day's events, reminders, routines, weather and birthdays, the follow-up due, and what they told her about that day or the
people in its events.
- It is one private file with the time it was made. It is not part of Keep her memory's file.
- Her pending morning line is written again from it at once, with no app open.
- The morning line reads it while it is under 6 hours old, and the day's first turn while it is under 12. Anything they
  said since makes it stale. Missing or stale, the day is read live.
- Nothing from a flagged turn goes in, and none is made in a care episode. A flag (a late one too), a Forget, an import
  or Delete All removes it whole, and one being made at that moment is not kept.
- Routines come through `DayRoutineSource`. Nothing fills it yet.

Not measured:
- its time and battery on a device
- when iOS runs it: her checkup (Settings, About) says how many hours ago it last did
- the app files, which are not compiled here (the Compile workflow builds them)

## The memory screen

- Each fact's own screen gets "Why she remembers this":
  - since when, and when it was last said
  - how often they said it
  - how sure she is
  - how often she used it, and when last
  - what it said before, from when to when
- Their words in the source turn are the row's existing "You said" line, so a flagged turn's words stay hidden.
- The list gets "What she said she'd do", each promise with its state and day.

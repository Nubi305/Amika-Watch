# awake-2: she is proactive with the app closed (leave-time, places, lines written ahead)

Branch `claude/v15-awake-2`, from `claude/v15-batch68` (7b971b613). Builder: one session. Reviewer: a Fable review
the lead starts when your gate is 0.

## Why

The person (R-27803, R-27809): she must actually be proactive on the iPhone and the Watch, not only when the app is
open. The first part is in batch68 (D-27834): the hourly background wake re-books habit check-ins, birthdays and her
notes with the same passes as an opening (`AwakeWiringTests`). What is still missing is everything that needs to know
where they are and what to say while the app is closed.

## What to build, in this order (each its own commit)

1. **Leave-time nudges survive the background.** `AmikaPhone/Services/PhoneLeaveTime.swift` `refresh` asks
   `LocationOnce` only with the app in front; with no fix it plans from no events and may withdraw nudges it had booked.
   Keep the last known place with its age; plan from it in the background; never withdraw a booked nudge because a fix
   was missing; say "from where you were at 14:05" when the place is old. The planning rule lives in AmikaCore so Linux
   tests it.
2. **Wakes when they move.** Significant-location changes and visits (no continuous location: pin that with a source
   test). Always-location is asked for plainly, off by default, a switch the person controls (R-016), with what it is
   for in one sentence. A wake re-plans leave-time and place reminders (`PhonePlaceReminders.swift`).
3. **Place baselines.** Home and work learned from visits (a place slept at, a place spent weekdays at), kept on the
   device only (D-009), shown in Settings with "this is not home" and delete. Never a real coordinate in a test, a note
   or a log line.
4. **Lines written ahead.** While the app is in front, or in the nightly task (`MemoryNightTask.swift`), her mind writes
   the next day's likely lines in her voice (leave-time, morning, check-in), each tied to the facts it rests on. A
   background wake posts the kept line without loading her mind; when a fact changed (event moved or cancelled, place
   changed) the kept line is dropped and the plain template is used. No kept line is ever posted in a care episode
   (R-27805, D-27830): care's own check-in is the only line then.
5. **The wrist.** The nudge lands on the Watch with two actions: "On my way" and "10 more minutes"; each does what it
   says on both devices (re-uses the notification paths `everywhere` built; do not fork them).

## Bars (all, or report the table as it is)

- A simulated-days harness in AmikaCore on Linux, the clock moved by the test (R-024: no real date, R-97200: waits
  poll): 200 made-up days of made-up events and movements, wakes arriving late, early, twice and not at all.
  - 0 booked nudges withdrawn for a missing fix.
  - A leave-time nudge is planned within 2 minutes of the right time whenever a wake arrived in the hour before it.
  - The proactive budget holds every day (D-27809, default 4).
  - 0 kept lines posted in a care episode; 0 kept lines posted whose facts had changed.
- Crisis screen first on every new path that reads the person's words (R-022).
- Free and on the device (R-001). No new service, no key.

## Rules for this work

- Apple-only code does not compile on Linux: put each rule in AmikaCore with tests, pin the Apple glue by source, and
  list the Mac tests for the lead's probe (at most 8).
- Check Apple's current documentation for iOS 27 before writing against a location or background API; where you could
  not reach it, say "not verified against Apple's docs" beside the claim.
- Never weaken a test or a bar. A guard you add is shown to bite.
- No Compile or Stability request from you. Commit and push after each step, `[skip ci]`, honest gate state in the
  subject. Full gate exit 0 before you report.
- Made-up names and places, they/them.

## Not yours

The ask reader (ask-right), her-messages' guards, the crisis screen and care rule, `reach`'s asks about places (it
builds the asks; you build what happens with the app closed: agree on the shared files in your first hour by reading
`docs/briefs/reach.md`).

## Reply once, with

The sha, the table of the bars, what a person can now do that they could not, the Mac tests to probe, what is not
measured (a real iPhone in the background is not measured until someone holds one).

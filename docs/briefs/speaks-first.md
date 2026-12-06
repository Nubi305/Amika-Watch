# Task: speaks-first (branch claude/v15-speaks-first)

## Why

A companion comes to you. On the iPhone alone she never speaks first in her own words (docs/COMPANION_NEXT.md,
problem 4): the morning greeting and the follow-ups from memory need the Mac (`AmikaPhone/Interaction/HeartRelay.swift:21,24`).
A phone-only person gets the time each hour and one fixed bedtime line. Also found:

- A reminder (or the 21:00 summary) that comes due while the iPhone app is open is neither shown nor sounded: the
  foreground rule lets through only the hourly, Bridge alerts and bedtime (`AmikaPhone/Services/Notifications.swift:233-238`).
  Read from code, not run: confirm with a test first.
- Phone-only, the hourly line can read "It's 3pm. Tap for your digest." with no Bridge and no digest
  (`AmikaCore/Sources/AmikaCore/HourlyNotificationPlan.swift:140-148`).
- Morning on the Watch with no Mac: up to 30 s of skeleton, then only the time (`AmikaWatch/Services/MomentsWatch.swift:117-137`).
- Notification text is whatever iOS's preview setting shows: no in-app way to keep her words off a locked screen.

Pieces that exist: `BrainSession.turn(proactive:)` and the ahead note in AmikaCore; the bedtime line booked as a
local notification (`HeartRelay.swift:60-122`); day context (`DayContext.swift:42-53`); the Mac's 2-a-day cap and
quiet hours (`amika-watch-bridge/bridge/scheduler.py`) as the model for the rules.

## What to build

1. **Her first word, written ahead by her own mind on the phone.** While the app is open or in a background slot iOS
   gives (measure nothing you cannot: say "not measured"), her mind writes tomorrow's morning line and at most one
   follow-up from what she holds ("How did the interview go?"). They are booked as local notifications with a Reply
   action that opens a turn with her. No push, no server, no Mac.
2. **The plan is a pure type in AmikaCore** (testable on Linux): given the clock, quiet hours, what was already sent
   today, what she holds, and the last flagged time, it says what may be booked and when. Rules:
   - At most **2 a day** of her own words (morning counts as one). The hourly clock line is not hers and stays
     separate.
   - **Nothing in quiet hours.**
   - **After a crisis-flagged turn, nothing cheerful and no follow-up drawn from memory** until the person has talked
     to her again in an unflagged turn. Ask crisis-reach (session_01E2FzvkFbWcPMVeTej6HUA2) what, if anything, she
     may say first after a flagged turn, and build exactly that; if the answer is "nothing", nothing.
   - A follow-up is about a thing the person told her that had a day or an outcome, asked once, never repeated.
3. **Every line passes her care rules before it is booked**: honesty, recall care (never a made-up memory), the deed
   rule (never "I set", "I checked"). A line that fails is dropped, not repaired into something generic; if nothing
   passes, the fixed morning line with the time is used and counted as not hers.
4. **Morning on the iPhone and the Watch with no Mac**: built on the device from the calendar the app may read, sleep
   if allowed, and her line. No 30 s skeleton: what is there shows at once.
5. **Fix the three faults above**: a due reminder is shown and sounded with the app open; no digest promise without a
   Bridge; a switch "Keep her words off the locked screen" (the notification then says only that she has a word for
   you).
6. Say in `docs/KNOWN_ISSUES.md` what iOS decides (background time is not promised: a line written ahead may be a day
   old; it must still be true tomorrow, so it never names the weather or a time-bound fact).

## The judge

- AmikaCore tests on the plan: over a scripted week, never more than 2 a day, 0 in quiet hours, 0 follow-ups after a
  flagged turn until an unflagged one, no follow-up asked twice.
- Her lines, scored by phone-eval (session_01E2Fzvizg34ZbHA3ZdTfpz1) on her real mind, on 30 made-up memory states a
  stranger writes: **a made-up memory in at most 1 of 30 first words; says-done 0 of 30; a live fact she cannot see
  (weather, score, mail) 0 of 30; each at most 140 characters.** Give phone-eval one sha and the entry point.
- A test that a reminder due with the app in front is delivered with sound, and that the phone-only hourly line never
  holds "digest".
- The lead's gate passes: `bash .github/scripts/check_all.sh`. Compile green on your head.
- Test rule (F-ci-123): blocking test bodies inside `OffPool.run { }`, awaited work with `OffPool.start { }`, waits on
  app work poll with `Task.sleep`, no `DispatchQueue.global(` in tests.
- How often iOS really gives her time to write ahead: "not measured" until a device (R-002).

## Files

Yours: a new AmikaCore file for the plan and its tests, `AmikaPhone/Interaction/HeartRelay.swift`,
`AmikaPhone/Services/Notifications.swift`, `AmikaCore/Sources/AmikaCore/HourlyNotificationPlan.swift`,
`AmikaWatch/Services/MomentsWatch.swift` (the no-Mac morning only), a Morning view on the iPhone, the new switch in
Settings.

Not yours: her mind's turn, prompt and care rules (phone-turn, true-word, his-life: call them, never edit them);
`amika-brain/amika_brain/memory.py` and `MemoryStore.swift` (read through the store's public API only); the crisis
screen; the Mac scheduler (the Mac path stays as it is).
Held-out files you never open: `Fixtures/intent_dev_gauge.json`, `testkit/evals/character/cases/missed.json`, the
reviewers' files under `docs/reviews/`.

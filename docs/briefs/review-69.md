# review-69 (Fable): her-sense (she speaks first by default), then watch-alone

Review only: change no code, commit nothing, push nothing. Judge claude/v15-her-sense at f1cf2c182 (merged with the
release candidate claude/v15-batch67, ee14ffa35) against that candidate; then claude/v15-watch-alone when the lead
names its sha. Briefs of the work: docs/briefs/her-sense.md, docs/briefs/watch-alone.md.

## Why

R-27809, the person's focus (2026-12-22): she functions and is proactive on the iPhone and the Watch. her-sense
changes a default: on a fresh install she now speaks first. A default that speaks to the person unasked has to be
right the first time: the wrong line at the wrong moment is worse than silence.

## Judge

1. **What she says first, from the code, on a default install:** every line she can say unasked (her morning line,
   follow-ups, "Did you ...?", leave-time nudges, routine alarms, recaps): when, how many a day (D-27809: the budget
   is the person's setting, default 4), and which of them are only planned when the app comes to the front
   (`AmikaPhone/Services/PhoneLeaveTime.swift` says so of itself). Play a made-up week and count them, day by day.
   Name each one that a person would call noise, and each moment she should have spoken and did not.
2. **Never at the wrong moment:** in a care episode nothing but the fixed check-in (R-022, R-27805: once per flagged
   stretch; unanswered, it ends 24 h after it rang; Watch Talk answers it only after it rang; Siri, Shortcuts, share
   and links never). Quiet hours, a call, CarPlay, Focus: what passes `ProactiveGate` and what should not. her-sense's
   own note "check-in gap at budget 0": reproduce it on the merged sha or show it is gone.
3. **What a notification shows on a locked phone:** the exact text of each unasked line. Nothing from memory that is
   sore, nothing another person said, no health or money detail on the Lock Screen.
4. **She answers from what she knows (her-sense part 1):** try to make her state something she does not have: a
   stale recall line, two that disagree, a thing the person took back, a thing only a contact said. She may say she
   does not know; she may not invent.
5. **Tests not weakened:** each guard off, a test fails (give the table). Swift and Python agree where both have
   the path. Made-up text only (D-009), fixed clock (R-024).
6. **No regression:** the crash lint, main-thread work, the blind crisis and hands sets no-worse (D-459).

## Report

Your FINAL message is the report (send_message to the lead's session is refused): MERGE or NOT YET, MUSTs with
file:line and a way to see each, SHOULDs, the week's count table, the table of guards turned off and the test that
failed, what was not measured. Trial-merge is done (the sha above is merged); run the related tests yourself, and
the full gate only if the builder's gate result is missing when you finish. The week's usage is nearly spent: read
the diff against ee14ffa35 first and go to what can hurt the person.

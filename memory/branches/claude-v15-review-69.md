---
title: Notes from branch claude/v15-review-69
type: branch-notes
branch: claude/v15-review-69
---
# Notes from branch `claude/v15-review-69`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-30800 review-69 part 1: her-sense at f1cf2c182 is NOT YET (three MUSTs)
Decision: review-69 part 1 verdict on claude/v15-her-sense at f1cf2c182 (against ee14ffa35) is NOT YET, with three MUSTs that can hurt the person on a default install. (1) Health, legal and money events are named on the Lock Screen by default: SpeaksFirstThings.swift:11-27 (eventHeads) accepts any word before heads like appointment, session, test, hearing, review, scan, biopsy, surgery; HeartRelay.swift:45 leaves 'Keep her words off the locked screen' off by default; HeartRelay.swift:553 writes the line as the notification body. Fix: name only from a short safe set, otherwise use the no-thing form, or hide her words by default. (2) A calendar answer from memory states rows that are not theirs or were taken back: HandsMemoryCalendar.swift:41-57 (thingAnswer) and HandsMemory.swift:186 (introduction). Fix: refuse rows about another person, rows with a negation, wish or hedge, and dated rows a later row negates; quote their words whole or say she can't see the calendar. (3) One mention of a world event switches off 'I can't see the news': deed_care.py:2033-2040 (about_theirs) and BrainDeedCare.swift:149-154. Why: the reviewer's probes on the merged sha showed each harm; the check-in gap at budget 0 is gone on this sha.

<!-- librarian {"since":"2026-12-22","evidence":["e21d01de:L224 tool","e21d01de:L248 tool","e21d01de:L332 agent","e21d01de:L338 agent"],"by":["claude-code"]} -->

## F-build-30800 AmikaCore on Linux: build and test timings for her-sense
`swift build --build-tests` on Linux took 377.27 s and exited 0. Full `swift test` gave 5363 tests in 895 suites passed after 327.072 s with 1 known issue (SpeaksFirstCheckInSpaceTests.swift:45, aCasualAskWithNoSubjectIsAKnownGap). Python: 1230 passed in 29.03s (test_her_sense, test_deed_care, test_follow_up, test_memory*); gen_deed_swift.py --check is current. Probe tests failed to compile with error: cannot convert value of type 'Int' to expected element type 'Double' (Double array literal); fixed by writing 504.0 and 960.0.

<!-- librarian {"since":"2026-12-22","evidence":["e21d01de:L231 tool","e21d01de:L243 tool","e21d01de:L247 agent","e21d01de:L262 tool","e21d01de:L283 tool"],"by":["claude-code"]} -->

## F-tests-30800 her-sense guards turned off one at a time: which tests catch them
Guards were switched off in a scratch copy with mutate.py, then restored with `git checkout -- AmikaCore/Sources`. All 19 at once: full swift test gave 57 issues in 5363 tests. Batch M1, M2, M8, M12, M19: 2 issues. Batch M9, M10, M13, M18: 2 issues. Batch M6, M11, M16: 26 issues. Guards with no test that fails: no line before the check-in's morning (SpeaksFirst.swift:742, 756); no memory in a care episode (Hands.swift:877); their closing words answer instead of the old day (HandsMemoryCalendar.swift:47); a moved-to-later-hour line asked only after it (SpeaksFirstOpening.swift:596-600); a capital first word may be a name (SpeaksFirstOpening.swift:190-192); a source row that says quit or over (SpeaksFirstThings.swift:113).

<!-- librarian {"since":"2026-12-22","evidence":["e21d01de:L292 agent","e21d01de:L293 tool","e21d01de:L300 tool","e21d01de:L310 tool","e21d01de:L317 tool","e21d01de:L338 agent"],"by":["claude-code"]} -->

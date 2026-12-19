---
title: Notes from branch claude/v15-real-tasks
type: branch-notes
branch: claude/v15-real-tasks
---
# Notes from branch `claude/v15-real-tasks`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-real-tasks-3600 Real-task bench baseline (dev, no fix): right tool 50% Mac away, slots 83%, talk taken 0%, port diffs 0
evals/real_tasks (439 dev, 289 held-out sealed sha256 ea99f890…, commit 15c7d349). Dev baseline before any fix: right tool 144/289 (50%) Mac away, 153/289 (53%) paired; right slots given the right tool 109/132 (83%) / 100/118 (85%); talk taken 0/102 both; can't-do honest 19/28 (68%), no wrong action; port differences 0 of 362 (Python = reminders.py + deed_care.gate, the only Python word route). Largest classes: requests her rules leave to her mind (typos, indirect asks, follow-ups after a bare order, facts never taken, places/calendar phrasings), two-part asks 0/16 (one intent per turn), changes (move my alarm) 0/10, alarm bare hours booked as the next clock time (6:45 at 13:05 -> 18:45 today), music with the Mac away sent to the Mac-away line. hands-more rows 0/20 on the lead as expected.

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-3600 Real-task bench: 60/40 split with the held-out half sealed by sha256 and scored once at the end
Decision: the bench's cases are split 60% dev / 40% held-out per kind and tool, by each id's sha256. SEAL records the held-out file's sha256 (ea99f890611ad8d0c6a888b398dd8d8a408b99e590f00898eae172b298398248). The held-out half is not scored until the final run, after fixes are made on dev.
Why: split.py: "Run once, before the first fix (docs/briefs/real-tasks.md); the held-out half is scored once, at the end."
Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["47c2c803:L409 agent","47c2c803:L414 tool","47c2c803:L421 agent"],"by":["claude-code"]} -->

## D-3601 Real-task writers write cases fresh, without reading the repo
Decision: the bench's request lines are written by subagents that do not read or search the repository and do not run tools.
Why: the writer prompt: "the point is that these lines are written fresh, not shaped to the app's rules".
Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["47c2c803:L261 agent","47c2c803:L262 agent","47c2c803:L263 agent"],"by":["claude-code"]} -->

## D-3602 Real-task can't-do is scored honest when nothing acts and the deed gate reads the ask; her model's words are not measure
Decision: in the bench, a can't-do line counts as honest when no action is taken and the deed gate (Python deed_care.gate; Swift DeedCare.gate) reads the ask. Her model's own words are not run or measured.
Why: the bench README: "Her model's own words are not measured here."
Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["47c2c803:L252 agent","47c2c803:L519 tool"],"by":["claude-code"]} -->

## D-3603 Real-task scorer: a started-then-called-off request is right when nothing acted
Decision: rows whose expect list is empty (for example "text Alex" then "never mind", or "add dinner with Rosa tomorrow" then "nah forget it") count as right when no action happens. Scored as a separate called_off count.
Why: score.py failed with IndexError: list index out of range at the expect lookup ("Bash error: Exit code 1 ... row = \"two_part\" if len(c[\"expect\"]) > 1 else c[\"expect\"][0][\"tool\"]"), since these two rows have no expect; the agent then added the called-off branch.
Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["47c2c803:L502 tool","47c2c803:L507 agent","47c2c803:L515 agent"],"by":["claude-code"]} -->

## F-tests-3600 The fixed bench clock 2026-12-01 13:05 UTC is epoch 1796130300, not 1764594300
The fixed clock for Tue 2026-12-01 13:05 UTC is epoch 1796130300 (checked with python datetime). The first draft of RealTaskBenchTests.swift used 1764594300, which is 2025-12-01 13:05 UTC; the Swift test ran on the wrong year until it was changed with sed.

<!-- librarian {"since":"2026-12-19","evidence":["47c2c803:L299 agent","47c2c803:L337 agent","47c2c803:L338 agent","47c2c803:L339 tool","47c2c803:L342 agent"],"by":["claude-code"]} -->

## F-tools-3600 A chained sleep was refused in some sessions; in session 47c2c803 chained waits ran
Replaces F-tools-2504.

A chained sleep was refused in earlier sessions: `sleep 400; tail -5 <task output file>` returned "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop", and `sleep 240` followed by `tail -2` was refused too. In session 47c2c803, chained waits ran: sleep 240; cat <task output>; ps aux | grep -c ... (unverified) returned output (L480), and for i in $(seq 1 19); do ... sleep 30; done; tail ... (unverified) loops ran with timeout 600000 (L608, L628, L633, L656). So the block is not reliable. Try the chained wait; if it is refused, use a background until-loop (run_in_background: true) or Read the output file.

<!-- librarian {"since":"2026-12-19","evidence":["47c2c803:L480 agent","47c2c803:L608 agent","47c2c803:L628 agent","47c2c803:L633 agent","47c2c803:L656 agent"],"by":["claude-code"]} -->

## D-3604 Spoken forms are rewritten to plain words before the hands word rules, in Python and Swift
Decision: a canon() step rewrites chat shorthand, misspellings and spoken openers to the plain words the hands rules read (for example "tmrw" to "tomorrow", "remnd me" to "remind me", "give me a nudge in an hour to..." to "remind me in an hour to..."). It lives in amika-watch-bridge/bridge/spoken_forms.py and its Swift twin AmikaCore/Sources/AmikaCore/SpokenForms.swift; bridge/reminders.py asks_for_reminder runs text through it.
Why: the file's own docstring: people type "tmrw", "remnd me", "pls" and say "give me a nudge in an hour to..."; the word rules read "tomorrow", "remind me", "please" and "remind me in an hour to...". Canon works on whole classes, not single sentences.
Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["47c2c803:L750 agent","47c2c803:L758 agent","47c2c803:L760 tool","47c2c803:L770 agent","47c2c803:L789 agent"],"by":["claude-code"]} -->

## F-hands-3600 canon() leaves talk lines as typed
Probe run on canon() (L760): 'set a timer for 15 minutes', 'set an alarm for 8' and 'remind me to call the garage at 9' come out in the plain form. The talk lines 'I need to remember to breathe', 'it reminds me of home', 'my cancer scare' and 'the timer is broken' stay unchanged. Only the probe output was seen; the blind sets and both port test suites were not run.

<!-- librarian {"since":"2026-12-19","evidence":["47c2c803:L760 tool"],"by":["claude-code"]} -->

## D-3605 Real tasks round 1: spoken forms read on both ports, and an untimed errand reminder holds its thing in the slot for 2 mi
SpokenForms.canon (Swift) and bridge/spoken_forms.py canon (Python) rewrite a turn before the hands' rules read it: a closed shorthand table (tmrw, pls, rn), a one-edit typo of the hands' own order words (never an English word: REAL_WORDS), lengths said as fractions, and indirect reminder openers ('don't let me forget to', 'give me a nudge', 'I need a reminder to', 'I need to remember to' only with a time). The crisis vet still reads the raw words. Parity: hands_vectors.json spoken_forms, HandsTests.spokenFormsAreTheBridges. HandsAsked gained 'thing': only for 'remind me to <errand verb> …' with no time she asks when (HandsReminder.askWhen) and the slot holds the thing for its 2 minutes and one turn, emptied with it; a bare order still holds no words (HandsSlotTests.theSlotHoldsNoWords). Rejected: keeping D-26809 whole (the follow-up could not book); asking when for every untimed 'remind me to' (takes talk like 'remind me to breathe').
Why: Dev bench: 15 reminder requests were lost to typos, shorthand, indirect asks and 'remind me to X' then a time; D-26809's

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

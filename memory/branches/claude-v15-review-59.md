---
title: Notes from branch claude/v15-review-59
type: branch-notes
branch: claude/v15-review-59
---
# Notes from branch `claude/v15-review-59`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-build-47000 Filtered Swift test for the crash shield must include CrashShield
`swift test --filter 'MindCrash|SubsystemGuard|Isolation|NoMac'` in AmikaCore ran 25 tests in 12 suites and passed, but it does not match the CrashShield suite where SubsystemGuard's tests live. Also run swift test --filter 'CrashShield|BrainMindModelSendable|NoAnswerLine' (unverified) (42 tests in 5 suites, passed). Use PATH=/opt/swift/usr/bin:$PATH.

<!-- librarian {"since":"2026-12-21","evidence":["d171a682:L201 tool","d171a682:L211 tool","d171a682:L222 agent"],"by":["claude-code"]} -->

## F-crash-shield-47000 Crash-hunt's merge drops D-56405: background endings step her mind down, one can turn it off
Crash-hunt's merge dropped D-56405: background endings step her mind down, and one can turn it off. On claude/v15-crash-hunt at 617b6509b (merge 3f0b60c76 of the lead 26b92e056), SubsystemGuard blamed a marker when diedInFront || $0.subsystem.hasReducedLevel (AmikaCore/Sources/AmikaCore/SubsystemGuard.swift:103). Her mind is the only subsystem with a reduced level, so a background ending stepped her down. The merge had dropped setInFront and the background/foreground observers in AmikaPhone/Services/PhoneMind.swift, and the test workLeftRunningInTheBackgroundIsNoCrash was removed. Rule to restore: work left running in the background counts nothing for her mind. Status: fixed on claude/v15-crash-hunt at 69ba8f8 (commit f9e6b64 restores the in-front rule; 69ba8f8 adds the one-CPU-rung rule and tests). Review-59 re-check at 69ba8f83a: MERGE, no MUSTs; not yet merged to the lead.

<!-- librarian {"since":"2026-12-21","updated":"2026-12-21","evidence":["d171a682:L210 agent","d171a682:L211 tool","d171a682:L222 agent","d171a682:L247 tool","d171a682:L256 tool","d171a682:L292 agent"],"by":["claude-code"]} -->

## F-lint-47000 Lint rules checked by turning each off in turn
Method used in review-59: turn each rule in .github/scripts/lint_isolation.py and lint_crash.py off one at a time and run its pytest. 9 of 10 lint_isolation mutations and all 6 lint_crash rules fail a test. The exception is the kept-closure call at .github/scripts/lint_isolation.py:320-323, which no test pins.

<!-- librarian {"since":"2026-12-21","evidence":["d171a682:L155 tool","d171a682:L222 agent"],"by":["claude-code"]} -->

## D-47000 Her mind counts only crashes in front (D-56405)
Decision: a background ending or a crash inside her mind's work while the app is in the background (a Watch turn) steps nothing down; her mind counts only crashes that happen in front. A real fault in the background repeats on each background turn until it shows in front (KNOWN_ISSUES line).
Why: the crash-hunt merge had dropped the in-front rule, so a background ending stepped her mind down; crash-hunt's commit f9e6b64 restores it as D-56405.
Rejected: the 'worth taking either way' rule that the old test pinned for her mind.

<!-- librarian {"since":"2026-12-21","evidence":["d171a682:L247 tool","d171a682:L256 tool","d171a682:L287 tool"],"by":["claude-code"]} -->

## D-47001 One CPU crash in front keeps her on the CPU rung (D-56401)
Decision: one CPU crash in front keeps her mind on the CPU rung; a second CPU crash in front turns her mind off.
Why: review-59 SHOULD 1 (one CPU crash alone); crash-hunt commit 69ba8f8 implements it, and the 'one CPU crash alone' test passes on that head.
Rejected: the old max(current, newest.level) rule, which turned her mind off after one CPU crash (review-59 turned it off in the mutation check and the test failed).

<!-- librarian {"since":"2026-12-21","evidence":["d171a682:L247 tool","d171a682:L269 tool","d171a682:L281 tool","d171a682:L292 agent"],"by":["claude-code"]} -->

## F-ci-47000 crash-hunt 69ba8f83a: all three macOS runs cancelled
On claude/v15-crash-hunt at 69ba8f83a, Compile, CI and Swift coverage all completed with conclusion cancelled (checked by gh api). So the app targets and the new UI test (DiagnosticsUITests) are not compiled on the Mac since the merge. Cause not stated in the transcript.

<!-- librarian {"since":"2026-12-21","evidence":["d171a682:L287 tool"],"by":["claude-code"]} -->

## F-crash-shield-47001 Crash-shield tests fail when each rule is switched off
Mutation check on claude/v15-crash-hunt at 69ba8f8: with the in-front rule switched off (old condition at SubsystemGuard.swift:104), aRunEndedInTheBackgroundStepsNothingDownHerMindIncluded and workLeftRunningWhenTheyLeaveIsNoCrashButBackInFrontItCounts fail. With the one-rung rule off, oneCPUCrashAloneKeepsHerOnTheCPU fails. With the lint call removed from lint_isolation.py, test_the_repository_lint_runs_the_kept_closure_check fails. Run: in AmikaCore, PATH=/opt/swift/usr/bin:$PATH swift test --filter 'CrashShield|MindCrash' (41 tests in 2 suites). Restore the file after each switch.

<!-- librarian {"since":"2026-12-21","evidence":["d171a682:L275 agent","d171a682:L281 tool"],"by":["claude-code"]} -->

## F-crash-shield-47002 Try again from the CPU rung: GPU returns at the next launch
On crash-hunt's head 69ba8f8: Try again from off sets the GPU at once and at the next launch. Try again from the CPU rung clears the record at once, but her mind's compute (GPU or CPU) is chosen when PhoneMind is made, once per launch, so the GPU comes back at the next launch, not the next message. The screen under Try again on the CPU rung says so. From off, her mind answers again from the next message.

<!-- librarian {"since":"2026-12-21","evidence":["d171a682:L256 tool","d171a682:L269 tool"],"by":["claude-code"]} -->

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
On `claude/v15-crash-hunt` at `617b6509b` (merge `3f0b60c76` of the lead `26b92e056`), SubsystemGuard blames a marker when `diedInFront || $0.subsystem.hasReducedLevel` (AmikaCore/Sources/AmikaCore/SubsystemGuard.swift:103). Her mind is the only subsystem with a reduced level, so a background ending steps her down. The merge dropped crash-hunt's `setInFront` and its background/foreground observers in AmikaPhone/Services/PhoneMind.swift, and the test `workLeftRunningInTheBackgroundIsNoCrash` was removed with no replacement. CrashShieldTests.swift:169 pins the opposite. Measured with a throwaway test (deleted): a run never in front with a CPU reply open, ended by the system, gives mind off after one ending; the same on the CPU rung gives off. Rule to restore: work left running in the background counts nothing for her mind.

<!-- librarian {"since":"2026-12-21","evidence":["d171a682:L210 agent","d171a682:L211 tool","d171a682:L222 agent"],"by":["claude-code"]} -->

## F-lint-47000 Lint rules checked by turning each off in turn
Method used in review-59: turn each rule in .github/scripts/lint_isolation.py and lint_crash.py off one at a time and run its pytest. 9 of 10 lint_isolation mutations and all 6 lint_crash rules fail a test. The exception is the kept-closure call at .github/scripts/lint_isolation.py:320-323, which no test pins.

<!-- librarian {"since":"2026-12-21","evidence":["d171a682:L155 tool","d171a682:L222 agent"],"by":["claude-code"]} -->

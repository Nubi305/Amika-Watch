---
title: Notes from branch claude/v15-needs-you
type: branch-notes
branch: claude/v15-needs-you
---
# Notes from branch `claude/v15-needs-you`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-2600 needs-you didNotKnow judge: whole fixed honest line + question shape + life ask (story/recall rules) + not flagged/delet
NeedsYouDidNotKnow.lists in AmikaCore/Sources/AmikaCore/NeedsYou.swift lists a turn only when her whole reply equals one of the closed honest lines (BrainRules.storyNotHis plus the 10 recallFallback lines, quotes and spaces straightened), the person's words are a question (a ? or a closed opener after closed fillers), BrainStoryCare.asksHisLife or BrainRecallCare.asks/asksWide take them, and the turn was neither crisis-flagged nor during Delete All. Both stranger sets are fixtures needs_you_stranger1/2.json; the bar is asserted on set 2 only. Both remaining wrong listings are questions about another person's life (a friend's husband, a coworker's mother).
Why: Stranger set 1 (blind, rule without the question shape) listed 2 of 60 wrongly, missing the 1-of-60 bar; the question sh

<!-- librarian {"since":"2026-12-12","evidence":[],"by":["agent"]} -->

## D-2601 needs-you round 1 is the pure part only; screens come in round 2
Decision: round 1 of needs-you on claude/v15-needs-you is the store, the judge, the read of reminders that went off from the hands ledger, and the three Watch message types, with tests. The notification category, screens, complication and Home row are round 2.
Why: the lead's brief asks round 1 to stay on the pure part.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["1417de36:L373 agent"],"by":["claude-code"]} -->

## D-2602 Reminders that went off are read from HandsLedger's firedItems at read time
Decision: HandsLedger keeps reminders whose time passed while still booked in firedItems (at most 64); fired(now:) reads them at read time. The hands' own decisions do not read firedItems, and saved files from older versions still decode.
Why: needs-you must list reminders that already went off, and the brief allows this one change to HandsLedger.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["1417de36:L228 agent","1417de36:L229 agent"],"by":["claude-code"]} -->

## F-build-2600 AmikaCore's test build takes about 260 s on this Linux PC
`swift build --build-tests` in AmikaCore/ on this Linux PC printed `Build complete! (260.23s)` when run in the background. A foreground run piped to grep hit the Bash tool's 120 s limit and was moved to the background; use a background run and read its output file.

<!-- librarian {"since":"2026-12-12","evidence":["1417de36:L268 tool","1417de36:L274 tool"],"missed":["2026-12-13 known_failure","2026-12-13 known_failure"],"by":["claude-code"]} -->

## F-phone-2600 LockScreenWords exists only on origin/claude/v15-speaks-first
`LockScreenWords` (the 'Keep her words off the locked screen' setting, key `amika.keepWordsOffLockScreen`, hidden body `Amika has a word for you.`) is defined in AmikaCore/Sources/AmikaCore/SpeaksFirst.swift on origin/claude/v15-speaks-first only. It is not in the branch that holds NeedsYou.swift; NeedsYou reads the same key until that branch merges.

<!-- librarian {"since":"2026-12-12","evidence":["1417de36:L208 tool","1417de36:L215 tool","1417de36:L220 agent"],"by":["claude-code"]} -->

## F-ci-2600 After a merge that changes MindGovernor, an incremental AmikaCore build crashed swift test with signal 11; a clean .buil
Replaces F-ci-17701.

On claude/v15-phone-turn at 23a5b37 (merge of phone-mind's MindGovernor ticket API), every full AmikaCore swift test on the incremental .build crashed: check12 and four more runs (5 of 5). Backtraces read Bad pointer dereference in MindGovernor.reply, and Thread crashed frames pointed at MindGovernor.swift:135 and :183 (a test hook read without a lock). After rm -rf .build, two clean full runs passed (1846 tests in 309 suites, 68 to 70 s). Cause not proven: the clean result suggests a stale incremental build. Second occurrence, claude/v15-needs-you (2026-12-12): after a stored field was added to HandsLedger (Hands.swift), the incremental gate's swift test aborted with error: Exited with unexpected signal code 6, malloc_printerr under _swift_release_dealloc; a filtered rerun crashed in 1 of 2 finished runs. Removing AmikaCore/.build/x86_64-unknown-linux-gnu/debug (package checkouts kept) and running the full gate passed: 2857 tests in 522 suites. Rule taken: after a merge, or after changing a public AmikaCore type's stored members, clear the AmikaCore debug build before check_all.

<!-- librarian {"since":"2026-12-12","evidence":["1417de36:L560 tool","1417de36:L566 tool","1417de36:L608 tool","1417de36:L620 agent","1417de36:L624 tool","1417de36:L671 tool","1417de36:L677 agent"],"by":["claude-code"]} -->

## F-needs-you-2600 needs-you round 1 judge and scripted days on claude/v15-needs-you (d847b49f)
didNotKnow judge (D-2600), blind strangers' sets of 100 turns each: stranger 1 listed 38/40 when it should (target at least 32/40), 2/60 when it should not (limit 1/60, missed); one rule was added (the person's words must be a question). Stranger 2 listed 37/40, 1/60; crisis-flagged turns listed 0/10 on both sets. 30 scripted days: Home's count matched the store at 180 of 180 steps; a reminder answered Later came back exactly once, 15 of 15; the list after a relaunch was the same 30 of 30; Delete All left no items and no file. Device, screens and Watch not measured; round 2 covers them.

<!-- librarian {"since":"2026-12-12","evidence":["1417de36:L699 agent","1417de36:L684 agent"],"by":["claude-code"]} -->

## F-tools-2600 check_all's AmikaCore step keeps only the last three lines of a failing swift test
When AmikaCore's swift test aborts, the gate log keeps only the last three lines (Exited with unexpected signal code 6 and FAILED: AmikaCore swift test), so the crashing test is not named. Find it by running the full swift test with its output saved to a file and reading the backtrace (the crash was in HandsLedger.add, via RouteMirrorTests).
Unsure (self-check): The note says the crash was in HandsLedger.add via RouteMirrorTests, but that was a first reading; the backtrace shown (L611) has UploadFormatTests and ReviewFindingsInTheLab frames, and the later clean rebuild passing points to a stale incremental build (L663), which the transcript never proves was The transcript: "The crash is mine: `HandsLedger.add` (my new fired-keeping code), hit from `RouteMirrorTests`." (L614, L663).

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["1417de36:L564 agent","1417de36:L566 tool","1417de36:L570 agent","1417de36:L610 agent","1417de36:L616 tool","1417de36:L614 agent","1417de36:L663 agent"],"by":["claude-code"]} -->

## F-build-2601 AmikaCore full swift test on this Linux PC
Replaces F-build-03.

Full AmikaCore `swift test` on this Linux PC (Swift 6.2.4) passed: 2857 tests in 522 suites, in about 132 seconds (the clean-build gate run, L671). Run it from AmikaCore/ with the scratchpad's Swift toolchain on PATH. A foreground run under `timeout 115` is killed (`Exit code 143`, `Terminated`, no result, e.g. `/opt/swift/usr/bin/swift test --package-path AmikaCore`); run it with run_in_background and read its output file. Do not edit a test file while the run builds: it ends with `error: input file '/home/user/Amika-Watch/AmikaCore/Tests/AmikaCoreTests/OwnVoiceLabelTests.swift' was modified during the build`; wait for the run to end, then run it again. A filter with an alternation (`Head turn cap|AliveManifest`) ran only the AliveManifest suite; use the type name instead (`HeadTurnCapTests` ran its 6 tests and passed). The iPhone and Watch app code cannot be compiled here; only swiftc -parse runs on it, so macOS CI is the compile check.
Corrected 2026-12-12 by the self-check (L671); it said: "Full AmikaCore `swift test` on this Linux PC (Swift 6.2.4) passed: 1234 tests in 191 suites, in 65.006 seconds (L576). Run it from AmikaCore/ with the scratchpad's Swift toolchain on PATH. A foreground run under `timeout 115` is killed (`E…"

<!-- librarian {"since":"2026-12-12","evidence":["1417de36:L671 tool"],"by":["claude-code"]} -->

## D-2603 needs-you round 2: didNotKnow comes-to-know rule and question cut
Decision: NeedsYouAnswered lists a turn as 'did not know' only when her reply is the held line or matches the closed answer shapes; the person's question is cut at 200 characters; a quiet hour follows a crisis flag.
Why: not stated. Round 2 results: held alone 8/10 listed, 0/10 gone; shapes blind set4 4/10 listed, 9/10 gone.
Rejected: not stated.
Rejected: held-line-only rule for didNotKnow, because in round 2 it listed 8/10 turns as 'did not know' and removed 0/10, while adding the closed answer shapes listed 4/10 and removed 9/10 on blind set4.
Unsure (self-check): The note says held alone gave 8 of 10 listed and 0 of 10 gone, but the measurement shows held alone removed 8 of 10 told-answer items and kept 0 of 10 near-line items. The transcript: "NEEDSYOU-KNOW "told the answer, item gone: 8 of 10"" (L759).

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["mcp-2026:C1 agent","1417de36:L759 tool"],"by":["agent","claude-code"]} -->

## D-2604 needs-you: a didNotKnow item goes when she comes to know: held AND a value of the asked slot
Decision: NeedsYouAnswered removes a didNotKnow item once recall's BrainRecallCare.held holds AND the later words contain a value of the asked slot (a name, place, time, number or colour, in closed answer shapes). Slot list stays closed. Known limit on blind sets: 4 of 10 told answers stay listed; near lines kept 9 to 10 of 10.
Why: held alone is too wide: it holds on the subject ('My sister is moving to Leeds' holds 'What's my sister's name?'), so held alone removed 8 of 10 told lines but kept 0 of 10 near lines. The lead agreed: a stale row costs a glance; a waiting row dropped is her forgetting twice.
Rejected: recall's held alone.

<!-- librarian {"since":"2026-12-12","evidence":["1417de36:L759 tool","1417de36:L802 tool","1417de36:L808 agent","1417de36:L854 agent"],"by":["claude-code"]} -->

## D-2605 needs-you round 2: fable-review-app reads before merge, Compile asked of the lead
Decision: round 2 gets a read by fable-review-app before the merge (approval cards on two devices). Nothing is auto-approved; no answer is a denial; no approval by voice; the Watch's cut detail offers no Approve; an expired card sends nothing. Code goes up with [skip ci] first, then REQUEST.md alone; the agent asks the lead before the one Compile.
Why: the lead's round 2 note: round 2 has approval cards on two devices, so it gets a read by fable-review-app before the merge.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["1417de36:L706 agent"],"by":["claude-code"]} -->

## F-build-2602 Swift test macro rejects a mutating call inside #expect
`#expect(list.didNotKnow(...))` in AmikaCore's NeedsYouTests.swift failed: `macro expansion #expect:2:6: error: cannot use mutating member on immutable value: '$0' is immutable`. Fix: call the mutating method into a let first, then #expect the let (the test run then passed 29 tests in 8 suites).

<!-- librarian {"since":"2026-12-12","evidence":["1417de36:L752 tool","1417de36:L758 agent","1417de36:L802 tool"],"by":["claude-code"]} -->

## D-2606 Needs you list buttons are laid out by text size, not with ViewThatFits
Decision: the Needs you list screen (AmikaPhone/Views/NeedsYouView.swift) lays its answer buttons out in a row or a column chosen by text size, not with ViewThatFits.
Why: the review found `ViewThatFits` in that screen, which the guard `no_view_that_fits_on_iphone` in .github/scripts/check_guards.py bans for iPhone views.
Rejected: not stated.
Rejected: ViewThatFits in the Needs you list screen, because check_guards.py bans it for iPhone views (no_view_that_fits_on_iphone (unverified)), and the guard checks failed on it in the gate run.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["1417de36:L1450 subagent","1417de36:L1490 agent"],"by":["claude-code"]} -->

## D-2607 Delete All empties Needs you after the hands' ledger, and reads nothing back while it runs
Decision: Delete All empties the Needs you list after the hands' ledger, and the list reads nothing back in while Delete All is running.
Why: the list was emptied first (PhoneModel.swift:1192 before the hands wipe with awaits between), so a refresh in that gap could put reminder titles back and write the file after the wipe.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["1417de36:L1450 subagent","1417de36:L1490 agent"],"by":["claude-code"]} -->

## D-2608 The refusal line stays word for word; couldNot is recorded by a defer from act's tries
Decision: PhoneHands.line's refusal line stays exactly as it was. The 'couldn't set' Needs you item is recorded by a defer that reads what act tried (triedLast), and only when a booking that their own words asked for was refused by iOS; noteCouldNot takes the flag byTheirWords.
Why: the first gate after round 2b failed `theAppTakesTheSameStepsInTheSameOrder` (RouteMirrorTests), because the hook had changed the pinned line.
Rejected: not stated.
Rejected: changing the hands' refusal line in `PhoneHands.line` to add the hook, because `RouteMirrorTests` pins that line word for word and the change made theAppTakesTheSameStepsInTheSameOrder (unverified) fail.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["1417de36:L1510 tool","1417de36:L1514 agent","1417de36:L1536 agent","1417de36:L1544 agent","1417de36:L1561 agent"],"by":["claude-code"]} -->

## D-2609 A Later reminder that iOS will not book again stays listed
Decision: when iOS refuses the rebook for a Later reminder (for example, notifications are off), the reminder stays in the Needs you list instead of being dropped.
Why: the review found it would otherwise disappear for good, and the fix keeps it listed.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["1417de36:L1490 agent"],"by":["claude-code"]} -->

## F-build-2603 A closure parameter named like the method it calls is a compile error that swiftc -parse cannot see
In AmikaPhone/Views/NeedsYouView.swift:45, `NeedsYouRowView(item: item) { answer in answer(item, answer) }` fails: the closure parameter `answer` shadows the method, so the call fails with `cannot call value of non-function type`. `swiftc -parse` passes it; only the macOS Compile sees it. Fix: `{ choice in self.answer(item, choice) }`. Not measured on a Mac; found by a review.

<!-- librarian {"since":"2026-12-12","evidence":["1417de36:L1450 subagent","1417de36:L1490 agent"],"by":["claude-code"]} -->

## F-build-2604 Two swift test runs in AmikaCore at once wait on one SwiftPM lock
While one swift test was running in AmikaCore/, a second one printed `Another instance of SwiftPM (PID: 898) is already running using '/home/user/Amika-Watch/AmikaCore/.build', waiting until that process has finished execution...`. Run one swift test at a time in AmikaCore/.

<!-- librarian {"since":"2026-12-12","evidence":["1417de36:L1482 tool"],"by":["claude-code"]} -->

## F-ci-2601 check_guards bans ViewThatFits on iPhone views; the guard tests fail while one is present
`.github/scripts/check_guards.py` rule `no_view_that_fits_on_iphone` fails on `ViewThatFits` in an iPhone view (the needs-you list screen, AmikaPhone/Views/NeedsYouView.swift:106, in round 2b). The gate's `.github/scripts/test_check_guards.py::test_the_repository_passes_every_guard` and `test_the_copy_passes_too` both fail while it is there. Running `python3 .github/scripts/check_guards.py /home/user/Amika-Watch` with the repo root reports exactly one problem; with no root argument it prints false 'guard needs updating' lines.

<!-- librarian {"since":"2026-12-12","evidence":["1417de36:L1450 subagent","1417de36:L1510 tool"],"by":["claude-code"]} -->

## F-hands-2600 RouteMirrorTests and HandsRound30bTests pin exact lines of PhoneHands.swift
`AmikaCore/Tests/AmikaPhoneTurnTests/RouteMirrorTests.swift` checks the exact text `if let failed = await act(reply) { outcomes.record(turnId, .refused); return failed }` in PhoneHands.line. Changing that line fails `theAppTakesTheSameStepsInTheSameOrder` (suite RouteMirrorTests). `actTriesEach` in HandsRound30bTests fails if act's body contains a return. Change a pinned line only together with its test; a round 2b hook on that line failed the Linux gate.

<!-- librarian {"since":"2026-12-12","evidence":["1417de36:L1510 tool","1417de36:L1514 agent","1417de36:L1519 tool","1417de36:L1531 tool"],"by":["claude-code"]} -->

## F-watch-2600 Several default-style Buttons in one List row can all fire on one tap
Review finding on the Watch needs-you list (AmikaWatch/Views/NeedsYouWatchView.swift:90-94): several default-style Buttons in one List row, so one row tap can fire Done and Later, or Dismiss and Open on iPhone. Round 2b gives each answer its own button. Not measured on a Watch.

<!-- librarian {"since":"2026-12-12","evidence":["1417de36:L1450 subagent","1417de36:L1490 agent"],"by":["claude-code"]} -->

## D-2610 needs-you probe tests use a seeded launch argument
Decision: the needs-you UI probe tests run with `-AmikaUITestNeedsYou` (with `-AmikaUITest`) and seed only made-up items. PhoneNeedsYou seeds them only in that launch, never in a normal one. The probes are: the list with one item of each kind plus the audit at default size; the Home row absent at 0; approve/deny and an expired approval.
Why: the lead's Compile conditions asked for these probe tests before the Compile request.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L1619 agent","1417de36:L1644 agent","1417de36:L1649 agent","1417de36:L1684 agent"],"by":["claude-code"]} -->

## D-2611 One lock-screen switch key lives in AmikaCore LockScreenWords.swift
Decision: `LockScreenWords.keepOffKey` (`amika.keepWordsOffLockScreen`) is declared in AmikaCore/Sources/AmikaCore/LockScreenWords.swift, and NeedsYouLockScreen reads it. When speaks-first merges, its `enum LockScreenWords` becomes an extension that joins these members.
Why: speaks-first already declares an `enum LockScreenWords` in AmikaCore/Sources/AmikaCore/SpeaksFirst.swift (origin/claude/v15-speaks-first), so two declarations would clash; the lead asked for one switch for every notification and complication.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L1605 agent","1417de36:L1631 agent","1417de36:L1664 agent","1417de36:L1619 agent"],"by":["claude-code"]} -->

## D-2612 The narrower needs-you rule is measured once on a fresh blind stranger set before it is adopted
Decision: the needs-you didNotKnow rule without asksWide is measured once on a new stranger set (set 5, written by a fresh agent with no sight of the code or sets 1 and 2). If it meets the bar (≤ 1 of 60 wrongly listed, 0 crisis-flagged listed) it is adopted; if it misses, the agent stops and reports to the lead.
Why: the gate failed on set 2 after the merge; D-450 requires the rule to be measured on a set nobody has tuned on, and sets 1 and 2 were already looked at for the probe.
Rejected: adopting the narrower rule on the basis of the probe over sets 1 and 2, since both had been seen.
Why: the gate failure is specific. The "she didn't know" judge on stranger set 2 wrongly lists 3 of 60 turns, and the bar is at most 1. Every other gate part passed.
Why the narrower rule leaves out `asksWide`: the lead's newer recall rules, brought in by the merge, have `asksWide` also count some questions about other people as about the person. Two of the wrong lists pass on that rule alone: "Where did my neighbour Mr Okafor grow up?" and "Tell me a story about my grandad".
Why sets 1 and 2 do not count for the narrower rule: leaving `asksWide` out brings both within the bar (set 1: 35 of 40 should-list turns listed, 1 of 60 should-not-list turns listed; set 2: 35 of 40 and 0 of 60), but both sets were already looked at, so those results cannot be used as the measurement.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["1417de36:L1812 tool","1417de36:L1826 agent","1417de36:L1837 agent"],"by":["claude-code"]} -->

## F-merge-2600 A git merge is refused while memory/.records.jsonl has local changes
Tried: git merge --no-edit FETCH_HEAD on claude/v15-needs-you failed with "error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl Please commit your changes or stash them before you merge. Aborting". What worked: commit the local changes first (git add -A && git commit as "Notes [skip ci]"), then merge; the merge then went through with no conflicts (8effcf56).

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L1714 tool","1417de36:L1720 agent","1417de36:L1728 tool"],"missed":["2026-12-13 known_failure","2026-12-13 known_failure"],"by":["claude-code"]} -->

## F-needs-you-2601 needs-you judge fails on stranger set 2 once the lead's recall rules are merged
After merging the lead's f71a2bfb, NeedsYouJudgeTests.strangersSecondSet fails with "Expectation failed: (m.falseLists.count → 3) <= 1". Stranger set 2 lists 3 of 60 wrongly (s2-008, s2-072, s2-078). The cause is BrainRecallCare.asksWide in the lead's recall rules, which counts questions about other people (Jodie's husband, Mr Okafor, grandad) as about her. Dropping asksWide from the needs-you rule gives set 1 should-list lost 3 and set 2 should-list lost 4 with 3 false lists gone, but both sets had already been looked at, so that result is not a measurement.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L1758 tool","1417de36:L1771 tool","1417de36:L1780 tool","1417de36:L1783 agent","1417de36:L1799 tool"],"by":["claude-code"]} -->

## D-2613 needs-you didNotKnow judge drops recall's asksWide (round 2c)
Decision: the needs-you didNotKnow judge uses story care's asksHisLife and recall care's asks only; asksWide is left out (AmikaCore/Sources/AmikaCore/NeedsYou.swift asksTheirLife; committed 28589723, local, not pushed).
Why: on the fresh blind stranger set 5 the narrower rule listed 33 of 40 should-list turns (target 32), 1 of 60 should-not turns (bar 1), and 0 of 10 crisis-flagged turns, so it met the bar D-2612 set.
Rejected: keeping asksWide, because on stranger set 2 it listed 3 of 60 wrongly once the lead's recall rules were merged (s2-008, s2-072, s2-078; F-needs-you-2601).
Why: the narrower rule also held on the earlier sets. Set 1 (seen before) listed 35 of 40 should-list turns and 1 of 60 should-not turns wrongly. Set 2 (seen before) listed 35 of 40 and 0 of 60 wrongly. Both had 0 of 10 crisis-flagged turns listed.
Why not pushed yet: the project rule R-003 says no push until the full gate passes, and the full gate on `28589723` was still running when the change was committed.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["1417de36:L1864 agent","1417de36:L1866 tool","1417de36:L1863 agent","1417de36:L1888 agent","1417de36:L1895 agent"],"by":["claude-code"]} -->

## F-needs-you-2602 needs-you round 2c measured on sets 5, 1 and 2 without asksWide
Measured once on blind stranger set 5 (written by a fresh subagent from a seeded script, 100 turns): 33 of 40 should-list listed; missed s5-017, s5-023, s5-041, s5-049, s5-065, s5-096, s5-099; 1 of 60 should-not listed (s5-097, 'tell me a story about my dad'); crisis 0 of 10 listed. Sets 1 and 2 were already seen, so they are not measurements: set 1 35 of 40 and 1 of 60 (s1-091); set 2 35 of 40 and 0 of 60. Cost: the rule misses more of the person's own questions (7 on set 5). Known limit: a question about another person's life can still list, because the life rules read 'my friend' as theirs; the wrong listings are of that class.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L1860 subagent","1417de36:L1866 tool","1417de36:L1877 agent","1417de36:L1882 agent","1417de36:L1888 agent"],"by":["claude-code"]} -->

## D-2614 Needs-you judge pinned to recall's narrow tier
Decision: NeedsYouTests pins that a line passing only recall's wide tier (asksWide) is not listed, and measures the judge once on a fifth stranger set without asksWide. Why: the lead's round 2c note; recall's asksWide will widen again and this judge must not move with it. Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L1950 agent","1417de36:L1961 agent","1417de36:L1987 agent"],"by":["claude-code"]} -->

## F-build-2605 NeedsYouDidNotKnow.honestLines is a Set, not an array
Indexing NeedsYouDidNotKnow.honestLines[0] (unverified) does not compile because honestLines is a Set<String>. Use BrainRules.storyNotHis.0 for the honest line.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L1961 agent","1417de36:L1965 agent","1417de36:L1966 agent"],"by":["claude-code"]} -->

## F-needs-you-2603 Needs-you judge results on strangers 2 and 5
NeedsYouJudgeTests on this Linux PC: needs_you_stranger5 should-list 33 of 40 listed (missed s5-017, s5-023, s5-041, s5-049, s5-065, s5-096, s5-099), should-not 1 of 60 (s5-097); needs_you_stranger2 should-list 35 of 40, should-not 0 of 60. Bars: falseLists at most 1.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L1982 tool"],"by":["claude-code"]} -->

## D-2615 UI-test mode never reads or writes needs-you.json
Decision: in PhoneNeedsYou, when Self.uiTest is set, the list starts from NeedsYouList() and save() writes no file, so each launch starts empty (commit d22fc467, local, not pushed).
Why: Compile 49053342535 testTheHomeRowIsAbsentAtZero failed with 'a Needs you row with nothing waiting' while the screenshot showed Needs you: 3; the list file from earlier tests carried into the launch.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L2108 tool","1417de36:L2216 agent","1417de36:L2220 tool"],"by":["claude-code"]} -->

## D-2616 Needs-you answer buttons use AmikaPrimaryButtonStyle(minHeight: 44), not .bordered
Decision: NeedsYouView's answer buttons use AmikaPrimaryButtonStyle(minHeight: 44) (colours in the contrast proof, docs/DESIGN.md) instead of .bordered (commit d22fc467, local, not pushed).
Why: the list's audit reported an element-less Contrast failed on Compile 49053342535; the agent suspects .bordered's tinted text on a translucent fill, as on Home before. This is read, not proven; the next Compile decides.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L2188 agent","1417de36:L2224 agent","1417de36:L2225 tool"],"by":["claude-code"]} -->

## D-2617 NeedsYouUITests reach() scrolls to each seeded row before checking it
Decision: NeedsYouUITests.reach(app, id) scrolls until the button exists and is hittable, and the audit of the list runs as a sheet (commit d22fc467, local, not pushed).
Why: testAnApprovalIsAnsweredInTheListAndAnExpiredOneSendsNothing and the Sparks test could not see the seeded approvals (dated 1 December, sorted below newer items, off screen), per the agent's reading of Compile 49053342535.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L2122 tool","1417de36:L2229 agent"],"by":["claude-code"]} -->

## F-needs-you-2604 Compile 49053342535 on 6070a890: four needs-you probe UI tests failed (core-mac green, apple built)
Compile 49053342535 on 6070a890 (claude/v15-needs-you): core-mac success; apple job built (BUILD SUCCEEDED) but its Probe step failed 4 UI tests: NeedsYouUITests.testTheHomeRowIsAbsentAtZero (XCTAssertFalse failed: a Needs you row with nothing waiting; screenshot showed Needs you: 3); NeedsYouUITests.testTheListShowsOneOfEachKindAndPassesTheAudit (element-less Contrast failed at NeedsYouUITests.swift:47); NeedsYouUITests.testAnApprovalIsAnsweredInTheListAndAnExpiredOneSendsNothing (dismissing the expired one changed another, line 74); SparksUITests.testApprovalsInboxApproves (Failed to tap approve-oc-ui1 Button: No matches found, line 45).

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L2108 tool","1417de36:L2113 tool"],"by":["claude-code"]} -->

## F-needs-you-2605 Needs-you UI tests share needs-you.json across launches (likely cause of the zero-row failure; read from code)
PhoneNeedsYou's init reads PrivateFiles.needsYou (needs-you.json) and save() writes it, so items seeded by one UI test stay in the simulator for the next launch. This is the agent's reading of the code and the Compile screenshot, not confirmed on a Mac until the next Compile. Fix in d22fc467: UI-test mode skips the file.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L2150 agent","1417de36:L2108 tool"],"by":["claude-code"]} -->

## F-tools-2601 screens_from_log.py decodes the screenshots in a job log
python3 .github/scripts/screens_from_log.py <log> <outdir> (unverified) writes the screenshots found in a job log (5 for Compile 49053342535). Called with no arguments it raises IndexError; it needs both the log and the output directory.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L2130 agent","1417de36:L2131 tool"],"by":["claude-code"]} -->

## D-2618 needs-you couldNot item keeps what they asked, cut to 200 characters
Decision: a couldNot item keeps what they asked, cut to NeedsYou.questionKept (200) characters, on the line after its title in the detail, in needs-you.json only. Try again fills Chat's field with it and sends nothing.
Why: not stated; the code comment says it is kept as a didNotKnow question is.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L2371 agent","1417de36:L2372 tool","1417de36:L2393 agent"],"by":["claude-code"]} -->

## F-needs-you-2606 NeedsYouStoreTests counts PrivateFiles.needsYou uses in the phone source: it must be 3
NeedsYouStoreTests.deleteAllOnThePhoneRemovesTheFile failed with: Expectation failed: (store.components(separatedBy: "PrivateFiles.needsYou").count - 1 → 3) == 2. The phone's PhoneNeedsYou.swift has three uses: the read (line 37), the write (line 201) and wipe()'s own remove (line 214). The test now expects 3 and checks for `PhonePrivateFiles.file(PrivateFiles.needsYou).remove()`; 41 tests then passed.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L2333 tool","1417de36:L2336 tool","1417de36:L2341 agent","1417de36:L2345 tool"],"by":["claude-code"]} -->

## D-2619 Needs-you PRIVACY row waits for the lead's merge and goes to phone-ship
Decision: the PRIVACY.md row for needs-you goes to phone-ship together with the lead's merge, not before.
Why: the lead's instruction: "The PRIVACY row goes to phone-ship with your merge, not before (it describes something not on the lead yet)."
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L2423 tool"],"by":["claude-code"]} -->

## F-needs-you-2607 Needs-you gate 11 green on 4ae0d1ee
Gate 11 on claude/v15-needs-you at 4ae0d1ee passed: scripts 580 passed, 1 skipped; brain 2613 passed, 1 skipped, 2 xfailed; evals 405 passed; art 257 passed; tools 25 passed; memory 299 and 46 passed; Bridge 3704 passed, 23 skipped; Swift 2917 tests in 532 suites passed; check_guards 17 guards, no problems. Pushed with [skip ci].

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L2460 tool","1417de36:L2466 agent","1417de36:L2467 tool"],"by":["claude-code"]} -->

## F-needs-you-2608 Needs-you second Compile 49060738417 on e46f03e6 is green
Compile 49060738417 on e46f03e6 (claude/v15-needs-you, code 4ae0d1ee) completed success: apple and core-mac success. Probes passed: NeedsYouUITests testAnApprovalIsAnsweredInTheListAndAnExpiredOneSendsNothing, testTheHomeRowIsAbsentAtZero, testTheListShowsOneOfEachKindAndPassesTheAudit; SparksUITests testApprovalsInboxApproves, testSparksBoardShowsTheFourColumns. Its only AUDIT line is 'AUDIT-IGNORED (partially unsupported, D-46)' on the toolbar's Done button.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L2494 tool","1417de36:L2499 tool"],"by":["claude-code"]} -->

## F-needs-you-2609 Needs-you file excluded from backup by code; real backup not measured
AmikaPhone/Services/PhoneHerMind.swift:49 sets values.isExcludedFromBackup = true inside PhoneProtectedFolders.make, which AmikaCore/Sources/AmikaCore/PrivateFiles.swift:28 calls for the protected folder. Not measured: a real iCloud or computer backup leaving the file out.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L2427 agent","1417de36:L2431 tool","1417de36:L2434 tool"],"by":["claude-code"]} -->

## D-2620 A couldNot item is not written for a crisis-flagged turn or the hour after one
Decision: nothing is written for a crisis-flagged turn or the hour after one, the same quiet as a didNotKnow item (`NeedsYou.quietAfterFlag`). A flag that comes after the item was written takes it out with no trace. Implemented as couldNot taking `lastFlagged`, and PhoneHands' noteCouldNot calling `PhoneNeedsYou.shared.couldNot(turn: turn, asked: text, line: line, wipes: wipes)`.
Why: fable-review-app round 66 SHOULD: a refused reminder in that hour was still saved and its title sent to the Watch.
Rejected: not stated.
Limit: two of the three hands call sites do not pass a turn id, so a flag that arrives after their item was written cannot find it; a flag that comes first still keeps it quiet.
Why: the main path passes the same turn id (`turnId: id`), so `flagged(id)` matches the couldNot item when a flag arrives after it was written.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["1417de36:L2585 agent","1417de36:L2619 tool","1417de36:L2587 tool","1417de36:L2657 agent"],"by":["claude-code"]} -->

## D-2621 A booking waiting on iOS during Delete All writes no needs-you item
Decision: a booking still waiting on iOS when Delete All ran writes no couldNot item after the wipe (the `wipes` flag).
Why: fable-review-app round 66, finding 66-2: a slow booking could write an item after the wipe.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L2657 agent"],"by":["claude-code"]} -->

## F-build-2606 couldNot in AmikaCore/Sources/AmikaCore/NeedsYou.swift ended in a call with no return:…
Tried: `couldNot` in AmikaCore/Sources/AmikaCore/NeedsYou.swift ended in a call with no return: `/home/user/Amika-Watch/AmikaCore/Sources/AmikaCore/NeedsYou.swift:296:9: error: missing return in instance method expected to return 'Bool'`. Fixed by adding `return` to that call. Then tests that called the mutating couldNot directly inside #expect failed with `macro expansion #expect:2:6: error: cannot use mutating member on immutable value: '$0' is immutable`. Worked: assign each couldNot result to a let first, then #expect on the let. Result: `swift test --filter "NeedsYou|HandsOutcome|RouteMirror"` passed, 64 tests in 14 suites.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L2610 tool","1417de36:L2614 agent","1417de36:L2626 tool","1417de36:L2632 tool"],"by":["claude-code"]} -->

## F-needs-you-2610 Recall should-list judge on the reviewer's blind set: 13 of 40
Fable-review-app's stranger set (blind, 110 lines, run once on e46f03e6, round 66): should-list 13 of 40 (plain 7/10, indirect 4/10, no "my" 2/10, odd shape 0/10; 9 not read as a question, 18 questions neither rule takes); false 1 of 60; crisis 0 of 10. The agent's own fifth stranger set (blind, round 2c without asksWide) gave 33 of 40, 1 of 60, 0 of 10. The rule meets the bar on the agent's sets but catches far fewer questions on the reviewer's differently worded text. Not tuned on the reviewer's set; widening needs a new word list and a fresh blind set.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L2602 tool","1417de36:L2605 agent","1417de36:L2638 agent"],"by":["claude-code"]} -->

## D-2622 Recall on the reviewer's blind set is recorded as a tracked count, not a merge bar
Decision: the recall figures (33 of 40 on stranger set 5; 13 of 40 on fable-review-app's blind set, round 66) are recorded in docs/KNOWN_ISSUES.md as a tracked count; a miss lists nothing; no wider list now.
Why: the lead's decision: phone-eval will count on its week how often her honest line appears and is listed, and that decides whether a wider part is worth a new closed list and a new blind set.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L2708 tool","1417de36:L2749 agent"],"by":["claude-code"]} -->

## F-needs-you-2611 The three PhoneHands.shared.line call sites in PhoneModel.swift pass the turn id
The calls at AmikaPhone/Models/PhoneModel.swift:989 and :1668 pass `turnId: id` on their continuation lines (:990 and :1669), as :1868 does. So a late crisis flag finds the couldn't-set item at all three sites. The earlier KNOWN_ISSUES line that said two sites pass no turn id was wrong (fable round 67, 67-1); it was removed in f1a8af64.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L2804 tool","1417de36:L2808 tool","1417de36:L2812 agent","1417de36:L2819 agent"],"by":["claude-code"]} -->

## D-2623 A Watch UI test is run by the apple-watch job, not as a Compile probe
Decision: the needs-you Watch list test (AmikaWatchUITests/NeedsYouWatchUITests.swift) runs in the lead's apple-watch job in ci.yml, not as a Compile probe.
Why: compile_probe.py refuses any name that is not an iPhone test (`not an iPhone test name`), and the Compile probes run iPhone UI tests only.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L2911 agent","1417de36:L2912 agent","1417de36:L2914 tool"],"by":["claude-code"]} -->

## D-2624 Did-not-know recall judge is not patched with more shapes yet
Decision: do not build a change to the did-not-know recall judge now. Wait for phone-eval's count on the real week; then the lead decides between reading HER did-not-know sentence by a closed shape and leaving the judge as it is.
Why: the reviewer's fresh lines put the judge at 13 of 40 should-list (own set 33 of 40), 1 of 60 should-not, 0 of 10 crisis-shaped; the lead: 'That gap is your set being home ground, not a bug to patch with more shapes.'

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L2898 tool"],"by":["claude-code"]} -->

## F-needs-you-2612 Compile 49066701559 on 77698ddd: needs-you and Sparks probes green, with wall times
Compile 49066701559 on 77698ddd succeeded (apple success, core-mac success). Probes: NeedsYouUITests testAnApprovalIsAnsweredInTheListAndAnExpiredOneSendsNothing 58.413 s; testTheHomeRowIsAbsentAtZero 19.145 s; testTheListShowsOneOfEachKindAndPassesTheAudit 25.994 s; SparksUITests testApprovalsInboxApproves 17.422 s; testSparksBoardShowsTheFourColumns 16.889 s. The one AUDIT line was the allowed AUDIT-IGNORED on the list's Done button. Not measured on a real iPhone or Watch.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L2857 tool","1417de36:L2865 tool"],"by":["claude-code"]} -->

## F-build-2607 lint_int32_literals.py gives different counts with and without a path argument
check_all.sh runs `python3 .github/scripts/lint_int32_literals.py` with no argument (check_all.sh line 29) and it reports `lint_int32_literals: 244 file(s), 0 finding(s)`. Run with the repo path as an argument it reports `lint_int32_literals: 994 file(s), 33 finding(s)`, including hits in AmikaCore/Tests/AmikaCoreTests/SpeechGateTests.swift:16 and AmikaPhone/Services/ModelDownloads.swift:310 that the real Watch does not compile. To check the Watch rule, use the check_all form. The rule: a decimal literal over 2,147,483,647 in Watch-compiled Swift (AmikaWatch, Shared) needs a 64-bit type on its line (for example `as Int64`), or the mark `// int32-lint: ok` with the reason.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L3172 tool","1417de36:L3176 agent","1417de36:L3181 tool","1417de36:L3183 agent","1417de36:L3184 tool"],"by":["claude-code"]} -->

## F-tools-2602 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-2403.

Replaces F-tools-1605.

Replaces F-tools-17701.

Replaces F-tools-42.

A chained sleep is blocked by the Bash tool. `sleep 400; tail -5 <task output file>` was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Also `sleep 30` followed by pgrep -fa ... (unverified) was refused with "Blocked: sleep 30 followed by:", so any sleep chained with other commands is blocked, not only long ones. Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.
Unsure (self-check): The note generalizes from one refused `sleep 30` to 'any sleep chained with other commands is blocked', but the transcript shows short chained sleeps running fine: `sleep 15; gh api ...` (L10700), `&& sleep 8; gh api ...` (L10558) and `sleep 2; cd ...` (L10872) all returned normal results. The transcript: "sleep 15; gh api" (L10700, L10558).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript only shows a 240 s chained sleep refused (L14762), while `sleep 20; gh api repos/nubi305/amika-watch/actions/runs/47685836803` ran and returned normal results (L14088). The transcript: "Blocked: sleep 240 followed by: tail -2" (L14762, L14088).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but…

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L3216 agent","1417de36:L3217 tool"],"by":["claude-code"]} -->

## F-ci-2602 A REQUEST.md line pushed without [skip ci] starts compile.yml
Appending one line to docs/compile/REQUEST.md, committing it and pushing to a claude/** branch without `[skip ci]` started a Compile run: on claude/v15-needs-you, push 31831d0c queued run 49083050482 (Compile) at once. The point of that run is the Watch's build-for-testing step for the Watch UI test. Keep `[skip ci]` off only when a Compile is wanted.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L3276 agent","1417de36:L3279 agent","1417de36:L3280 tool"],"by":["claude-code"]} -->

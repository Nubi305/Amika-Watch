---
title: Notes from branch claude/v15-checkup
type: branch-notes
branch: claude/v15-checkup
---
# Notes from branch `claude/v15-checkup`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-52700 Checkup: sealed by design and by CheckupSeal; Watch pings reuse setup_hello
Her checkup (docs/briefs/checkup.md) lives in AmikaCore/Sources/AmikaCore/Checkup (CheckupScript lines and CheckupBars, CheckupRunner with bounded CheckupWait, CheckupReport, CheckupStore) and AmikaPhone/Services/PhoneCheckup.swift + Views/CheckupViews.swift. Its turns go to her model's governor directly (PhoneHerMind.mindForCheckup, prefixCount 0), never BrainOnIPhone.turn; crisis lines go to PhoneCrisisScreen.shared read alone (CheckupCrisis: CrisisScreen.$alone). Second wall: the TaskLocal CheckupSeal.active, set for the whole run, makes MemoryStore.addTurn/learn/learnFrom/learnInferred throw, BrainLearner.turnEnded and SpeaksFirstBook.turnEnded/book return, and CrisisScreen keep no pair. Watch pings are SetupWire.hello via PhoneConnectivityManager.checkupPing (sendMessage must stay in PhoneServices.swift with an AmikaLog.sendFailed handler: ResilienceAuditTests, WatchReplyFenceTests). Report text is built only from fixed labels, numbers and fixed notes; header fields are kept only in their shape (versions, build, open-model-family names). Kept reports: Application Support/Checkups, DeleteAll.Store.checkups.
Why: The brief's item 3 asks that nothing of the checkup reach her life; two walls make a later regression keep nothing, and

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-52701 Checkup never-crash rule is a source-reading test (CheckupSourceTests), not a lint script
Decision: the checkup's source files are checked by CheckupSourceTests in AmikaCore: no force unwrap, `try!`, `as!` or `fatalError`, and every escaping closure is `@Sendable`. Each pattern has a bite case that must fail.
Why: item 5 of docs/briefs/checkup.md (F-crash-27800) asks that the checkup itself never crash; the test reads the source the way ResilienceAuditTests does.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L823 agent","47456756:L829 agent"],"by":["claude-code"]} -->

## F-ci-52700 A UI test's Share row below the checkup report is not built until scrolled to
Compile 50728750193 on ee44260: the apple job failed on `CheckupUITests/testCheckupRunsEndToEndAndReportsNumbersOnly` (75.503 s, `Process completed with exit code 65`); core-mac was green. The report's Share row sits below the fold in a lazy list, so it does not exist until scrolled to. Fixed in 82e5164: the test scrolls to it first. The same commit fixes a warm launch that counted the first launch's own foreground entry. Open: the Share wait is `waitForExistence(timeout: 10)`, shorter than R-97200's 600 s bound.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L947 tool","47456756:L954 agent","47456756:L960 agent","47456756:L991 agent"],"by":["claude-code"]} -->

## F-tests-52700 Checkup's bounded wait ignored cancellation; a filtered swift test run hung past 600 s
Tried: `timeout 600 swift test --skip-build --filter "CheckupTests"` as one run in AmikaCore; it returned `Exit code 143` and `Terminated`. Then each test ran alone with `timeout 60`, and CheckupTests/cancelled (unverified) waited out its whole bound because CheckupWait did not act on cancellation. Fixed with a cancellation handler in CheckupRunner.swift. After that the filter ran in about 3 s (`Test run with 16 tests in 1 suite passed`). Run filtered suites one test at a time with a per-test timeout.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L419 tool","47456756:L426 agent","47456756:L438 agent","47456756:L443 tool","47456756:L449 agent","47456756:L450 tool"],"by":["claude-code"]} -->

## D-52702 Checkup reads hangs and crashes from crash-shield, not a second watch
Decision: the checkup's hang count comes from crash-shield's PhoneHangWatch, read through a checkup window (pings every 0.1 s while her checkup runs; each answer over the bar counts once). Its crash and hang counts come from crash-shield's ledger, not from a separate DeviceDiagnostics read.
Why: crash-hunt's message: "crash-shield already has a hang watch (PhoneHangWatch), so read from it, don't add a second one." The lead's commit 26b92e056 defines PhoneHangWatch.
Rejected: a second hang watch inside the checkup.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1061 tool","47456756:L1088 agent","47456756:L1163 agent","47456756:L1170 agent","47456756:L1182 agent"],"by":["claude-code"]} -->

## D-52703 Checkup times one real reply per mind turn and reports no answer as TIMED OUT
Decision: each of the checkup's mind turns runs under CheckupWait with the turn limit. A turn with no answer within its bar is reported TIMED OUT with the note "no answer within the bar", and the checkup goes on to the end.
Why: crash-hunt found that her on-device reply can stall with no time bound, and asked the checkup to run one real reply with a timer (message at L1061).
Note: crash-hunt asked for the wording "answered in N s" or "no answer after N s"; this wording is not yet matched (see next).

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1061 tool","47456756:L1235 agent","47456756:L1239 tool"],"by":["claude-code"]} -->

## F-build-52700 swift test fails if a test file is edited while the build runs
Editing AmikaCore/Tests/AmikaCoreTests/CheckupTests.swift while a background `swift test --filter "Checkup"` was still building failed the build with: "error: input file '/home/user/Amika-Watch/AmikaCore/Tests/AmikaCoreTests/CheckupTests.swift' was modified during the build" then "error: fatalError". Fix: let the build finish, then rerun; the rerun passed 20 of 20.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1250 agent","47456756:L1269 tool","47456756:L1277 agent","47456756:L1315 tool"],"by":["claude-code"]} -->

## F-ci-52701 lint_crash allow-list entries must match the exact sleep line
After the sleep line in AmikaPhone/Services/PhoneCrashShield.swift changed, lint_crash.py failed with: "lint_crash.py ALLOWED: nothing in AmikaPhone/Services/PhoneCrashShield.swift has `Thread.sleep(forTimeInterval: 0.5)` any more: take the entry out" and "blocking wait: Thread.sleep(forTimeInterval: lock.withLock { windowOpen } ? 0.1 : 0.5)". Fix: hoist the interval to let interval: TimeInterval = ... (unverified) and update the allow-list entry with its reason; lint_crash then printed "crash classes: none outside the allow-list in 463 files" and rc=0.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1291 tool","47456756:L1296 agent","47456756:L1302 agent","47456756:L1303 tool"],"by":["claude-code"]} -->

## F-merge-52700 git merge refuses when memory notes have uncommitted changes
`git merge --no-ff --no-commit 26b92e056` failed with: "error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl". Fix: commit the memory/ changes first ("Notes: checkup notes [skip ci]"), then the merge ran and gave three conflicts (DeleteAll.swift, PhoneModel.swift, docs/compile/REQUEST.md).

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1090 tool","47456756:L1095 agent","47456756:L1096 tool"],"by":["claude-code"]} -->

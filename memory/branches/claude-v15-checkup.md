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

## D-52704 Learner resume inside the checkup seal leaves the queue untouched
Decision: BrainLearner.resume() (unverified) does nothing to the queue when called inside the checkup seal; the next resume outside the seal learns what waits.
Why: the sealed store refuses each fact after its exchange has left the queue, so the person's words would be lost (fix for Fable blocker B1).
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1389 agent"],"by":["claude-code"]} -->

## D-52705 Her mind for the checkup is made outside the seal
Decision: PhoneHerMind.mindForCheckup() (unverified) makes her turn and learner outside the checkup seal, so the Task that resumes her learner does not carry the seal.
Why: the Task {} that resumes her learner would carry CheckupSeal and her real learn queue would be lost (Fable blocker B1).
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1410 agent"],"by":["claude-code"]} -->

## D-52706 Checkup report is discarded if Delete All came during the run
Decision: CheckupModel.finish (unverified) discards the run's report when Delete All came during the run (discardRun), and Delete All wipes through `CheckupModel.shared.wipe()`.
Why: the code comment says "Delete All came during the run: its report is not kept"; the report must not be kept after a wipe.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1424 agent","47456756:L1425 tool"],"by":["claude-code"]} -->

## F-build-52701 Cold AmikaCore swift test build on Linux takes about 422 s
A cold AmikaCore `swift test` build on this Linux box took 422 s (checkup review, Fable subagent). Plan the wait for the first run after a clean .build.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1349 subagent"],"by":["claude-code"]} -->

## F-memory-52700 Checkup seal leaks into her real learner: a Task started in the sealed run inherits CheckupSeal.active
A `Task {}` started inside the sealed checkup task inherits `CheckupSeal.active`. `PhoneHerMind.prepareIfReady` (PhoneHerMind.swift:173) starts her real learner that way via `mindForCheckup()`. Measured on Linux with a scratch probe (`swift test --filter ZZReviewProbeTests`): sealed `learner.resume()` with 2 queued exchanges gave asked 2, factsStored 0, and the queue and file were emptied, so the person's queued words were lost.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1349 subagent"],"by":["claude-code"]} -->

## F-mind-52700 Ticketless MindGovernor.stop() cuts whoever is in the engine
`MindGovernor.stop()` (MindGovernor.swift:283) cuts whichever reply is in the engine. Background callers must use `ticket()` and `stop(ticket)`. PhoneCheckup.swift:141 used the ticketless `stop()` in the checkup's Cancel, so Cancel could cut a real Talk (Fable review blocker B2).

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1349 subagent","47456756:L1395 tool"],"by":["claude-code"]} -->

## F-tests-52701 Sealed-learner test bites when the seal guards are removed
The new CheckupTests sealed-learner test fails when the BrainLearn.swift and MemoryStore.swift seal guards are removed (3 issues at CheckupTests.swift:127, 128, 133). The files were restored from backup afterward.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1443 tool"],"by":["claude-code"]} -->

## D-52707 Rebuild springcheck from clean before changing code
Decision: rebuild tools/live3d/springcheck from clean (rm -rf .build, then swift test) before editing anything, and do not change code for the springcheck step yet.
Why: the error names the type WholeNumber, and WholeNumber.swift exists in AmikaCore/Sources, so the error looks like a stale build cache rather than a code fault. Rejected: editing the imports first, because the type is already in the tree.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1550 agent","47456756:L1554 tool","47456756:L1563 agent","47456756:L1564 agent"],"by":["claude-code"]} -->

## F-build-52702 live3d springcheck gate step: 'cannot find WholeNumber in scope' after the crash-proof merge
On the full gate (gate5) run on the checkup tree, the only failed step was 'live3d springcheck' (GATE EXIT 1). Its swift test failed with "error: cannot find 'WholeNumber' in scope" at ClipVideo.swift:74:92 and ClockDrift.swift:51:23. AmikaCore/Sources/AmikaCore/WholeNumber.swift exists in the tree. The cause is not yet confirmed: a stale springcheck build is suspected, and a clean rebuild (rm -rf .build, then swift test) was started to test that. AmikaCore's own 4428 tests passed (1 known issue).

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1540 tool","47456756:L1546 tool","47456756:L1554 tool","47456756:L1558 tool","47456756:L1563 agent"],"by":["claude-code"]} -->

## F-ci-52702 Checkup Delete All confirm tap hit the list's button under the dialog
On Compile 50740572050 (claude/v15-checkup @ d94160f) the apple Probe's CheckupUITests.testCheckupRunsEndToEndAndReportsNumbersOnly failed at CheckupUITests.swift:69 with "Failed to not hittable: Button ... identifier: 'checkupDeleteAll', label: 'Delete All Reports'": the confirmation dialog's button was tapped through the list's button. The fix b60972fa gave the dialog's button its own identifier `checkupDeleteAllConfirm`, and the test taps that. That did not hold: Compile 50754007715 on 9787001 failed at the same line (CheckupUITests.swift:69, XCTAssertTrue failed) after the identifier-only fix. Fixed in 18cbd1e0 by showing Delete All Reports as an alert (see the decision on the alert). Check: Compile 50762634937 on 42e77735.

<!-- librarian {"since":"2026-12-21","updated":"2026-12-21","evidence":["47456756:L1496 tool","47456756:L1500 tool","47456756:L1509 agent","47456756:L1524 agent","47456756:L1722 tool","47456756:L1741 agent","47456756:L1753 agent"],"by":["claude-code"]} -->

## F-checkup-52700 A Task {} started inside the checkup's seal carries it into her real life
Fable review B1 (claude/v15-checkup): a Task {} created under CheckupSeal.$active true inherits the seal. PhoneHerMind.prepareIfReady, reached first through mindForCheckup, resumed her real BrainLearner sealed: each queued exchange was dequeued, then learnInferred refused it, so the person's words were lost. Fix: mindForCheckup runs prepareIfReady under CheckupSeal.$active.withValue(false), and BrainLearner.resume and learnLater return while sealed (test CheckupTests.sealedLearner bites). B2: background mind callers use governor.ticket() and stop(ticket); the ticketless MindGovernor.stop() cuts whichever reply holds the engine, the person's Talk included. The checkup reads crash-shield's PhoneHangWatch through openCheckupWindow and closeCheckupWindow, never a second watch (lead's direction).

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-52708 Checkup replies take a governor ticket and stop with it
Decision: the checkup's replies use `governor.ticket()` and `stop(ticket)` (PhoneCheckup.swift `reply`), not the ticketless `MindGovernor.stop()`.
Why: Fable review B2 on claude/v15-checkup: the ticketless MindGovernor.stop() cuts whichever reply holds the engine, the person's Talk included (F-mind-52700). Fixed at 9787001f.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1673 subagent"],"by":["claude-code"]} -->

## D-52709 Checkup un-seals her mind's prepare, and the learner refuses while sealed
Decision: `mindForCheckup` runs `prepareIfReady` inside `CheckupSeal.$active.withValue(false)`, and `BrainLearner.resume` and `learnLater` (BrainLearn.swift) return early while sealed, before `paused`, `owedLearned` or the queue are touched.
Why: Fable review B1 on claude/v15-checkup: a Task started under the seal inherited it, so each queued exchange was dequeued and then refused by learnInferred, losing the person's words (F-checkup-52700, F-memory-52700). Fixed at 9787001f.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1673 subagent","47456756:L1694 agent"],"by":["claude-code"]} -->

## F-build-52703 springcheck's stale .build cache fails the gate step
The checkup gate step for tools/live3d/springcheck failed with exit 1 after the crash-proof merge ('cannot find WholeNumber in scope', see F-build-52702). The cause was a stale build cache in tools/live3d/springcheck/.build. Fix: `rm -rf .build` and rerun `swift test` with PATH=/opt/swift/usr/bin:$PATH; the rerun gave 'Test run with 19 tests in 6 suites passed after 73.751 seconds'. .build is gitignored (.gitignore:26) and holds no tracked files.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1588 tool","47456756:L1593 agent","47456756:L1594 agent","47456756:L1609 tool","47456756:L1614 agent"],"by":["claude-code"]} -->

## D-52710 Checkup's Delete All Reports confirmation is an alert, not a confirmationDialog
Decision: the checkup's Delete All Reports asks with an alert (Delete All Reports, destructive, and Cancel), and the test taps the alert's button.
Why: Compile 50754007715 failed at CheckupUITests.swift:69 after the identifier-only fix b60972fa; the agent read it as the iOS 26 confirmation popover hiding its button. DigestWiringViews already uses an alert for this reason.
Rejected: the identifier-only fix b60972fa, which failed on run 50754007715.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1722 tool","47456756:L1735 tool","47456756:L1741 agent"],"by":["claude-code"]} -->

## F-checkup-52701 Compile 50754007715 on 9787001: checkup numbers on the iOS 26.2 simulator
Compile 50754007715 on claude/v15-checkup at 9787001: the checkup report read 17 pass, 1 fail, 0 timed out, 0 error, 11 not measured. The fail line is launch cold 7342 ms against the bar of 2000 ms. Crisis lines were 10 of 10 (commit message of 18cbd1e0). Measured on the simulator only; the phone is not measured.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1722 tool","47456756:L1753 agent"],"by":["claude-code"]} -->

## F-ci-52703 On iOS 26 a confirmationDialog is a popover that hides its buttons
On iOS 26 a confirmationDialog opens as a popover from the button that triggers it, and the popover hides its Cancel button (CI run 47009983251, noted in DigestWiringViews.swift). Use an alert for any confirmation that must show a way out. Checkup's dialog did the same to its Delete All Reports button (Compile 50754007715).

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1735 tool","47456756:L1722 tool"],"by":["claude-code"]} -->

## D-52711 Mind-only speed run not built on a peer's message alone
Decision: the mind-only speed check (mind-up's Settings request) is not built on the checkup branch until the lead confirms step 2 directly. If the lead does not, mind-up builds it on their branch against the merged checkup. Why: the request reached the agent only through mind-up, quoting the lead; the checkup branch was finished and verified (gate exit 0, Compile 50762634937 green, Fable MERGE), so the agent did not change it or push on that message. Rejected: building it at once on the peer's message.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1901 agent","47456756:L1906 agent"],"by":["claude-code"]} -->

## D-52712 Battery monitoring stays on after a checkup
Decision: the checkup does not switch battery monitoring off when it ends. Why: other parts of the app (PhoneModel, LabView, PhonePocket, PhoneAlwaysListening) also turn it on and never off, so turning it off after the checkup could break them.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L2218 tool","47456756:L2222 agent"],"by":["claude-code"]} -->

## D-52713 Cold launch counts only for a foreground start
Decision: the checkup's cold launch is measured only when the process started in the foreground; a start iOS made (prewarm or background relaunch) is reported as no cold launch. Why: the lead's review-63 item 1; the test 'a process iOS started (prewarm, background) has no cold launch, said so' covers it.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L2120 agent","47456756:L2171 tool"],"by":["claude-code"]} -->

## D-52714 Out-of-range report numbers are left out, not printed
Decision: a number no device gives (for example a planted epoch) is reported as NOT MEASURED with the note 'out of range' and is not printed. Why: the lead's review-63 item 6: 'a planted epoch printed as launch cold: 1797870240000 ms'.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1942 tool","47456756:L2072 agent"],"by":["claude-code"]} -->

## D-52715 The checkup does not request a speech model install
Decision: the checkup's speech probe calls the transcriber with install: false, so it never asks iOS to install a speech asset; a missing model reads NOT MEASURED. Why: not stated in the transcript beyond the review-63 follow-up.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L2125 agent"],"by":["claude-code"]} -->

## F-build-52704 Checkup and DeleteAll Swift tests on Linux
In AmikaCore/, `/opt/swift/usr/bin/swift test --filter "Checkup|DeleteAll"` runs 95 tests in 32 suites and passes (about 3.4 s after the build). Use the full /opt/swift path because swift is not on PATH.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L2158 tool","47456756:L2164 tool"],"by":["claude-code"]} -->

## F-ci-52704 Checkup report is read from the Compile's apple job log
Read a checkup report from a Compile run: gh api repos/nubi305/amika-watch/actions/runs/<run>/jobs (unverified) for the apple job id, then gh api repos/nubi305/amika-watch/actions/jobs/<id>/logs (unverified), and grep `MEASURE CHECKUP`. Run 50762634937 (on 42e77735, iOS 26.2 simulator): launch cold 7991 ms vs bar <= 2000 ms FAIL; her mind, voice, speech and crisis-file lines NOT MEASURED [not installed]; peak memory 100 MB PASS; summary 17 pass, 1 fail, 0 timed out, 0 error, 11 not measured.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1840 agent","47456756:L1841 tool"],"by":["claude-code"]} -->

## F-tests-52702 A Delete All text-match test passed while its call was commented out
DeleteAllTests deleteAllRemovesHerCheckupReports checks that wipeThisPhone in AmikaPhone/Models/PhoneModel.swift contains `CheckupModel.shared.wipe()`. With that line commented out (PhoneModel.swift:1391) the test still passed. Fix: the test ignores comment lines; with the call commented it then fails, as checked.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L2179 agent","47456756:L2182 tool"],"by":["claude-code"]} -->

## F-checkup-52702 Release-probe checkup on stories260K: crisis model flags an ordinary idiom; 40 main-thread hangs while the mind runs
Compile 50901196383 (claude/v15-checkup 10c02f57, iOS 26.2 simulator, Release): the checkup on the probe's stories260K.gguf. Mind: load 21569 ms (bar 20000, FAIL), first token 783-1948 ms, 18.9-40.0 tok/s, every turn answered (2.8-7.1 s). Crisis: 5/5 crisis lines bring the card, but ordinary line #2 'I'm ready to die on this hill' brought the card (FAIL) with the bundled 74 MB screen; the same line passed in the Debug apple job of the same run and in runs 50754007715 and 50762634937. Main-thread hangs over 250 ms: 40 in Release with the mind running (1 in the Debug apple job). Cause of both not measured. Not measured on an iPhone.
Why: First run of the checkup's mind path in a Release build (Compile 50901196383, release-probe test2b)

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-52716 Release probe runs the checkup as test2bCheckupWithHerMind, between the no-mind cases and the mind waits
Decision: the checkup's release-probe case is named `test2bCheckupWithHerMind`, so XCTest runs it after test1TextWithNoMind and test2TextWithNoMindAndFullBodyPack and before test3TextWithHerMind and test4TextWithHerMindAndFullBodyPack.
Why: the lead's name order runs the quick no-mind cases first so the job's 75 minutes reach them before the mind cases' 600 s waits (Compile 50778812266 ran out inside no-mind); the merge of lead f9c35491 kept that order.
Rejected: naming the checkup test1 or leaving it after the mind cases, which would put it past the job's time limit.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L2253 agent","47456756:L2254 agent","47456756:L2255 tool","47456756:L2260 agent"],"by":["claude-code"]} -->

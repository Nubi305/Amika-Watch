---
title: Notes from branch claude/v15-ci-green
type: branch-notes
branch: claude/v15-ci-green
---
# Notes from branch `claude/v15-ci-green`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-ci-3500 Lead's Watch step timeout since 2026-12-16 is NeedsYouWatchUITests (about 45 min alone)
The apple-watch step 'watchOS build + UI tests' ran 20-25 min through run 49441321361 (90dcb22e2) and hit its 55-min limit on every full run from 49700715826 (9eceb267c, which merged needs-you's NeedsYouWatchUITests). Its grep and awk did not flush, so those logs showed no test; the exported attachments and the screenshots' clocks show the tests up to MomentsUITests done by about 11 min in, then about 30 min to NeedsYou's list screenshot, about 6 more to its card, and the step killed 9-12 min later. The test looked for each item's row by identifier and turned the Crown 60 times for each search that failed. Home and the pushed list each carry an ApprovalOverlay, so a reopened card's approvalDeny is in the tree twice. ci-green rewrote the test (answer buttons only, the hittable deny, NEEDS-YOU timing lines) and made the Watch steps' log filters flush every line. Not yet confirmed by a run.
Why: Screenshot clocks in the lead's runs 50223094197 and 50387419750

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-ci-3501 apple (rest) never finished on the lead since 2026-12-05; split into rest (A-L) and late (M-Z)
Every full run on the lead from 2026-12-05 to 50387419750 ran apple (rest)'s iOS UI-test step into its 115-min limit; it reached only classes A-E, and 24 classes have no result in the last three runs. Three tests fail every time: AliveBodyUITests.testAccessibilityAuditWithHerFullBody (-902 Invalid target app), EasySetupUITests.testNewScreensPassTheAuditDark (no Settings tab after the home-setup placement; passed 2026-12-09/10), EasySetupUITests.testNewScreensPassTheAuditLargestLightNotice (600 s budget). ci-green added a third shard (late, M-Z) via .github/scripts/phone_shards.py; the three failures are not fixed (KNOWN_ISSUES Not measured).
Why: Jobs 145728385830 through 155456366974

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-ci-3502 phone-memory speed passes drifted upward within one job; passes now start from one copied store
The release speed test ran its three passes in one store that kept learning from the same eight sentences, so recall CPU p95 rose pass by pass (10.63, 16.11, 23.89 in 50298480551; 10.87, 17.73, 22.82 in 49700715826) and best of 3 was in effect the first pass; 50387419750 failed on a slow first pass (28.43, 23.49, 24.23), and its re-run passed (17.19, 23.66, 20.56). ci-green: each pass starts from a copy of the filled store at the same hour, best of 5; the 20 ms bar is unchanged and is the lead's to rule on.
Why: MEMORY-SPEED lines of the lead's runs 49700715826 through 50387419750 and re-run job 155547996831

**Superseded 2026-12-19:** A local A/B (Linux, release) read flat passes with the old test: 10.35, 10.25, 10.28 and 10.05, 10.10, 8.85, so the stor; replaced by F-ci-3503

<!-- librarian {"since":"2026-12-19","updated":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-ci-3503 phone-memory speed: CI passes vary 2-3x within one job; the test's own passes are equal work
On the lead's runs, release recall CPU p95 per pass read 10.21 to 37.26 ms, often rising within one job (10.63, 16.11, 23.89 in 50298480551); 50387419750 failed (28.43, 23.49, 24.23) and its re-run job 155547996831 passed (17.19, 23.66, 20.56). The same test on a quiet Linux box reads flat passes (10.35, 10.25, 10.28), so the variation is the hosted runner, not the test. ci-green keeps the gate as it was (best of the first 3, 20 ms) and adds 2 more passes plus a fixed memory-walk reference timed after each pass, printed as MEMORY-SPREAD (recall p95 over reference), for the lead to rule on the bar.

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-ci-3504 phone-memory: recall's CPU p95 is bimodal on CI (about 7-9 or about 18 ms a pass) while a fixed reference holds
With ci-green's MEMORY-SPREAD, one CI job read recall CPU p95 per pass 18.03, 18.06, 8.62, 6.88, 18.51 ms while a fixed 16 MB memory-walk reference read 0.29-0.30 ms in every pass. So the runner did not slow down: some passes' recall did more CPU work in its tail. A ratio to a baseline does not steady the bar. A quiet Linux box reads about 10 ms flat. The cause of the 18 ms mode is not found (not measured: which recall calls make the tail, whether SQLite checkpoints or FTS merges coincide with it).
Why: Run 50428334251, job 155595457260, MEMORY-SPREAD line

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-3500 NeedsYouWatchUITests taps answers in list order, without Crown scrolling for answers further down
Decision: NeedsYouWatchUITests taps each answer in list order on the hittable approvalDeny button, and does not Crown-scroll for answers further down.
Why: CrownScroll turned the Crown its full 60 steps (about 345 s) for each answer further down, and the Watch step hit its 55-minute limit (runs 50223094197, 50387419750).

**Superseded 2026-12-19:** Answers below the screen are not in the tree until scrolled (run 50445764852: 600 s each without scrolling found none).

<!-- librarian {"since":"2026-12-19","updated":"2026-12-19","evidence":["ffbb743a:L974 tool","ffbb743a:L942 agent"],"by":["claude-code"]} -->

## D-3501 Watch stream fixture: parts long enough to need more lines than Talk shows
Decision: the Watch stream fixture's parts are long enough to need 8 or more lines on the 40 mm Watch, so the scroll test can see her newest words kept in sight.
Why: StreamingUITests.swift:57 failed on Ultra with "100.5 is not greater than 115.25" (WATCH-STREAM [end] text=(10.0, 10.75, 188.5, 100.5) in run 50387419750).

<!-- librarian {"since":"2026-12-19","evidence":["ffbb743a:L371 tool","ffbb743a:L424 agent"],"by":["claude-code"]} -->

## D-3502 Watch step log filter is line-buffered, and a failed Watch test runs once more
Decision: the Watch step's log filter uses `grep --line-buffered`, and a failed Watch test runs once more, as the iPhone step does (D-170).
Why: the killed Watch steps (runs 50223094197, 50387419750) showed no test lines, because the grep was not line-buffered; the log of run 50428334251 did show them.

<!-- librarian {"since":"2026-12-19","evidence":["ffbb743a:L111 agent","ffbb743a:L424 agent","ffbb743a:L956 tool"],"by":["claude-code"]} -->

## F-build-3500 Editing a test file while swift test -c release builds fails the build
Tried: editing AmikaCore/Tests/AmikaCoreTests/MemoryStoreTests.swift while `swift test -c release --filter "MemoryStoreTests/speed"` was compiling. Error: `error: input file '/home/user/Amika-Watch/AmikaCore/Tests/AmikaCoreTests/MemoryStoreTests.swift' was modified during the build`, and the run measured nothing. Worked instead: copy the file aside and run the A/B from the copy, with no edits to the tree during the build.

<!-- librarian {"since":"2026-12-19","evidence":["ffbb743a:L709 tool","ffbb743a:L715 agent"],"by":["claude-code"]} -->

## F-ci-3505 Three iPhone UI tests fail on every apple (rest) run on the lead
On the lead's apple (rest) runs (148663290309, 146915728802, 145728385830, 154895185092, 155146424209) the same three tests fail each time: AliveBodyUITests testAccessibilityAuditWithHerFullBody (failed after 46.158 s) and EasySetupUITests testNewScreensPassTheAuditDark (failed after 293.742 s), plus a third listed in docs/KNOWN_ISSUES.md 'Not measured'.

<!-- librarian {"since":"2026-12-19","evidence":["ffbb743a:L456 tool","ffbb743a:L527 tool","ffbb743a:L535 tool"],"by":["claude-code"]} -->

## F-ci-3506 iPhone UI tests by name in two shards do not fit; packed by minutes into four
Run 50428334251: rest (A-L) hit the 115-min step again in EasySetupUITests (47.4 min for 7 of 13 tests, plus AuditEvidence 18.8); late (M-Z) took 97 min of tests and 110 of its 115-min step. Class minutes range 0.1 to ~70, so a split by name cannot be even. phone_shards.py now packs classes largest-first into dynamic/rest/late/more by measured minutes (65-70 each, unmeasured classes count 5). Six late tests fail both tries in their first run (see docs/KNOWN_ISSUES.md Not measured); ArtProof, PhoneWatchReply, ReduceMotion skip every test.
Why: Run 50428334251 measured each class

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-ci-3507 Watch Needs-you list answers below the screen are not in the tree until scrolled; Ultra step needs 25 min; EasySetup pac
Run 50445764852: waiting 600 s each for the Needs-you list's lower answers (done-reminder, later-reminder, reopen-approval) without scrolling found none, most likely because a watchOS List builds rows lazily (not measured); run 50428334251's Crown turns had made them exist but not hittable. The test now scrolls (Crown down, then swipes, then Crown up, 600 s) until each exists, then taps. Ultra step: 14 of 15 min in 50428334251, past 15 in 50445764852 (build+boot ~7, Design 2-5.5, Streaming ~2), so 25 and the job 110. Pet step failed in both runs with no error: line; it now prints the log's end on failure. iPhone: four shards packed by class took 48-55 min of tests, but EasySetupUITests alone ran past 115 (four failing tests tried twice, LargestLightSetup 27 min a try), so phone_shards.py packs it test by test (about 70 min per shard). phone-memory 50445764852: recall p95 15.27, 30.89, 15.33, 8.25, 22.46 with reference 0.57-0.61: recall's own spread again.
Why: Runs 50428334251 and 50445764852

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-ci-3508 Run 50462183383: Watch green; EasySetup budget clock started at the suite's build; five iPhone shards
Run 50462183383: apple-watch green (main step 24.5 min; Needs-you 257 s: done-reminder revealed by the Crown, reopen-approval only by the swipe fallback after the 200 s Crown phase; Ultra and pet steps passed). iPhone: three shards fit (44-78 min steps), late ran out at 115 with 97 min of EasySetupUITests (Light 33 min, LargestDarkSetup 23 min, both past their budgets twice). EasySetupUITests' budgetStarted was set at instance creation, and XCTest creates every instance when it builds the suite, so low-space and low-memory counted from the run's start (5556 s, 2301 s): fixed by starting the clock in setUp. LargestLightSetup passed in 407 s with one other EasySetup test before it, after failing at 27 min a try in 50445764852. phone_shards.py now uses the larger of runs 50445764852 and 50462183383 per item and five shards (about 68 min each). phone-memory: recall p95 16.54, 22.02, 16.24, 8.81, 21.65 vs reference 0.55-0.56.
Why: Run 50462183383 logs

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-ci-3509 Run 50477846239: every job fits its limits; red only on known iPhone test failures
Run 50477846239 (8d889414): apple-watch green (second in a row), extra and rest green, phone-memory green; dynamic, late, more fail only on tests listed in docs/KNOWN_ISSUES.md (MindDownload audit, PhoneWiring 'Gmail' contrast, Resilience airplane banner, SettingsGroups Light, EasySetup Dark and Light, Memory XXXL, PhoneLab 'Report'). iPhone steps 52-65 of 115 min; rest queued 50 min behind the 5-job macOS limit. wc-pair fails as always (continue-on-error, not measured). LookUITests audit and EasySetup LargestLightSetup failed once and passed on retry.
Why: Run 50477846239 logs

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-3503 Watch Needs-you test reveals each answer by scrolling it into the tree, then taps it
Decision: NeedsYouWatchUITests.reveal scrolls until the answer exists (Crown turns in small steps for 200 s, then swipes for 200 s, then Crown up; bounded at 600 s), then taps it.
Why: run 50428334251 spent about 345 s on each lower answer with the Crown alone, and run 50445764852 found none of them in 600 s without scrolling; the test passed in 257 s in run 50462183383.
Rejected: taps in list order with Crown turns only (D-3500), which timed out.

<!-- librarian {"since":"2026-12-19","evidence":["ffbb743a:L1430 agent","ffbb743a:L1441 agent","ffbb743a:L1702 tool","ffbb743a:L1967"],"by":["claude-code"]} -->

## D-3504 iPhone UI tests run in five shards packed by measured minutes, not by class name
Decision: .github/scripts/phone_shards.py packs the iPhone UI test classes (and EasySetupUITests per test) into five shards by the larger measured minutes from runs 50445764852 and 50462183383, so each shard is about 68 minutes against the 115-minute step.
Why: the name split A-L and M-Z left late at 110 of 115 minutes and rest at the limit on runs 50428334251 and 50445764852.
Rejected: split by name A-L/M-Z.

<!-- librarian {"since":"2026-12-19","evidence":["ffbb743a:L1156 agent","ffbb743a:L1210 agent","ffbb743a:L1568 agent","ffbb743a:L1853 agent","ffbb743a:L1866 tool"],"by":["claude-code"]} -->

## D-3505 apple-watch job limit 110 minutes; Ultra design step limit 25 minutes
Decision: ci.yml's apple-watch job timeout is 110 minutes and the Ultra design step limit is 25 minutes.
Why: the Ultra step took 14 minutes in run 50428334251 and past 15 in run 50445764852; the main step took about 25 minutes once Needs-you was fixed. The Watch job had hit its 100-minute limit.

<!-- librarian {"since":"2026-12-19","evidence":["ffbb743a:L1459 agent","ffbb743a:L1700 agent","ffbb743a:L1694 tool"],"by":["claude-code"]} -->

## D-3506 Speed passes print this thread's CPU, faults and switches (Linux)
Decision: the MemoryStoreTests speed test gets `threadUsage()`, which reads this thread's user and kernel CPU time in microseconds, its minor page faults and its involuntary context switches (getrusage, Linux only; zeros elsewhere). It is printed beside each speed pass to show the cause of a slow pass. The gate stays on CPU time; wall p95 is printed and fails past 60 ms.
Why: F-ci-3504 shows recall's CPU p95 on CI is bimodal (about 7-9 or about 18 ms a pass); the code comment at L2148 gives the aim as 'the slow mode's cause, printed beside a speed pass'.
Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["ffbb743a:L2113 agent","ffbb743a:L2148 agent","ffbb743a:L2153 tool"],"by":["claude-code"]} -->

## F-phone-memory-3500 RUSAGE_THREAD is not visible to Swift on Linux; __rusage_who_t(1) works
Tried: `getrusage(RUSAGE_THREAD, &ru)` in a Swift probe compiled with /opt/swift/usr/bin/swiftc on Linux. Error: `cannot find 'RUSAGE_THREAD' in scope`. Worked instead: getrusage(__rusage_who_t(1), &ru) (unverified) (1 is RUSAGE_THREAD in glibc's resource.h); the probe printed `0 0 0 320 0`. Use this in MemoryStoreTests on Linux; the Darwin path is separate.

<!-- librarian {"since":"2026-12-19","evidence":["ffbb743a:L2132 tool","ffbb743a:L2137 agent","ffbb743a:L2138 tool","ffbb743a:L2141 agent","ffbb743a:L2143 tool"],"by":["claude-code"]} -->

## D-3507 iPhone section headers draw palette text (Section(amika:), lint_section_headers.py)
Every List/Form section header in AmikaPhone draws .amikaText: titled sections use Section(amika:) (Shared/AmikaDesign.swift, AmikaListHeader), header closures give their Text .foregroundStyle(.amikaText) (the Memory screen's own colors.text stays). .github/scripts/lint_section_headers.py (ci.yml, check_all.sh) fails on a plain Section("…") or a header in the system grey. Rejected: an audit rule for headers (D-210). Whether it clears the audits is not measured until a CI run.
Why: Run 50477846239 and earlier: the failing first-row contrast cells ('Voice', 'Report', 'Gmail' at (16,157.7,370,44)) and

<!-- librarian {"since":"2026-12-19","updated":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-ci-3510 ci-green round 5: Memory XXXL and Resilience airplane were test faults; MindDownload and EasySetup notice not found
Run 50477846239. MemoryUITests XXXL: the screen opened (memoryExportNote audited at y 818) but the lazy list built no memoryFact row within the 10 s wait: a test fault (layout, not seeding); the test now swipes to the first fact, polled to 600 s. Resilience airplane: LinkBanners shows the link banner only with a Mac paired (PhoneOnlyWording.linkBanner) and the test paired none: a test fault, not a slow banner; it now pairs a stand-in Mac (-amika.bridgeURL, -AmikaUITestBridgeKey) and checks phone-only shows none. EasySetup Light/Dark 'no Settings tab' came ~7 s after Home's audits with the bar whole: Tabs.open polled only 6 swipes; now polls to 600 s, opens a collapsed bar, prints the bar. Not found: MindDownload ask at XXXL element-less Text clipped / Dynamic Type unsupported (F-ci-111 class; progress card passes); EasySetup light-home-notice element-less Potentially inaccessible text. PhoneHands undo flake: the hands ledger is a file that outlives a launch, so 'You have one reminder' can be another test's; the check now names the ferns.

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-ci-3511 phone-memory: locally the slowest tenth of recalls is user CPU, not kernel, faults or switches
MemoryStoreTests speed() now gates on the best of 5 passes' p95 (lead, 2026-12-19), warns (::warning) when the median of 5 passes' recall CPU p95 is over 30 ms, and prints MEMORY-SLOW per pass: getrusage RUSAGE_THREAD (__rusage_who_t(1)) around each timed recall. Local release run (this container, 2026-12-19): passes 10.57, 10.50, 10.49, 9.63, 11.23 ms (median 10.50); slowest tenth about 10.5 ms CPU = user 10.4 + kernel 0.02-0.23, 1-3 minor faults, 0-0.1 involuntary switches; the rest about 5-7 ms. So here the p95 is set by heavier queries (pure user CPU). The CI slow mode (passes of 16-30 ms beside 8 ms, run 50445764852) is not reproduced locally; its cause is not measured until the phone-memory job prints MEMORY-SLOW.

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-3508 Resilience airplane test pairs a stand-in Mac for the banner check
Decision: ResilienceUITests' airplane test launches with a stand-in Bridge (-amika.bridgeURL http://127.0.0.1:8765, -AmikaUITestBridgeKey resilience-made-up-key-0123456789abcdef) and expects 'Airplane Mode - Amika offline'; a phone-only launch must show no link banner.
Why: LinkBanners shows the airplane banner only when a Mac was ever paired (PhoneOnlyWording, gap check item 7). testHomeSaysAirplaneModeAndPublicWiFi (ResilienceUITests.swift:28) never paired one, and the app was right not to show it.
Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["ffbb743a:L2455 tool","ffbb743a:L2462 agent","ffbb743a:L2468 tool","ffbb743a:L2478 agent","ffbb743a:L2497 agent"],"by":["claude-code"]} -->

## D-3509 phone-memory speed gate is the best of 5 passes, with a warning past a 30 ms median
Decision: MemoryStoreTests' release speed check fails on the best of 5 passes' recall and filing p95 (CPU 20 ms, wall 60 ms, all five printed). It adds a ::warning annotation when the median of the five recall p95s is over 30 ms, and prints MEMORY-SLOW per pass (user, kernel, faults, switches from getrusage RUSAGE_THREAD).
Why: the lead's ruling (ci-green, 2026-12-19): on CI one job's five passes read 8.25 to 30.89 ms (run 50445764852), so one pass can be noise and the bar uses the best.
Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["ffbb743a:L2189 tool","ffbb743a:L2201 agent","ffbb743a:L2779 agent"],"by":["claude-code"]} -->

## F-ci-3512 lint_test_waits.py defaults to AmikaCore/Tests; on AmikaPhoneUITests it reports four short waits that predate round 5
Run `python3 .github/scripts/lint_test_waits.py AmikaPhoneUITests`: 4 short test waits, all already there before round 5: CrisisUITests.swift:156 (3 s), FirstEveningUITests.swift:55 and :104 (60 s each), OnboardingUITests.swift:170 (3 s). The lint does not read .waitForExistence(timeout:) (unverified) calls, so a short one like the 15 s wait added in MemoryUITests passes it (see T-269).

<!-- librarian {"since":"2026-12-19","evidence":["ffbb743a:L2407 agent","ffbb743a:L2409 tool","ffbb743a:L2418 agent","ffbb743a:L2424 tool","ffbb743a:L2427 agent","ffbb743a:L2429 tool"],"by":["claude-code"]} -->

## F-testing-3500 .github/scripts pytest needs the bridge venv, not the system python
`python3 -m pytest -q -p no:cacheprovider .github/scripts` stops at collection: ImportError ... ModuleNotFoundError: No module named 'httpx' (unverified) (test_watch_reply.py). Run it with `amika-watch-bridge/.venv/bin/python -m pytest -q -p no:cacheprovider .github/scripts`: 689 passed, 1 skipped in 199.94s (this is what check_all.sh's PY uses).

<!-- librarian {"since":"2026-12-19","evidence":["ffbb743a:L2696 tool","ffbb743a:L2701 tool","ffbb743a:L2706 tool"],"by":["claude-code"]} -->

## F-tests-3500 PhoneHands ledger outlives a launch: 'You have one reminder' can be another test's reminder
PhoneHands keeps what she booked in a file (PhonePrivateFiles, PrivateFiles.hands) that survives between launches. testUndoOnHerLineTakesTheBookingBack checked 'nothing may stay booked after the undo' by looking for 'You have one reminder', so a reminder left by another test could match. It failed once in run 50477846239 (XCTAssertFalse failed). Fixed in 1929d116: the check now looks for the ferns reminder by name.

<!-- librarian {"since":"2026-12-19","evidence":["ffbb743a:L2625 agent","ffbb743a:L2640 tool","ffbb743a:L2649 tool","ffbb743a:L2685 agent","ffbb743a:L2739 agent"],"by":["claude-code"]} -->

## F-ci-3513 TurnVerdictsOrderTests.stopPathReRead: the stalled screen now holds until released and the test polls for it to start
The lead (review-53: failed once in a full gate, passed alone 3 of 3). Mechanism read from the code: the first verdict gives up after 0.05 s while its screen runs on a detached task; under load that task may not have logged when the test went on, so its entry landed after 'the second turn, heard again' or never (both expectations fail); the fixed 2 s stall could also end mid-test. Now Log.hold() holds the stalled screen until the test's deferred release (at most 600 s) and Log.asked polls until the stalled screen started (at most 600 s). Locally: 15 of 15 passed with 8 busy loops; the old version under the same load was not run.

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-ci-3514 Run 50518864115 failed to compile: AmikaSectionHeader already existed (Shared/AmikaComponents.swift); renamed AmikaListH
ci-green round 5's palette header type was named AmikaSectionHeader, which Shared/AmikaComponents.swift already declares (the Mac's and Home's section titles), so every Apple job of run 50518864115 (43e54ba7) failed to build: 'invalid redeclaration of AmikaSectionHeader'. Renamed AmikaListHeader (db58e5a39). The Linux container's swiftc -parse cannot catch a redeclaration; grep the Shared folder for a new type name before adding one. Nothing of round 5 has run on CI yet.

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-3510 ITSAppUsesNonExemptEncryption is NO
Decision: ITSAppUsesNonExemptEncryption is set to NO (export compliance declared in 475cb1232).
Why: not stated in the lead's message beyond the TestFlight upload context.

<!-- librarian {"since":"2026-12-19","evidence":["ffbb743a:L2974 tool","ffbb743a:L2980 tool"],"by":["claude-code"]} -->

## R-3500 App Intent text says "phone" and "watch", never the Apple product names
Lead: App Store Connect dropped TestFlight builds 15-21 because an App Intent description said "iPhone" (ITMS-90626). The lint `.github/scripts/lint_intent_text.py` fails on Apple product names in App Intent text: say "phone" and "watch".

<!-- librarian {"since":"2026-12-19","evidence":["ffbb743a:L2974 tool"],"by":["claude-code"]} -->

## F-ci-3515 phone-memory slow mode: same work, 2-3x user CPU; no kernel, faults or switches (local, merged lead 4c259e679)
Local release run on the merged tree (2026-12-20): recall p95 CPU per pass 20.77, 13.28, 17.95, 16.18, 10.80 ms (best 10.80, median 16.18); the reference loop held 0.70-0.90 ms. MEMORY-SLOW: the slowest tenth of each pass cost 11-22 ms, all user CPU (kernel 0.01-0.37 ms, 0-1 faults, 0-0.1 involuntary switches); the rest 6-8 ms. Each pass times the same 8 messages 25 times each on a store that only grows, and the last pass was the fastest. So the slow mode is the same work costing more user CPU in some passes: not allocation faults, a lock or thread start-up; consistent with cache or memory contention on a shared machine. No hardware counters here: its exact cause is not measured. The gate's best-of-5 bar (D-27800) holds it. Also: lead run 50568450737's phone-memory never ran a test: the release build ran past the 25-minute step (green runs took 17-21 min); ci.yml now builds in a 45-minute step (swift build -c release --build-tests -Xswiftc -enable-testing; local 1469 s) and runs the tests with --skip-build in a 10-minute step.

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## D-3511 phone-memory: build with tests, then run the tests with --skip-build, as two steps
Decision: the phone-memory job builds the test target in its own step (`swift build -c release --build-tests -Xswiftc -enable-testing`, own timeout), then runs `swift test -c release --filter "MemoryStoreTests|MemoryParity" --skip-build` in a 10-minute step. test_ci_time_limits.py asserts this split and that the two timeouts fit the job timeout.
Why: the single step timed out at 25 min on run 50568450737 with no test output; the release build alone took 1469 s locally, so the test run was never reached.
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["ffbb743a:L3303 tool","ffbb743a:L3335 agent","ffbb743a:L3132 agent","ffbb743a:L3146 agent"],"by":["claude-code"]} -->

## F-build-3501 swift build -c release --build-tests fails with 'not compiled for testing' without -Xswiftc -enable-testing
Running `swift build -c release --build-tests` in AmikaCore/ failed on AmikaSimTests: "/home/user/Amika-Watch/AmikaCore/Tests/AmikaSimTests/LinkAndRelayTests.swift:4:18: error: module 'AmikaSimKit' was not compiled for testing". Then `swift test -c release --skip-build` found no `AmikaCorePackageTests.xctest` ("doesn't exist in file system"). `--enable-testable-imports` is listed only by `swift test --help`, not `swift build`. Fix that worked: add `-Xswiftc -enable-testing` to the build command (`swift build -c release --build-tests -Xswiftc -enable-testing`), which then built in 1469 s and the tests ran with --skip-build.

<!-- librarian {"since":"2026-12-20","evidence":["ffbb743a:L3239 tool","ffbb743a:L3259 tool","ffbb743a:L3281 tool","ffbb743a:L3303 tool"],"by":["claude-code"]} -->

## F-ci-3516 phone-memory release step timed out at 25 min on run 50568450737
On run 50568450737 (lead 4c259e6) the phone-memory step `MemoryStore parity and speed, release` (`swift test -c release --filter "MemoryStoreTests|MemoryParity"`, timeout-minutes 25) timed out with no test output: "The action 'MemoryStore parity and speed, release' has timed out after 25 minutes." Earlier green runs of the same step took 17 to 21 min (runs 50428334251, 50445764852, 50462183383, 50477846239, 50518864115). Locally on this Linux PC, the release build of the test target alone took 1469 s.

<!-- librarian {"since":"2026-12-20","evidence":["ffbb743a:L3106 agent","ffbb743a:L3121 tool","ffbb743a:L3303 tool"],"by":["claude-code"]} -->

## F-tools-3500 Chained sleeps: some are refused by the Bash tool, others run
Replaces F-tools-2503.

Some Bash calls that chain a sleep with other commands are refused, and others run normally. Refused: `sleep 400; tail -5 <task output file>` ("Blocked: sleep 400 followed by: tail -5 ..."), `sleep 240` followed by `tail -2` ("Blocked: sleep 240 followed by: tail -2"), and `sleep 30` followed by pgrep ("Blocked: sleep 30 followed by:"). Ran normally: `sleep 15; gh api ...`, sleep 420; cat ... | tail -3; tail -3 ... (unverified) (2026-12-20), and sleep 595; tail ... ; grep -c ... (unverified) (2026-12-20). No rule separating the two has been found. Safe method: a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.

<!-- librarian {"since":"2026-12-20","evidence":["ffbb743a:L3231 tool","ffbb743a:L3280 tool","ffbb743a:L14762","ffbb743a:L14088","ffbb743a:L10700"],"by":["claude-code"]} -->

## F-tools-3501 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-2502.

**Retired 2026-12-20:** Duplicate of F-tools-2503 (same wording and the same self-check notes); the corrected body is kept on F-tools-2503.

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["claude-code"]} -->

## F-tools-3502 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-2504.

**Retired 2026-12-20:** Duplicate of F-tools-2503 (same wording and the same self-check notes); the corrected body is kept on F-tools-2503.

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["claude-code"]} -->

## F-ci-3517 AmikaCore swift test on macOS outgrew 15 min at batch55: MotionDirectorTests
Lead run 50629755956 (7c642c7a3, 4257 tests): the apple (rest) 'AmikaCore swift test' step hit 15 min still printing (no SWIFT-TEST-STALLED): build 402 s, then 510 s of tests unfinished. Runs before: 506-624 s in all (build 276-402, tests 222-272 s for 3568-3869 tests). Locally (Linux, 4 cores) the merged suite went from 161-169 s to 351-361 s; MotionDirectorTests (live-3d, simulates minutes of frames at 100-200 Hz on 5 seeds, debug build) takes 160 s alone, CrisisBackstopNonASCIITests 26 s, every other new batch55 file under 6 s. Swift Testing starts nearly every test at once, so per-test times from its output or the event stream are wall time in parallel and do not name a slow test; time suites alone with --filter. ci-green raised the step to 30 min and the apple job to 160 (one step, not a shard: each shard would rebuild the package for 5-7 min); Compile core-mac to 30/35.

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## F-ci-3518 Compile 50651509568: Watch streaming passes on Ultra and 40 mm; AmikaCore on macOS 947 s
Compile 50651509568 on ci-green 05a52701c (lead 7c642c7a3 merged): the new Watch probe ran AmikaWatchUITests/StreamingUITests/testAStreamedReplyShowsAsItArrives once, no retry: passed on the Ultra (49.3 s; reply 318 chars, text 184 pt tall in 115.25 pt of room, scrolled) and on the 40 mm (42.1 s). The lead's red (100.5 not greater than 115.25, a 180-char reply) is the D-3501 fixture, missing on the lead. core-mac: AmikaCore build 390 s, 4260 tests 557 s, 947 s in all (15.8 min): why ci.yml's 15-minute step ran out; the step is now 30. The run's only red was its Probe screenshots step: after a Watch-only probe the iPhone simulator's app folder does not exist and find exited 1 under -eo pipefail; fixed with a -d guard.

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## D-3512 AmikaCore swift test step: 30 min, apple job 160; not sharded
Decision: the 'AmikaCore swift test' step in apple (rest) has timeout-minutes 30 and the apple job 160 (iOS step 115 + 30 + about 15). core-mac runs its measurement with 30 and 35 minutes.
Why: lead run 50629755956 hit the 15-minute limit while still printing. Measured on macOS in Compile 50651509568: 390 s build + 557 s tests = 947 s. MotionDirectorTests take about 160 s alone on Linux.
Rejected: sharding AmikaCore into the iPhone shards, since each shard would rebuild the package (estimated 5 to 7 min).

<!-- librarian {"since":"2026-12-20","evidence":["ffbb743a:L3555 tool","ffbb743a:L3562 agent","ffbb743a:L3782 agent","ffbb743a:L3852 agent","ffbb743a:L3906 agent","ffbb743a:L3982 tool"],"by":["claude-code"]} -->

## D-3513 Compile probes can name AmikaWatchUITests tests; run once on the Ultra and smallest Watch
Decision: compile_probe.py accepts AmikaWatchUITests/Class[/testMethod] names. compile.yml runs them after the iPhone probe, on the Ultra and the smallest Watch, once each, with no retry.
Why: to prove the apple-watch StreamingUITests fix without a deciding run. A probe gates nothing (compile.yml header). Compile 50651509568 passed the test on both Watches.
Rejected: running the Watch test through a full ci.yml run.

<!-- librarian {"since":"2026-12-20","evidence":["ffbb743a:L3616 agent","ffbb743a:L3659 agent","ffbb743a:L3670 agent","ffbb743a:L3698 agent","ffbb743a:L3982 tool"],"by":["claude-code"]} -->

## F-ci-3519 Compile screenshot step failed after a Watch-only probe; fixed with a folder guard
After a Watch-only probe the iPhone simulator is never booted, so its app folder does not exist. The 'Probe screenshots' step then ran find on a missing folder: find exited 1 under -eo pipefail and ended the step (Compile 50651509568, 'Process completed with exit code 1'). Fixed in e9b4fb1e4 by a -d guard on the iPhone clip; tested with a simulated missing folder.

<!-- librarian {"since":"2026-12-20","evidence":["ffbb743a:L3974 tool","ffbb743a:L3992 agent","ffbb743a:L4007 agent","ffbb743a:L4009 tool"],"by":["claude-code"]} -->

## F-ci-3520 Run-count check read 1 macOS run while two others were in progress
The loop counting in_progress and queued runs named Compile, TestFlight, CI or Intel Mac printed `macOS active: 1, pushing` at 16:38 and pushed 05a52701c. The next listing showed Compile 50651509568, Compile 50647224961 and Intel Mac 50643009108 all in_progress. The count did not match the run list; check the list directly before the next Compile.

<!-- librarian {"since":"2026-12-20","evidence":["ffbb743a:L3917 tool","ffbb743a:L3924 agent","ffbb743a:L3949 tool"],"by":["claude-code"]} -->

## F-tests-3501 Ranking slow Swift tests: event-stream output and --skip-build
swift test --skip-build --experimental-event-stream-output <file> --experimental-event-stream-version 0 (unverified) writes testStarted/testEnded events with instant.absolute; parsing them ranks test durations. Running each suite with --filter in turn also works. On this Linux box the full `swift test --skip-build` took 351 to 361 s for 4257 tests. Parallel runs inflate per-test wall time (MotionSpecTests showed 159 s for every seed), so time suites alone with --filter before blaming one.

<!-- librarian {"since":"2026-12-20","evidence":["ffbb743a:L3750 agent","ffbb743a:L3782 agent","ffbb743a:L3793 tool","ffbb743a:L3799 agent","ffbb743a:L3800 tool","ffbb743a:L3766 agent"],"by":["claude-code"]} -->

## F-tools-3503 /usr/bin/time is not installed here
Tried: /usr/bin/time -f "%e s wall" swift test --skip-build ... (unverified) to time the AmikaCore tests. Error: "/bin/bash: line 1: /usr/bin/time: No such file or directory" (exit 127), so the test run never started. Worked instead: the shell's own timer, s=$(date +%s); swift test ...; echo "$(( $(date +%s)-s )) s" (unverified).

<!-- librarian {"since":"2026-12-20","evidence":["ffbb743a:L3731 tool","ffbb743a:L3736 agent","ffbb743a:L3737 tool"],"by":["claude-code"]} -->

## F-tools-3504 send_message from a cloud session to the lead is refused
Tried: mcp__claude-code-remote__send_message to the lead session. Error: "non-retryable (elevated_session_untrusted_device): a message from a cloud session into one that has or had one of its owner's computers attached ... this one may not." Nothing was sent. The owner has to forward the report from the Claude app on a trusted device. The closing report was returned to the user instead.

<!-- librarian {"since":"2026-12-20","evidence":["ffbb743a:L4093 agent","ffbb743a:L4094 tool","ffbb743a:L4100 agent"],"by":["claude-code"]} -->

## D-3514 AmikaCore swift test is split into two parts on two shards instead of raising its timeout
Decision: the AmikaCore swift test step runs in two parts through `.github/scripts/swift_test_watch.sh` with SWIFT_TEST_PART. Part `motion` (MotionSpecTests, MotionPartsTests; 38 tests) runs on the extra shard; part `others` (all other suites, 4271 tests) runs on the rest shard. The 15-min step and 140-min job limits stay as they were.
Why: the lead's full CI run 50629755956 had its 15-min AmikaCore step time out (whole suite 947 s on macOS, F-ci-3518; batch55's motion suites simulate minutes of frames). The lead said: "Don't raise the timeout without a measured reason; if one is truly needed, put the evidence in a commit of its own."
Rejected: raising the step to 30 min (bba9b8136), undone in 9a728857a.

<!-- librarian {"since":"2026-12-20","evidence":["ffbb743a:L4138 tool","ffbb743a:L4167 tool","ffbb743a:L4201 tool","ffbb743a:L4237 tool","ffbb743a:L4310 agent","ffbb743a:L4405 agent","ffbb743a:L4408 agent"],"by":["claude-code"]} -->

## F-build-3502 Linux swift build link error after a merge that changed HandsBooking's initialiser
After merging the lead 7cbec9104, `swift build --build-tests` in AmikaCore/ failed to link: "error: undefined reference to '$s9AmikaCore12HandsBookingV2id4kind6fireAt4text4name5lasts8strength5everyACSS_AC4KindOSdS2SSgSdSgAA16ReminderStrengthOSgAOtcfC'" from AmikaPhoneTurnTests/HandsRound29Tests.swift. A retry did not fix it; removing .build/debug (x86_64-unknown-linux-gnu and aarch64 debug dirs) and rebuilding gave build 0.

<!-- librarian {"since":"2026-12-20","evidence":["ffbb743a:L4167 tool","ffbb743a:L4172 agent","ffbb743a:L4183 tool"],"by":["claude-code"]} -->

## F-ci-3521 macOS Compile slot never cleared for a worker waiting over 2 hours on 2026-12-20
A background loop (`count` of in_progress/queued Compile, TestFlight, CI and Intel Mac runs; push when at most 1) ran from about 20:20 to 22:26 UTC and never saw 1 or fewer. Other branches kept starting Compiles (50673431281, 50673409447, 50673533727, 50675618976, 50677854923, 50679464021, 50683308856, 50682588123, 50687114529, 50685594947). The loop printed nothing when it was killed, so the AmikaCore split was not measured on macOS.

<!-- librarian {"since":"2026-12-20","evidence":["ffbb743a:L4319 agent","ffbb743a:L4331 tool","ffbb743a:L4333 tool","ffbb743a:L4339 tool","ffbb743a:L4348 tool","ffbb743a:L4359 tool","ffbb743a:L4369 tool","ffbb743a:L4376 tool","ffbb743a:L4386 agent","ffbb743a:L4389 tool"],"by":["claude-code"]} -->

## F-tests-3502 AmikaCore motion suites vs the rest, Linux times
MotionSpecTests + MotionPartsTests: 38 tests in 2 suites, 165.650 s (timed run; 168 to 176 s in later runs, Linux 4 cores). The other 4271 tests in 767 suites: 196.9 s (197.3 s and 206 s in later runs). Both halves are about equal on Linux; on macOS the whole suite took 947 s (F-ci-3518).

<!-- librarian {"since":"2026-12-20","evidence":["ffbb743a:L4201 tool","ffbb743a:L4237 tool"],"by":["claude-code"]} -->

## R-3501 Lead: do not raise a CI timeout without a measured reason
Lead's instruction to a worker: "Fix it by sharding or by making the slow suites faster. Use the numbers from your macOS measurement. Don't raise the timeout without a measured reason; if one is truly needed, put the evidence in a commit of its own." (cross-session message, relayed to ci-green session ffbb743a).

<!-- librarian {"since":"2026-12-20","evidence":["ffbb743a:L4127 agent","ffbb743a:L4128 tool"],"by":["claude-code"]} -->

## D-3515 MotionBone and MotionExpression names are static tables; a lint blocks reflection in AmikaCore
Decision: `MotionBone.names`, `MotionBone.mirrors` and `MotionExpression.presets` are stored tables built once, used by `MotionBone.vrmName`, `MotionBone.mirror` and MotionExpression.vrmPreset (unverified). `.github/scripts/lint_reflection_names.py` fails on `String(describing: self)`, `\(self)` and `Mirror(reflecting:` in AmikaCore sources; it runs in .github/workflows/ci.yml and .github/scripts/check_all.sh.
Why: two core-mac stalls on 7704343e7 (see the finding on motion reflection). Locally the motion suites took 497 s serial for 38 tests before the change, and 238 s for 41 tests after (longest case talkingBlinksFaster 53.5 s to 30.7 s). The lint reported 2 problems before the fix and 0 after.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["ffbb743a:L4568 tool","ffbb743a:L4605 tool","ffbb743a:L4626 tool","ffbb743a:L4587 tool","ffbb743a:L4670 tool","ffbb743a:L4599 tool"],"by":["claude-code"]} -->

## F-ci-3522 core-mac swift test stalls on reflection in the motion code (Compiles 50966845757, 50956552280 on 7704343e7)
Both core-mac runs stalled with no output: 'SWIFT-TEST-STALLED no output for 150 s, 497 s into the run' (50966845757, run 157342445578) and '... 286 s into the run' (50956552280, run 157308563052). The lead's watchdog stack sample shows the test threads inside MotionDirector's seeded cases (talkingBlinksFaster, noPoseRepeatsAtLagsOfTwoToSixtySeconds) going through `MotionBone.mirror.getter` and `MotionBone.vrmName.getter` (MotionTypes.swift:24-25, 30) into `Mirror.init(internalReflecting:subjectType:customAncestor:)` and swift_allocObject (unverified). `String(describing: self)` and the per-call name search hold Swift concurrency's pool threads (3 on macos-15), like F-ci-123. Fixed by the decision below.

<!-- librarian {"since":"2026-12-22","evidence":["ffbb743a:L4447 tool","ffbb743a:L4463 tool","ffbb743a:L4473 tool","ffbb743a:L4540 tool","ffbb743a:L4520 tool"],"by":["claude-code"]} -->

## F-ci-3523 Compile queue: core-mac and release-probe use Mac time; numbers since 2026-12-20 05:00 UTC
Across 184 `compile.yml` runs: core-mac ran in 182 (2549 min, mean 14.0); 353 of those minutes were in the 27 runs where AmikaCore was unchanged from the branch's previous Compile. apple ran in 180 (4418 min, mean 24.5). release-probe ran in 98 (1436 min, mean 14.7): 73 runs under 3 min (13 min total) were not asked, yet each took a Mac; its 'Asked?' step only greps docs/compile/REQUEST.md for the line `release-probe`; 25 asked runs took 1423 min. These are proposal numbers for the lead; nothing in the queue was changed.

<!-- librarian {"since":"2026-12-22","evidence":["ffbb743a:L4638 tool","ffbb743a:L4645 tool","ffbb743a:L4652 tool","ffbb743a:L4660 tool","ffbb743a:L4666 agent","ffbb743a:L4668 tool"],"by":["claude-code"]} -->

## F-ci-3524 core-mac stalls of 2026-12-22: MotionBone names built by reflection on every frame held all three macOS pool threads; bu
Watchdog stack samples (swift_test_watch.sh, core-mac): run 50966845757 Thread_21027 in MotionSpecTests.everyValueStaysFiniteBoundedAndSmooth(seed:) MotionDirectorTests.swift:556 -> simulate :40 -> MotionDirector.frame(at:input:) MotionDirector.swift:126 -> IdleSchedule.basePose(at:) MotionClips.swift:286 -> MotionPose.mirrored() MotionTypes.swift:128 -> MotionBone.mirror.getter :24 -> Sequence.first(where:) -> MotionBone.vrmName.getter :30 -> String.init(describing:) -> Mirror.init(internalReflecting:) / swift_allocObject; run 50956552280 Thread_25550 the same chain under sheReactsWithinAQuarterSecondOfThePersonFinishing(seed:) :402. CPU work that never suspends (the F-ci-145 kind), not blocking (F-ci-123): mirror searched allCases comparing names made by reflection, per bone per frame. Fix: MotionBone.names/mirrors and MotionExpression.presets are static tables built once (MotionNameTableTests checks they equal the reflection rule); lint_reflection_names.py fails on String(describing: self), "\(self)" and Mirror(reflecting: in AmikaCore/Sources unless marked `// reflection-lint: once`. Motion suites serial on Linux: 497 s -> 234 s, longest case 53.5 -> 30.7 s (talkingBlinksFaster). Whole suite at 3 threads (taskset -c 0-2, LIBDISPATCH_COOPERATIVE_POOL_STRICT=1) under the 150 s watchdog: about 6 min a run, clean.
Why: Compile 50966845757 and 50956552280 stalled (SWIFT-TEST-STALLED) on unrelated branches with no failing test

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-3516 iPhone UI tests in six shards (tail added): the lead's 7704343e7 brought 16 classes; five would plan 90 min each, the bo
Measured the new classes' minutes from Compile apple jobs (2026-12-19..22, largest job each, retries included; total 108 min; ReleaseProbeUITests never ran there, counts DEFAULT 5) into phone_shards.MINUTES and added a sixth shard 'tail' to ci.yml's apple matrix: about 75 min each. The 80-minute bound was not loosened. Cost: one more macOS job per full ci.yml run (another app build, about 10 min). Rejected: raising the bound (R-3501-like; the step limit is 115 with about 10 of it the build).
Why: test_the_iphone_suite_runs_in_five_shards_that_cover_every_class_once failed after the merge (83.8 > 80 at DEFAULT minut

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-3517 her-morning's shared-thread test change taken as it is
Decision: take her-morning's 3c321ef58 as it is: `aTaskBesideAnEndlessFillRunsOnTheSameThread()` gets `.timeLimit(.minutes(25))` and its wait message says 600 s. Staged with `git cherry-pick -n`, not committed.
Why: Compile 50986832529: the apple job is green; core-mac failed only on this test's own 60 s limit, on a runner where tests took over 450 s.

<!-- librarian {"since":"2026-12-22","evidence":["ffbb743a:L5092 tool","ffbb743a:L5104 agent"],"by":["claude-code"]} -->

## D-3518 AmikaCore's macOS tests split into watched parts with the CPU-bound holders run separately
Decision: in CI, AmikaCore's swift test runs as watched runs by part. `motion` = MotionSpecTests and MotionPartsTests plus 11 long holder tests (HOLD_A). `others` = the rest in one run, then the 12 holder tests (HOLD_B) in a second run with its own log (`$BASE_LOG.$n`).
Why: the MeaningShares test waited 462 s for a pool thread that CPU-bound tests held (Compile 50986832529). The 29 long CPU-bound tests take 799 of 970 serial seconds. On 3 threads the light run took 86 s and the holders 255 s. Each part measured on Linux: motion exit 0 in 206 s, others exit 0 in 180 s.

<!-- librarian {"since":"2026-12-22","evidence":["ffbb743a:L5582 tool","ffbb743a:L5606 agent","ffbb743a:L5651 tool"],"by":["claude-code"]} -->

## D-3520 ci_summary.py reports a job by its steps
Decision: ci_summary.py marks a job by its steps: `not run (not asked for)` when no test or probe step ran; `cancelled after N min, no failed step` for a cancelled job with no failed step; the apple job's UI test names and counts come from its log.
Why: the lead asked that ci_summary.py show "cancelled after N min, no failed step" for such a job, not a bare failure.

<!-- librarian {"since":"2026-12-22","evidence":["ffbb743a:L5086 tool","ffbb743a:L5242 tool"],"by":["claude-code"]} -->

## D-3521 MotionDirector long-gap test times the frame in-test, not with a 1-minute limit
Decision: `aLongGapRestartsTheSchedulesInsteadOfReplayingThem()` drops its 1-minute `.timeLimit`. It times the frame after a 365-day gap with ContinuousClock, expects under 1 s, and checks the pose is finite. MotionDirector.catchUp (unverified) stays 30.
Why: with catch-up off, three days took 0.81 s, so the limit could not tell replay from restart; the limit also counted queue time behind other tests (Compile 50986832529). A 365-day replay took 23.5 s with catch-up off, so the in-test bound fails on a replay (checked).

<!-- librarian {"since":"2026-12-22","evidence":["ffbb743a:L5741 tool","ffbb743a:L5756 agent","ffbb743a:L5765 tool","ffbb743a:L5772 tool"],"by":["claude-code"]} -->

## F-ci-3525 core-mac: MeaningShares 60 s limit failed on Compile 50986832529; Compile 50992992223 was cancelled with no failed step
Compile 50986832529 core-mac failed on `aTaskBesideAnEndlessFillRunsOnTheSameThread()` (MeaningSharesAThreadTests.swift:21): `Time limit was exceeded: 60.000 seconds`, after 462 s. The test waited for a pool thread that CPU-bound tests held. Compile 50992992223 core-mac (job 157427705983) was cancelled after 37 min (06:43:23 to 07:20:13 UTC) with no failed step and no log kept. The same suite passed in 512 s on run 50989036223.

<!-- librarian {"since":"2026-12-22","evidence":["ffbb743a:L5106 tool","ffbb743a:L5112 tool"],"by":["claude-code"]} -->

## F-ci-3526 Parameterized Swift tests end with a different log line
A parameterized Swift Testing test ends with ✔ Test NAME with N test cases passed after S seconds. (unverified), not a Test case ... passed (unverified) line. A log parser that only looks for the case lines misses them (`rightAfterABookingTheseTakeItBack(_:)` with 5 test cases).

<!-- librarian {"since":"2026-12-22","evidence":["ffbb743a:L5286 tool","ffbb743a:L5289 agent","ffbb743a:L5290 tool","ffbb743a:L5295 agent"],"by":["claude-code"]} -->

## F-tests-3503 AmikaCore serial timings on Linux: 29 CPU-bound tests take 799 of 970 s
Serial run (`swift test --skip-build --no-parallel`, event stream, Linux): 5675 tests in 976 s wall. 29 CPU-bound tests of 5 s or more take 799 of the 970 serial seconds, each near 100% CPU. Largest: `AmikaSimTests.ReviewFindingsInTheLab/B1aLateResendNoLongerStartsASecondTurn()` 85.5 s, `MemoryParityTests/evalScripts()` 63.9 s, `CrisisBackstopNonASCIITests/everyPlacedLineGetsTheBridgesVerdict()` 54.3 s, `MotionSpecTests/talkingBlinksFaster(seed:)` 136.6 s under the CPU profile.

<!-- librarian {"since":"2026-12-22","evidence":["ffbb743a:L5447 tool","ffbb743a:L5495 tool","ffbb743a:L5517 tool"],"by":["claude-code"]} -->

## F-tests-3504 MotionDirector replay timing: a 1-minute limit cannot tell replay from restart
With MotionDirector.catchUp (unverified) set to `.infinity` (catch-up off), the frame after a 3-day gap took 0.81 s, after 30 days 2.24 s, after 365 days 23.5 s. As shipped (catchUp 30) the 365-day frame takes 0.001 s. So `aLongGapRestartsTheSchedulesInsteadOfReplayingThem()` with `.timeLimit(.minutes(1))` could not tell the two apart.

<!-- librarian {"since":"2026-12-22","evidence":["ffbb743a:L5741 tool","ffbb743a:L5765 tool","ffbb743a:L5772 tool"],"by":["claude-code"]} -->

## F-tests-3505 aStoreAtTheCapWithALongHistoryOpensQuickly is timing-bound under load
Under two `taskset -c 0-2` burner processes, the lead's 7704343e7 tree failed `aStoreAtTheCapWithALongHistoryOpensQuickly()` in round 2: `Expectation failed: (took → 4.356789708137512) < 4.0` (MemoryRekeyReviewTests.swift:143). Only failure in that run.

<!-- librarian {"since":"2026-12-22","evidence":["ffbb743a:L5863 tool"],"by":["claude-code"]} -->

## F-tools-3505 swift test list ignores --filter
swift test list --skip-build --filter "..." (unverified) returned 4887 lines for both the holder filter and the holder-plus-motion filter, so the filter is ignored. Take test counts from each run's own summary line (Test run with N tests (unverified)).

<!-- librarian {"since":"2026-12-22","evidence":["ffbb743a:L5542 tool","ffbb743a:L5547 agent"],"by":["claude-code"]} -->

## F-tools-3506 A /proc scan by substring matches its own shell
Matching a process by b"AmikaCorePackageTests.xctest" in cmdline (unverified) made the CPU sampler latch onto the bash shell whose command text contains the script. Match the first NUL-separated argument instead: open(p,'rb').read().split(b"\0")[0].endswith(b"AmikaCorePackageTests.xctest") (unverified).

<!-- librarian {"since":"2026-12-22","evidence":["ffbb743a:L5391 agent","ffbb743a:L5392 tool","ffbb743a:L5397 agent","ffbb743a:L5398 agent"],"by":["claude-code"]} -->

## F-tools-3507 Command substitution on a background burner hangs
`b1=$(burn)` with `burn() { taskset -c 0-2 python3 -c 'while True: pass' & echo $!; }` never returned, because the burner keeps the substitution's stdout open. Send the burner's output to /dev/null inside the function: ... > /dev/null 2>&1 & echo $! (unverified).

<!-- librarian {"since":"2026-12-22","evidence":["ffbb743a:L5721 tool","ffbb743a:L5726 agent","ffbb743a:L5729 tool"],"by":["claude-code"]} -->

## F-ci-3527 swift-testing charges queue time to a test, and CPU-bound holders fill the 3-thread pool
swift-testing counts a test's time and its .timeLimit from when it is scheduled, not from when it gets a pool thread. On macos-15 (3 pool threads), synchronous CPU-bound tests (5 s or more, CPU/wall 0.85 or more; 29 measured serially on Linux, 799 s) hold the threads, and quick tests queued behind them are charged minutes: aCasualAskWithNoSubjectIsAKnownGap (one #expect) was charged 455 s. Linux at 3 threads (taskset -c 0-2, LIBDISPATCH_COOPERATIVE_POOL_STRICT=1): the run with holders took 256 s and charged the two victims 170 s and 204 s; without them, 81 s and 67/61 s. Under load (two burners) the lead's one-run layout reproduced "Time limit was exceeded: 60.000 seconds" (failed after 525 s). Fix (ci-green): swift_test_watch.sh runs the holders in their own runs (HOLD_A beside motion, HOLD_B after others). Also: swift test's output reaches the log in 4096-byte blocks, so the stall check counts the run's CPU time as progress. A wall-time bound that only a busy runner breaks (MemoryRekeyReviewTests:143, CrashProofAuditTests longRuns) is listed, not changed.
Why: Compile 50986832529: aTaskBesideAnEndlessFill hit its 60 s limit after 462 s on core-mac

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-3522 Watched swift test steps end themselves: SWIFT_TEST_DEADLINE 45-120 s before the step limit
Each step that runs swift_test_watch.sh sets SWIFT_TEST_DEADLINE (build included): ci.yml AmikaCore 840 s, compile.yml core-mac 1140 s (step limit 20 min, job 25). At the deadline the script prints SWIFT-TEST-DEADLINE, the tests still running, a thread sample, and SWIFT-TEST-END deadline, then exits 1. test_ci_time_limits keeps the deadline between limit-120 and limit-45 and the step limit under the job's. The stall check (150 s) fires only with no output and under 1 s of the run's CPU per 5 s; a busy run that never ends meets the deadline. Rejected: raising the step or job limits (R-3501), and a longer stall window.
Why: Compile 50992992223: core-mac cancelled after 37 min with no failed step and no log

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-3519 Watched Swift steps end themselves before their own limit
Decision: each watched Swift test step ends itself before its own limit. `SWIFT_TEST_DEADLINE` is 1140 in compile.yml's core-mac step (20-minute limit) and a minute under the 15-minute AmikaCore step in ci.yml, counting the build. At the deadline `swift_test_watch.sh` prints `SWIFT-TEST-DEADLINE`, the running tests (`SWIFT-TEST-RUNNING`) and a thread sample (`SWIFT-TEST-SAMPLE`), and exits red with `SWIFT-TEST-END deadline`.
Why: core-mac in Compile 50992992223 was cancelled after 37 min with no failed step and no log kept; the lead asked for the step to end before the job's limit and print what was running. test_ci_time_limits.py fails when the deadline equals the step limit (1200 against 1200).

**Retired 2026-12-22:** Duplicate of D-3522, which says the same and adds the CPU-aware stall check.

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["ffbb743a:L5086 tool","ffbb743a:L5355 agent","ffbb743a:L5371 agent","ffbb743a:L5373 tool"],"by":["claude-code","agent"]} -->

## D-3523 Slow CPU-bound AmikaCore tests get runs of their own (HOLD_A beside motion, HOLD_B after others)
Decision: the 23 slow CPU-bound tests named in HOLD_A and HOLD_B in `.github/scripts/swift_test_watch.sh` run in runs of their own: HOLD_A with the motion part, HOLD_B after the others part. The parts add up to the whole suite once (49 + 4812 + 12 = 4873). A test fails if a list entry no longer names a real test. No test is skipped or weakened.
Why: on the Mac's 3 test threads, slow tests hold the threads and swift-testing charges queued tests their wait. Compile 50986832529 on core-mac had `aTaskBesideAnEndlessFillRunsOnTheSameThread` fail at its 60 s limit after 462 s. Linux, 3 threads: 256 s with the slow tests and 81 s without.

<!-- librarian {"since":"2026-12-22","evidence":["ffbb743a:L5996 tool","ffbb743a:L6002 agent","ffbb743a:L6259 agent"],"by":["claude-code"]} -->

## F-tools-3508 A background gate run with no timeout is killed before it finishes; give check_all.sh a 2-hour timeout
A `check_all.sh` run started with `run_in_background` and no `timeout` was stopped with `[killed]` at the AmikaCore swift test step, after about 40 minutes of the worker's own waits (the worker had written that it was a 30-minute limit). Rerunning it with a `timeout` of 7200000 ms finished with exit 0.

<!-- librarian {"since":"2026-12-22","evidence":["ffbb743a:L6182 agent","ffbb743a:L6212 agent","ffbb743a:L6214 tool","ffbb743a:L6220 agent","ffbb743a:L6228 agent","ffbb743a:L6247 tool"],"by":["claude-code"]} -->

## F-motion-3500 A talking frame read the whole speech plan; per-bone loops were generic in debug
SpeechLayer.mouth(at:) and beats(at:) scanned every sound, lip closure and stress of the plan on every frame, so a 600 s plan (5,000 sounds) cost O(plan) a frame: 11 of 12 gdb samples of talkingBlinksFaster sat there. They now read windows found by binary search (longest sound and closure kept at set(), 1 s of slack); MotionFramePathTests holds the windows bit for bit against the whole scan and their size under 25 sounds. MotionPose.add, mix and mirrored, and motionOverlay, are counted loops over buffers (same expressions, bit for bit on 2,000 random pose pairs); MotionBone.count and MotionExpression.count replace allCases.count, which built an array on each call. Debug on Linux: 46-63 -> 27-35 us a frame (hash of 18,003 frames unchanged); talkingBlinksFaster 136.6 -> 8.5 s; motion suites one at a time 196 -> 93 s. What is left is the tests' own arithmetic (swayStaysInItsBand: a naive DFT, 18 s).
Why: Lead's Compile 50998758663 sample and a gdb sample of talkingBlinksFaster on Linux

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-3524 Motion: mouth and beat read only the spans near the frame
Decision: SpeechLayer.mouth(at:) and beats(at:) read only the sounds, lip closures and stresses near the frame's time (binary search, 1 s slack), not the whole plan. Why: a gdb sample of talkingBlinksFaster on Linux put 11 of 12 samples in these two functions, since every frame scanned about 5,000 sounds for a 10-minute plan. Result: debug frame 46-63 to 27-35 us, the hash of 18,003 frames unchanged, talkingBlinksFaster 136.6 to 8.5 s, motion suites 196 to 93 s (Linux numbers; the phone is not measured).

<!-- librarian {"since":"2026-12-22","evidence":["ffbb743a:L6412 agent","ffbb743a:L6468 tool","ffbb743a:L6474 tool","ffbb743a:L6488 tool"],"by":["claude-code"]} -->

## D-3525 MotionPose add and mix stop at the shorter pose instead of trapping
Decision: MotionPose add and mix use the shorter pose's bone count, with no precondition. Why: the crash lint fails on precondition in AmikaCore sources (test_lint_crash.py). Behaviour change: a pose with fewer bones no longer traps. Every real pose has the same number of bones.

<!-- librarian {"since":"2026-12-22","evidence":["ffbb743a:L6780 tool","ffbb743a:L6789 agent"],"by":["claude-code"]} -->

## D-3526 OpenGreeting and OnceLookup tests prove order, not elapsed time
Decision: herMindsWriteIsBounded holds the write until the test releases it (600 s backstop) and checks that bounded returned false while it was held; OnceLookup tests hold the lookup with a semaphore and poll. The wall-clock bars (10 s, 0.2 s, 0.1 s) are removed. Why: the lead's message: 'C. OpenGreetingTests.herMindsWriteIsBounded failed on inject-guard's core-mac (job 157458072707): 10.077 s against 10 s ... It proves an order with a clock. Make it prove the order.' Rejected: keeping the clock bar with a larger number. Sibling tests that check how much work a call does (TurnDoor:489, CrisisScreen:109, MindGovernorLoad:320) were left as they are.

<!-- librarian {"since":"2026-12-22","evidence":["ffbb743a:L6275 tool","ffbb743a:L6588 agent","ffbb743a:L6619 agent","ffbb743a:L6641 tool","ffbb743a:L6646 agent"],"by":["claude-code"]} -->

## F-build-3503 test_brains needs amika-phone-turn newer than its sources; a comment-only edit does not relink it
Tried: a gate run started, then a comment was edited in AmikaCore/Sources/AmikaCore/Motion/MotionSpeech.swift while the gate ran. Error: `AssertionError: /home/user/Amika-Watch/AmikaCore/.build/debug/amika-phone-turn is older than /home/user/Amika-Watch/AmikaCore/Sources/AmikaCore/Motion/MotionSpeech.swift: rebuild it (cd AmikaCore && swift build --product amika-phone-turn)`. `swift build --product amika-phone-turn` printed `Build of product 'amika-phone-turn' complete!` without relinking, because the file time did not change. What worked: `rm .build/debug/amika-phone-turn`, then the same build relinked it, and the gate passed (exit 0).

<!-- librarian {"since":"2026-12-22","evidence":["ffbb743a:L6931 tool","ffbb743a:L6938 tool","ffbb743a:L6946 agent","ffbb743a:L6953 tool","ffbb743a:L7004 tool"],"by":["claude-code"]} -->

## F-ci-3528 test_lint_crash.py bans precondition in AmikaCore sources
`.github/scripts/test_lint_crash.py::test_the_shipping_tree_passes_and_every_allowed_entry_is_used` failed with `AssertionError: AmikaCore/Sources/AmikaCore/Motion/MotionTypes.swift:131: trap: precondition(other.angles.count >= angles.count, "a pose with fewer bones")`. What worked: removed the precondition and used the shorter pose's count (min). Then `python3 -m pytest -q .github/scripts/test_lint_crash.py` gave 9 passed.

<!-- librarian {"since":"2026-12-22","evidence":["ffbb743a:L6780 tool","ffbb743a:L6789 agent","ffbb743a:L6791 tool"],"by":["claude-code"]} -->

## F-tests-3506 A guard-off mutation must sit after the lookup starts, or it tests nothing
Tried: a guard-off mutation of OnceLookup.get that returned before startIfNeeded(). The tests still passed, so the mutation tested nothing. What worked: the mutation was moved after startIfNeeded(), and then askingBeforeItIsMadeDoesNotWaitForTheMaking failed (`Expectation failed: (!answered.isSet → false)`).

<!-- librarian {"since":"2026-12-22","evidence":["ffbb743a:L6635 tool","ffbb743a:L6639 agent","ffbb743a:L6641 tool"],"by":["claude-code"]} -->

## F-tools-3509 Cross-session messages from the lead can arrive hours late
The lead's messages sent at 07:57 and 08:08 reached the ci-green session about 4 hours later, after it had already pushed 720379ea7. A worker session cannot reply by message; its final message is the report to the lead.

<!-- librarian {"since":"2026-12-22","evidence":["ffbb743a:L6275 tool","ffbb743a:L7029 agent"],"by":["claude-code"]} -->

## F-tools-3510 Chained sleeps of up to 598 s with grep ran in this session
sleep 595; grep ... log | tail -1 (unverified) and sleep 598; grep ...; cat <task output> (unverified) ran with timeout 600000 and returned normal results, and so did sleep 240; cat <task output> (unverified). So a sleep chained with grep or cat is not always refused, as the blocked-sleep notes say.

<!-- librarian {"since":"2026-12-22","evidence":["ffbb743a:L6691 agent","ffbb743a:L6723 agent","ffbb743a:L6745 agent","ffbb743a:L6890 agent"],"by":["claude-code"]} -->

---
title: Notes from branch claude/v15-crash-shield
type: branch-notes
branch: claude/v15-crash-shield
---
# Notes from branch `claude/v15-crash-shield`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-33600 crash-shield breadcrumbs hold only fixed names and numbers
Decision: crash-shield breadcrumbs hold only fixed event kinds, subsystem or screen names and at most one number; no field takes the person's words.
Why: the brief requires the report to hold no personal content, and D-188 bans third-party SDKs and any sending without the person's tap.

<!-- librarian {"since":"2026-12-20","evidence":["f944ee1c:L137 agent","f944ee1c:L33 tool"],"by":["claude-code"]} -->

## D-33601 crash-shield Safe Mode after two early bad endings
Decision: two bad endings in a row within 60 s of launch start Safe Mode for the next launch; Safe Mode keeps the crisis card working and stops her mind, voice, 3D look and art pack.
Why: the person said: "make this an amazing anti-crashing and if it crashes we need a way to report it and fix it ... detailed and working".

<!-- librarian {"since":"2026-12-20","evidence":["f944ee1c:L33 tool","f944ee1c:L137 agent"],"by":["claude-code"]} -->

## D-33602 stopped the background gate to rerun after review fixes
Decision: the background check_all gate (b2aw7l8hb) was stopped and will rerun after the review fixes.
Why: the Fable review (NOT YET, L745) found defects in the tree the gate was testing: the agent wrote "The gate is testing a tree I'm about to change".

<!-- librarian {"since":"2026-12-20","evidence":["f944ee1c:L745 subagent","f944ee1c:L760 agent"],"by":["claude-code"]} -->

## F-crash-shield-33600 breadcrumb write race (fixed)
A queued async write of the breadcrumb ring could land after a synchronous flush with an older snapshot. Fixed by routing every write through one serial queue (writeFile on that queue, clear() via queue.sync). Found by the test: "Test aHangIsRecordedWithTheSubsystemThatWasRunning() recorded an issue at CrashShieldTests.swift:290:9: Expectation failed: (BreadcrumbLog.read(run.breadcrumbs.fileURL).last?.kind → .started) == .hang".

<!-- librarian {"since":"2026-12-20","evidence":["f944ee1c:L356 tool","f944ee1c:L366 agent","f944ee1c:L374 agent","f944ee1c:L376 tool"],"by":["claude-code"]} -->

## F-crash-shield-33601 Fable review NOT YET: causes found on the uncommitted tree
Fable reviewer (L745), read-only, on the staged tree at HEAD 61a95aa; core swift tests passed 66 in 9 suites; the iPhone glue was not run.
MUST 1: PhoneHangWatch (AmikaPhone/Services/PhoneCrashShield.swift:157-177) measures systemUptime minus lastAnswer and never pauses for suspension, so each resume after more than 8 s records a hang.
Other causes: the Watch-link breadcrumb is started and never finished, so lastUnfinished blames it (AmikaPhone/Services/PhoneServices.swift:69, CrashShieldBreadcrumbs.swift:112); RunLedger treats a never-fronted launch as clean and resets the streak (CrashShieldRuns.swift:85-90); ranFor is the last written crumb and screen crumbs do not write (CrashShieldBreadcrumbs.swift:177).
Status: fixes applied at L782 to L804, not yet tested or gated.

<!-- librarian {"since":"2026-12-20","evidence":["f944ee1c:L745 subagent","f944ee1c:L782 agent","f944ee1c:L795 agent","f944ee1c:L804 agent"],"by":["claude-code"]} -->

## F-tests-33600 made-up secret words must not be substrings of fixed names
A made-up secret word "she" matched inside the fixed breadcrumb name "finished", so the privacy test failed: "Expectation failed: !((bytes → ..."kind":"finished"...).contains(word → "she") → true)". Use made-up words that are not substrings of any fixed event, subsystem or field name.

<!-- librarian {"since":"2026-12-20","evidence":["f944ee1c:L348 tool","f944ee1c:L354 agent"],"by":["claude-code"]} -->

## F-crash-shield-33602 ResilienceUITests airplane test cannot pass without a paired Mac
testHomeSaysAirplaneModeAndPublicWiFi waits for 'Airplane Mode - Amika offline', but PhoneOnlyWording.linkBanner (AmikaCore Resilience.swift:260) returns nil unless macPaired, and the test seeds no bridge URL. It failed in crash-shield Compile runs 50728165119 and 50739026996 (the full 60 s wait). The code is already in base 3faa909; not run on the base (reasoned from code, not measured). Separately, core-mac stalled once in MotionSpecTests.sheReactsWithinAQuarterSecondOfThePersonFinishing (run 50739026996; passed in 50728165119), untouched by crash-shield.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-33603 crash-shield: the launch mark is promoted by UIScene.willEnterForegroundNotification, not willConnect
Decision: the iPhone's crash-shield promotes the launch mark (and starts the hang watch) on UIScene.willEnterForegroundNotification (AmikaPhone/Services/PhoneCrashShield.swift:64). The 2 s background-launch check starts from the first main-queue turn.
Why: Fable re-review (second round) MUST-1: a scene may connect in the background on a background launch (a refresh or a WatchConnectivity wake), so willConnect would count a suspended background launch as a front launch and report a false crash. Not measured on a device.
Rejected: willConnect (the first fix's signal).

<!-- librarian {"since":"2026-12-21","evidence":["f944ee1c:L1235 subagent","f944ee1c:L1247 agent","f944ee1c:L1298 subagent"],"by":["claude-code"]} -->

## F-ci-33600 core-mac's swift test watcher can stall on MotionSpecTests and kill the run
In Compile run 50739026996 (core-mac), the watcher printed SWIFT-TEST-STALLED 'no output for 150 s, 251 s into the run' while MotionSpecTests.sheReactsWithinAQuarterSecondOfThePersonFinishing (AmikaCoreTests/MotionDirectorTests.swift and AliveMotionSpecTests.swift) was running, then killed swift test (exit 1). The same test passed in run 50728165119. The branch did not touch motion code. Seen once: not measured as a recurring fault.

<!-- librarian {"since":"2026-12-21","evidence":["f944ee1c:L1765 tool","f944ee1c:L1770 tool","f944ee1c:L1775 tool"],"by":["claude-code"]} -->

## F-tools-33600 A reviewer agent can be resumed by SendMessage to its agent id
SendMessage to the finished Fable reviewer's agent id (ad309a46de59faea0) returned 'Resuming agent ad309a4' and it re-reviewed the new commits in the same context. Used three times for crash-shield.

<!-- librarian {"since":"2026-12-21","evidence":["f944ee1c:L1226 tool","f944ee1c:L1285 tool"],"by":["claude-code"]} -->

## F-ui-tests-33600 A DisclosureGroup row in the crash card does not open on a UI-test tap
A UI test that taps a DisclosureGroup ('Review the report') never showed the report text: CI run 50728165119 failed with 'XCTAssertTrue failed - the report must be shown before it is sent' at AmikaPhoneUITests/CrashShieldUITests.swift:31. Fix that worked: a plain Button that opens the text (ead186b). The test passed in run 50739026996.

<!-- librarian {"since":"2026-12-21","evidence":["f944ee1c:L1545 tool","f944ee1c:L1666 agent","f944ee1c:L1733 tool"],"by":["claude-code"]} -->

## D-33604 crash-shield: KSCrash and the lead's other crash additions not started; D-188 kept
Decision: crash-shield does not add KSCrash, crash-pattern tags, 'Send to my Mac' or the Watch Analytics line yet. It asks the user first, because the brief cites D-188 (no third-party SDK) and the lead's KSCrash decision note could not be found.
Why: the lead's message said 'A decision note is saved in the notes (search "KSCrash")', and `search KSCrash` returned 'Not in the notes'. The lead's later message said to keep it lean.
Rejected: adding KSCrash now, which would contradict D-188 without a recorded decision.

**Superseded 2026-12-21:** KSCrash was started in this session. Replaced by D-27808 (local-only KSCrash 2.6.1 catcher on iPhone and Watch; D-188 re

<!-- librarian {"since":"2026-12-21","updated":"2026-12-21","evidence":["f944ee1c:L1835 tool","f944ee1c:L1951 agent","f944ee1c:L2096 agent","f944ee1c:L2102 agent"],"by":["claude-code"]} -->

## F-build-33600 springcheck keeps its own stale AmikaCore build
tools/live3d/springcheck builds AmikaCore in its own `.build`. After a merge added AmikaCore/Sources/AmikaCore/WholeNumber.swift, the live3d springcheck step failed with `error: cannot find 'WholeNumber' in scope` (HandsHealth.swift:111). Removing the `AmikaCore.build` folders under tools/live3d/springcheck/.build and rerunning passed (rc=0, 19 tests in 6 suites). check_all.sh cleans only AmikaCore/.build, so this folder does not clean itself.

<!-- librarian {"since":"2026-12-21","evidence":["f944ee1c:L1915 tool","f944ee1c:L1920 agent","f944ee1c:L1936 agent","f944ee1c:L1937 tool"],"by":["claude-code"]} -->

## D-33605 Do not add a second hang watch; checkup's PhoneHangWatch change is left alone
Decision: KSCrash is added for out-of-memory and watchdog kills at next launch and a symbolicated local stack, not as a second hang watch. PhoneHangWatch in AmikaPhone/Services/PhoneCrashShield.swift stays the one hang watch; checkup's branch (claude/v15-checkup) changes it, and the crash-shield worker does not touch it.
Why: the lead's message: "Don't add a second hang watch: PhoneHangWatch stays the one. Coordinate with checkup (claude/v15-checkup), which reads hangs for its report."

<!-- librarian {"since":"2026-12-21","evidence":["f944ee1c:L2124 tool","f944ee1c:L2191 agent","f944ee1c:L2201 agent"],"by":["claude-code"]} -->

## F-crash-shield-33603 KSCrash 2.6.1 candidate: licence, modules, termination reasons
Checked 2026-12-21 for the crash-shield one-tap report. Tags on https://github.com/kstenerud/KSCrash.git: 2.4.0, 2.5.0, 2.5.1, 2.6.0, 2.6.1 (latest). LICENSE is MIT (Copyright 2012 Karl Stenerud). Package.swift is swift-tools-version 5.9, iOS 12 minimum. The KSCrashRecording product has no report senders; network reporting lives in KSCrashSinks. Monitors include KSCrashMonitorTypeWatchdog and KSCrashMonitorTypeTermination. The app reads previousTerminationReason after installWithConfiguration:error: (cases include Hang, Crash, Thermal, CPU, Clean, Unexplained). Every module ships a PrivacyInfo.xcprivacy.

<!-- librarian {"since":"2026-12-21","evidence":["f944ee1c:L2141 tool","f944ee1c:L2145 tool","f944ee1c:L2153 agent","f944ee1c:L2158 tool","f944ee1c:L2162 tool","f944ee1c:L2169 tool","f944ee1c:L2179 tool"],"by":["claude-code"]} -->

## F-merge-33600 Lead merge conflicts in docs/compile/REQUEST.md
Merging origin/claude/epic-brown-wgr4lg into claude/v15-crash-shield conflicted in docs/compile/REQUEST.md: both sides append status lines at the same place. Resolved by keeping both sides' lines with no conflict markers left; merge committed as 40c840b9f.

<!-- librarian {"since":"2026-12-21","evidence":["f944ee1c:L2203 tool","f944ee1c:L2208 tool","f944ee1c:L2217 agent","f944ee1c:L2218 tool"],"by":["claude-code"]} -->

## F-crash-shield-33604 KSCrash 2.6.1: never deleteAllReports; no Mach or signal monitor on watchOS
KSCrash 2.6.1 kscrs_deleteAllReports (KSCrashReportStoreC.m:776-787) empties Reports, Sidecars and RunSidecars, the current run's included; the next launch then reads FirstLaunch and no memory, thermal or CPU kill is ever seen. For a self-managed store: read with report(for:), delete with deleteReport(with:) per id, then cleanupOrphanedRunSidecars() (keeps the current run). On watchOS KSCrash 2.6.1 compiles out the Mach and signal monitors (KSSystemCapabilities.h: KSCRASH_HAS_MACH/SIGNAL 0), so Swift traps, bad access and abort leave no report on the Watch; exceptions and kills still do. enableSwapCxaThrow defaults to true (experimental, process-wide); set false. Its System sidecar holds an identifierForVendor hash and the time zone. Used in Shared/NativeCrashCatcher.swift.
Why: Fable review of the native catcher, checked in KSCrash's source

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-33606 KSCrash 2.6.1 native catcher, local-only (D-27808)
Decision: KSCrash 2.6.1 (MIT, pinned exactly) records native crashes on the iPhone and Watch, local-only. Only its Recording product is linked: no sink, installation, filter or send call. Nothing leaves the device except in a report the person sends by their own tap. At the next launch its reports are cut to fixed fields (kind, signal and Mach names, exception name, crashed-thread frames as code names) and deleted by id with deleteReport(with:), then cleanupOrphanedRunSidecars(). Its watchdog stays off; PhoneHangWatch (on the Watch, MainStallWatch) is the only hang watch.
Why: the shield needs the out-of-memory, thermal and CPU kills worked out at the next launch, and the crashed thread's stack, which MetricKit and the shield's own guard do not give (Shared/NativeCrashCatcher.swift header).
Rejected: KSCrash's Sinks, Installations and Filters (senders); its own watchdog; deleteAllReports(), which empties the current run's sidecars so a memory kill is never seen (Fable review M1, F-crash-shield-33604).

<!-- librarian {"since":"2026-12-21","evidence":["f944ee1c:L2848 agent","f944ee1c:L2854 agent","f944ee1c:L2716 agent","f944ee1c:L2780 subagent"],"by":["claude-code"]} -->

## F-crash-shield-33605 KSCrash forced crash reads as EXC_BREAKPOINT swift_runtime on the iPhone simulator
Compile 50880928753 on a794577e6 passed apple, release-probe and core-mac. The forced crash (an index past the end in NativeCrashCatcher.forceTestCrashIfAsked, DEBUG only) was read at the next launch as Cause: a failed safety check in the code (swift_runtime), from EXC_BREAKPOINT / SIGTRAP, with the crashing closure in the stack. The card summary read: It closed 6 s after opening.

<!-- librarian {"since":"2026-12-21","evidence":["f944ee1c:L3086 tool","f944ee1c:L3098 tool"],"by":["claude-code"]} -->

## F-ui-tests-33601 CrashShieldUITests: Not now is off-screen while the report stack is open in the card's Form
A tap on crashCardNotNow failed with: Failed to tap "crashCardNotNow" Button: No matches found for Elements matching predicate '"crashCardNotNow" IN identifiers' (Compile 50866924079). The card is a lazy SwiftUI Form: with the report's stack expanded, Not now sits below the fold. Fix: fold the report before tapping Not now (f9b4e3050). Compile 50880928753 passed.

<!-- librarian {"since":"2026-12-21","evidence":["f944ee1c:L2962 tool","f944ee1c:L2994 agent","f944ee1c:L3097 agent"],"by":["claude-code"]} -->

## D-33607 Crash-shield: KSCrash's hang watchdog stays off; a freeze probe replaces it
Decision: The iPhone's freeze probe (PhoneFreezeProbe.swift with FreezeLog.swift) takes the samples. It uses KSCrash's own backtrace call and suspends only the main thread while it reads the stack. It counts every stop of 0.25 s or more and samples long ones several times. A stop of 2 s or more makes a report the person can send, with code names and offsets only.
Why: The agent's reading of KSCrash 2.6.1's source: on each hang the watchdog suspends every thread, then allocates memory. If a suspended thread holds the allocator's lock, a stutter could become a permanent freeze. The crash-shield rule is that no guard may add hang risk.
Rejected: turning on KSCrash's Watchdog monitor (its hang reports).

<!-- librarian {"since":"2026-12-21","evidence":["f944ee1c:L3238 agent","f944ee1c:L3260 agent","f944ee1c:L3407 agent"],"by":["claude-code"]} -->

## F-build-33601 After a merge, AmikaCore's test link failed on a stale GovernorTests object; clearing the test build fixed it
Tried: `swift test --filter "FreezeLog|NativeCrash|CrashShield|DeleteAll"` in AmikaCore/ after the merge of origin/claude/epic-brown-wgr4lg. It failed with `error: link command failed with exit code 1` and `AmikaCore/Tests/AmikaPhoneTurnTests/GovernorTests.swift:32: error: undefined reference to '$s9AmikaCore10MindPolicyV17idleUnloadSeconds7threads10hotThreads12gpuAvailable010resignWaitG0ACSd_S2iSbSdtcfC'`. Worked: `rm -rf .build/*/debug/AmikaPhoneTurnTests.build`, then the same filter ran: 123 tests in 33 suites passed.

<!-- librarian {"since":"2026-12-21","evidence":["f944ee1c:L3390 tool","f944ee1c:L3402 agent","f944ee1c:L3403 tool"],"by":["claude-code"]} -->

## F-crash-shield-33606 KSCrash 2.6.1 watchdog suspends all threads before it allocates
Read from the KSCrash 2.6.1 source (scratch checkout, not the repo): the Watchdog monitor's hang path suspends every thread and then allocates. A suspended thread holding the allocator's lock would freeze the app for good. Not observed on a device. Decision: the freeze probe replaces it.

<!-- librarian {"since":"2026-12-21","evidence":["f944ee1c:L3237 agent","f944ee1c:L3238 agent","f944ee1c:L3260 agent","f944ee1c:L3407 agent"],"by":["claude-code"]} -->

## D-33608 Freeze probe: a run-loop gap counts as a suspension only past 5 s
Decision: FreezeLog's sleptThrough threshold is 5 s, not 1.5 s. Why: the reviewer found that a slow first symbol lookup could make the probe discard the very 29 s freeze it exists to catch (L3490). Rejected: keeping 1.5 s.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3490 agent","f944ee1c:L3516 agent"],"by":["claude-code"]} -->

## D-33609 Delete All and the freeze probe: generation counter under freezeLock
Decision: `deleteAll` bumps `freezeGeneration` under `freezeLock`; the probe reads the generation before it takes the stops and resets its log when it changes; `recordFreezes` refuses stale generations. `PhoneFreezeProbe.forget()` clears the untaken stops and the running pass. Why: review MUST 'Delete All does not cover the probe's log': `wipeThisPhone` calls the shield's delete mid-pass, and the probe rewrote `freezes.json` when that pass ended at 0.25 s or more (L3437). Lock order: `freezeLock` outermost; `lock` and the shelf's static lock are never nested.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3437 subagent","f944ee1c:L3482 subagent","f944ee1c:L3511 tool"],"by":["claude-code"]} -->

## F-crash-shield-33607 KSCrash backtrace capture is safe to call from the freeze probe
`ksbt_captureBacktraceFromMachThread` (KSBacktrace.c:187-212) takes an atomic try-lock, suspends only the target thread, does no malloc or lock during the unwind, and returns 0 when another capture is in flight. Read from the 2.6.1 source by the reviewer; not compiled or run.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3437 subagent","f944ee1c:L3482 subagent"],"by":["claude-code"]} -->

## F-ui-tests-33602 testAForcedFreezeIsNamedInAReport may pass without the probe working
`AmikaPhoneUITests/CrashShieldUITests.swift` `testAForcedFreezeIsNamedInAReport` freezes the app for 3 s. The reviewer found it can pass with dead observers, because the launch pass's 8 s sample lands in the forced 6-9 s freeze. Also unchecked: whether the app under test is `P_TRACED` under xcodebuild; if it is, the probe is off and the test fails. Not measured until a Compile runs.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3437 subagent","f944ee1c:L3482 subagent"],"by":["claude-code"]} -->

## D-33610 Freeze probe waits while idle (S6)
Decision: the PhoneFreezeProbe wakes on the pass-begin observer, not 4 times a second at user-interactive priority for the app's whole life.
Why: the lead's review S6: "PhoneFreezeProbe wakes 4×/s at user-interactive priority for the app's whole life: wait on the pass-begin observer instead".

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3736 agent","f944ee1c:L3754 agent"],"by":["claude-code"]} -->

## F-crash-shield-33608 Freeze probe green on the iPhone simulator (Compile 50933418564)
Compile 50933418564 on `8aef0c010` (branch tip `95c69ab6e`) was green on core-mac, apple and release-probe. A forced 3 s freeze wrote a FREEZE-REPORT on the simulator, and all four CrashShieldUITests passed. Simulator only: not measured on a real iPhone, and the probe's cost is not measured.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3573 tool","f944ee1c:L3582 tool","f944ee1c:L3588 agent"],"by":["claude-code"]} -->

## F-tests-33601 test_check_guards plant adds an empty first line
The `plant` helper in `.github/scripts/test_check_guards.py` adds an empty first line, so a planted import sits on line 3, not 2. 16 cases failed with `assert False` on any("Track.swift:2:" in p ...) (unverified). Fixed by asserting `Track.swift:3:`; 20 import and pin tests then pass.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3769 tool","f944ee1c:L3775 agent","f944ee1c:L3776 agent"],"by":["claude-code"]} -->

## F-tests-33602 NativeCrashTests name shapes: numbers after llvm hidden
`namesOfCodeAreKept` failed on `ggml_metal_graph_compute.llvm.1234567890123456789`: (NativeCrash.identifier(name, limit: 100) → "<hidden>") == (name → ...) (unverified) at NativeCrashTests.swift:152. The regex in `AmikaCore/Sources/AmikaCore/NativeCrash.swift` was changed; the filtered suite then passed 159 tests in 35 suites.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3742 tool","f944ee1c:L3749 agent","f944ee1c:L3750 tool","f944ee1c:L3754 agent"],"by":["claude-code"]} -->

## D-33611 Freeze probe's park/wake clock moved into AmikaCore (FreezeClock) and unit-tested
Decision: the probe's pass/park/wake rules (begin/end/look/park/turnedOut/forget) live in `AmikaCore/Sources/AmikaCore/FreezeLog.swift` as FreezeClock, so AmikaCore's tests cover them; `AmikaPhone/Services/PhoneFreezeProbe.swift` calls it.
Why: the reviewer showed that deleting the lost-wakeup guard `clock.passes == passes` (at PhoneFreezeProbe.swift:226 before the move) or the `parked` reset in begin() left every test green, because the logic was only in the untestable iOS probe.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3817 subagent","f944ee1c:L3825 agent","f944ee1c:L3832 tool"],"by":["claude-code"]} -->

## F-crash-shield-33609 NativeCrash.shape's C++ template alternative backtracks exponentially on runs of `<`
In `AmikaCore/Sources/AmikaCore/NativeCrash.swift:128` the C++ alternative `(?:::~?ident|<[A-Za-z0-9_:,<>*&]*>?)+` lets a run of `<` be split between group iterations in about 2^n ways when the final `$` fails. Measured on Linux Foundation with `NativeCrash.identifier("a" + n×"<" + "!", limit: 100)`: n=14 0.03 s, n=16 0.21 s, n=18 1.5 s, n=20 9.8 s (about x2.6 per character). Fixed by making the template part possessive (`*+`); a crafted-name test now runs in 0.4 s. Also noted by the reviewer: the phone pattern in `notCode` allows only `-_.` separators, so `tel<555:123:4567>` passes `identifier`; the lowercase-run limit is 15, so camelCase or shorter glued runs pass.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3817 subagent","f944ee1c:L3826 agent","f944ee1c:L3846 tool"],"by":["claude-code"]} -->

## F-crash-shield-33610 Freeze probe's cost on a real iPhone and the launch run-loop mode are not measured
Not measured: the probe's processor cost on an iPhone; which run loop mode the launch callout runs in on iOS (it matters for `isLaunch` after the `.unwatched` restart); Apple's ICU timing (the reviewer assumed it matches Linux Foundation). The probe type-checks on Linux only against stubs (swift -swift-version 6 -typecheck (unverified) with scratch darwin.swift), not the real Apple APIs.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3817 subagent","f944ee1c:L3852 agent"],"by":["claude-code"]} -->

## D-33612 Crash-shield: stop and restart the full gate when the lead's branch moves under it
Decision: stop the running full gate, merge the lead's new head, and start the gate again from the beginning.
Why: batch64 landed on the lead's branch with one more fix (5ffe331cd, to the pip-audit script the gate itself uses), so the earlier gate no longer tested the merged code.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3948 agent","f944ee1c:L3958 tool","f944ee1c:L3959 agent","f944ee1c:L3964 agent"],"by":["claude-code"]} -->

## F-ci-33601 Full gate on crash-shield 7baf84789 exits 0
The full gate on `claude/v15-crash-shield` at `7baf84789` (lead `5ffe331cd` merged) exited 0 on its rerun (gate9). Swift: 4,756 tests in 815 suites, 1 known issue. Python and guard suites passed. Full gate runs took 25 to 45 min on past runs. The Compile for this sha has not started yet (waits for a free slot).

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3937 agent","f944ee1c:L4018 agent","f944ee1c:L4019 tool","f944ee1c:L4023 agent"],"by":["claude-code"]} -->

## F-crash-shield-33611 Crash-shield S1 to S6 re-check at e8582ad08: MERGE, no MUST
A Fable re-check of the S1 to S6 fixes at e8582ad08 returned MERGE with three small non-blocking nits. Regex M1 is fixed: `AmikaCore/Sources/AmikaCore/NativeCrash.swift:129` is possessive; 90 `<` characters return at once; the slowest of 300k fuzzed frames took 0.015 s. Not checked: any macOS or iOS compile or run, the UI test on a simulator, real CFRunLoop behaviour on device, CPU cost on a device.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3897 subagent"],"by":["claude-code"]} -->

## F-tools-33601 AmikaCore suites can run from a scratch copy outside the repo build folder
Run `git archive <sha> AmikaCore Shared AmikaPhone/Services AmikaPhone/Views | tar -x -C <scratch>`, then `swift test --filter …` in AmikaCore; the first build takes about 6 min. Without the AmikaPhone files in that copy, three source-reading tests fail with "file doesn't exist"; that is the copy, not the code. `aCraftedNameIsReadInNoTime` would hang rather than fail on a regex regression.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3897 subagent"],"by":["claude-code"]} -->

## F-tools-33602 A container restart during the gate's last step loses the run's exit code
On 2026-12-22 the container restarted while the full gate (check_all.sh) was on its last step (live3d springcheck). The run had no GATE EXIT line, so it was rerun from the start. The Swift tests in that run had already passed (4,756 tests, 1 known issue) but that does not count as a gate pass.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3992 agent","f944ee1c:L4006 agent","f944ee1c:L4007 agent","f944ee1c:L4011 agent"],"by":["claude-code"]} -->

## D-33613 Merge lead batch65 before the crash-shield gate, not after
Decision: merged the lead's 7704343e7 (batch65) into claude/v15-crash-shield before running the full gate, pushed as 738891ac3 with [skip ci].
Why: the lead had moved on to batch65, which changes the checkup too; a new gate and Compile were needed for the S1 fix anyway.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L4141 agent","f944ee1c:L4142 agent","f944ee1c:L4147 agent"],"by":["claude-code"]} -->

## F-ci-33602 Compile 50966845757 on 854d2c3f8: core-mac stalled, apple and release-probe green
Compile 50966845757 on claude/v15-crash-shield at 854d2c3f8: apple and release-probe passed, including all four CrashShieldUITests. core-mac failed in the AmikaCore swift test watcher with `SWIFT-TEST-STALLED no output for 150 s, 497 s into the run` (build took `SWIFT-TEST-BUILD done in 458 s`). The sampled stack was in the motion code (MotionBone.mirror.getter, MotionTypes.swift:24). Same kind of stall as F-ci-33600; not caused by the crash-shield change.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L4093 tool","f944ee1c:L4114 tool","f944ee1c:L4120 tool","f944ee1c:L4122"],"by":["claude-code"]} -->

## F-crash-shield-33612 NativeCrash cut of a long Objective-C block name dropped its method (`<hidden>`)
NativeCrash.identifier cut a long Objective-C block name inside `_block_invoke`, so FrontBoardServices frames printed as `<hidden>` in the native crash report (Compile 50966845757 showed `TEST NATIVE-CRASH-REPORT 8 FrontBoardServices <hidden>`). The test objectiveCNamesKeepTheirPartsAndSurviveASecondCut() in NativeCrashTests.swift:196 failed with `Expectation failed: (cut.hasPrefix("__92-[FBS") → false)`. Fixed: after the cut, trailing spaces and dots are removed so the cut stops just before the method's name. `swift test --filter "FreezeLog|NativeCrash|CrashShield"` then passed (73 tests in 3 suites).

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L4108 tool","f944ee1c:L4131 tool","f944ee1c:L4137 tool","f944ee1c:L4126 agent","f944ee1c:L4136 agent"],"by":["claude-code"]} -->

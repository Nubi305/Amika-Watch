---
title: Crash shield
type: findings
---
# Crash shield

## F-crash-shield-33600 breadcrumb write race (fixed)
A queued async write of the breadcrumb ring could land after a synchronous flush with an older snapshot. Fixed by routing every write through one serial queue (writeFile on that queue, clear() via queue.sync). Found by the test: "Test aHangIsRecordedWithTheSubsystemThatWasRunning() recorded an issue at CrashShieldTests.swift:290:9: Expectation failed: (BreadcrumbLog.read(run.breadcrumbs.fileURL).last?.kind → .started) == .hang".

<!-- librarian {"since":"2026-12-20","evidence":["f944ee1c:L356 tool","f944ee1c:L366 agent","f944ee1c:L374 agent","f944ee1c:L376 tool"],"by":["claude-code"]} -->

## F-crash-shield-33601 Fable review NOT YET: causes found on the uncommitted tree
Fable reviewer (L745), read-only, on the staged tree at HEAD 61a95aa; core swift tests passed 66 in 9 suites; the iPhone glue was not run.
MUST 1: PhoneHangWatch (AmikaPhone/Services/PhoneCrashShield.swift:157-177) measures systemUptime minus lastAnswer and never pauses for suspension, so each resume after more than 8 s records a hang.
Other causes: the Watch-link breadcrumb is started and never finished, so lastUnfinished blames it (AmikaPhone/Services/PhoneServices.swift:69, CrashShieldBreadcrumbs.swift:112); RunLedger treats a never-fronted launch as clean and resets the streak (CrashShieldRuns.swift:85-90); ranFor is the last written crumb and screen crumbs do not write (CrashShieldBreadcrumbs.swift:177).
Status: fixes applied at L782 to L804, not yet tested or gated.

<!-- librarian {"since":"2026-12-20","evidence":["f944ee1c:L745 subagent","f944ee1c:L782 agent","f944ee1c:L795 agent","f944ee1c:L804 agent"],"by":["claude-code"]} -->

## F-crash-shield-33602 ResilienceUITests airplane test cannot pass without a paired Mac
testHomeSaysAirplaneModeAndPublicWiFi waits for 'Airplane Mode - Amika offline', but PhoneOnlyWording.linkBanner (AmikaCore Resilience.swift:260) returns nil unless macPaired, and the test seeds no bridge URL. It failed in crash-shield Compile runs 50728165119 and 50739026996 (the full 60 s wait). The code is already in base 3faa909; not run on the base (reasoned from code, not measured). Separately, core-mac stalled once in MotionSpecTests.sheReactsWithinAQuarterSecondOfThePersonFinishing (run 50739026996; passed in 50728165119), untouched by crash-shield.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-crash-shield-33603 KSCrash 2.6.1 candidate: licence, modules, termination reasons
Checked 2026-12-21 for the crash-shield one-tap report. Tags on https://github.com/kstenerud/KSCrash.git: 2.4.0, 2.5.0, 2.5.1, 2.6.0, 2.6.1 (latest). LICENSE is MIT (Copyright 2012 Karl Stenerud). Package.swift is swift-tools-version 5.9, iOS 12 minimum. The KSCrashRecording product has no report senders; network reporting lives in KSCrashSinks. Monitors include KSCrashMonitorTypeWatchdog and KSCrashMonitorTypeTermination. The app reads previousTerminationReason after installWithConfiguration:error: (cases include Hang, Crash, Thermal, CPU, Clean, Unexplained). Every module ships a PrivacyInfo.xcprivacy.

<!-- librarian {"since":"2026-12-21","evidence":["f944ee1c:L2141 tool","f944ee1c:L2145 tool","f944ee1c:L2153 agent","f944ee1c:L2158 tool","f944ee1c:L2162 tool","f944ee1c:L2169 tool","f944ee1c:L2179 tool"],"by":["claude-code"]} -->

## F-crash-shield-33604 KSCrash 2.6.1: never deleteAllReports; no Mach or signal monitor on watchOS
KSCrash 2.6.1 kscrs_deleteAllReports (KSCrashReportStoreC.m:776-787) empties Reports, Sidecars and RunSidecars, the current run's included; the next launch then reads FirstLaunch and no memory, thermal or CPU kill is ever seen. For a self-managed store: read with report(for:), delete with deleteReport(with:) per id, then cleanupOrphanedRunSidecars() (keeps the current run). On watchOS KSCrash 2.6.1 compiles out the Mach and signal monitors (KSSystemCapabilities.h: KSCRASH_HAS_MACH/SIGNAL 0), so Swift traps, bad access and abort leave no report on the Watch; exceptions and kills still do. enableSwapCxaThrow defaults to true (experimental, process-wide); set false. Its System sidecar holds an identifierForVendor hash and the time zone. Used in Shared/NativeCrashCatcher.swift.
Why: Fable review of the native catcher, checked in KSCrash's source

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-crash-shield-33605 KSCrash forced crash reads as EXC_BREAKPOINT swift_runtime on the iPhone simulator
Compile 50880928753 on a794577e6 passed apple, release-probe and core-mac. The forced crash (an index past the end in NativeCrashCatcher.forceTestCrashIfAsked, DEBUG only) was read at the next launch as Cause: a failed safety check in the code (swift_runtime), from EXC_BREAKPOINT / SIGTRAP, with the crashing closure in the stack. The card summary read: It closed 6 s after opening.

<!-- librarian {"since":"2026-12-21","evidence":["f944ee1c:L3086 tool","f944ee1c:L3098 tool"],"by":["claude-code"]} -->

## F-crash-shield-33606 KSCrash 2.6.1 watchdog suspends all threads before it allocates
Read from the KSCrash 2.6.1 source (scratch checkout, not the repo): the Watchdog monitor's hang path suspends every thread and then allocates. A suspended thread holding the allocator's lock would freeze the app for good. Not observed on a device. Decision: the freeze probe replaces it.

<!-- librarian {"since":"2026-12-21","evidence":["f944ee1c:L3237 agent","f944ee1c:L3238 agent","f944ee1c:L3260 agent","f944ee1c:L3407 agent"],"by":["claude-code"]} -->

## F-crash-shield-33607 KSCrash backtrace capture is safe to call from the freeze probe
`ksbt_captureBacktraceFromMachThread` (KSBacktrace.c:187-212) takes an atomic try-lock, suspends only the target thread, does no malloc or lock during the unwind, and returns 0 when another capture is in flight. Read from the 2.6.1 source by the reviewer; not compiled or run.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3437 subagent","f944ee1c:L3482 subagent"],"by":["claude-code"]} -->

## F-crash-shield-33608 Freeze probe green on the iPhone simulator (Compile 50933418564)
Compile 50933418564 on `8aef0c010` (branch tip `95c69ab6e`) was green on core-mac, apple and release-probe. A forced 3 s freeze wrote a FREEZE-REPORT on the simulator, and all four CrashShieldUITests passed. Simulator only: not measured on a real iPhone, and the probe's cost is not measured.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3573 tool","f944ee1c:L3582 tool","f944ee1c:L3588 agent"],"by":["claude-code"]} -->

## F-crash-shield-33609 NativeCrash.shape's C++ template alternative backtracks exponentially on runs of `<`
In `AmikaCore/Sources/AmikaCore/NativeCrash.swift:128` the C++ alternative `(?:::~?ident|<[A-Za-z0-9_:,<>*&]*>?)+` lets a run of `<` be split between group iterations in about 2^n ways when the final `$` fails. Measured on Linux Foundation with `NativeCrash.identifier("a" + n×"<" + "!", limit: 100)`: n=14 0.03 s, n=16 0.21 s, n=18 1.5 s, n=20 9.8 s (about x2.6 per character). Fixed by making the template part possessive (`*+`); a crafted-name test now runs in 0.4 s. Also noted by the reviewer: the phone pattern in `notCode` allows only `-_.` separators, so `tel<555:123:4567>` passes `identifier`; the lowercase-run limit is 15, so camelCase or shorter glued runs pass.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3817 subagent","f944ee1c:L3826 agent","f944ee1c:L3846 tool"],"by":["claude-code"]} -->

## F-crash-shield-33610 Freeze probe's cost on a real iPhone and the launch run-loop mode are not measured
Not measured: the probe's processor cost on an iPhone; which run loop mode the launch callout runs in on iOS (it matters for `isLaunch` after the `.unwatched` restart); Apple's ICU timing (the reviewer assumed it matches Linux Foundation). The probe type-checks on Linux only against stubs (swift -swift-version 6 -typecheck (unverified) with scratch darwin.swift), not the real Apple APIs.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3817 subagent","f944ee1c:L3852 agent"],"by":["claude-code"]} -->

## F-crash-shield-33611 Crash-shield S1 to S6 re-check at e8582ad08: MERGE, no MUST
A Fable re-check of the S1 to S6 fixes at e8582ad08 returned MERGE with three small non-blocking nits. Regex M1 is fixed: `AmikaCore/Sources/AmikaCore/NativeCrash.swift:129` is possessive; 90 `<` characters return at once; the slowest of 300k fuzzed frames took 0.015 s. Not checked: any macOS or iOS compile or run, the UI test on a simulator, real CFRunLoop behaviour on device, CPU cost on a device.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3897 subagent"],"by":["claude-code"]} -->

## F-crash-shield-33612 NativeCrash cut of a long Objective-C block name dropped its method (`<hidden>`)
NativeCrash.identifier cut a long Objective-C block name inside `_block_invoke`, so FrontBoardServices frames printed as `<hidden>` in the native crash report (Compile 50966845757 showed `TEST NATIVE-CRASH-REPORT 8 FrontBoardServices <hidden>`). The test objectiveCNamesKeepTheirPartsAndSurviveASecondCut() in NativeCrashTests.swift:196 failed with `Expectation failed: (cut.hasPrefix("__92-[FBS") → false)`. Fixed: after the cut, trailing spaces and dots are removed so the cut stops just before the method's name. `swift test --filter "FreezeLog|NativeCrash|CrashShield"` then passed (73 tests in 3 suites).

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L4108 tool","f944ee1c:L4131 tool","f944ee1c:L4137 tool","f944ee1c:L4126 agent","f944ee1c:L4136 agent"],"by":["claude-code"]} -->

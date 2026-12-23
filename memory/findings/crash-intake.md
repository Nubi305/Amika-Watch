---
title: Crash intake
type: findings
---
# Crash intake

## F-crash-intake-40000 TestFlight build 23 crash: Swift executor isolation check (EXC_BREAKPOINT) in PhoneHerMind.prepareIfReady
TestFlight run 50669343849 (testflight.yml mode=crashes, asc_crashes.py) read 1 shared crash: build 23, 2026-12-20T19:13Z, iOS 27.2.1. EXC_BREAKPOINT (SIGTRAP), SIGNAL 5. Thread 1: _dispatch_assert_queue_fail <- dispatch_assert_queue <- _swift_task_checkIsolatedSwift <- swift_task_isCurrentExecutorWithFlagsImpl <- closure in closure in PhoneHerMind.prepareIfReady() (map) <- PhoneHerMind.swift:158 <- BrainMindModel.stream (BrainMindModel.swift:42) <- BrainFittingModel.stream (BrainFittingModel.swift:45). A closure isolated to an actor/queue (likely @MainActor) runs off it. Not yet fixed; the cause is read from the trace only.

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## F-crash-intake-40001 TestFlight shared crashes: App Store Connect endpoints and how the reader is run
Shared TestFlight crashes come from GET /v1/apps/{id}/betaFeedbackCrashSubmissions (unverified); each crash log comes from GET /v1/betaFeedbackCrashSubmissions/{id}/crashLog (unverified) (field `logText`). Apple's developer documentation pages for these returned 200.
Run the reader with gh api -X POST repos/Nubi305/Amika-Watch/actions/workflows/439136269/dispatches -f ref=<branch> -f 'inputs[mode]=crashes' -f 'inputs[crashes]=10' (unverified). Run 50669343849 completed success: gate and crashes jobs ran, upload, rehearsal and testers were skipped.

<!-- librarian {"since":"2026-12-20","evidence":["cd54363b:L60 tool","cd54363b:L63 agent","cd54363b:L64 tool","cd54363b:L71 agent","cd54363b:L174 agent","cd54363b:L183 tool","cd54363b:L188 tool"],"by":["claude-code"]} -->

## F-crash-intake-40002 Making and reading a test dSYM on this Linux box
`ld64.lld` is not on PATH here: `/bin/bash: line 1: ld64.lld: command not found`. It is at `/usr/lib/llvm-18/bin/ld64.lld`. Working recipe: clang -g -O0 -target arm64-apple-ios17 -c Amika.c (unverified), then /usr/lib/llvm-18/bin/ld64.lld -arch arm64 -platform_version ios 17.0 17.0 -o Amika Amika.o -e _main (unverified), then `dsymutil Amika -o Amika.dSYM`. llvm-symbolizer --obj=... <addr> (unverified) names the functions. A `dsymutil` run on a binary that ld64.lld did not link failed with `error: cannot parse the debug map for 'a.out': No such file or directory`. A real Swift dSYM has not been tried.

<!-- librarian {"since":"2026-12-20","evidence":["cd54363b:L296 tool","cd54363b:L299 agent","cd54363b:L300 tool","cd54363b:L311 tool","cd54363b:L375 tool"],"by":["claude-code"]} -->

## F-crash-intake-40003 Dry-run 50690081924: two build 23 crashes with one signature
TestFlight crashes shared on 2026-12-20, read by testflight.yml mode `crashes` (run 50690081924, completed success). Two crashes, both build 23, iPhone, OS 27.2.1, `EXC_BREAKPOINT (SIGTRAP)`, in PhoneHerMind.prepareIfReady (PhoneHerMind.swift:158, BrainMindModel.swift:42, BrainFittingModel.swift:45). Signature `17fe30940ec2` (count 2, builds 23:2). Apple's log says the run for build 23 kept no dSYM artifact, so no symbolication. Both carry a tester comment (not printed). The crash is the same one the lead tracks as F-crash-27800; crash-hunt is fixing it.

<!-- librarian {"since":"2026-12-20","evidence":["cd54363b:L470 tool","cd54363b:L480 tool"],"by":["claude-code"]} -->

## F-crash-intake-40004 No dSYM exists for any build yet, so crash frames cannot be symbolicated
Finding: the real dry-run 50691898024 on 402a5fc29 printed `symbols: as in Apple's log: run for build 23 kept no dSYM artifact` for both build-23 crashes. Symbolication waits on crash-hunt's dSYM artifacts, whose names must contain "dSYM".

<!-- librarian {"since":"2026-12-20","evidence":["cd54363b:L614 tool","cd54363b:L624 agent"],"by":["claude-code"]} -->

## F-crash-intake-40005 A timestamp inside a frame symbol leaked into the crash issue until a time-of-day scrub was added
The leak test (`test_no_device_value_reaches_the_issue_or_its_dry_run`, in .github/scripts/test_crash_formats.py) failed on its first run before any scrub change: the made-up timestamp `2026-12-19 09:41:27.33 +0000` appeared inside a frame symbol (`am(_:) at 2026-12-19 09:41:27.33 +0000`) and reached the issue body. Fixed by a time-of-day scrub in issue_scrub (crash_watch.py) and a day-only rule for timestamps. Removing the issue scrub, removing both scrubs, or removing the day-only rule each made the test fail; with everything in place it passes.

<!-- librarian {"since":"2026-12-20","evidence":["cd54363b:L689 tool","cd54363b:L695 agent","cd54363b:L714 agent","cd54363b:L715 tool","cd54363b:L720 agent"],"by":["claude-code"]} -->

## F-crash-intake-40006 Crash-watch dry-run prints the would-be issue as TFCRASH-ISSUE lines; the job log still carries device lines
The crash-watch dry-run (issues=dry-run (unverified), run 50695993018 on claude/v15-crash-intake at d8564492b) prints each would-be issue as `TFCRASH-ISSUE-TITLE` and `TFCRASH-ISSUE-BODY` lines in the job log, so the exact issue can be read before anything is posted. The job log still prints each crash's full timestamp (`when=`), `device=IPHONE` and `os=27.2.1`, and the issue body does not. Not changed; crash-intake offered to cut these to the day.

<!-- librarian {"since":"2026-12-20","evidence":["cd54363b:L738 agent","cd54363b:L739 tool","cd54363b:L744 tool","cd54363b:L754 agent"],"by":["claude-code"]} -->

## F-crash-intake-40007 Reverting the job-log line in .github/scripts/crashwatch.py to asccrashes.scrub(l) makes python3…
Reverting the job-log line in `.github/scripts/crash_watch.py` to `asc_crashes.scrub(l)` makes `python3 -m pytest -q -p no:cacheprovider test_crash_formats.py -k device_value` fail: assert 'TFCRASH-1 build=23 when=2026-12-19 device=IPHONE os=27.2.1' in 'TFCRASH-COUNT 1 newest shared crash(es)\nTFCRASH-1 build=23 when=2026-12-19T09:41:27.330Z device=IPHONE os=27.2.1...' (unverified) (1 failed). With `issue_scrub` restored it passes (25 passed in the crash-intake files).

<!-- librarian {"since":"2026-12-21","evidence":["cd54363b:L798 tool"],"by":["claude-code"]} -->

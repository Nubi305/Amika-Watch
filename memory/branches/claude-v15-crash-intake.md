---
title: Notes from branch claude/v15-crash-intake
type: branch-notes
branch: claude/v15-crash-intake
---
# Notes from branch `claude/v15-crash-intake`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-crash-intake-40000 TestFlight build 23 crash: Swift executor isolation check (EXC_BREAKPOINT) in PhoneHerMind.prepareIfReady
TestFlight run 50669343849 (testflight.yml mode=crashes, asc_crashes.py) read 1 shared crash: build 23, 2026-12-20T19:13Z, iOS 27.2.1. EXC_BREAKPOINT (SIGTRAP), SIGNAL 5. Thread 1: _dispatch_assert_queue_fail <- dispatch_assert_queue <- _swift_task_checkIsolatedSwift <- swift_task_isCurrentExecutorWithFlagsImpl <- closure in closure in PhoneHerMind.prepareIfReady() (map) <- PhoneHerMind.swift:158 <- BrainMindModel.stream (BrainMindModel.swift:42) <- BrainFittingModel.stream (BrainFittingModel.swift:45). A closure isolated to an actor/queue (likely @MainActor) runs off it. Not yet fixed; the cause is read from the trace only.

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## D-40000 Crash reader asks for tester names only to blank them, never for e-mail
Decision: `testflight.yml` mode=crashes (`asc_crashes.py`) reads the tester's first and last name only to blank them out of the comment. It never requests the tester's e-mail. It prints counts, build, time, exception and the app's frames with a TFCRASH- prefix, and scrubs addresses, IDs, IP addresses and phone numbers from the comment.
Why: the CI log is public, so nothing identifying may print (crash-intake brief); D-188 bars a third-party crash SDK.
Rejected: fetching the tester relationship with its default fields, which would bring the tester's e-mail into the response (the request was changed to `fields[betaTesters]=firstName,lastName`).

<!-- librarian {"since":"2026-12-20","evidence":["cd54363b:L115 agent","cd54363b:L117 tool","cd54363b:L122 agent"],"by":["claude-code"]} -->

## F-crash-intake-40001 TestFlight shared crashes: App Store Connect endpoints and how the reader is run
Shared TestFlight crashes come from GET /v1/apps/{id}/betaFeedbackCrashSubmissions (unverified); each crash log comes from GET /v1/betaFeedbackCrashSubmissions/{id}/crashLog (unverified) (field `logText`). Apple's developer documentation pages for these returned 200.
Run the reader with gh api -X POST repos/Nubi305/Amika-Watch/actions/workflows/439136269/dispatches -f ref=<branch> -f 'inputs[mode]=crashes' -f 'inputs[crashes]=10' (unverified). Run 50669343849 completed success: gate and crashes jobs ran, upload, rehearsal and testers were skipped.

<!-- librarian {"since":"2026-12-20","evidence":["cd54363b:L60 tool","cd54363b:L63 agent","cd54363b:L64 tool","cd54363b:L71 agent","cd54363b:L174 agent","cd54363b:L183 tool","cd54363b:L188 tool"],"by":["claude-code"]} -->

## D-40001 Crash symbols are read on Linux with llvm-symbolizer, not on a macOS runner
Decision: `crash_symbols.py` symbolicates the app's own frames on Linux with `llvm-symbolizer` against the dSYM kept by the matching TestFlight run; `atos` is used only when it is present. A frame is named only when the dSYM's UUID matches the crashed image; otherwise the line says so.
Why: the macOS runners are limited (R-011), so the agent did not add a macOS symbolication job; a tiny real dSYM plus a non-matching-UUID test shows it works end to end (agent's report).
Rejected: `atos` on a GitHub macOS runner.

<!-- librarian {"since":"2026-12-20","evidence":["cd54363b:L309 agent","cd54363b:L382 tool","cd54363b:L501 agent"],"by":["claude-code"]} -->

## D-40002 crash-watch dry-run only until someone approves opening issues
Decision: the real run 50690081924 used testflight.yml mode `crashes` as a dry-run (`crash_watch.py --issues dry-run`); no `crash` GitHub issue was opened.
Why: the agent's stated reason: opening public GitHub issues is a new outward step, so it asks first. A new workflow can only be started by hand once it is on the default branch (the agent's reading, not tested), which is why `crashes` mode carries the same code for now.
Rejected: running crash-watch with issues=apply on the worker branch.

<!-- librarian {"since":"2026-12-20","evidence":["cd54363b:L420 agent","cd54363b:L469 agent","cd54363b:L501 agent"],"by":["claude-code"]} -->

## F-crash-intake-40002 Making and reading a test dSYM on this Linux box
`ld64.lld` is not on PATH here: `/bin/bash: line 1: ld64.lld: command not found`. It is at `/usr/lib/llvm-18/bin/ld64.lld`. Working recipe: clang -g -O0 -target arm64-apple-ios17 -c Amika.c (unverified), then /usr/lib/llvm-18/bin/ld64.lld -arch arm64 -platform_version ios 17.0 17.0 -o Amika Amika.o -e _main (unverified), then `dsymutil Amika -o Amika.dSYM`. llvm-symbolizer --obj=... <addr> (unverified) names the functions. A `dsymutil` run on a binary that ld64.lld did not link failed with `error: cannot parse the debug map for 'a.out': No such file or directory`. A real Swift dSYM has not been tried.

<!-- librarian {"since":"2026-12-20","evidence":["cd54363b:L296 tool","cd54363b:L299 agent","cd54363b:L300 tool","cd54363b:L311 tool","cd54363b:L375 tool"],"by":["claude-code"]} -->

## F-crash-intake-40003 Dry-run 50690081924: two build 23 crashes with one signature
TestFlight crashes shared on 2026-12-20, read by testflight.yml mode `crashes` (run 50690081924, completed success). Two crashes, both build 23, iPhone, OS 27.2.1, `EXC_BREAKPOINT (SIGTRAP)`, in PhoneHerMind.prepareIfReady (PhoneHerMind.swift:158, BrainMindModel.swift:42, BrainFittingModel.swift:45). Signature `17fe30940ec2` (count 2, builds 23:2). Apple's log says the run for build 23 kept no dSYM artifact, so no symbolication. Both carry a tester comment (not printed). The crash is the same one the lead tracks as F-crash-27800; crash-hunt is fixing it.

<!-- librarian {"since":"2026-12-20","evidence":["cd54363b:L470 tool","cd54363b:L480 tool"],"by":["claude-code"]} -->

## D-40003 Crash issue titles lead with a kind tag
Decision: every crash signature gets a kind tag that leads the issue title: Swift isolation trap, memory kill (the issue says there is no stack), watchdog, bad access, Swift runtime failure, C++/ObjC exception, or other.
Why: the lead's round 3 request, sent as a cross-session message to crash-intake.

<!-- librarian {"since":"2026-12-20","evidence":["cd54363b:L511 agent","cd54363b:L549 agent","cd54363b:L550 agent","cd54363b:L624 agent"],"by":["claude-code"]} -->

## D-40004 Memory-kill reports: only Amika's own entry is read
Decision: the crash reader takes iOS memory-kill (Jetsam) reports but reads only Amika's own entry, and no other app is named in the output.
Why: a Jetsam report lists every app on the phone; tests check that the device name, e-mail, incident id and tester's words never reach the output.

<!-- librarian {"since":"2026-12-20","evidence":["cd54363b:L533 agent","cd54363b:L543 agent","cd54363b:L624 agent"],"by":["claude-code"]} -->

## D-40005 pymobiledevice3 is a separate GPL tool; ask before installing on the Mac
Decision: the crash doc points to `pymobiledevice3 crash pull` as a separate tool run at the Mac with the iPhone on USB. Its code is never copied, and the person is asked before anything is installed on their Mac. Nothing was installed.
Why: the lead's message: it is GPL-3.0, so run it as a separate tool and never copy its code; ask the person before anything is installed on their Mac.

<!-- librarian {"since":"2026-12-20","evidence":["cd54363b:L507 tool","cd54363b:L576 agent","cd54363b:L624 agent"],"by":["claude-code"]} -->

## F-build-40000 check_all.sh quick takes about 3 min 20 s in background
Finding: `.github/scripts/check_all.sh quick` run in the background exited 0 on 402a5fc29. Script tests: `742 passed, 1 skipped in 165.46s`; the full run ended `GATE_EXIT=0` after about 200 s of pytest.

<!-- librarian {"since":"2026-12-20","evidence":["cd54363b:L599 tool","cd54363b:L605 tool"],"by":["claude-code"]} -->

## F-crash-intake-40004 No dSYM exists for any build yet, so crash frames cannot be symbolicated
Finding: the real dry-run 50691898024 on 402a5fc29 printed `symbols: as in Apple's log: run for build 23 kept no dSYM artifact` for both build-23 crashes. Symbolication waits on crash-hunt's dSYM artifacts, whose names must contain "dSYM".

<!-- librarian {"since":"2026-12-20","evidence":["cd54363b:L614 tool","cd54363b:L624 agent"],"by":["claude-code"]} -->

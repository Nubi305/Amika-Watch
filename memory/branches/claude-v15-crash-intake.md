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

## D-40006 Crash issues hold only an allow-list, never device data
Decision: a crash issue body holds only the crash signature, its kind tag, the crashed thread's top frames, each build with its version and count, and the first and last day. Team ids, serials, incident and vendor ids, UDIDs, device family, OS version, exception codes, full timestamps and tester comment counts are left out. Issue text also gets a scrub for team-id and serial shapes, hex ids of 12+ characters and times of day. The hidden marker stores one hash per crash, not timestamps.
Why: the lead's instruction: the issue holds nothing from the device, "only the signature, symbolicated top frames, build and version, count, and first/last day"; issues are public for good.
Rejected: keeping device family and OS version in the issue (dropped to match the list; crash-intake flagged this as lost context).

<!-- librarian {"since":"2026-12-20","evidence":["cd54363b:L646 tool","cd54363b:L650 agent","cd54363b:L661 agent","cd54363b:L696 agent","cd54363b:L702 agent","cd54363b:L754 agent"],"by":["claude-code"]} -->

## F-crash-intake-40005 A timestamp inside a frame symbol leaked into the crash issue until a time-of-day scrub was added
The leak test (`test_no_device_value_reaches_the_issue_or_its_dry_run`, in .github/scripts/test_crash_formats.py) failed on its first run before any scrub change: the made-up timestamp `2026-12-19 09:41:27.33 +0000` appeared inside a frame symbol (`am(_:) at 2026-12-19 09:41:27.33 +0000`) and reached the issue body. Fixed by a time-of-day scrub in issue_scrub (crash_watch.py) and a day-only rule for timestamps. Removing the issue scrub, removing both scrubs, or removing the day-only rule each made the test fail; with everything in place it passes.

<!-- librarian {"since":"2026-12-20","evidence":["cd54363b:L689 tool","cd54363b:L695 agent","cd54363b:L714 agent","cd54363b:L715 tool","cd54363b:L720 agent"],"by":["claude-code"]} -->

## F-crash-intake-40006 Crash-watch dry-run prints the would-be issue as TFCRASH-ISSUE lines; the job log still carries device lines
The crash-watch dry-run (issues=dry-run (unverified), run 50695993018 on claude/v15-crash-intake at d8564492b) prints each would-be issue as `TFCRASH-ISSUE-TITLE` and `TFCRASH-ISSUE-BODY` lines in the job log, so the exact issue can be read before anything is posted. The job log still prints each crash's full timestamp (`when=`), `device=IPHONE` and `os=27.2.1`, and the issue body does not. Not changed; crash-intake offered to cut these to the day.

<!-- librarian {"since":"2026-12-20","evidence":["cd54363b:L738 agent","cd54363b:L739 tool","cd54363b:L744 tool","cd54363b:L754 agent"],"by":["claude-code"]} -->

## D-40007 The crash issue body keeps the device model family and the iOS/watchOS version (e.g
Decision: the crash issue body keeps the device model family and the iOS/watchOS version (e.g. `IPHONE iOS 27.2.1`), nothing finer. The job log lines get the same day-only scrub (`issue_scrub`) as the issue, with no time of day.
Why: the lead ruled that CI logs are public, so the job's own log lines get the same scrub as the issue; the device family and OS version are generic and needed to reproduce.
Rejected: keeping frame addresses out (the lead kept them: they are ASLR offsets, not identifying).

<!-- librarian {"since":"2026-12-21","evidence":["cd54363b:L778 tool","cd54363b:L790 agent"],"by":["claude-code"]} -->

## F-crash-intake-40007 Reverting the job-log line in .github/scripts/crashwatch.py to asccrashes.scrub(l) makes python3…
Reverting the job-log line in `.github/scripts/crash_watch.py` to `asc_crashes.scrub(l)` makes `python3 -m pytest -q -p no:cacheprovider test_crash_formats.py -k device_value` fail: assert 'TFCRASH-1 build=23 when=2026-12-19 device=IPHONE os=27.2.1' in 'TFCRASH-COUNT 1 newest shared crash(es)\nTFCRASH-1 build=23 when=2026-12-19T09:41:27.330Z device=IPHONE os=27.2.1...' (unverified) (1 failed). With `issue_scrub` restored it passes (25 passed in the crash-intake files).

<!-- librarian {"since":"2026-12-21","evidence":["cd54363b:L798 tool"],"by":["claude-code"]} -->

## D-40008 Every field the crash reader prints must match an allow-shape (exception, signal, codes, OS line,…
Decision: every field the crash reader prints must match an allow-shape (exception, signal, codes, OS line, image, symbol); anything else is replaced by fixed words. A termination reason prints only namespace and code; an exception reason prints only its class name plus '(its message is not printed)'. The tester's comment is printed only as 'comment: the tester added one (not printed)' or 'comment: none'.
Why: the lead's review-58 said NOT YET on f2ccd268c ('Lead: review-58 (Fable) on crash-intake f2ccd268c says NOT YET. Fix these as round 6'), so free text from crash logs could reach the public job log and issues.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["cd54363b:L889 tool","cd54363b:L1184 agent"],"by":["claude-code"]} -->

## D-40009 MAXOPENS = 3 in crashwatch.py
Decision: MAX_OPENS = 3 in crash_watch.py. Further new signatures are listed in the log as 'TFCRASH-ISSUE held' and opened on a later run.
Why: the lead's round 6 item M3 ('at most 3 new issues a run').
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["cd54363b:L1184 agent"],"by":["claude-code"]} -->

## D-40010 An existing issue is read as crash-watch's only when its user.login is github-actions[bot]
Decision: an existing issue is read as crash-watch's only when its user.login is github-actions[bot]. Each state entry in the issue is shape-checked on read; a bad one is dropped.
Why: the lead's review S3: 'Adopt only issues the bot wrote, and validate state on read.'
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["cd54363b:L889 tool","cd54363b:L1184 agent"],"by":["claude-code"]} -->

## D-40011 testflight.yml with mode 'crashes' uses concurrency group 'testflight-crashes' (cancel-in-progress…
Decision: testflight.yml with mode 'crashes' uses concurrency group 'testflight-crashes' (cancel-in-progress false); other modes keep 'testflight'.
Why: the workflow comment states it: 'Reading crashes touches no build or upload: its own group, so it never waits on (or holds up) an upload.' (lead's S7).
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["cd54363b:L1101 agent","cd54363b:L1184 agent"],"by":["claude-code"]} -->

## D-40012 The stored crash id is a hash of the App Store Connect submission id
Decision: the stored crash id is a hash of the App Store Connect submission id. It does not change with createdDate, and the build is checked once when the report is made.
Why: the lead's round 6 items M2 (time from the mark) and S1 (build checked once).
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["cd54363b:L1184 agent"],"by":["claude-code"]} -->

## F-merge-40000 Git merge --no-edit 26b92e056 with a modified memory/.records.jsonl
Tried: git merge --no-edit 26b92e056 with a modified memory/.records.jsonl. Error: 'error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl Please commit your changes or stash them before you merge. Aborting'. Worked: commit memory/ first ('crash-intake: librarian notes [skip ci]'), then merge.

<!-- librarian {"since":"2026-12-21","evidence":["cd54363b:L894 tool","cd54363b:L898 agent"],"by":["claude-code"]} -->

## F-tests-40000 Fake issues without a user field
Tried: fake issues without a user field. Once crash-watch adopts only bot-written issues, the known-signature and close tests failed with 'AssertionError: assert 'open' == 'closed'' and 'AssertionError: assert 'closed' == 'open''. Worked: the fake sets user {login: github-actions[bot]} (sed on test_crash_watch.py). Also fake submission ids must be unique per build, since the mark is a hash of the submission id.

<!-- librarian {"since":"2026-12-21","evidence":["cd54363b:L1011 tool","cd54363b:L1015 agent","cd54363b:L1021 agent","cd54363b:L1042 agent"],"by":["claude-code"]} -->

## F-tests-40001 Method: a script (scratchpad mutate.py) removes one guard line at a time from asccrashes.py or…
Method: a script (scratchpad mutate.py) removes one guard line at a time from asc_crashes.py or crash_watch.py, runs the four crash test files, and counts a survivor when all pass. Result on a2066e88f: 26 guards, 0 survivors (every guard bites). Files are restored with git after each run.

<!-- librarian {"since":"2026-12-21","evidence":["cd54363b:L1118 agent","cd54363b:L1124 tool","cd54363b:L1129 agent"],"by":["claude-code"]} -->

## F-tools-40000 A heredoc replacement writing r"/\x01/<name" into crashwatch.py
Tried: a heredoc replacement writing r"/\x01/<name>" into crash_watch.py. The file then held a raw 0x01 byte in the regex group, and the test output was wrong. Worked: write r"/\\1/<name>" and check with grep -nP '[\x01-\x08]' on the files before running tests.

<!-- librarian {"since":"2026-12-21","evidence":["cd54363b:L966 agent","cd54363b:L971 tool","cd54363b:L974 agent"],"by":["claude-code"]} -->

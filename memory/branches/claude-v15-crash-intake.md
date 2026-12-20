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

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

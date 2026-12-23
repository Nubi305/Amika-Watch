---
title: Notes from branch claude/v15-awake-2
type: branch-notes
branch: claude/v15-awake-2
---
# Notes from branch `claude/v15-awake-2`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-84900 awake-2 step 1: leave-time nudges planned with the app closed, from the last place seen
Decision: leave-time nudges are planned again at each background wake from the last place the iPhone saw the person at (LeaveAway). A nudge says when that place is old. Nothing is withdrawn for a missing fix.
Why: not stated beyond the brief docs/briefs/awake-2.md step 1.

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L141 agent","a3106984:L152 agent","a3106984:L224 agent"],"by":["claude-code"]} -->

## D-84901 awake-2 step 2: wakes when they move use significant-change and visits only, off by default
Decision: the wakes-when-they-move switch uses iOS significant-change and visits only, and is off by default. The app starts no continuous location updates and holds no background location session; a test pins this by source. PlaceReminders.whyAlways now reads MoveWakes.whyAlways, one sentence for both uses.
Why: not stated beyond the awake-2 brief's rule against continuous location.

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L266 agent","a3106984:L283 agent","a3106984:L295 agent"],"by":["claude-code"]} -->

## D-84902 awake-2 step 3: home and work learned from visits, kept on the device
Decision: home is the place slept at on 3 of the last 14 nights; work is a place spent 3 of the last 14 weekdays at. Kept on the device only in PrivateFiles.whereabouts, for at most a fixed number of places; Settings shows the learned places with use, not, and forget choices, and never shows a coordinate.
Why: the thresholds are from the awake-2 step 3 code comment; the privacy reason is not stated.

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L309 agent","a3106984:L322 agent","a3106984:L333 agent","a3106984:L337 tool"],"by":["claude-code"]} -->

## F-build-84900 Editing a Swift test file during a Linux build fails the build
Editing AmikaCore/Tests/AmikaCoreTests/AwakeWiringTests.swift while `swift build --build-tests` ran failed it with: error: input file '/home/user/Amika-Watch/AmikaCore/Tests/AmikaCoreTests/AwakeWiringTests.swift' was modified during the build. Fix: do not edit test files while a build runs; rebuild and run `swift test` again after the edit.

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L209 tool","a3106984:L216 agent"],"by":["claude-code"]} -->

## F-build-84901 The awake-2 200-day simulation was too slow until events were precomputed
The AwakeSim test (AmikaCore, `swift test --filter "AwakeSim"`) first rebuilt every made-up event at every wake; the foreground run was moved to the background after running for 600s. Precomputing each event once and finding a person's position by binary search brought the 200-day test to about 6 s.

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L407 tool","a3106984:L419 agent","a3106984:L434 agent","a3106984:L435 tool"],"by":["claude-code"]} -->

## F-tools-84900 Apple's developer documentation can be read over curl on this PC
curl to https://developer.apple.com/tutorials/data/documentation/ plus a path ending .json returned 200 for corelocation/cllocationmanager/requestlocation() and corelocation/handling-location-updates-in-the-background, and 404 for corelocation/using-the-significant-change-location-service and corelocation/using-the-visits-location-service. Parse the JSON with a script in its own directory, not run from the download folder.

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L183 tool","a3106984:L197 tool","a3106984:L201 tool"],"by":["claude-code"]} -->

## D-84903 awake-2 step 4: her leave lines are written ahead and posted at a wake only while their facts hold
Decision: the app in front and the nightly task (PhoneLeaveTime.writeAhead via MemoryNightTask) write her leave lines ahead for events with an address starting within 36 hours; a background wake only reads one and posts it if its facts still hold. Nothing is written or posted in a care episode. Lines are kept in PrivateFiles.keptLines (out of backups), and Delete All removes the file.
Why: docs/briefs/awake-2.md step 4, so a wake with the app closed has a line to post (L548). Not built on a Mac; focused tests pass on Linux.

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L530 agent","a3106984:L536 agent","a3106984:L548 agent","a3106984:L600 agent"],"by":["claude-code"]} -->

## D-84904 awake-2 step 5: On my way and 10 more minutes answer the leave nudge without opening the app
Decision: the leave nudge gets two answers, On my way and 10 more minutes, on the Lock Screen and the Watch's mirror, routed through NotificationRouter the same way habits' Done is. On my way withdraws what is pending for that event. An answer tapped while a re-plan pass runs stands: a nudge that pass books for that event after On my way is withdrawn.
Why: the answer tapped during the pass would otherwise be undone by it (L651 to L652).

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L641 agent","a3106984:L651 agent","a3106984:L652 agent","a3106984:L661 agent"],"by":["claude-code"]} -->

## F-build-84902 Swift Testing #require fails on a mutating call on $0 inside a closure
Tried: try #require(V.leaveBody(...)) (unverified) style calls in KeptLinesTests.swift, where the call is a mutating member on the closure argument $0. swift test failed with: macro expansion #require:2:6: error: cannot use mutating member on immutable value: '$0' is immutable (rc=1, L570). Worked: assign the mutating call to a let first, then #require that let (L577); the focused suites then passed (117 tests in 17 suites, L594).

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L570 tool","a3106984:L577 agent","a3106984:L594 tool"],"by":["claude-code"]} -->

## F-tests-84900 ProactiveGate duplicate check does not hold a same leave nudge a week apart
A weekly leave nudge with the same fingerprint, 7 days after last week's, passes the gate (decision .pass). The test expecting .skip(.duplicate) failed: Expectation failed at ProactiveGateTests.swift:129 (L578). The duplicate rule only applies inside Self.repeatWindow. Worked: the test uses this week's nudge a few minutes earlier (17:15 instead of 17:20), which is the real repeat case (L590, L594).

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L578 tool","a3106984:L583 tool","a3106984:L589 agent","a3106984:L590 agent"],"by":["claude-code"]} -->

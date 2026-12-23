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

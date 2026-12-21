---
title: Notes from branch claude/v15-float
type: branch-notes
branch: claude/v15-float
---
# Notes from branch `claude/v15-float`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-92700 Float: her PiP window renders the rig/drawn body at 15/5 fps; a switch, a one-time offer, come with me
Her window over the iPhone's screen is AVPictureInPictureController with an AVSampleBufferDisplayLayer (AmikaPhone/Float). Frames: FloatRenderer draws AliveDirectorBox + BodySprites (pack rig body and clips) or BodyCanvas (drawn body), framing .full, 300x400 px, via ImageRenderer into CVPixelBuffers. Logic in AmikaCore FloatLife.swift (tested on Linux): 15 fps lively, 5 calm (care, asleep 23-6, Low Power, serious heat), paused on critical heat or memory low (60 s); FloatStroll walks within +-0.18 of the window width and back, stops in care. Switch FloatSwitch.key amika.float.enabled (off by default), Home's offer once (amika.float.offered; hidden in UI tests unless -AmikaUITestFloatOffer), 'come with me' is a closed set of whole sayings after the crisis backstop. Closing the window turns the switch off; the return button and the app coming back do not. Not done: the pack's painted full-body sprite player in the window, a walk clip (none exists), spoken 'come with me', steps 3-4 (bubble/wave/voice/Live Activity).
Why: docs/briefs/float.md steps 1-2; PiP is the only way iOS lets an app draw over other apps

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-float-92700 iOS draws over other apps only through Picture in Picture
The brief (docs/briefs/float.md) says no app may draw over the Home Screen or other apps except through Picture in Picture. Her float uses AVPictureInPictureController with an AVSampleBufferDisplayLayer content source (iOS 15+). Not measured on a device: whether iOS starts the window on its own when the app is left.

<!-- librarian {"since":"2026-12-21","evidence":["383d3e74:L42 tool"],"by":["claude-code"]} -->

## F-gate-92700 live3d springcheck's own .build goes stale across a merge that adds AmikaCore files
After merging lead 26b92e056 (it adds AmikaCore/Sources/AmikaCore/WholeNumber.swift), check_all's live3d springcheck step failed with 'cannot find WholeNumber in scope' in Recap.swift and MorningDay.swift, while AmikaCore's own swift test passed (4415 tests). swift_build_fresh.py freshens only AmikaCore's build folder. Removing tools/live3d/springcheck/.build and running swift test there again passed (19 tests). Fix to try when it recurs: rm -rf tools/live3d/springcheck/.build before the step after a merge.

<!-- librarian {"since":"2026-12-21","evidence":[],"missed":["2026-12-21 known_failure"],"by":["agent"]} -->

## D-92701 Float frame loop is a one-shot main run-loop Timer, not a sleeping Task
Decision: her Picture in Picture frame loop is a one-shot `Timer` on the main run loop, re-armed after each frame (schedule(after:) (unverified), `wake()`), in AmikaPhone/Float/FloatWindow.swift (00813fa).
Why: the lead's crash lint asked for a timer-driven loop instead of a sleeping render thread; after the change `lint_crash` reported 0 outside the allow-list.

<!-- librarian {"since":"2026-12-21","evidence":["383d3e74:L634 tool","383d3e74:L673 agent","383d3e74:L688 agent"],"by":["claude-code"]} -->

## F-tools-92700 Merging with uncommitted changes in memory/.records.jsonl is refused
`git merge --no-edit 26b92e056` failed with "Please commit your changes or stash them before you merge. Aborting" (memory/.records.jsonl was modified). Fix that worked: `git stash -q`, merge, resolve conflicts, commit, then git stash apply -q <sha> (unverified) to restore the uncommitted notes.

<!-- librarian {"since":"2026-12-21","evidence":["383d3e74:L645 tool","383d3e74:L648 agent","383d3e74:L674 agent"],"by":["claude-code"]} -->

## R-92700 Render threads: no sleeping thread; use a timer-driven loop (lead's crash lint)
Lead, as relayed in a cross-session message: "A render thread that sleeps needs an ALLOWED entry with why it can't hang main, like MainStallWatch's, so prefer a CADisplayLink- or timer-driven loop." The crash lint (`.github/scripts/lint_crash.py`) must stay at 0 on worker code.

<!-- librarian {"since":"2026-12-21","evidence":["383d3e74:L634 tool"],"by":["claude-code"]} -->

## F-float-92701 UI tests: a UserDefaults value given as a launch argument outranks what the app writes
Compile 50744074219: FloatUITests launched with -amika.float.enabled NO; tapping Let her out called UserDefaults.set(true) but the probe still read off (the argument domain outranks the app's domain), and @AppStorage on the offer never saw Not now. Use a reset flag the app acts on (-AmikaUITestFloatReset removes the keys) when a test needs the app to change the value; launch-argument defaults only for values the test never expects to change.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

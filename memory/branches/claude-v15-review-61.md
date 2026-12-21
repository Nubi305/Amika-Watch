---
title: Notes from branch claude/v15-review-61
type: branch-notes
branch: claude/v15-review-61
---
# Notes from branch `claude/v15-review-61`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-apps-64700 Apple Picture in Picture and App Review text for non-video content
Fetched by a web-fetch subagent (not verified by a second source): Apple's PiP article says 'Only begin PiP playback in response to user interaction and never programmatically. The App Store review team rejects apps that fail to follow this requirement.' App Review guideline 2.5.4 says 'Multitasking apps may only use background services for their intended purposes: VoIP, audio playback, location, task completion, local notifications, etc.' The AVPictureInPictureController abstract calls PiP 'playback of video'. Not checked: the auto-start property page (the URL typed with `avpictureincontroller` returned 404; the class path is documentation/avkit/avpictureinpicturecontroller). Whether a companion counts as video, and whether a hidden inline layer that triggers auto-start is rejected, is guesswork.

<!-- librarian {"since":"2026-12-21","evidence":["929dede7:L138 subagent","929dede7:L149 agent"],"by":["claude-code"]} -->

## F-float-64700 review-61 verdict on claude/v15-float (second pass at 3ca43d2b9: NOT YET)
Verdict history for claude/v15-float (float window, steps 1-6).
First pass at 813a3015f: NOT YET with three MUSTs: (1) a late flag clears the bubble but not her voice (AmikaPhone/Float/FloatWindow.swift:182-186); (2) a paused window keeps its last frame and bubble (:154-155; memoryLow :212-216 releases the pool but does not flush the layer); (3) wake() (:140-143) checks only the switch, so frames run on every tab and in the background (AmikaPhoneApp.swift:79 handles only .active). SHOULDs: wall-clock cadence (FloatLife.swift:83-85); FloatLines.pending() takes every pending notification (FloatWindow.swift:280-295).
Second pass at 3ca43d2b9: the three MUSTs are fixed by reading (hush in tick, clear() before due, FloatRun.runs gates loop and wake, care read at most every 10 s). Ran: swift test --filter Float 25 tests in 5 suites pass; lint_crash.py exit 0; seven rule-off mutations each fail a test. Not run: iPhone unit and UI tests (macOS only); no device.
Still blocking: MUST 1 no green Compile on the head (only run 50744074219 on 969596814 failed at apple, step Probe; fix 36e66f5). MUST 2: a stale 'come with me' can start Picture in Picture later: tryStart is retried only from tick (FloatWindow.swift:265) and FloatStartWait.outcome returns .start whenever the system says possible, however old the ask (FloatLife.swift:607-610); Chat's sendTyped() (ChatStatusBar.swift:113, 120) leaves the ask waiting. Fix: start only inside the 4 s wait; give up with the line when the loop is n…

<!-- librarian {"since":"2026-12-21","updated":"2026-12-21","evidence":["929dede7:L90 tool","929dede7:L118 tool","929dede7:L122 tool","929dede7:L146 tool","929dede7:L175 tool","929dede7:L184 tool","929dede7:L199 agent","929dede7:L210 tool","929dede7:L218 tool","929dede7:L231 agent"],"by":["claude-code"]} -->

## F-tools-64700 Web-fetch summary of the App Review Guidelines page is unreliable
A web-fetch subagent returned only about the first 40k of the page's 114k characters verbatim; the rest was a model summary. The summary wrongly said guidelines 2.5.4 and 2.5.1 were 'not on the page', though the verbatim text contains both. Check any quote against the verbatim text before relying on it.

<!-- librarian {"since":"2026-12-21","evidence":["929dede7:L138 subagent"],"by":["claude-code"]} -->

## F-float-64701 float FloatUITests probe reset: launch-argument defaults outrank the app's writes
The FloatUITests probe on Compile 50744074219 (claude/v15-float at 969596814) failed at the apple job, step 'Probe'. Launch-argument defaults outranked the app's own writes to the float switch, so the test saw the wrong state. Fix in 36e66f5: the test clears the switch with the launch argument `-AmikaUITestFloatReset` instead. Only the core Float tests (25 tests in 5 suites) have run on the fixed head; the iPhone UI probe has not run on it.

<!-- librarian {"since":"2026-12-21","evidence":["929dede7:L175 tool","929dede7:L231 agent"],"by":["claude-code"]} -->

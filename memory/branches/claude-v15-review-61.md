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

## F-float-64700 review-61 verdict on claude/v15-float at 813a3015f: NOT YET
Read-only review of claude/v15-float (steps 1-5 over lead 26b92e056). Three MUSTs: (1) a late flag clears the bubble but not her voice: AmikaPhone/Float/FloatWindow.swift:182-186 starts an utterance and nothing in AmikaPhone/Float/ calls stopSpeaking; (2) a paused window (nil rate: critical heat, or 60 s after a memory warning) keeps its last frame with the bubble, FloatWindow.swift:154-155; memoryLow() :212-216 releases the pool but does not flush the layer; (3) wake() (:140-143) checks only the switch, the app handles only .active (AmikaPhoneApp.swift:79), so frames run at 5 fps on every tab and in the background. SHOULDs: wall-clock cadence (FloatLife.swift:83-85: after the clock is set back 10 min, 0 frames in 60 s); FloatLines.pending() takes every pending notification (FloatWindow.swift:280-295). Ran: swift test --filter Float in AmikaCore, 18 tests in 4 suites pass; four mutations (care passes lines, care keeps bubble, care not still, crisis screen off) each failed a test. Not run: FloatRendererTests, FloatSwitchTests, FloatUITests (macOS only). Compile 50744074219 on 969596814 (steps 1-2): core-mac and release-probe green, apple in progress at 07:51 UTC; no run on 813a3015f.

<!-- librarian {"since":"2026-12-21","evidence":["929dede7:L149 agent","929dede7:L103 tool","929dede7:L111 tool","929dede7:L84 agent","929dede7:L90 tool","929dede7:L118 tool","929dede7:L122 tool","929dede7:L146 tool"],"by":["claude-code"]} -->

## F-tools-64700 Web-fetch summary of the App Review Guidelines page is unreliable
A web-fetch subagent returned only about the first 40k of the page's 114k characters verbatim; the rest was a model summary. The summary wrongly said guidelines 2.5.4 and 2.5.1 were 'not on the page', though the verbatim text contains both. Check any quote against the verbatim text before relying on it.

<!-- librarian {"since":"2026-12-21","evidence":["929dede7:L138 subagent"],"by":["claude-code"]} -->

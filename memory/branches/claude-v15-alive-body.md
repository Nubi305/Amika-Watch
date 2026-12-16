---
title: Notes from branch claude/v15-alive-body
type: branch-notes
branch: claude/v15-alive-body
---
# Notes from branch `claude/v15-alive-body`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-2700 Her full body is one AmikaCore vector scene drawn by every player and the snapshot SVG
alive-body step 1: AmikaCore builds her full body as a VScene (VectorScene.swift, BodyFigure.swift: the bust face from Shared/AmikaFace.swift ported shape for shape, same 100-unit head space and PetPalette, on a 240x480 body). AliveDirector holds a BodyLife and puts a BodyPose in every AliveFrame (breath, weight shifts, fidgets in idle/happy/waiting only, morning stretch, sleepy late night via AliveConditions.hour, lean-in while listening, attend(x:y:at:) for touch, AliveConditions.care for a flagged turn). Shared/AliveBodyView.swift draws the same scene in a Canvas at 60 fps behind FullBodySwitch (key amika.fullBody.enabled, off by default until the person's verdict). Snapshot test compares Fixtures/alive-body-rest.svg within 0.05; the preview PNG docs/previews/alive-body-step1.png is a Chromium render of that SVG. Rejected: overlaying the existing SwiftUI AmikaDrawing head on a body (could not be rendered on Linux, so the preview would not be what ships). The bust (AmikaAvatar) is unchanged when the switch is off.
Why: So the preview image is exactly what the apps draw, and pose, framing and care rules are tested on Linux

<!-- librarian {"since":"2026-12-16","evidence":[],"by":["agent"]} -->

## F-tests-2700 restSnapshotMatchesTheCommittedOne fails after each body drawing change until the fixture is rewritten
After any change to the body drawing, `restSnapshotMatchesTheCommittedOne` fails (AliveBodyTests.swift:230, Expectation failed: (Self → AliveBodyTests).sameWithin(...) (unverified)). Worked: write the SVG with AMIKA_BODY_PREVIEW=<path> (unverified) set, copy it over `AmikaCore/Tests/AmikaCoreTests/Fixtures/alive-body-rest.svg`, then rerun `swift test --filter AliveBodyTests`.

<!-- librarian {"since":"2026-12-16","evidence":["f14b39fe:L256 tool","f14b39fe:L293 tool"],"by":["claude-code"]} -->

## F-tests-2701 Editing sources while check_all runs makes that gate run invalid
An AmikaCore source edit made while `bash .github/scripts/check_all.sh` was running made that run invalid. Fix: stop the run (TaskStop on task b9p1f03vf), run the targeted tests, then start a clean gate run.

<!-- librarian {"since":"2026-12-16","evidence":["f14b39fe:L470 tool","f14b39fe:L476 agent","f14b39fe:L477 agent"],"by":["claude-code"]} -->

## F-tools-2700 `swift test --filter "Alive body"` runs no tests; filter by the type name
Tried: `swift test --filter "Alive body"` (the suite's display name with a space). Result: `Test run with 0 tests in 0 suites passed after 0.001 seconds.` Worked: `swift test --filter AliveBodyTests` (type name) ran the suite.

<!-- librarian {"since":"2026-12-16","evidence":["f14b39fe:L217 tool","f14b39fe:L226 tool"],"by":["claude-code"]} -->

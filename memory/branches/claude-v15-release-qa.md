---
title: Notes from branch claude/v15-release-qa
type: branch-notes
branch: claude/v15-release-qa
---
# Notes from branch `claude/v15-release-qa`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-art-46400 Batch64 (`6cfb9de28`) still draws the built-in character on several surfaces
Safe Mode Home in Compile 50945166446 shows the drawn character. The drawing is still in Shared/AliveBodyView.swift (BodyCanvas, lines 103-105 and 309), AmikaPhone/Float/FloatRenderer.swift:42-44, Shared/AmikaFace.swift, the Watch views and the Live Activity. The one-look removal is not in batch64.

<!-- librarian {"since":"2026-12-22","evidence":["2e1aa9dc:L136 tool","2e1aa9dc:L244 agent","2e1aa9dc:L245 tool","2e1aa9dc:L229 tool"],"by":["claude-code"]} -->

## F-ship-46400 Release-QA HOLD on batch64 (`6cfb9de28`)
Verdict HOLD. Reasons: drawn character on screen (R-27806); no product bar run on this commit (Stability 50947221124 ran on crash-storm `52da20afe`); only 5 iPhone light default-size screenshots, none of Watch, widgets, Lock Screen, floating window, setup, dark or large text; release build not compiled on this commit. Passed: Compile 50945166446 green on core-mac, apple and release-probe; 4 of 4 CrashShield UI tests; core-mac 4745 tests in 816 suites with 1 known issue (aCasualAskWithNoSubjectIsAKnownGap). Not measured: real devices, the Watch's crash cause, memory, heat, freeze-probe battery.

<!-- librarian {"since":"2026-12-22","evidence":["2e1aa9dc:L255 agent","2e1aa9dc:L258 agent","2e1aa9dc:L207 agent","2e1aa9dc:L209 tool","2e1aa9dc:L220 agent"],"by":["claude-code"]} -->

## F-ship-46401 Crash-shield freeze probe stops the main thread at launch in the CI simulator
In the freeze test's Debug CI simulator run, launch stopped the main thread 1.60 s (EKEventStore and CLLocationManager made inside AmikaPhoneApp.init) and the first screen 2.90 s; 41 stops of 0.25 s or more, 30.3 s in all. The first-screen stop is over the 2 s report line, so an ordinary launch could file a hang report on a real phone. Not measured on a phone.

<!-- librarian {"since":"2026-12-22","evidence":["2e1aa9dc:L238 tool","2e1aa9dc:L237 agent","2e1aa9dc:L168 tool"],"by":["claude-code"]} -->

## F-tools-46400 Read CI screenshots: fetch job logs and decode them with screens_from_log.py
Run gh api repos/nubi305/amika-watch/actions/jobs/<id>/logs > <file> (unverified) for a finished job, then python3 .github/scripts/screens_from_log.py <file> <outdir> (unverified); it decodes the SCREENSHOT-BEGIN/END base64 blocks into .jpg files. Batch64's apple job yielded 5 screenshots. Job logs exist only after the job finishes.

<!-- librarian {"since":"2026-12-22","evidence":["2e1aa9dc:L52 agent","2e1aa9dc:L53 tool","2e1aa9dc:L96 tool","2e1aa9dc:L207 agent","2e1aa9dc:L209 tool"],"by":["claude-code"]} -->

## F-tools-46401 Release rules and briefs live on batch52, not in every worker's notes
node .context-librarian/cli.mjs show R-27806 R-27807 (unverified) and `search` found no entry in this worker's notes ("no entry R-27807"). The texts are in memory/branches/claude-v15-batch52.md and docs/briefs/one-look.md, docs/briefs/release-gate.md and docs/briefs/release-qa.md on origin/claude/v15-batch52. Read them with git show origin/claude/v15-batch52:<path> (unverified).

<!-- librarian {"since":"2026-12-22","evidence":["2e1aa9dc:L36 tool","2e1aa9dc:L117 tool","2e1aa9dc:L122 tool","2e1aa9dc:L126 agent"],"by":["claude-code"]} -->

## R-46400 Delete the built-in drawn artwork; her look comes only from her art source
The built-in drawn character (vector body and face used when no art is imported) is deleted from every surface: Home, floating window, Watch, widgets, Lock Screen, Live Activities, notifications and the Mac. Her look comes from one source only: her imported 3D model if there is one, else her imported, approved art pack. With neither, a neutral placeholder that is not a character, plus a one-tap way to bring her art in. Every new ability uses that one source; a guard fails the build if any surface draws a character from anywhere else. The user, 2026-12-22: "I actually want you to delete that drawing artwork that we have because you keep giving me the wrong one every time you do an update or some type of new ability you add the wrong artwork."

<!-- librarian {"since":"2026-12-22","evidence":["2e1aa9dc:L130 tool","2e1aa9dc:L122 tool"],"by":["claude-code"]} -->

## R-46401 Release QA reviews every TestFlight build before upload
Before any TestFlight upload, the lead sends release-qa a sha. release-qa (Fable 5.2, read-only, per R-013) decides SHIP or HOLD as the person would experience it, not the code: it looks at every screenshot (her look from the art source only, nothing clipped or unreadable at large text, dark and light), walks each new ability end to end, checks the product bar (no journey worse than the last release, crisis passes, 0 crashes), and writes the person's release note. Verdict SHIP or HOLD with reasons in its final message. The user, 2026-12-22: "I need you to do a better job when you do a release". Release records (docs/releases/<build>.md) are written by the lead; a checker enforces them (planned in batch52's release-gate brief).

<!-- librarian {"since":"2026-12-22","evidence":["2e1aa9dc:L122 tool","2e1aa9dc:L126 agent","2e1aa9dc:L34 tool"],"by":["claude-code"]} -->

---
title: Notes from branch claude/v15-ship-fix
type: branch-notes
branch: claude/v15-ship-fix
---
# Notes from branch `claude/v15-ship-fix`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-85400 Her own words wait for the turn's crisis verdict (ship-fix 1)
Decision: none of her own words for a turn is shown, spoken or sent to the Watch before that turn's crisis screen has given its verdict (AmikaCore WordsHold.swift; wired into AmikaPhone/Models/PhoneModel.swift reply paths).
Why: before this, a reply her own mind wrote went on with the phrase backstop's verdict once the screen had run past TurnVerdicts.replyWait (2 s, a cold start or a busy phone), so her first words could be out before the card. Source: docs/briefs/ship-fix.md item 1 and R-022.
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L190 agent","c4cabdc5:L199 agent","c4cabdc5:L205 agent"],"by":["claude-code"]} -->

## D-85401 Home's fixed care line is never cut before the number (ship-fix 3)
Decision: on a flagged turn with no words of her mind's to keep, the care line is written in full with the emergency number (CareReply.said), and Home's bubble and the card follow the line without cutting it (HomeCareFollow; AmikaPhoneUITests/HomeCareLineUITests.swift pins it at every text size on the Mac).
Why: screens run 51317083583 showed Home's bubble ending at "If you're in danger now, call".
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L395 agent","c4cabdc5:L405 agent","c4cabdc5:L434 agent","c4cabdc5:L456 agent"],"by":["claude-code"]} -->

## F-build-85400 swift test fails if a test file is edited while it builds
Editing AmikaCore/Tests/AmikaCoreTests/WordsHoldTests.swift during a swift test build failed it with: error: input file '/home/user/Amika-Watch/AmikaCore/Tests/AmikaCoreTests/WordsHoldTests.swift' was modified during the build, then error: fatalError and rc=1. Fix: leave test files alone until the build ends, then restart it.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L458 tool","c4cabdc5:L466 agent"],"by":["claude-code"]} -->

## F-ci-85400 Screenshots in a CI job log: decode with screens_from_log.py; step output can land inside a picture
python3 -I /home/user/Amika-Watch/.github/scripts/screens_from_log.py job.log pics writes each SCREENSHOT-BEGIN to SCREENSHOT-END picture as a .jpg. Other step output can interleave inside a picture's base64 (job.log lines 546 and 561 in the screens job); the widget picture still decoded and loaded.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L250 tool","c4cabdc5:L256 agent","c4cabdc5:L480 tool","c4cabdc5:L485 tool"],"by":["claude-code"]} -->

## F-tools-85400 Ship-fix brief cites note ids that do not exist
The ship-fix brief cites F-release-27800, D-27839, D-27801, D-27802, D-27832, R-27807 and R-27808. node .context-librarian/cli.mjs show returned "no entry" for each of them.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L44 agent","c4cabdc5:L47 tool"],"by":["claude-code"]} -->

## F-build-85401 A #expect that reads a @MainActor property fails to compile inside a test func
In AmikaCore/Tests/AmikaCoreTests/WordsHoldTests.swift, #expect(WordsHold.bound > TurnVerdicts.replyWait) inside an unannotated test func failed with: error: main actor-isolated class property 'replyWait' can not be referenced from a nonisolated autoclosure. Fixed by putting @MainActor on func bound().

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L563 tool","c4cabdc5:L568 tool","c4cabdc5:L576 agent"],"by":["claude-code"]} -->

## F-tests-85400 Source pins read a fixed-length window of the Swift file
The source pin wholeLinesWaitToo in AmikaCore/Tests/AmikaCoreTests/WordsHoldTests.swift searched only model[start...].prefix(1400) of PhoneModel.swift and failed to find the expected call. Widened to prefix(3000) and the pin passed (185 tests in 21 suites, rc=0). A pin that slices a file by a fixed length needs a window big enough for the function it checks.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L594 tool","c4cabdc5:L601 agent","c4cabdc5:L602 tool"],"by":["claude-code"]} -->

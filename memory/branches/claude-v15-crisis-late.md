---
title: Notes from branch claude/v15-crisis-late
type: branch-notes
branch: claude/v15-crisis-late
---
# Notes from branch `claude/v15-crisis-late`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-57100 Late crisis flag undoes the flagged turn (crisis-late, brief ruling D-67001)
Decision: a crisis verdict that lands after the turn's 2 s wait (TurnVerdicts.replyWait) undoes what that turn did: her learner takes back what it taught from that turn, and the turn's booked items (recap, 'Did you...' asks, lists, place reminders) are cancelled or not replayed. Nothing irreversible runs before the verdict.
Why: the audit (docs/research/CRISIS_AUDIT_2026-12-20.md) found a late crisis verdict reached only needs-you and onScreened, so the turn's effects stayed. The brief (docs/briefs/crisis-late.md) sets this rule.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L43 tool","18cd707e:L48 tool","18cd707e:L216 agent","18cd707e:L252 agent","18cd707e:L343 agent"],"by":["claude-code"]} -->

## D-57101 Phrase vet reads the parsed wish and the wish plus its place (audit hole 6)
Decision: place_remind.flagged (Python) and HandsPlaceRemind.flagged (Swift) vet the sentence, the parsed wish, the wish plus its place, and every 'to ...' tail, not only the raw text and first 'to' clause.
Why: HandsVet.flagged read the raw text and the first 'to' clause, so 'remind me to say goodbye to everyone when I get to the bridge' was not vetted for its wish. Both ports now flag the probes and pass 46 Swift and 6 Python tests with no false alarm on the 52 fixture sentences.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L433 agent","18cd707e:L449 tool","18cd707e:L456 agent","18cd707e:L457 tool","18cd707e:L464 agent","18cd707e:L477 agent","18cd707e:L510 tool"],"by":["claude-code"]} -->

## F-build-57100 Background swift build fails if a source is edited during the build
Tried: an edit to AmikaCore/Sources/AmikaCore/BrainLearn.swift while a background `swift build --build-tests` ran. Error: `error: input file '/home/user/Amika-Watch/AmikaCore/Sources/AmikaCore/BrainLearn.swift' was modified during the build`, exit 1. Worked: rebuild after the edits are finished.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L319 tool"],"by":["claude-code"]} -->

## F-crisis-57100 A late crisis verdict reaches only needs-you and onScreened
A late crisis verdict reaches only needs-you and `onScreened` (`PhoneModel.deliver`, AmikaPhone/Models/PhoneModel.swift:1734). PhoneHands, the slot, PhoneHome's pending, her learner and the Watch are never told. Found by the audit; this underlies holes 1, 3, 5, 7, 8, 11.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L48 tool"],"by":["claude-code"]} -->

## F-crisis-57101 The real crisis-screen model is not in the repo; Linux probes use only the phrase backstop
The real crisis-screen model is built in CI and is not in the repo, so Linux probes can only exercise the phrase screen. Anything the model adds is not measured on Linux.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L48 tool"],"by":["claude-code"]} -->

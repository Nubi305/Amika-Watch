---
title: Notes from branch claude/v15-needs-you
type: branch-notes
branch: claude/v15-needs-you
---
# Notes from branch `claude/v15-needs-you`

New notes filed and saved on this branch (D-148): one entry per id, each added at the end. The home branch reads this file in at its next sync and never edits it; a note here that starts "Replaces D-x" takes D-x's place there.

## D-2600 needs-you didNotKnow judge: whole fixed honest line + question shape + life ask (story/recall rules) + not flagged/delet
NeedsYouDidNotKnow.lists in AmikaCore/Sources/AmikaCore/NeedsYou.swift lists a turn only when her whole reply equals one of the closed honest lines (BrainRules.storyNotHis plus the 10 recallFallback lines, quotes and spaces straightened), the person's words are a question (a ? or a closed opener after closed fillers), BrainStoryCare.asksHisLife or BrainRecallCare.asks/asksWide take them, and the turn was neither crisis-flagged nor during Delete All. Both stranger sets are fixtures needs_you_stranger1/2.json; the bar is asserted on set 2 only. Both remaining wrong listings are questions about another person's life (a friend's husband, a coworker's mother).
Why: Stranger set 1 (blind, rule without the question shape) listed 2 of 60 wrongly, missing the 1-of-60 bar; the question sh

<!-- librarian {"since":"2026-12-12","evidence":[],"by":["agent"]} -->

## D-2601 needs-you round 1 is the pure part only; screens come in round 2
Decision: round 1 of needs-you on claude/v15-needs-you is the store, the judge, the read of reminders that went off from the hands ledger, and the three Watch message types, with tests. The notification category, screens, complication and Home row are round 2.
Why: the lead's brief asks round 1 to stay on the pure part.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["1417de36:L373 agent"],"by":["claude-code"]} -->

## D-2602 Reminders that went off are read from HandsLedger's firedItems at read time
Decision: HandsLedger keeps reminders whose time passed while still booked in firedItems (at most 64); fired(now:) reads them at read time. The hands' own decisions do not read firedItems, and saved files from older versions still decode.
Why: needs-you must list reminders that already went off, and the brief allows this one change to HandsLedger.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["1417de36:L228 agent","1417de36:L229 agent"],"by":["claude-code"]} -->

## F-build-2600 AmikaCore's test build takes about 260 s on this Linux PC
`swift build --build-tests` in AmikaCore/ on this Linux PC printed `Build complete! (260.23s)` when run in the background. A foreground run piped to grep hit the Bash tool's 120 s limit and was moved to the background; use a background run and read its output file.

<!-- librarian {"since":"2026-12-12","evidence":["1417de36:L268 tool","1417de36:L274 tool"],"by":["claude-code"]} -->

## F-phone-2600 LockScreenWords exists only on origin/claude/v15-speaks-first
`LockScreenWords` (the 'Keep her words off the locked screen' setting, key `amika.keepWordsOffLockScreen`, hidden body `Amika has a word for you.`) is defined in AmikaCore/Sources/AmikaCore/SpeaksFirst.swift on origin/claude/v15-speaks-first only. It is not in the branch that holds NeedsYou.swift; NeedsYou reads the same key until that branch merges.

<!-- librarian {"since":"2026-12-12","evidence":["1417de36:L208 tool","1417de36:L215 tool","1417de36:L220 agent"],"by":["claude-code"]} -->

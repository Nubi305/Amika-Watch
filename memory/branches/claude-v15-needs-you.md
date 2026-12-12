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

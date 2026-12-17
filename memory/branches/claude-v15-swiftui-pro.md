---
title: Notes from branch claude/v15-swiftui-pro
type: branch-notes
branch: claude/v15-swiftui-pro
---
# Notes from branch `claude/v15-swiftui-pro`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-swiftui-pro-3200 An @Observable stored struct re-renders its readers on every mutating call, even with no change; tick a copy and write b
Calling a mutating method on a stored struct property of an @Observable model goes through its modify accessor and notifies every view that reads it, even when the value ends up equal. The Watch's 0.5 s tick (WatchViewModel.event/screensTick: talk, replies, replay), PhoneSetup's 1 s loop (hello) and the approval card's 20 Hz tick redrew their readers on every tick this way. The fix pattern: var next = x; next.mutate(); if next != x { x = next } (TalkMachine made Equatable for it; AmikaCore QuietTickTests). The redraw saving is not measured. Report: docs/reports/swiftui-pro-audit.md.
Why: swiftui-pro audit, read in code; three timers redrew Home this way

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## D-3200 swiftui-pro round 1: timer-driven state is written back only when it changes
Decision: the Watch and phone tick loops (WatchViewModel event and screensTick, PhoneSetup tick, ApprovalCard 20 Hz tick) run on a copy and assign the observed value only when the copy differs. TalkMachine is made Equatable to allow this; SetupHello, ReplyTracker and ReplyReplay are checked by tests (AmikaCore QuietTickTests).
Why: F-swiftui-pro-3200: an @Observable write re-renders its readers even when the value is equal, and the ticks ran twice a second to every second. The redraw saving is not measured.
Rejected: not stated.

<!-- librarian {"since":"2026-12-17","evidence":["4d16afd1:L394 agent","4d16afd1:L405 agent","4d16afd1:L427 agent","4d16afd1:L429 agent","4d16afd1:L431 agent","4d16afd1:L441 agent","4d16afd1:L660 agent"],"by":["claude-code"]} -->

## D-3201 swiftui-pro round 1: mind download progress kept a tenth of a percent at a time
Decision: the app keeps a download's byte count only when progress moved at least a tenth of a percent, reached the end, or the total is unknown (MindProgressStep in AmikaCore/Sources/AmikaCore/ModelFetch.swift).
Why: the screens that read the count would otherwise redraw on every URLSession callback; the rule is written in the ModelFetch comment.
Rejected: not stated.

<!-- librarian {"since":"2026-12-17","evidence":["4d16afd1:L549 agent","4d16afd1:L559 agent"],"by":["claude-code"]} -->

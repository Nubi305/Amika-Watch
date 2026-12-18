---
title: Swiftui pro
type: findings
---
# Swiftui pro

## F-swiftui-pro-3200 An @Observable stored struct re-renders its readers on every mutating call, even with no change; tick a copy and write b
Calling a mutating method on a stored struct property of an @Observable model goes through its modify accessor and notifies every view that reads it, even when the value ends up equal. The Watch's 0.5 s tick (WatchViewModel.event/screensTick: talk, replies, replay), PhoneSetup's 1 s loop (hello) and the approval card's 20 Hz tick redrew their readers on every tick this way. The fix pattern: var next = x; next.mutate(); if next != x { x = next } (TalkMachine made Equatable for it; AmikaCore QuietTickTests). The redraw saving is not measured. Report: docs/reports/swiftui-pro-audit.md.
Why: swiftui-pro audit, read in code; three timers redrew Home this way

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

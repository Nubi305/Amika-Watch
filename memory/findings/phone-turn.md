---
title: Phone turn
type: findings
---
# Phone turn

## F-phone-turn-17700 A main-actor call to a nonisolated async method of a non-Sendable class is an Xcode error the Linux build misses unless
PhoneModel.swift:1526 'sending herTurn risks causing data races': herTurn came from PhoneHerMind.shared.turn (a @MainActor property) and BrainPhoneTurn.heardKept was a plain async method. A Linux test reproduces it only when the value is read from a @MainActor class's property (a local is a disconnected region and compiles). Fix used: nonisolated(nonsending) on heardKept (Swift 6.2), so it runs on the caller's executor. Test: HeardKeptMainActorRound10Tests in PhoneTurnRound10Tests.swift.
Why: Compile run 47566985901 (ee8ce3c) failed on it; Linux check_all passed

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

---
title: Notes from branch claude/v15-hands-more
type: branch-notes
branch: claude/v15-hands-more
---
# Notes from branch `claude/v15-hands-more`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-2800 hands-more: shortcuts.run, health.read, contacts.read ask first; Shortcuts and Health are phone-only hands
Three AGENT.md tools, default ask first, enforced on the iPhone (agent_policy.py ENFORCED phone, AgentPolicy.enforcedPhone): shortcuts.run (HandsShortcuts, opens shortcuts://run-shortcut?name=, says opened never ran), health.read (HandsHealth, sleep/steps/heart rate read only, filed history is HandsHealth.historyLine with no numbers via PhoneHands.failedHistory), contacts.read (a compose order with a name uses compose + contacts.read; a number said aloud uses compose only). Hands.phoneOnly = [.shortcuts, .health]: the iPhone's hands take them even with the Mac as her mind (Hands.onPhone(_:macAway:intent:)). Watch voice timers/alarms already route to PhoneHands (D-272), not duplicated. Branch claude/v15-hands-more.
Why: The brief's defaults (ask first) and its deed rules: the Bridge has no Shortcuts or Health tool, so her brain must never

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-build-2800 Adding cases to the Hands intent enum breaks an exhaustive switch in RouteMirror.swift
After new Hands intent cases were added (shortcuts, health), `swift build` in AmikaCore failed with `RouteMirror.swift:93:25: error: switch must be exhaustive`. Fix: add the new cases to the switch in AmikaCore/Sources/AmikaPhoneTurnKit/RouteMirror.swift.

<!-- librarian {"since":"2026-12-17","evidence":["5a4b1d65:L283 tool","5a4b1d65:L287 tool","5a4b1d65:L295 agent"],"by":["claude-code"]} -->

## F-ci-2800 lint_isolation fails on a HealthKit or framework callback in @MainActor code unless it is @Sendable
The gate's `lint_isolation` test (`python3 .github/scripts/lint_isolation.py`) fails with 'Framework callbacks in @MainActor code: all @Sendable or reviewed' when a framework closure in @MainActor code is not marked @Sendable. Seen in PhoneHealth.swift's HealthKit query handler. Fix: mark the closure `@Sendable` and rerun the lint; it must print nothing.

<!-- librarian {"since":"2026-12-17","evidence":["5a4b1d65:L529 tool","5a4b1d65:L536 agent","5a4b1d65:L546 agent"],"by":["claude-code"]} -->

## F-testing-2800 Source-text tests fail when the PhoneHands source lines they quote change
Replaces F-testing-26800.

Source-text tests fail when the PhoneHands or PhoneModel source lines they quote change. Tests that check the text of AmikaPhone/Services/PhoneHands.swift and PhoneHandsAlarmKit.swift: HandsTruthTests.swift thePhoneTakesTheSystemsAnswer, HandsHistoryTests.swift phoneHandsKeepsItByTurnAndDeleteAllEmptiesIt, HandsOutcomeTests.swift phoneHandsRecordsTheRefusedPathToo (quotes 'if let failed = await act(reply) { outcomes.record(turnId, .refused); return failed }'), and RouteMirrorTests.swift theAppTakesTheSameStepsInTheSameOrder (quotes the PhoneModel answerOnIPhone steps). Any edit to the quoted lines fails them with 'Expectation failed' until the expected text is updated. Tried: a wide Swift filter after round 30 edits: 'recorded an issue at HandsTruthTests.swift:44:9: Expectation failed'. Worked: updating the expected strings in the tests.

<!-- librarian {"since":"2026-12-17","evidence":["5a4b1d65:L528 agent","5a4b1d65:L536 agent","5a4b1d65:L436 tool","5a4b1d65:L442 agent"],"by":["claude-code"]} -->

## F-tools-2800 New AGENT.md tools must also go in the Bridge's agent_gate.py DEFAULTS
A new AGENT.md tool added to the Python and Swift tables fails `amika-watch-bridge/tests/test_agent_gate.py` (`test_the_bridges_reader_gives_what_both_brains_give`, `test_the_bridges_enforced_tools_are_the_brains`) until it is also in `DEFAULTS` in `amika-watch-bridge/bridge/agent_gate.py`. Seen with shortcuts.run, health.read, contacts.read; fixed by adding them there as ASK.

<!-- librarian {"since":"2026-12-17","evidence":["5a4b1d65:L528 agent","5a4b1d65:L542 agent","5a4b1d65:L546 agent","5a4b1d65:L556 tool"],"by":["claude-code"]} -->

## D-2801 Share to Amika: ask first works as off on the phone
Decision: on the phone, AgentPolicy's `share.receive` treats ask first as off (AgentPolicy.askAsOffPhone). `allowed()` in ShareInbox.swift passes only when the policy is "on".
Why: A share has no spoken turn to ask in (the worker's note at L773).
Rejected: not stated.

<!-- librarian {"since":"2026-12-17","evidence":["5a4b1d65:L773 agent","5a4b1d65:L774 agent","5a4b1d65:L775 tool","5a4b1d65:L823 agent"],"by":["claude-code"]} -->

## D-2802 Share to Amika is a fifth bundle ID (AmikaShare)
Decision: the share extension AmikaShare is embedded in the iPhone app through project.yml, with its own bundle ID (the `.share` suffix in tools/device_logs.py). It makes five bundle IDs, not four.
Why: A fifth bundle ID touches the free-install limits (10 App IDs per 7 days) and the CI guards (the worker's note at L704).
Rejected: not stated.

<!-- librarian {"since":"2026-12-17","evidence":["5a4b1d65:L704 agent","5a4b1d65:L705 agent","5a4b1d65:L863 agent"],"by":["claude-code"]} -->

---
title: Notes from branch claude/v15-memory-sweep
type: branch-notes
branch: claude/v15-memory-sweep
---
# Notes from branch `claude/v15-memory-sweep`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-apps-40700 AlarmKit: Apple's page lists iOS, iPadOS and Mac Catalyst 26.0 only; the alarm cap has no number
Apple's AlarmKit page (developer.apple.com/tutorials/data/documentation/alarmkit.json, read 2026-12-21) lists iOS 26.0, iPadOS 26.0 and Mac Catalyst 26.0, with no watchOS entry. The error `AlarmManager.AlarmError.maximumLimitReached` says only 'A maximum number of alarms is already scheduled.' No number is published. A forum guess of 15 to 30 is unverified. Repeating alarms have 'a weekly cadence'.

<!-- librarian {"since":"2026-12-21","evidence":["305518ff:L123 tool","305518ff:L133 tool"],"by":["claude-code"]} -->

## F-eval-40700 Memory benchmarks and repo licences, read 2026-12-21: LoCoMo is non-commercial; Mem0's headline scores are from its paid
LoCoMo (snap-research/locomo, LICENSE.txt) is CC BY-NC 4.0: copy its shape only. Mem0's README says its headline numbers (LoCoMo 92.5, LongMemEval 94.4) come from its managed platform, not the open-source SDK. Licences read from repo files: Letta, Graphiti, cognee, Memobase Apache-2.0; A-MEM, LangMem, LightMem, supermemory, Nemori, Hindsight, BEAM, PersonaMem, MemoryAgentBench MIT; Mastra's ee/ directories have their own licence and the rest is Apache-2.0. HaluMem's LICENSE was not found (404 on main). Benchmark scores quoted from vendors or authors were not reproduced.

<!-- librarian {"since":"2026-12-21","evidence":["305518ff:L78 tool","305518ff:L202 tool","305518ff:L237 tool","305518ff:L242 tool"],"by":["claude-code"]} -->

## F-tools-40700 developer.apple.com documentation JSON can be read with curl
Replaces F-tools-77.

Apple's developer documentation can be read with curl from https://developer.apple.com/tutorials/data/documentation/<path>.json. AlarmKit's declarations were read this way (alarmkit/alarmmanager/alarmconfiguration and alarmkit/alarmpresentation/alert). Apple support pages are a different case (F-tools-2000). Some paths return HTTP 404 and cannot be read this way: `alarmkit/alarm/schedule-swift.enum/relative-swift.struct`, `coremotion/cmmotionactivitymanager/querymotionactivities(from:to:to:withhandler:)`, `appintents/app-intents-updates`, `healthkit/hkcategorytypeidentifier/sleepingwristtemperature`.

<!-- librarian {"since":"2026-12-21","evidence":["305518ff:L133 tool","305518ff:L137 tool","305518ff:L146 tool"],"by":["claude-code"]} -->

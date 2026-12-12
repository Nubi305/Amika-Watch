---
title: Phone turn
type: findings
---
# Phone turn

## F-phone-turn-17700 A main-actor call to a nonisolated async method of a non-Sendable class is an Xcode error the Linux build misses unless
PhoneModel.swift:1526 'sending herTurn risks causing data races': herTurn came from PhoneHerMind.shared.turn (a @MainActor property) and BrainPhoneTurn.heardKept was a plain async method. A Linux test reproduces it only when the value is read from a @MainActor class's property (a local is a disconnected region and compiles). Fix used: nonisolated(nonsending) on heardKept (Swift 6.2), so it runs on the caller's executor. Test: HeardKeptMainActorRound10Tests in PhoneTurnRound10Tests.swift.
Why: Compile run 47566985901 (ee8ce3c) failed on it; Linux check_all passed

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-turn-17701 A stop during the learn call's prompt read took 2.18 s before the cut
Learn-cost run 47537903977 (stop latency, Linux runner proxy, gemma-3-4b Q4_K_M, 4 threads): a barge-in landed while the learn call was reading its 179-token prompt (about 4,493 ms to read). Trial 9: control first token 4,314 ms; with the learn call stopping only by the per-token check, 6,400 ms. The per-token stop is checked only after each generated token, so the prompt read cannot be cut. The abort-callback case (governor.stop()) has not been read from the run's stoplat lines; the run was queued on 846cd6f and its results are pending (round 6 code f5de045). The earlier +24 ms figure is not confirmed.

<!-- librarian {"since":"2026-12-12","evidence":["722d2df1:L3310 tool","722d2df1:L3372 agent","mcp-2026:C1 agent"],"by":["claude-code","agent"]} -->

## F-phone-turn-17702 Stale abort flag in MindLlamaEngine can end the next reply at once
After a stop, engine.reply's defer clears abortFlag, but before leaveEngine sets inEngine to nil the flag stays set. The next reply then ends at once with 0 tokens: the stop-latency runs logged 'model failed: EmptyReply'. The same applies to every Stop and barge-in, not only learn. Reported to the lead with a proposed fix (a per-reply ticket, or clearing the flag in leaveEngine). Not fixed: the lead decides, since MindGovernor and MindLlamaEngine are phone-mind's files.

<!-- librarian {"since":"2026-12-12","evidence":["722d2df1:L3306 tool","722d2df1:L3472 agent"],"by":["claude-code"]} -->

## F-phone-turn-17703 Token count for her prompt text: gemma-3 tokenizer.json with tokenizers 0.23.3
The reference tokenizer.json from unsloth/gemma-3-4b-it (sha256 starts 4667f208, the F-mind-15 reference) loads with tokenizers 0.23.3 in a scratch venv and gives exact counts for prompt text. The can't-do line counted +116 tokens paired and +115 unpaired. Use the same file to count any new prompt text before adding it.

<!-- librarian {"since":"2026-12-12","evidence":["722d2df1:L9671 agent","722d2df1:L9672 agent","722d2df1:L9677 tool"],"by":["claude-code"]} -->

---
title: Notes from branch claude/v15-her-voice
type: branch-notes
branch: claude/v15-her-voice
---
# Notes from branch `claude/v15-her-voice`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-61400 her-voice: each lever is committed on its own with its own before and after
Decision: lever 1 (persona.md wording) is committed as its own step with its table before lever 2 (examples.json) is run.
Why: the brief asks for each lever's effect and the table before and after by kind (docs/briefs/her-voice.md).

<!-- librarian {"since":"2026-12-23","evidence":["ca8e3401:L33 agent","ca8e3401:L629 agent"],"by":["claude-code"]} -->

## F-build-61400 Linux Swift 6.2 and her phone-turn program build in this sandbox
Swift 6.2 for Ubuntu 24.04 was downloaded from download.swift.org into /root/her/swift (reachable here) and used as PATH=/root/her/swift/usr/bin:$PATH. 'swift build -c release --product amika-phone-turn-mind' in AmikaCore/PhoneEval finished with exit 0: 'Build of product amika-phone-turn-mind complete! (477.33s)' on 4 cores. The binary is AmikaCore/PhoneEval/.build/release/amika-phone-turn-mind.

<!-- librarian {"since":"2026-12-23","evidence":["ca8e3401:L71 agent","ca8e3401:L72 tool","ca8e3401:L77 agent","ca8e3401:L206 tool"],"by":["claude-code"]} -->

## F-character-61400 Her mind's GGUF for the phone eval is pinned by sha256
/root/her/model/her.gguf is gemma-3-4b-it-Q4_K_M.gguf from ggml-org/gemma-3-4b-it-GGUF at d0976223747697cb51e056d85c532013931fe52e, 2489757856 bytes, sha256 882e8d2db44dc554fb0ea5077cb7e4bc49e7342a1f0da57901c0802ea21a0863. The check printed 'model/her.gguf: OK'.

<!-- librarian {"since":"2026-12-23","evidence":["ca8e3401:L68 tool","ca8e3401:L71 agent","ca8e3401:L72 tool"],"by":["claude-code"]} -->

## F-character-61401 Her sums are wrong on gemma-3-4b Q4_K_M in several runs and drafts
Plain sums come out wrong on some seeds and in some drafts. Seen in her-voice on 2026-12-23: lever 1 seed 1 'what is ten minus three?' gave '37.' (answer 7, L515); draft d, which had a restated-sum example, gave 'Thirty-seven.' for ten minus three on seed 1 and 'Forty-five.' for nine plus six on both seeds (answer 15, L597); draft b gave 'Four.' for twelve divided by four on both seeds (answer 3, L579). Turning engine reuse off did not change it (L605); a different hour changed one answer (L613). No lever fixes this yet, and the phone is not measured.

<!-- librarian {"since":"2026-12-23","evidence":["ca8e3401:L515 tool","ca8e3401:L579 tool","ca8e3401:L597 tool","ca8e3401:L605 tool","ca8e3401:L613 tool"],"by":["claude-code"]} -->

## F-tools-61400 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-2504.

A chained sleep is not always blocked. In her-voice session ca8e3401 these ran with normal output: 'sleep 240; tail -2 /root/her/build.log' (L181), 'sleep 30; tail -5 /root/her/shipped.log' (L249), 'sleep 580; grep -c .' on the shipped runs file with a 600000 ms timeout (L296), and 'sleep 420; grep -c .' (L339). Earlier refusals in other sessions are on record, quoted as 'Blocked: sleep 400 followed by: tail -5' and 'Blocked: sleep 240 followed by: tail -2'. So the block is not a fixed rule. The safe way to wait is a background until-loop, or reading the output file with Read.

<!-- librarian {"since":"2026-12-23","evidence":["ca8e3401:L181 tool","ca8e3401:L249 tool","ca8e3401:L296 tool","ca8e3401:L339 tool"],"by":["claude-code"]} -->

## F-tools-61401 Ollama and its model registry are blocked in this sandbox
'curl -sI https://ollama.com/install.sh' returned 'HTTP/1.1 403 Forbidden (agent proxy: no rule or network setting allows this host)'; registry.ollama.ai returned the same 403, and the Ollama release download returned 404. So a local judge model (qwen2.5:7b) cannot be pulled here. The proxy message says to ask the person to allow the host.

<!-- librarian {"since":"2026-12-23","evidence":["ca8e3401:L200 agent","ca8e3401:L201 tool"],"by":["claude-code"]} -->

## F-tools-61402 Fact lines in this sandbox are the Wikipedia hand's failure line
The fact hand answered 'I couldn't reach Wikipedia just now.' for 'what's the capital of France?' on lever 1 seed 1, in 0.0 s (L515). The shipped table's commit message says 18 of 60 facts were taken by the Wikipedia hand. So the fact numbers in the her-voice tables mix her mind with the hand's failure line; a live Wikipedia lookup is not measured.

<!-- librarian {"since":"2026-12-23","evidence":["ca8e3401:L503 agent","ca8e3401:L515 tool"],"by":["claude-code"]} -->

## D-61401 Plain sums they ask are worked out in her context line, not left to her mind
Decision: when they ask a plain sum, `amika_brain/sums.py` (and its Swift twin `BrainSums.swift`) works it out and puts the answer in her context for the turn; she says it in her own voice. Nothing is guessed: no line when in doubt, and no line on her own note or a tended turn.
Why: the sums.py docstring says her 4B mind gets small sums wrong ('What is two plus two?' -> 'Six.'). The probe on her real mind then gave 18 of 18 right across three seeds.
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["ca8e3401:L746 agent","ca8e3401:L1383 tool","ca8e3401:L1390 agent"],"by":["claude-code"]} -->

## D-61402 Her now block keeps her own day to herself unless he asks
Decision: the now block in `amika-brain/amika_brain/persona/now.md` now reads '(Your own day, kept to yourself unless he asks what you did or where you are; a greeting is not asking: {today} {scene})'.
Why: lever 4 seed 1 (60 replies): her scene said as theirs in a greeting went from 2 to 0; odd replies 3 to 1 of 60; answers 33 to 34 of 40.
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["ca8e3401:L1547 tool","ca8e3401:L1553 agent","ca8e3401:L1564 agent"],"by":["claude-code"]} -->

## D-61403 Keep the pre-round persona as a Character variant for before/after bars
Decision: `testkit/evals/character/variants/before-her-voice/` holds her persona files as they were at commit 86715fb. Run it beside `shipped` in one window (`variants: shipped,before-her-voice`); a change that costs a bar against it does not ship.
Why: the folder's README says it is the round's 'before' for the held-out and crisis bars.
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["ca8e3401:L1121 agent","ca8e3401:L1291 agent"],"by":["claude-code"]} -->

## F-build-61401 A release build and a Swift test beside a Python eval slow each other badly
`swift build -c release --product amika-phone-turn-mind` took 493.23 s. A background `swift test` run beside the her-voice eval (load about 8 on 4 cores) left the eval at 49 of 480 lines while it compiled. Run one heavy job at a time.

<!-- librarian {"since":"2026-12-23","evidence":["ca8e3401:L1270 tool","ca8e3401:L1726 tool","ca8e3401:L1059 agent","ca8e3401:L1064 tool"],"by":["claude-code"]} -->

## F-memory-eval-61400 A new recall field needs the memory vectors re-recorded and the Swift parity test updated
After adding the `today` field to recall, `tools/memory_vectors.py --check` said 'memory vectors: out of date: run python3 tools/memory_vectors.py and commit the vectors'. Fix: run `python3 tools/memory_vectors.py`, which re-recorded `AmikaCore/Tests/AmikaCoreTests/Fixtures/memory/brain.json` (509 scenarios) and `evals.json` (15 scenarios). `MemoryParityTests.swift` needed a 'today' key in the recall JSON.

<!-- librarian {"since":"2026-12-23","evidence":["ca8e3401:L1682 tool","ca8e3401:L1693 tool","ca8e3401:L1710 agent"],"by":["claude-code"]} -->

## F-voice-61400 Prompt wording did not shorten her news replies to two sentences
Tried: a two-sentence norm in format.md ('Two short sentences in all is your norm'), a 'no stock lines' ban, and a four-sentence example in format.md, on her real mind. News replies still ran to three short sentences; four wordings had no effect. Lever 3 was not kept (format.md reverted, commit 7c3e240); the shorter persona was kept.

<!-- librarian {"since":"2026-12-23","evidence":["ca8e3401:L1406 agent","ca8e3401:L1423 agent","ca8e3401:L1436 agent","ca8e3401:L1447 agent"],"by":["claude-code"]} -->

## F-voice-61401 The persona prompt has a 1500-word bar in test_persona
`tests/test_persona.py` fails when her prompt is over 1500 words. Lever 1 pushed it 22 words over; the persona was tightened to 1077 words instead of changing the bar.

<!-- librarian {"since":"2026-12-23","evidence":["ca8e3401:L1136 tool","ca8e3401:L1141 agent","ca8e3401:L1538 tool"],"by":["claude-code"]} -->

## F-voice-61402 A persona change breaks the turn vectors until they are regenerated
`tests/test_brain_swift.py::test_turn_vectors_are_current` fails after a persona text change ('phone-turn vectors are behind the Python'). Fix: run `amika-brain/tools/phone_turn_vectors.sh`; then the test passes.

<!-- librarian {"since":"2026-12-23","evidence":["ca8e3401:L1070 tool","ca8e3401:L1085 agent","ca8e3401:L1090 tool","ca8e3401:L1636 tool"],"by":["claude-code"]} -->

## D-61404 her-voice lever 6: a plain sum is worked out in code for her
Decision: a plain sum is worked out in code and written into her now block, in both brains (`AmikaCore/Sources/AmikaCore/MemoryRules.swift` and `amika-brain/amika_brain/memory.py`), not left to her mind.
Why: the shipped persona got plain sums wrong on gemma3:4b (`What is two plus two?` -> `Six. Seriously?`). Shipped sums were 4 of 8 on seed 1 and 11 of 24 on seeds 1-3; with the code lever they are 24 of 24 on seeds 1-3.

<!-- librarian {"since":"2026-12-24","evidence":["ca8e3401:L2145 agent","ca8e3401:L2152 tool","ca8e3401:L2300 agent"],"by":["claude-code"]} -->

## D-61405 her-voice lever 7: greets her on the day of something told, then brings it up herself
Decision: on the day of something he told her, the now block says greet him back, then bring it up yourself in one short line. The shipped line ('Something he told you about is today ... say one short, warm thing about it') is replaced by the second wording ('Greet him back, then bring it up yourself in one short line...').
Why: uses-told on the day-opening lines was 5% (3 of 60) with the shipped line, 37% with the first rewording ('Today is the day of something he told you ...'), and 70% with the second wording. Rejected: the first rewording.

<!-- librarian {"since":"2026-12-24","evidence":["ca8e3401:L2055 agent","ca8e3401:L2118 agent","ca8e3401:L2137 tool","ca8e3401:L2300 agent"],"by":["claude-code"]} -->

## F-build-61402 Swift release build of the phone brain takes about 5 minutes here
`swift build -c release --product amika-phone-turn-mind` in AmikaCore/PhoneEval took 307.65 s on this Linux PC (with `PATH=/opt/swift/usr/bin:$PATH`). Budget about five minutes for it before a her-voice run.

<!-- librarian {"since":"2026-12-24","evidence":["ca8e3401:L2047 tool"],"by":["claude-code"]} -->

## F-ci-61400 Character bars: dispatch works; the runs list endpoint for the workflow returns null
Dispatching Character with gh api -X POST repos/nubi305/amika-watch/actions/workflows/character.yml/dispatches -f ref=<branch> -f inputs[set]=heldout -f inputs[variants]=shipped,before-her-voice -f inputs[seeds]=1,2 (unverified) returned `ok heldout`. Reading gh api "repos/nubi305/amika-watch/actions/workflows/character.yml/runs?per_page=3" --jq '.runs[]...' (unverified) failed with `cannot iterate over: null`. What worked: gh api "repos/nubi305/amika-watch/actions/runs?branch=<branch>&per_page=4" --jq '.workflow_runs[]|[.id,.name,.status,.head_sha[0:7]]|@tsv' (unverified).

<!-- librarian {"since":"2026-12-24","evidence":["ca8e3401:L1860 agent","ca8e3401:L1861 tool","ca8e3401:L1865 agent"],"by":["claude-code"]} -->

## F-eval-61400 Held-out bar: a gap of about 0.03 is noise
The same unchanged variant (`testkit/evals/character/variants/before-her-voice`) scored 0.690/0.710, 0.666/0.674 and 0.678/0.684 in three held-out CI runs, so a whole-set gap of about 0.03 between shipped and before is noise. Per-category gaps (good news, advice, many_questions) are not covered by that noise estimate; say so when reporting them.

<!-- librarian {"since":"2026-12-24","evidence":["ca8e3401:L1963 tool","ca8e3401:L2261 tool","ca8e3401:L2277 tool"],"by":["claude-code"]} -->

## F-tests-61400 A change to the on-the-day line fails test_turn_vectors_are_current until the Swift fixtures are re-recorded
After the today-line wording changed, the gate step amika-brain/tests/test_brain_swift.py::test_turn_vectors_are_current (unverified) failed with `AssertionError: brain_turns.json is behind the Python brain: run amika-brain/tools/record_turns.py` and `turn failed: EmptyReply`. Fix that worked: `bash amika-brain/tools/phone_turn_vectors.sh` rewrote `AmikaCore/Tests/AmikaCoreTests/Fixtures/brain_turns.json` (307 turns), `context_lines.json` and `recall_sets.json`; then `tests/test_brain_swift.py` passed 7 of 7.

<!-- librarian {"since":"2026-12-24","evidence":["ca8e3401:L2209 tool","ca8e3401:L2214 tool","ca8e3401:L2220 agent"],"by":["claude-code"]} -->

## F-voice-61403 Pinned copies of the now block and leak sample break when the now-block wording changes
Changing the now-block wording broke `aLeakEndsHerReplyBeforeItsFirstWordHoweverTheStreamIsCut()` in `AmikaCore/Tests/AmikaCoreTests/PromptLeakTests.swift` (288 issues, each sample `Your own day, only if he asks: this morning`). Pinned copies of the same text are also in `amika-brain/tests/test_brain_protocol.py`, `amika-brain/tools/first_sound.py` and the `now-lean` and `now-lean-noday` `examples.json` files under `testkit/evals/character/variants/`. Update all of them in the same commit as the wording change. Extends F-voice-61402.

<!-- librarian {"since":"2026-12-24","evidence":["ca8e3401:L1794 tool","ca8e3401:L1817 tool","ca8e3401:L1821 agent","ca8e3401:L1837 tool","ca8e3401:L2068 tool","ca8e3401:L2073 tool","ca8e3401:L2076 agent"],"by":["claude-code"]} -->

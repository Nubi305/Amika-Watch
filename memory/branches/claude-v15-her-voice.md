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

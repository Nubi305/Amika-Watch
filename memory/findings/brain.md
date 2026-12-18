---
title: Brain
type: findings
---
# Brain

## F-brain-01 Intel runner: a persona-first learn call slows her first word after it
Intel run 47055945729 (GitHub's Intel runner, gemma3:4b, not the user's Mac): with the learn call opening with her persona, her first word after a learn call took 7.4, 10.4 and 13.5 s over 3 rounds, against 6.6 to 7.6 s without it and 5.5 to 5.7 s after a plain Talk. The logs showed llama-server reused the slot in place and overwrote the conversation, so later Talks re-read it. The persona-first learn call also took facts from her persona text instead of what the user said. Reverted by D-074 (the learn call is asked without her persona again).

<!-- librarian {"since":"2026-12-03","evidence":["ca86516d:L13975 agent","ca86516d:L13986 agent","ca86516d:L14073 agent"],"by":["claude-code"]} -->

## F-brain-02 Her kept history does not match what was sent, so every Talk re-reads the conversation (estimate, not measured)
The Mac brain's kept history is not exactly the history that was sent, so the model cache cannot resume after her persona on each turn, and her brain re-reads the whole conversation. Estimated cost: about 7 to 15 s per turn on GitHub's slower Intel runner; not measured yet. The claude/v15-mac-brain worker is measuring an exact-as-sent history with chunked dropping on the Intel runner. The lead's conditions: a measured gain, no loss on the held-out character score, and the exact history (which may hold calendar and weather context) stays in memory only; her saved history on disk stays as it is.

<!-- librarian {"since":"2026-12-03","evidence":["ca86516d:L14153 agent","ca86516d:L14157 agent"],"by":["claude-code"]} -->

## F-brain-03 On GitHub's Intel runner, 'Amika, look' took 65-79 s to first sound with gemma3:4b; shrinking the photo did not help
Measured on GitHub's Intel test machine (not the user's Mac), 2026-12-03. Time to first sound was 65-79 s. Shrinking the image changed nothing, because the vision model reads every image at the same cost (image tokens fixed). The lead's target: a sound within 2 s and a first real sentence within 20 s on the runner. The 120 s and 135 s timeouts stay only as a safety net.

<!-- librarian {"since":"2026-12-03","evidence":["ca86516d:L15263 agent","ca86516d:L15268 agent"],"by":["claude-code"]} -->

## F-brain-04 Gemma 4 did not fail; our engine fed it the Gemma 3 chat format, so replies ended before any words
Found by mind-next: the engine's conversation format was Gemma 3's, so Gemma 4 ended its replies before saying anything. mind-next wrote the correct formats for Gemma 4 and Qwen 3.5 and checked them against the model files. It now scores gemma3:4b, Gemma 4 in two sizes and Qwen 3.5 on the test sets, and switches her mind only if one clearly beats gemma3:4b. Results pending.

<!-- librarian {"since":"2026-12-05","evidence":["ca86516d:L32069 agent"],"by":["claude-code"]} -->

## F-brain-23600 Mac brain's crisis hold moves a fact to the turn after next
With the verdict hold on (D-469 H4), a fact from turn N reaches the prompt of turn N+2, not N+1; turn N's words are in N+1's history. On a made-up 40-turn script: 0 of 39 next-turn prompts missed both the words and the fact; without the hold, 16 carried N's fact. Tests that expected a fact after one turn must change: amika-brain/tests/test_bridge_live.py test_she_remembers_and_delete_all_wipes_her_memory (now three turns), and amika-brain/tests/test_phone_turns_bridge.py (fails check_all; two-turn patch proposed).

<!-- librarian {"since":"2026-12-15","evidence":["169e526f:L13654 agent","169e526f:L13659 agent","169e526f:L13699 tool","169e526f:L13989 agent","169e526f:L14003 agent"],"by":["claude-code"]} -->

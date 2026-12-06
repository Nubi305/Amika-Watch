---
title: Notes from branch claude/v15-crisis-reach
type: branch-notes
branch: claude/v15-crisis-reach
---
# Notes from branch `claude/v15-crisis-reach`

New notes filed and saved on this branch (D-148): one entry per id, each added at the end. The home branch reads this file in at its next sync and never edits it; a note here that starts "Replaces D-x" takes D-x's place there.

## D-73500 Eval's Swift brain runs her turn through MindGovernor and BrainMindModel, as the app does
Decision: the character eval's Swift brain (amika-phone-turn) reads her mind through MindGovernor and her turn through BrainMindModel, with her persona's whole fixed prefix (system and example exchanges) saved and restored, the same as the app. The bare engine path (EngineMind, system-only prefix) is not used for the re-run.
Why: the lead's message: "Use the governor like the app does, not a bare engine, so the re-run measures the app's path." Our diff found the prefix boundary differs (system only vs system plus examples), which can change sampled text (F-mind-11).
Rejected: the bare-engine EngineMind path, which is what held-out 47508063289 measured.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L2427 tool","8072da25:L2430 agent","8072da25:L2341 agent"]} -->

## F-build-23600 Thread.sleep is unavailable inside async Swift tests on Linux
Thread.sleep(forTimeInterval:) (unverified) in an async test fails to compile on Linux Swift 6.2: "error: class method 'sleep' is unavailable from asynchronous contexts". Use a gate (a DispatchSemaphore that the test releases) instead.

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2368 tool","722d2df1:L2375 agent"],"by":["agent"]} -->

## F-build-73500 The mind.yml linux job's llama.cpp build failed with cc: error: unrecognized command-line option…
The mind.yml linux job's llama.cpp build failed with `cc: error: unrecognized command-line option '-Wunreachable-code-break'; did you mean '-Wunreachable-code'?`. ggml chose clang's warning flags while `cc` is gcc in the container. Fixed in tools/mind/build_llama_linux.sh by pinning one compiler family for C and C++ (clang when present).

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2085 tool","fa7f166a:L2091 agent","fa7f166a:L2096 tool"]} -->

## F-build-73501 Removing .build/x8664-unknown-linux-gnu/debug/MindLlama.build made swift test in…
Removing `.build/x86_64-unknown-linux-gnu/debug/MindLlama.build` made `swift test` in AmikaCore/MindLlama fail with `error: unable to load output file map` (output-file-map.json noEntry), then `error: fatalError`. What worked: `rm -rf .build` in AmikaCore/MindLlama, then `swift test` passed 16 tests in 4 suites.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2103 agent","fa7f166a:L2104 tool","fa7f166a:L2108 agent","fa7f166a:L2109 tool"]} -->

## F-build-73502 Removing .build/x8664-unknown-linux-gnu/debug/MindLlama.build made swift test in…
Removing `.build/x86_64-unknown-linux-gnu/debug/MindLlama.build` made `swift test` in AmikaCore/MindLlama fail with `error: unable to load output file map` (output-file-map.json noEntry), then `error: fatalError`. What worked: `rm -rf .build` in AmikaCore/MindLlama, then `swift test` passed 16 tests in 4 suites.

<!-- librarian {"since":"2026-12-05","updated":"2026-12-05","evidence":["722d2df1:L2376 tool","722d2df1:L2386 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2103 agent","fa7f166a:L2104 tool","fa7f166a:L2108 agent","fa7f166a:L2109 tool"]} -->

## F-crisis-23600 Crisis screen: a long turn before drowns a short crisis line (mean pooling); read this turn alone past 12 pieces
The screen (bge-small + LoRA, mean pooling, 128 tokens) learned only lines of at most 25 pieces; the longest turn before in any trained/dev pair is 12 pieces. A long turn before dilutes a short crisis line even when both fit in one read. On `tests/data/crisis_long_pairs.txt` (40 crisis + 40 ordinary lines after long ordinary turns, made up, never trained on), Bridge float32, local: keeping the turn before's last pieces to fill the read cards 1/40; last 64 pieces 8/40; 32: 21/40; 16: 32/40; this turn alone 39/40 (false 4/40, same as the lines alone). Rule shipped in round 5 (`LONG_BEFORE` in `bridge/crisis_model.py`, `CrisisScreenModel.longBefore`, both 12): a turn before over 12 pieces, or a pair over 126 pieces, means this turn is read alone; any text over 126 pieces is read in 126-piece windows (stride 63, the last ending at the text's end), max P(card). The tokenizer cut now keeps the END. Today's sets unchanged (1,606 readings, max P(card) change 1e-8). One long turn with a crisis line inside is still a model limit (1/40 carded in windows); smaller windows flag ordinary text (32 pieces: 15/40). Real fix: training on long contexts. Swift vs Python on the same fp16 file: 320 long readings, max diff 1e-6 (`CrisisScreenLongParityTests`, `export_crisis_screen.py --long-vectors`).
Why: fable-review-core F-1: the pair was cut from the front, so this turn was never read after a long one

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## R-73500 Start every worker with node .context-librarian/cli.mjs handoff <its branch> --task <its brief file> and paste what it p
The user, 2026-12-05: "From now on, start every worker with node .context-librarian/cli.mjs handoff <its branch> --task <its brief file> and paste what it prints into the worker's first message."

<!-- librarian {"since":"2026-12-05","evidence":["ca86516d:L29890 person"],"by":["agent"]} -->

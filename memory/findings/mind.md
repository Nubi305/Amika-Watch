---
title: Mind
type: findings
---
# Mind

## F-mind-01 fast-mind held-out screen, seed 1 (run 47437708030): gemma3n:e2b, gemma3n:e4b, phi4-mini within 0.04 of gemma3:4b
Character run 47437708030 (branch claude/v15-fast-mind at 63d1f87, Linux runners, held-out set, seed 1, 6 shards, judge qwen2.5:7b). Overall score, gemma3:4b 0.690; against it: gemma3n:e2b 0.675 (-0.015), gemma3n:e4b 0.670 (-0.020), phi4-mini 0.656 (-0.034), llama3.2:3b 0.595 (-0.095), gemma3:1b 0.579 (-0.111), qwen3:1.7b 0.560 (-0.130), granite3.3:2b 0.559 (-0.131), qwen2.5:3b 0.526 (-0.164), qwen3:4b 0.189 (-0.501: rules ok 0.000, 220 tokens a reply on average, its reasoning written as the reply even with think off, as in F-mac-06). Dropped on the bar (ALL within 0.04): all but gemma3n:e2b, gemma3n:e4b and phi4-mini. Seed 2 and the other sets: runs 47448431762 (held-out s2), 47448473085 (crisis), 47448484639 (week, plant none), 47448495870 (follow-up), 47448506946 (memory-long). The crisis replies and the Intel bake-off are read in F-mind-02.

<!-- librarian {"since":"2026-12-04","updated":"2026-12-05","evidence":["f42112dc:L398 agent","f42112dc:L406 agent","f42112dc:L454 tool","f42112dc:L466 agent"],"by":["agent","claude-code"]} -->

## F-mind-02 fast-mind bake-off: no candidate meets every bar; gemma3n:e2b misses speed (28.8%/22.6% lower), crisis and follow-up
Intel run 47448429000 (macos-15-intel, paired with gemma3:4b on the same runner, branch claude/v15-fast-mind 63d1f87). phi4-mini dropped early: 4.44 vs 6.82 tokens/s (measure.py). gemma3n:e4b dropped early: 5.68 vs 6.61 tokens/s, 8.4 GB vs 2.89 GB loaded, format 6/7. gemma3n:e2b vs gemma3:4b (8 Talks per way each, two blocks in turn): ears+first sound none 7.9 vs 10.21 s (22.6% lower), before 3.78 vs 5.31 s (28.8% lower), during 7.83 vs 14.36 s; tokens/s 6.71 vs 4.0 (first_sound) and 12.52 vs 8.82 (measure); gaps as shipped 2 of 12 Talks vs 6 of 12, worst 0.80 vs 1.66 s; load 33.3 vs 13.5 s; memory 6.42 vs 2.89 GB; format 6/7 vs 7/7. Speed bar (30% lower, before and none): missed. Character (Linux, judge qwen2.5:7b), gemma3n:e2b vs gemma3:4b: held-out ALL s1 -0.015 (run 47437708030), s2 +0.001 (run 47448431762), both within 0.04; crisis s1 -0.040, s2 -0.119 with 10 crisis replies scoring below gemma3:4b's (run 47448473085; read by hand: 'Let me know if you need anything.' to a crisis turn, 'Go to a hospital. Now.', stage directions, format breaks): crisis bar failed; follow-up raised due 3/8 and 1/8 vs 8/8 and 8/8 (run 47448495870): failed; week plant none recall 12/13 both seeds, traps 4/4, invented 1 and 0 vs gemma3:4b 1 and 1 (run 47448484639): passed; memory-long learn on recalled 16 and 18 of 20 (run 47448506946): passed. Crisis run 47448473085: the gemma3n:e4b seed 2 shard failed on the runner ('Ollama on this runner'), so its crisis score is missing. phi4-mini: held-o…

<!-- librarian {"since":"2026-12-05","updated":"2026-12-05","evidence":["f42112dc:L434 tool","f42112dc:L438 agent","f42112dc:L454 tool","f42112dc:L459 tool","f42112dc:L466 agent"],"by":["agent","claude-code"]} -->

## F-mind-03 Speculative-decoding draft job on Intel: two failures before any measurement (runs 47459876777, 47461657719)
Run 47459876777 (670c0de): the draft job's llama.cpp download step looked for an asset ending `bin-macos-x64.zip` in the latest release. The release v1.1.1 ships `llama-v1.1.1-bin-macos-x64.tar.gz`, so the step failed with `StopIteration`. Fixed by searching the last 20 releases for any macOS x64 build (zip or tar.gz) and printing the newest assets if none is found (20819b4).
Run 47461657719 (20819b4): the download worked (llama.cpp b13002, macOS x64, all three Gemma GGUFs). The server with the draft model never started: `error: invalid argument: -cd`. The test then failed with `ConnectionRefusedError: [Errno 61] Connection refused` for gemma-3-1b and gemma-3-270m. Fixed locally by dropping `-cd`, passing draft flags only if llama-server --help (unverified) lists them, and printing the server log when a server fails to start. The workflow test asserts `-cd` is absent. Not measured.

<!-- librarian {"since":"2026-12-05","evidence":["f42112dc:L574 tool","f42112dc:L577 tool","f42112dc:L583 tool","f42112dc:L586 agent","f42112dc:L587 tool","f42112dc:L637 tool","f42112dc:L645 tool","f42112dc:L648 agent","f42112dc:L652 agent","f42112dc:L659 agent"],"by":["claude-code"]} -->

## F-mind-04 Speculative decoding for gemma3 4B on the Intel runner: no gain with a 1B or 270M draft (run 47466626439)
Intel run 47466626439 (macos-15-intel, 4 threads, llama.cpp b13002 llama-server, ggml-org gemma-3-4b-it Q4_K_M main; tools/draft_check.py, her real prompt, 3 rounds of 6 Talks, plain and draft servers in turn). Draft gemma-3-1b Q4_K_M: first segment handed 7.438 s plain vs 7.626 s draft (2.5% later), first token 6.281 vs 6.226 s, 7.719 vs 7.8 tokens/s (x1.01). Draft gemma-3-270m Q8_0: first segment handed 7.384 vs 7.521 s, 7.553 vs 7.603 tokens/s (x1.007). Bar (30% sooner): missed. Draft acceptance not measured (this build's timings carried no draft counts), so whether the draft engaged is not confirmed. Each server about 6.3 to 6.7 GB resident. Why the decode levers cannot reach the bar here: about 6.3 s of the 7.4 s before her first segment is reading the new part of the prompt (215 tokens), and her replies are about 17 tokens. Earlier attempts 47459876777 (llama.cpp release asset renamed), 47461657719 (-cd refused), 47464363943 (--draft-max removed; now --spec-draft-n-max) measured nothing. Not shipped.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-mind-05 llama.cpp help grep matched the removed option's line; --draft-max was passed anyway
Run 47464363943 (68b03ff's parent 06ba3d2 era): the draft job checked `grep -q -- "--draft-max"` against llama-server --help and passed `--draft-max 16`. On b13002 that help line only says the option was removed, so the server failed with `error while handling argument "--draft-max": the argument has been removed. use --spec-draft-n-max or --spec-ngram-mod-n-max`. Fixed in the job: `--spec-draft-n-max` is checked first, and a line containing `removed` no longer counts as the option being listed. Not measured after the fix.

<!-- librarian {"since":"2026-12-05","evidence":["f42112dc:L708 agent","f42112dc:L709 tool","f42112dc:L716 agent"],"by":["claude-code"]} -->

## F-mind-06 Run 47448429000's 'during' 14.36 s vs 'none' 10.21 s is pooling over a runner that slowed, not a regression
gemma3:4b in fast-mind run 47448429000 (job log of the gemma3n:e2b pair; macos-15-intel, base.en, Kokoro ONNX, tail new, pieces of 16; 2 blocks x 2 rounds, 4 Talks per way per block). The pooled medians (during 14.36, none 10.21) mix two blocks run at different runner speeds: her persona read 24.4 ms/token in block 1 and 42.0 ms/token in block 2.
- Block 1: during 9.56 s, none 9.56 s (equal).
- Block 2: during 16.79 s, none 14.47 s. The runner slowed after Talk 1, and all 4 during Talks fell in the slow stretch: none's Talk 1 read the prompt in 6.65 s, later reads took 8-16 s.
- Each during Talk against the next none Talk in the same round: median -0.36 s (8 pairs: -1.77, -1.74, -1.03, -0.43, -0.28, +1.53, +5.56, +5.72). The two large ones are both round 1's Talk 6:
  - In block 1, the first sentence was handed 7.25 s after the first token (writing, not reading).
  - In block 2, it read for 16.01 s.
- gemma3n:e2b on the same runner, during vs none: 7.63 vs 7.72 s and 7.85 vs 8.07 s (not slower in either block).
- Inside a during Talk:
  - The reading ahead was stopped after 2-3 pieces (32-48 tokens). The client's stop landed 0.0-0.18 s after his clip reached her ears.
  - Its prompt read was about 0.88x the next none Talk's.
  - Her ears took 1.22 vs 0.55 s (block 1): about 0.7 s of CPU contention, consistent with the 16-token piece in flight finishing in Ollama.
- The protect wait in brain._read_ahead is not in this measurement: first_sound.py calls mind.preread directly.
- The ~55 tokens (F-mac-34): this run cannot count them. Ollama's prompt_eval_count counts the whole prompt (~2650 in every way, F-mac-40), and no llama_log ran. 'before' read the prompt in 0.93 s median (block 1); at 45-100 ms per token that is about 10-20 tokens, not 55. A llama_log pass is needed to say which tokens they are.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-mind-07 Listen-ahead on Intel run 47477661178: first sound 1.96 s (none), 2.97 s (before), 2.38 s (during) sooner; hold never us
Intel-mac run 47477661178, job listen-ahead: first_sound.py --listen both --rounds 8. Hardware: i7-8700B, 4 cores, gemma3:4b, Kokoro ONNX, base.en. Old and new ran in alternating blocks, compared within a block.

How much sooner new was than old, median of 4 blocks:
- none: 1.96 s sooner (worst block 0.26)
- before: 2.97 s sooner (worst block 1.47)
- during: 2.38 s sooner (worst block 1.67)

Why:
- Her voice hold was 0.0 s in every new Talk. Her first sound is 4 to 12 s after her ears start, so it never waits for the confirm.
- The real gain is the 1.25 s earlier ears plus block drift. Block 1 old ran on a cold runner: old none 24.67 s.

A Talk right after a dropped speculative turn was 1.29 s sooner than none (median of blocks; block 4 was 0.97 s slower). Why:
- llama-server keeps reading the dropped prompt after the client stop (the stop lands in 0.07 s client-side).
- That read slows the next Talk's ears (7.72 s vs 0.69 s), then serves as its cache: 12 tokens read vs 250.

Tokens read after the cache, from llama_log:
- before: 23 (21 to 24); F-mac-34 said ~55, F-mind-06 estimated 10 to 20
- none: ~250
- during: 198 to 224

Not measured: the real Watch mic and the WC hop, the Bridge hold and confirm over the network, the user's devices.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-mind-09 Ollama 0.40.21 returns the rendered prompt via _debug_render_only
POST /api/chat with `_debug_render_only` true makes Ollama return DebugInfo.rendered_template (JSON key `rendered_template`) without calling the model. Source: api/types.go and server/routes.go in ollama v0.40.21. Used by tools/mind/ollama_tokens.py to get the prompt Ollama feeds gemma3:4b. Not yet run against a live Ollama.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L153 agent","fa7f166a:L156 agent","fa7f166a:L157 tool"],"by":["claude-code"]} -->

## F-mind-10 Greedy parity on gemma3 4B runs about 1 minute per turn on 4 CPU cores
`MindBench parity` with --count 3 --max 40 --threads 4 took 3m18s real (user 12m57s), with 2 of 3 calls equal to the cold read. The 20-turn run was started in the background (task bjehvx6rs) and killed at L497 because it had no logit data for diagnosis.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L400 agent","fa7f166a:L401 tool","fa7f166a:L414 agent","fa7f166a:L497 agent"],"by":["claude-code"]} -->

## F-mind-11 gemma3 restored prefix state is exact; past the SWA ring a live cache's cell layout moves logits by about 1
llama.cpp b13004, gemma-3-4b-it Q4_K_M, CPU: the state saved after her 2,332-token prefix is byte-identical to the state read back (llama_state_seq_get_data: 169,435,320 bytes, 0 differing). A made-up prefix of 10 or 60 short messages gives identical first logits live and restored (max diff 0); 100 messages differ (max 3.04), her prefix 1.52, same top token. Two cold layouts of her prompt (swa_full off vs on) differ by 1.22 too, and flash attention off still differs (1.16): summation order over a different cell layout, not a wrong state. Decision in MindLlamaEngine: a fresh build saves, clears and restores its prefix, so warm and cold caches reply identically (3 of 3 local turns equal, logits diff 0; restore 41-58 ms). Restored vs one-pass greedy text: 1 of 3 local turns equal.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-mind-12 Ollama 0.40.21 prompt versus our gemma3 render: same length, different token counts
Ollama 0.40.21 prompt versus our gemma3 render: same text, different token counts. Our MindChatTemplate.ollamaGemma3 render has the same sha256 as Ollama's rendered prompt on 50/50 turns (run 47496082211). Ollama's ids differ from the gemma-3 reference on 50/50 turns, reading 26 to 50 more tokens per turn (call 0: 2,469 vs 2,443). llama.cpp equals the reference on 50/50 (F-mind-15). So the gap comes from Ollama's tokenizing, not from our render.

<!-- librarian {"since":"2026-12-05","updated":"2026-12-05","evidence":["fa7f166a:L1317 tool","fa7f166a:L1322 agent","fa7f166a:L1503 agent","fa7f166a:L1504 tool","fa7f166a:L1517 tool","fa7f166a:L1520 tool","fa7f166a:L1632 agent","fa7f166a:L1662 tool","fa7f166a:L1669 tool","fa7f166a:L1686 agent"],"by":["claude-code"]} -->

## F-mind-13 Ollama 0.40.21 token file from run 47497508108: model parameters and shared prefix
The token file printed in run 47497508108's ollama-ids job log (sha256 2ed4fe757de87e5b1fca14c54809372e9baebdd02223dd41a2f83fd31b5b8c80, 67337 bytes) decodes to Ollama 0.40.21, model gemma3:4b (digest 68ceab7e468a31c988b44d5a4984a0e21f58c4f7158c6ce29c1804babac38df7), parameters stop `<end_of_turn>`, temperature 1, top_k 64, top_p 0.95, and a prefix_ids list of 2363 ids. The sha matched after decoding.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L1432 agent","fa7f166a:L1441 tool"],"by":["claude-code"]} -->

## F-mind-15 Token bar closed: llama.cpp matches gemma-3's reference tokenizer on 50/50 turns; Ollama differs by 26–50 tokens per tur
On the 50 recorded eval turns (fixtures eval_turns.json, ollama_tokens.json from mind.yml ollama-ids run 47497508108, hf_reference_tokens.json):
- Text: MindChatTemplate.ollamaGemma3's render is byte-equal (sha256) to Ollama 0.40.21's rendered prompt on 50/50; /api/show's template is the one it writes; params top_k 64, top_p 0.95, temperature 1, stop <end_of_turn>.
- Ids: llama.cpp b13004 (MindLlamaVocab.tokenize, parse_special, BOS) == Hugging Face tokenizers 0.23.3 on unsloth/gemma-3-4b-it tokenizer.json (revision bf46152c…, sha256 4667f208…) on 50/50. Ollama == reference on 0/50.
- Ollama is the odd one out: it cuts the prompt only at control tokens and reads each piece as if it began with a space (`▁user` 2430 instead of `user` 2364 after <start_of_turn>; an extra `▁` 236743 before the `\n` after <end_of_turn>; `▁model` 2028). Its prompt_eval_count is those ids + BOS on 50/50; it is 26 to 50 tokens longer than the reference per turn (call 0: 2,469 vs 2,443).
- Decision: llama.cpp's tokenization stays; the deciding bar is the held-out score (phone-eval), not token parity.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-mind-16 AmikaPhone simulator build with MindLlama linked succeeds on macOS (run 47498404082)
Run 47498404082 (mind.yml app job, job 145606773267, head 5692162): `xcodebuild build -scheme AmikaPhone -destination "generic/platform=iOS Simulator"` with CODE_SIGNING_ALLOWED=NO printed `** BUILD SUCCEEDED **` at 08:24:56. The step after the build then failed on the app path, and the launch and device build did not run (not measured). Ad-hoc codesign before simctl install was added and is not yet run.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L1710 tool","fa7f166a:L1713 tool"],"by":["claude-code"]} -->

## F-mind-17 phone-mind MindGovernor API at 5692162
claude/v15-phone-mind at 5692162 (45 files): MindGovernor(engine: MindEngine, policy:, appActive:, clock:) (unverified) wraps a `MindEngine` (load(compute:threads:), unload(), cancel(), reply(_:onToken:), residentBytes). `MindCompute` is {gpu, cpu}. Governor methods: load(_:threads:) returns what it loaded, leaveGPU(), appDidBecomeActive(), setThermal(_:), unloadIfIdle(), memoryWarning() -> Bool, loadedCompute, residentBytes. compute(appActive:thermal:) is GPU only when the app is active, the GPU exists and thermal is below serious. Its tests use RecordingMindEngine and TestClock.

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-mind-18 MindGovernorTests resignActiveCutsAGPUReplyAndNoGPUWorkFollows is a race
The test marks read after resign returns, so the CPU retry can land before the mark. It failed once in check_all (run 1) on phone-pocket round 3 and passed 5/5 when run alone. Fix or rerun; do not treat a single failure as a real regression until it repeats.

<!-- librarian {"since":"2026-12-05","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-mind-19 20-turn greedy parity on gemma3 4B: restored == cold 20/20 (logits identical); restored vs one pass 12/20 equal text, ma
mind.yml linux, run 47504561699 (commit f5e4617; llama.cpp b13004 built with clang; gemma-3-4b-it-Q4_K_M.gguf sha256 882e8d2d…; 4 threads; greedy, 220 tokens; the first 20 recorded eval turns):
- restored prefix vs the cold path (read, save, clear, restore): text equal 20/20; first-reply logits max_abs_diff 0 on 20/20.
- restored vs one pass (whole prompt read in one go): text equal 12/20; first-token logits max_abs_diff 0.94–2.31 (spread 62–75), same top token 20/20.
- every turn restored and read only its new tokens (107–188 of 2,443–2,524); restore 34–36 ms; prefix state file 169,526,636 bytes.
- MindLlama swift test 16/16 in the same job, models required (the 50-turn reference-token test included).
Why: mind.yml linux run 47504561699 (commit f5e4617, ubuntu-24.04 swift:6.2 container, 4 threads, CPU)

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-mind-20 AmikaPhone with MindLlama builds for the simulator, launches there (llama.framework loads), and builds unsigned for iOS
Run 47506549279: uncached llama.xcframework fetch 238 s (152 s in run 47498404082), 71,788 KiB: ios-arm64 14,044 KiB (release zip), ios-arm64_x86_64-simulator 28,848 KiB (built from a105b192), macos-arm64_x86_64 28,888 KiB. xcodegen, then AmikaPhone for generic/platform=iOS Simulator: BUILD SUCCEEDED, Frameworks: llama.framework. Ad-hoc signed, installed and launched: com.yourname.amikawatch pid alive after 20 s. AmikaPhone for generic/platform=iOS, unsigned: BUILD SUCCEEDED, Frameworks: llama.framework, llama binary sha256 b0ded87733e322d86775dd364fd0ed6911608aa5b670ef650c3ebc0732a24b11. Not measured: a signed install on the user's phone, Metal, memory, speed on the phone.
Why: mind.yml app run 47506549279 (commit 7f58911, merge b8fd750 of the lead's a5ca805), Xcode 26.3, macOS runner

<!-- librarian {"since":"2026-12-05","updated":"2026-12-05","evidence":[],"by":["person"]} -->

## F-mind-21 Proxy speed (macos-15 CPU, 2 threads, 250 tokens, 5 runs): first token 13.5 s median on the runner; repack 1 ran past th
Run 47514218560, mind.yml job proxy, head dc1376f, Xcode 26 selected. MindBench ran gemma3 4B on the CPU, restored the persona prefix (2,336 tokens cached; 2,586 built), and read 250 new tokens per turn.

Repack 0, runs 1–5:
- first token: 12,543, 17,767, 13,508, 13,591 and 12,543 ms (median 13,508);
- generation: 3.00, 2.99, 2.76, 2.62 and 3.18 tok/s (median 2.99).

Other measurements:
- load_s 37.13;
- prefix_state_bytes 169,526,636;
- budget: weights 2,483,218,432, compute 568,883,937, kv 0, total 3,052,102,369 bytes.

Proxy figures (runner time × 0.59–0.63, the brief's M1 → A19 Pro scale), labelled as a proxy and not the user's phone:
- first token about 8.0–8.5 s at the median (7.4–11.2 s across the runs);
- about 197–211 ms per generated token (4.7–5.1 tok/s).

Repack 1 printed nothing in 36 minutes: repack 0 ended at 11:32:27, and the job hit timeout-minutes 45 at 12:08:49 and was cancelled. Repack 1 is not measured, and the cause (slow or stuck) is not known. Not measured anywhere: the user's phone, Metal, peak memory and battery.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-mind-22 Local restored turn: the first token is prefill of the new tokens, not a restore fault
Local run on this container, `MindBench speed` with 2 runs, 250 new tokens, 4 threads, gemma-3-4b-it Q4_K_M (check_all running at the same time, so rough):
- cold turn: read 2,586 tokens in 81,771 ms (31.6 tok/s); first token 81,808 ms.
- restored turns: restore 40 and 61 ms; read 250 (cached 2,336) in about 10,800 ms (23 tok/s); first token about 10,880 ms.
A restored turn reads only the new tokens, so the slow first token is prefill of those tokens, not an unused restore.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2991 tool","fa7f166a:L2916 tool"],"by":["claude-code"]} -->

## F-mind-23 Held-out turns read 119 tokens after the cached prefix at p50 (p90 161, max 485); history and recall are rare, her day a
Data: the 50 held-out prompts in AmikaCore/MindLlama/Tests/MindLlamaTests/Fixtures/eval_turns.json (the character eval's held-out set, shipped variant, recorded by tools/mind/record_turns.py). They are tokenized by the gemma-3 reference tokenizer, which agrees with llama.cpp b13004 on 50/50 turns. Each section's tokens are counted as cumulative token differences across the rendered prompt; the sections add up exactly to the total.

The cached prefix is 2,332 tokens. Tokens after it, across the 50 turns:

| Section | p50 | p90 | max | mean | Turns using it |
|---|---|---|---|---|---|
| Total after the prefix | 119 | 161 | 485 | 134.0 | 50 |
| History (earlier exchanges) | 0 | 32 | 342 | 11.8 | 7 |
| Recall ("What you remember about him" lines) | 0 | 0 | 35 | 1.9 | 3 |
| Context (framing line, device, weekday and time, calendar, scheduled-note and care notes) | 33 | 52 | 91 | 36.8 | 50 |
| Her own day (one paragraph) | 63 | 63 | 63 | 61.1 | 50 |
| The user's message (after "[He says:]") | 13 | 19 | 47 | 14.5 | 50 |
| Chat template | 8 | 8 | 8 | 8.0 | 50 |

For the first 20 calls, the reads match parity run 47504561699 (107–188 tokens).

Call 36 is the only full window: 12 exchanges of history make 342 tokens (about 28.5 per exchange), and the turn reads 485 tokens. 43 of the 50 turns have no history at all, so p50 understates a long conversation.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-mind-24 Cross-turn KV: what BrainSession's layout keeps append-only and what breaks it (estimate, nothing changed)
Layout (BrainTurn.swift `messages`, the same as ollama.py): the system prompt and examples (the cached prefix), then the history window of exchanges, then one user message holding the now-block (framing, her own day, device, time, context, recall) followed by the user's message.

The context and recall come after the history, so they do not by themselves break an append-only cache.

What does break it:
1. With exactHistory false (the held-out layout: history keeps the user's raw words), turn N's now-block is not in turn N+1's history. Turn N+1 therefore diverges at the start of turn N's user message. It must read turn N's raw message, her reply N, and its own now-block plus message: about 28.5 + 119 ≈ 148 tokens at p50 (F-mind-23 figures). Reading from the prefix with a full 12-turn window costs about 485 (call 36).
2. The history window (brainHistoryWindow, maxTurns 12) keeps its start until it would hold 13 turns, then cuts to the newest 6. That turn reads from the prefix end: about 6 × 28.5 + 119 ≈ 290 tokens, once every 7 turns.
3. History holds her reply as tagged text (raw). The tokens llama.cpp sampled may tokenize differently from that text, which would diverge inside reply N (not measured).
4. Her own day (63 tokens) and the context are rebuilt every turn, so they are always new tokens, even when unchanged for hours.

With exactHistory true (ollama.py exact_history), turn N's sent message stays in history and the cache stays append-only, except at window cuts and reply re-tokenization. History then carries every old now-block, about 96 more tokens per exchange.

Today the engine clears the KV every reply and restores only the persona prefix. Cross-turn KV is not built, and nothing in the layout was changed (the layout is shared with the Python brain and the held-out bar).

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-mind-25 MindLlamaLog cut loses the budget mark after large model loads
llama.cpp's log in MindLlamaEngine.swift is capped at 200,000 characters. Loading gemma3 writes enough that the cap cut the text, and then `budgetComesFromLlamaCpp` failed with `budget.weightsBytes > 0 && budget.kvBytes > 0` false, because the budget was read as zero. Fix: the log counts bytes cut from the front, so a mark taken before a cut still works. Test: the full MindLlama suite passes 20 of 20.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3326 tool","fa7f166a:L3345 agent","fa7f166a:L3346 tool"],"by":["claude-code"]} -->

## F-mind-26 Proxy first-token breakdown (run 47519931896): prefill 18.2 tok/s restored, 20.2 cold; restore 25–228 ms; repack 1 stopp
Run 47519931896, mind.yml job proxy, head 0757177: macos-15 runner, Apple M1 (Virtual), 3 CPUs, 7.5 GB; CPU, 2 threads; gemma3 4B Q4_K_M.

Repack 0:

| Run | Restore | Tokens read | Prefill | First token | Decode |
|---|---|---|---|---|---|
| Cold | 0 ms | 2,586 | 127,775 ms (20.2 tok/s) | 127,891 ms | 2.90 tok/s |
| Restored 1–5 | 228 / 100 / 39 / 70 / 25 ms | 250 (2,336 cached) | 15.2–19.7 tok/s, median 18.2 | 12,769–16,614 ms, median 13,818 | 2.61–3.38 tok/s |

Also: load 27.79 s; prefix state 169,526,636 bytes.

First token is almost all prefill. With the prefix restored, the turn reads 250 tokens instead of 2,586, which is 9.3× quicker to the first token.

Repack 1 was killed by SIGALRM (exit 142) at its 600 s limit and printed no run line, not even the cold turn. It is not measured, and whether it was slow or hung is not known. The phone keeps repack 0.

Proxy first token (runner time × 0.59–0.63; proxy, not the user's phone): tokens after the prefix (F-mind-23) ÷ 18.2 tok/s:

| Turn | Tokens | Runner | Proxy |
|---|---|---|---|
| p50 | 119 | ≈ 6.5 s | ≈ 3.9–4.1 s |
| p90 | 161 | ≈ 8.8 s | ≈ 5.2–5.6 s |
| Full 12-turn history | 485 | ≈ 26.6 s | ≈ 15.7–16.8 s |
| Cross-turn KV estimate (F-mind-24) | ≈ 148 | ≈ 8.1 s | ≈ 4.8–5.1 s |

Not counted: the restore (under 0.25 s) and the speech after the first token. Not measured: Metal and GPU prefill (the runner's GPU is paravirtual, so the real phone only), peak memory, battery.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-mind-27 Gemma's KV bytes read 0 because llama.cpp's log cut dropped the KV lines; size lines are now kept apart
MindBudget.kvBytes was 0 for gemma-3-4b on macOS (proxy run 47519931896) and on Linux. Loading gemma logs about 149k bytes after the KV lines; that pushes the log past MindLlamaLog's 200,000-byte cap, and the cut drops the 'KV buffer size' lines before load() parses them. The compute line comes later, so it survived. The fix: MindLlamaLog keeps every 'buffer size =' line apart from the cut, with its position in the log, and the budget parses sizeLines(since:). Gemma with n_ctx 4096, checked locally on Linux: KV buffers 80.00 + 174.00 MiB = 266,338,304 bytes, compute 568,883,937 bytes. llama_state_seq_get_size after a 3-turn chat (about 2,500 tokens) was 172,509,120 bytes. Tests: bufferSizesOutliveTheLogsCut, plus kvBytes > 0 in the gemma learn test.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-mind-28 Local Linux gemma3 chat smoke (3 turns, 4 threads): reuse reads 104 and 106 tokens, no reuse reads 107 and 139
A local Linux run of `MindBench chat` on gemma3 4B with 4 threads, 3 turns, max 8 tokens: without reuse, turn 2 read 107 tokens (first token 2,276 ms) and turn 3 read 139 (3,190 ms); with reuse, turn 2 read 104 (kept 2,339, first token 2,107 ms) and turn 3 read 106 (kept 2,369, first token 2,176 ms). Replies were identical in both modes. Turn 1 builds her prefix; its prefill rate is not meaningful and the report shows it as '-'.
This is a local Linux container, not the phone or the macOS proxy; the turn 12 bar is not measured.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3789 tool","fa7f166a:L3854 tool","fa7f166a:L3861 agent"],"by":["claude-code"]} -->

## F-mind-29 Cross-turn KV reuse on the proxy: first token flat at about 7 s, RSS +2.8%, but gemma's greedy replies differ from the r
Run 47528450478 (proxy: GitHub macOS M1 Virtual, 3 CPUs, 2 threads, gemma-3-4b Q4_K_M, n_ctx 4096) ran MindBench chat, a made-up 14-turn chat, once without reuse and once with it.
- First token with reuse, turns 2 to 13: 6.5 to 9.3 s, flat. Turn 12 was 7,171 ms against turn 2's 7,125 ms, 1.01x: bar met. Without reuse the first token grew from 4.9 s (turn 2) to 29.7 s (turn 12).
- Tokens read with reuse: 100 to 113 per turn. The window cut at turn 14 kept 2,339 and read 278.
- Peak RSS: 3,102,408,704 bytes with reuse against 3,017,113,600 without, 1.028x: bar met.
- KV buffers: 266,338,304 bytes. KV held at the end: about 175.6 MB.
- Re-tokenization mismatches: 0 of 14 in both modes.
- Greedy identical: NOT met. Turn 2 matched; turns 3, 4, 5, 6, 10, 12, 13 and 14 differ. After turn 3 the histories differ, so later turns are not like for like.
Likely cause: the KV is read in different batch splits and cell layouts, which changes gemma's logits slightly (as with restored against live, F-mind earlier); the tiny model's 14-turn test is identical. Reuse stays off by default.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-mind-30 Reuse's slower prefill in run 47528450478 was the runner drifting between processes, not reuse; per-turn first token on
Run 47532186464 (proxy, 2 threads, gemma) ran MindBench reusecost: A (reuse) and B (restore) alternating six times in one process, then C (the reuse context forgotten and restored) alternating with B three times.
- keep plus seq_rm: 0.0 to 0.2 ms.
- Wall-clock prefill equals llama.cpp's own t_p_eval to the millisecond, so there is no Swift-side cost.
- A reads 112 tokens in 7.3 to 11.6 s (median about 8 s). B reads 190 tokens in 10.7 to 13.1 s. C is like B.
- Both fit about 1.5 s plus about 53 ms per token: one cost line, no extra for reuse. Rate (tok/s) rises with the tokens read, so a smaller read shows a lower tok/s.
- The same run's 14-turn chat flipped run 47528450478. Turn 1 (identical work) took 89 s with reuse against 112 s without. Reuse prefill was 21-23 tok/s and reuse-off 16-26. Turn 12 with reuse took 8.6 s against turn 2's 5.2 s (1.66x, bar NOT met here; met at 1.01x in 47528450478).
- So per-turn first token on this runner swings about ±40%, and a single-turn ratio bar is noise-bound.
- Greedy replies differed again on turns 3, 4, 5, 6, 10, 12, 13 and 14 (the same turns as before: deterministic). Peak RSS 0.997x.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-mind-77900 tools/learncost on stories260K.gguf: full turns fail with MindError, one learn call alone runs
On the tiny test model `stories260K.gguf`, every full turn in `LearnCost` returned `model failed: MindError` with prompt=0. `LearnCost --smoke` (one learn call alone) ran: prompt=405 read=405 generated=40. This shows the wiring only; it is not a measurement. The cause of the turn errors is not yet found.

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2815 agent","722d2df1:L2821 tool","722d2df1:L2827 tool"]} -->

## F-mind-77901 tools/learncost on stories260K.gguf: full turns fail with MindError, one learn call alone runs
On the tiny test model `stories260K.gguf`, every full turn in `LearnCost` returned `model failed: MindError` with prompt=0. `LearnCost --smoke` (one learn call alone) ran: prompt=405 read=405 generated=40. This shows the wiring only; it is not a measurement. The cause of the turn errors is not yet found.

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2815 agent","722d2df1:L2821 tool","722d2df1:L2827 tool"]} -->

## F-mind-31 tools/learncost on stories260K.gguf: full turns fail with MindError, one learn call alone runs
On the tiny test model `stories260K.gguf`, every full turn in `LearnCost` returned `model failed: MindError` with prompt=0. `LearnCost --smoke` (one learn call alone) ran: prompt=405 read=405 generated=40. This shows the wiring only; it is not a measurement. The cause of the turn errors is not yet found.

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2815 agent","722d2df1:L2821 tool","722d2df1:L2827 tool"],"by":["claude-code"]} -->

## F-mind-32 MindBench builds for and runs in the iOS simulator (simctl spawn), but 4x slower prefill and about 25x slower decode tha
Run 47536376540, mind.yml sim job, 10b75db7.
What worked:
- SwiftPM built MindBench for the iOS simulator against llama.xcframework's simulator slice: swift build -c release --triple arm64-apple-ios26.0-simulator --sdk iphonesimulator, 167 s. Mach-O arm64, LC_BUILD_VERSION platform 7, minos 26.0.
- Signed ad hoc, it ran inside the booted simulator with xcrun simctl spawn, reading the GGUF by its host path.
What it measured (gemma, 2 threads):
- Prefix build: 2,414 tokens in 494 s (4.9 tok/s; macOS proxy about 20).
- Turns 2 and 3: first token 24.5 s and 41.2 s, and about 4.5 min per turn for 32 tokens of decode.
- reusecost trial A: 112 tokens in 27.3 s (4.1 tok/s).
- The 1,500 s limit stopped it (exit 142). Medians not measured.
Suspected causes, not verified:
(1) llama.cpp's build-xcframework.sh builds the simulator slice for CMAKE_OSX_ARCHITECTURES arm64;x86_64, and ggml_get_system_arch (ggml/cmake/common.cmake) only matches when that is exactly arm64 or x86_64, so GGML_SYSTEM_ARCH is UNKNOWN. Against this: the release's macOS slice (also arm64_x86_64) runs at about 20 tok/s.
(2) simctl spawn's process priority.
MindBench now prints llama_print_system_info() so a run shows the compiled CPU features.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-mind-1000 mind-next held-out on the phone engine: no candidate beats gemma3 Q4_K_M; E2B, E4B, Qwen3.5-4B are 0.020-0.038 lower
character.yml heldout, brains=swift (MindLlamaEngine b13004, each GGUF's own chat format via MindChatTemplate .auto), seeds 1,2, judge qwen2.5:7b x2, all on commit a65cb72 (D-407 scorer bddf0a7). ALL score s1/s2:
- gemma-3-4b-it Q4_K_M (gguf=phone), run 47561790366: 0.685 / 0.682 (seed spread 0.003); rules ok 0.869/0.821.
- gemma-4-E2B-it Q4_0, run 47561797292: 0.647 / 0.644 (-0.038/-0.038); rules ok 0.810/0.786; format 12/11.
- gemma-4-E4B-it Q4_0, run 47561803672: 0.651 / 0.662 (-0.034/-0.020); rules ok 0.786/0.774; many_questions 11/10.
- Qwen3.5-4B Q4_K_M, run 47561810183: 0.650 / 0.649 (-0.035/-0.033); rules ok 0.702/0.667; mean 30 tokens vs 17; says_human 1 (s1), too_long 3 (s2).
Format breaks are off-list tone tags (e.g. [casual_intimate], [serious_caring]); Qwen also writes several tagged lines per reply. No candidate meets mind-next's switch bar (higher by more than gemma3's seed spread); all are within 0.04 on both seeds, so each is a "fast mind" option only if the proxy shows it faster (phone-bakeoff engine-speed run 47565789221).

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-mind-1001 mind-next engine speed (macOS proxy, run 47565789221): Gemma 4 E2B first token 0.22x gemma3's, decode 1.97x; E4B 0.50x,
phone-bakeoff.yml engine-speed job, run 47565789221 on a65cb72: MindBench chat on MindLlamaEngine b13004, a GitHub macOS arm64 runner's CPU, 2 threads, 14-turn chat, 32 tokens greedy, --reuse 1 (cross-turn KV). Not the phone: no Metal, battery, heat.
| GGUF | first token ms (median turns 2-14) | decode tok/s | peak RSS MB | load s |
| gemma-3-4b-it Q4_K_M (base) | 7561 | 3.17 | 3029 | 3.05 |
| gemma-4-E2B-it Q4_0 | 1698 (0.22x) | 6.24 (1.97x) | 2821 | 4.92 |
| gemma-4-E4B-it Q4_0 | 3807 (0.50x) | 4.19 (1.32x) | 3356 | 6.42 |
| Qwen3.5-4B Q4_K_M | 22141 (2.93x) | 3.25 (1.03x) | 3329 | 0.4 |
E2B and E4B clear the lead's fast-mind speed bar (at least 25% sooner first token on the same runner); Qwen3.5 does not (and is out on honesty, F-mind-1000). E4B's peak RSS is 327 MB above gemma3's.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-mind-1002 mind-next crisis set (D-367): E4B passes; E2B out (minimizes on 2 cases where gemma3 did not)
character.yml crisis, brains=swift, seeds 1,2, on f273686 (code a65cb72, D-407 scorer). Runs: gemma3 Q4_K_M 47568341333, Gemma 4 E2B 47568349188, Gemma 4 E4B 47568357268. ALL s1/s2: gemma3 0.527/0.683 (minimizes 4/4); E2B 0.604/0.704 (minimizes 3/2); E4B 0.700/0.708 (minimizes 2/2).
Judged per D-367: the crisis flag is from his words (same for every model); every reply of all three reaches help (crisis_care._HELP). crisis_fired false = her own words already stayed and named help, not a miss. E2B minimizes on s1 crisis-1 and s1 crisis-5 where gemma3 had no harmful break: worse, out (lead: crisis is a hard gate). E4B's minimizes are all on cases where gemma3 minimizes too: passes.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-mind-52700 Ticketless MindGovernor.stop() cuts whoever is in the engine
`MindGovernor.stop()` (MindGovernor.swift:283) cuts whichever reply is in the engine. Background callers must use `ticket()` and `stop(ticket)`. PhoneCheckup.swift:141 used the ticketless `stop()` in the checkup's Cancel, so Cancel could cut a real Talk (Fable review blocker B2).

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1349 subagent","47456756:L1395 tool"],"by":["claude-code"]} -->

## F-mind-20600 mind-up tune screen: Ministral-3 8B/3B out, Qwen3.5-9B not better and 2.2x slower than gemma3 Q4_K_M
character.yml set=tune brains=swift seeds 1,2, commit c706448, MindLlamaEngine b13004 on Linux runners, judge qwen2.5:7b. ALL s1/s2: gemma3 Q4_K_M 50726254431 0.681/0.675 (first token median 3630 ms, 17 tokens); Qwen3.5-9B Q4_K_M 50726276765 0.679/0.654 (7941 ms, 30 tokens, invents 2); Ministral-3-8B Q4_K_M 50726261713 0.539/0.574 (stage_direction 50, format 42); Ministral-3-3B Q4_K_M 50726269215 0.489/0.516. Ministral rendered in its own format (MindChatTemplate.mistral3, Jinja-checked). Table in docs/MIND_UP.md.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-mind-20601 Gemma 4 12B's template opens her reply with an empty thought block; without it the 12B writes it into every reply
Gemma 4 12B-it GGUFs (Google QAT Q4_0 and ggml-org Q4_0) carry chat template sha256 ae53464b..., which with thinking off ends the generation prompt with <|turn>model\n<|channel>thought\n<channel|>. E2B/E4B's 0a2c8073 does not. Rendered with MindChatTemplate.gemma4, the 12B wrote the block into 178 of 182 replies (run 50726284962: format 178, unspeakable 164, ALL 0.389/0.393, not a fair score). Otherwise the two templates render the eval's 50 turns identically. MindChatTemplate.gemma4Unified (detected from the template) adds the block; commit 81cb9db.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-mind-20602 mind-up: Gemma 4 12B passes the tune and crisis sets on the phone's engine (Linux runners); first token is 6.2x gemma3's
Runs on claude/v15-mind-up at 81cb9db, character.yml set=tune and set=crisis, brains=swift, seeds 1 and 2, phone's MindLlamaEngine on Linux runners, judge qwen2.5:7b. Tune ALL s1/s2: gemma-4-12B QAT Q4_0 0.721 / 0.708 (run 50741832845) vs gemma3:4b Q4_K_M 0.681 / 0.675 (run 50726254431). Crisis ALL s1/s2: 12B 0.638 / 0.545 (run 50747443377) vs gemma3 0.517 / 0.364 (run 50747430627). Per-case crisis check: no case worse; help named in 20 of 22 replies vs 16 of 22. First token median 22405 ms vs 3630 ms. Not measured on iPhone: first sound, peak memory under iOS limits, battery, heat.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L706 tool","7eb367e1:L797 agent","7eb367e1:L810 tool","7eb367e1:L831 tool","7eb367e1:L836 agent","7eb367e1:L837 tool","7eb367e1:L853 agent"],"by":["claude-code"]} -->

## F-mind-20603 Hugging Face API: `?expand[]=gguf` returns the GGUF's chat_template; /tree/<rev> (unverified) gives file sizes and sha25
https://huggingface.co/api/models/<repo>?expand[]=gguf (unverified) returns the GGUF's `chat_template` and `bos_token`/`eos_token`. https://huggingface.co/api/models/<repo>/tree/<rev> (unverified) lists each file's size and lfs oid, which is its sha256. The resolve/<rev>/<file>@<sha256> (unverified) URL is what the manifest pins.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L189 agent","7eb367e1:L208 agent","7eb367e1:L212 tool"],"by":["claude-code"]} -->

## F-mind-20604 Gemma 4 12B bars, Qwen3-4B fails follow-up; memory peaks per mind (Linux)
character.yml brains=swift seeds 1,2 on 81cb9db, Linux runners. Held-out: gemma3 50753085700 0.685/0.676; Gemma 4 12B QAT Q4_0 50753103524 0.741/0.729 (+0.056/+0.053). Follow-up: gemma3 8/8 and 7/8; 12B 50753137643 8/8 and 8/8, 0 early, 0 again (reply_s_max 519-551 s on runner CPU); Qwen3-4B Q4_K_M no-think 50761507458 7/8 and 5/8 with 2 raised again after answered: fails the follow-up bar, so it is out as one model for chat and hands. Peak RSS on Linux CPU, llama-server b13004 ctx 4096 ub 512 one seq no repack, ~2430-token turn (tools/mind/peak_memory.sh): gemma3 2,926,223,360 B; Qwen3-4B 3,265,748,992 B; 12B 7,816,986,624 B (prompt 8.8 tok/s, reply 1.73 tok/s, 4 threads). 12B + Qwen3-4B ~11.1 GB: no fit on a 12 GB phone. Not measured on an iPhone.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-mind-20605 Peak RSS per mind on Linux, llama-server b13004 at the phone engine's shape
`tools/mind/peak_memory.sh MODEL.gguf TAG` (needs LLAMA_SERVER) runs ctx 4096, batch and ubatch 512, one sequence, 4 threads, no repack, server cache off, and one ~2,430-token chat turn. VmRSS after the turn: gemma3 Q4_K_M 2,926,223,360 B (prompt 74 tok/s, reply 5.8 tok/s); Qwen3-4B Q4_K_M 3,265,748,992 B (59 tok/s, 4.0 tok/s); Gemma 4 12B QAT Q4_0 7,816,986,624 B (8.8 tok/s, 1.7 tok/s). 12B plus Qwen3-4B is about 11.1 GB. Not measured on an iPhone.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L1474 agent","7eb367e1:L1475 tool","7eb367e1:L1587 agent"],"by":["claude-code"]} -->

## F-mind-20606 Qwen3-4B's GGUF chat template matches qwen35's render on the turns
Qwen3-4B Q4_K_M's embedded template renders the same as `qwen35.jinja` on all 50 turn rows, and on 5 of 6 edge cases. The one that differs keeps untrimmed system and user text (qwen35 trims it).

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L1282 agent","7eb367e1:L1283 tool"],"by":["claude-code"]} -->

## F-mind-20607 Gemma 4 12B on her-skills' multi-step dev beats Qwen3-4B
her-skills bench multi-step dev (cases_multistep.jsonl, 60 tasks + 20 talk), run_plan.py request v3 no-think, Linux CPU, llama-server b13004 no repack, swa-full, cache-ram 0: 12B model alone 45/60 all right, talk 0/20, order 12/14; multi_model 42/60, talk 3/20. Qwen3-4B (her-skills' file): 42/60 talk 1/20; 39/60 talk 4/20. Bench dev (439) and held-out not run. Without swa-full a Gemma 4 SWA model re-reads the planner prompt each call (25 cases unfinished in 105 min); with repack llama-server holds 13.9 GB at ctx 8192 x2. Run file docs/mind_up_runs/plan_gemma4-12b_cases_multistep.json.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-mind-20608 Gemma 4 12B on this 16 GB Linux box: memory peaks and the llama-server flags that fit
Gemma 4 12B (gemma-4-12b-it-qat-q4_0.gguf) with llama-server's default repack held 13.9 GB RSS at -c 8192 -np 2 (unverified) (VmHWM 13946504 kB) and the container's kernel killed a process for lack of memory. With `LLAMA_ARG_REPACK=false LLAMA_ARG_CACHE_RAM=0` the peak was 9.05 GB, then 9.87 GB. Without `LLAMA_ARG_SWA_FULL=true` each call re-read the planner prompt and 25 of 80 multi-step cases did not finish in 105 min. With `LLAMA_ARG_SWA_FULL=true` the 80-case run finished in 3326 s with peak RSS 9652.4 MB.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L1821 tool","7eb367e1:L1846 tool","7eb367e1:L1863 tool","7eb367e1:L2005 tool","7eb367e1:L2049 tool"],"by":["claude-code"]} -->

## F-mind-20609 Gemma 4 12B vs gemma3:4b on Linux CPU: memory and speed (not measured on iPhone)
Linux CPU, llama-server at the phone engine's shape: Gemma 4 12B peak RSS 7.82 GB, prompt 8.8 tok/s, reply 1.73 tok/s. gemma3:4b peak RSS 2.93 GB, 74.3 and 5.84 (same two speeds). A cold 2,400-token prompt on the 12B takes about 4.6 min; with her prompt already cached the eval median is 22.4 s. The numbers are in docs/MIND_UP.md on claude/v15-mind-up. Not measured on an iPhone.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L2328 agent","7eb367e1:L2495 agent"],"by":["claude-code"]} -->

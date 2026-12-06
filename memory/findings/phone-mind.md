---
title: Phone mind
type: findings
---
# Phone mind

## F-phone-mind-80401 Learn call in a side sequence on the M1 proxy: read tokens equal, peak RSS 1.0504x (bar 1.05x missed by 1.24 MB)
Mind run 47581414656 (proxy, M1 virtual, CPU 2 threads, gemma-3-4b Q4_K_M, 8 turns, reuse on). With a learn call after each turn in a second sequence: her next turn reads the same tokens as without (~105-113), and every reply is byte-identical. Peak RSS 3,163,947,008 vs today 3,012,100,096 = 1.0504x, just over the 1.05x bar (side sequence alone 1.009x; KV 266 MB -> 388 MB). Learn call 12.5-23.5 s (median 17.6 s) for ~180 read + 22-67 generated. Next turn's first token median 5,471 ms after a learn call vs 5,923 without (noise on a shared runner). One run only. Not measured: the iPhone (A19 Pro, Metal, jetsam headroom, battery, heat), background learn calls.
Why: Mind run 47581414656, proxy job

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-mind-80402 Learn call in a side context of its own (Linux preview): her replies and reads equal today's, peak RSS 1.031x vs 1.040x
Linux container preview (4 threads, not a CI run; scratchpad linuxprev), gemma-3-4b-it Q4_K_M, 8 chat turns, reuse on, learn call after each turn.
- llama.cpp b13004 cannot size one sequence apart from another: unified KV sizes SWA as min(n_ctx, n_swa*n_seq_max + n_ubatch) cells (llama-kv-cache-iswa.cpp:73); split KV gives n_ctx/n_seq_max each (llama-context.cpp:397). gemma3 4B KV: 5 global x 4096 + 29 SWA x 1536 cells x 4 KiB = 266,338,304 B; two sequences unified: SWA 2560 cells = 387,973,120 B.
- sideContextTokens 512 (learn call in its own context, hers left with one sequence): KV 337,641,472 B; every reply the same as today's (8/8 hashes) and the same tokens read from turn 2 on; peak RSS 3,022,532,608 / 2,930,937,856 = 1.0313x. Second sequence (unified): 1.0402x, and on Linux its replies differed from today's from turn 4 (on macOS run 47581414656 they did not).
- The side context's compute buffer is declared at ~564 MB (llama.cpp reserves for a batch of 512 outputs of the 262K vocabulary); with a 128 batch it is ~141 MB and RSS 1.0277x, but the learn call's JSON changed (batch size changes the order of sums), so the side batch stays at hers (512).
- Not measured: macOS runner (pending), the iPhone (Metal compute buffers, jetsam).
Why: Linux preview here, 4 threads, gemma-3-4b Q4_K_M, 8 turns; not a run id (container)

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

---
title: Mac brain
type: findings
---
# Mac brain

## F-mac-brain-01 Reading ahead on the Intel runner: first sound 6.2 s sooner; a Talk during it not slower, but its ears wait on the CPU
Intel run 47140042458 on 343c0f03 (gemma3:4b, base.en ears, Kokoro ONNX; tools/first_sound.py --rounds 4, 8 Talks per way). Medians, seconds from his clip start:
- none: ears 0.96, first token 9.66 (prompt read ~190-245 tokens), ears + first sound 14.11
- before (the reading ahead finished, 8.3 s): ears 1.02, first token 3.52 (~55 tokens read), ears + first sound 7.95 (6.16 s sooner)
- during (the Talk starts 2 s into it; the client stops at ears start): ears 6.90, first token 3.53, ears + first sound 13.86 (0.25 s sooner than none)
Stopping the client does not stop llama-server's prompt reading: the server finishes the prefix (the calls with no read_ms in llama_log are the stopped ones), so the ears share the CPU with it, but the Talk then resumes from the read prefix. Net: not slower, but the pre-read does not truly yield the CPU. Worst during Talk 18.2 s vs worst none 17.5 s (the first Talk of round 1).
Character run 47140047956 (now-settled shipped vs now-lean, heldout): 0.667/0.663 vs 0.675/0.664 in the same run; D-081 now-lean 0.680/0.668 -> within 0.04 on both seeds.

<!-- librarian {"since":"2026-12-03","evidence":[],"by":["agent"]} -->

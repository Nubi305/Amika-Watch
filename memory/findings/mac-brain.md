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

## F-mac-brain-02 Intel run 47172521947 (b49bd711): reading ahead 4.4 s sooner when it finishes, 1.4 s later when he speaks into it
Intel run 47172521947 on the lead at b49bd711 (read-ahead D-100 and the idle learn call D-074 shipped together; GitHub macos-15-intel runner, gemma3:4b on CPU, ears base.en, Kokoro ONNX). Measured, medians of 8 Talks per case (amika-brain/tools/first_sound.py):
- Ears + first sound: no reading ahead 12.9 s; reading ahead finished before he spoke 8.53 s (4.37 s sooner); a Talk 2 s into it 14.27 s (1.37 s later). In that last case her ears took 6.61 s (0.78 s without): speech-to-text waits on the CPU while the stopped read-ahead's batch still runs; its first token then comes at 3.66 s (9.32 s without).
- Earlier run 47140042458 (F-mac-brain-01) gave 6.2 s sooner and "a Talk during it not slower". With 8 Talks per case, whether the during case got worse or this is run-to-run spread is not established.
- Her next Talk right after the learn call (shipped body, no persona): first word 8.26 / 6.41 / 6.49 s against 5.87 / 5.96 / 5.88 s after a plain Talk (3 rounds). The persona-first variant: 6.51 / 12.66 / 17.57 s, so D-074 holds.
- First word after a learn call with a read-ahead between them: not measured (no step runs that order).
- Look: describer whole 66.8 to 88.0 s at 512 to 1024 px (one 512 px row 7.55 s, its prompt read 0.71 s); her turn first sound 70.1 to 72.4 s. Same range as F-mac-32.
- Probe vs Talk (Bridge live): median probe 9.52 s, median Talk first word 15.22 s, ratio 1.6; the first Talk ended tts_failed (first word 26.88 s).
- First evening: warm-up 238.0 s (load 146.8 s, persona read 90.5 s for 2282 tokens); first Talk once ready whole in 8.40 s.
- Brain table: later turns first word 4.9 s median (5.9 worst); 4 threads 5.5 s; 6 threads did not finish within 900 s.
Not measured: the user's own 6-core Mac; real devices.

<!-- librarian {"since":"2026-12-03","evidence":[],"by":["agent"]} -->

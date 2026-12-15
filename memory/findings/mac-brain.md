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

## F-mac-brain-03 Run 47172521947: every stopped reading ahead read its whole prompt; closing the request does not stop llama-server's bat
Intel run 47172521947 (lead b49bd711, gemma3:4b, Ollama with llama-server, OLLAMA_NUM_PARALLEL=1, default batch). The 8 "during" reading-ahead calls (tasks 50, 107, 139, 198, 234, 291, 377, 435) have no "prompt eval time" line (stopped: the client closed at about 2.19 s). Each had 161 to 204 tokens to read (prompt_tokens - resumed_at: 204, 196, 189, 194, 161, 197, 201, 194). The Talk right after each resumed exactly 6 tokens before the stopped call's end (e.g. task 50: 2480 tokens; task 53 resumed at 2474), the same gap as after the finished reading aheads (task 24: 2437, task 27 resumed at 2431): the stopped calls read all of their prompt. The read time of a stopped call is not in the log (not measured); at that run's 30-46 ms per token for ~190-token reads it is about 6-9 s, which fits ears 4.8 to 8.2 s (median 6.61) against 0.78 s without. Reading: the read-ahead is one batch (under Ollama's default batch of 512), and llama-server does not stop a batch under way; closing the HTTP request only stops what comes after it. tools/llama_log.py now marks such calls `stopped` with `read_before_next`.
Why: From the run's own llama_log lines (first-sound step), no new run needed

<!-- librarian {"since":"2026-12-03","evidence":[],"by":["agent"]} -->

## F-mac-brain-04 Intel run 47200257323 (7873956): reading ahead in 32-token pieces; stop lands 0.07 s, ears in a Talk during it 2.26 s (w
Intel run 47200257323 on claude/v15-readahead at 7873956 (macos-15-intel, gemma3:4b CPU, ears base.en, Kokoro ONNX), amika-brain/tools/first_sound.py, 4 rounds, 8 Talks per case, medians:
- Pieces of 32 tokens (default): ears + first sound: none 15.81 s (spread 8.9-20.76), before 9.13 s (6.68 s sooner), during 13.93 s (1.88 s sooner than none). Ears in the during case 2.26 s vs 1.17 s none (run 47172521947: 6.61 vs 0.78). Stop landed (thread returned after his clip reached her ears) median 0.07 s, worst 0.17 s. Its time (reading ahead finished) 21.41 s median, against 7.6 s as one request in run 47172521947: the small requests read at 50-340 ms per token against about 40 ms for a 200-token Talk read.
- The none case (15.81 s) is 2.9 s slower than run 47172521947's 12.9 s although the change does not touch it: its Talks read at 42 ms per token (40 before) and wrote slower; the brain table also slower (default threads: writing 6.9 tok/s vs 8.6, persona read 170 s vs 130 s; 6 threads did not finish in 900 s). Brain table later turns first word: default 5.5 / 6.9, 4 threads 4.9 / 9.5 (run 47172521947: 4.9 and 5.5).
- One request with num_batch 32 (2 rounds): persona read 169.0 s vs 58.9 s (2.9x); Ollama reloaded between n_batch 512 and 32 (calls without the option), with full re-reads of 2400-2600 tokens (98-126 s) in Talks. Stop landed 0.12 s. Dropped.
- When the reading ahead starts vs end of her audio on the Watch (estimate: max(voice done, reply written) + 1 s idle, Watch playing her sentences back to back from her first sound): median -1.25 s (-2.7 to -0.27), 24 of 24 while the Watch still plays her voice. Her voice synthesizes faster than it plays; the Watch's playback is not reported to her brain. Watch playback gaps and hops: not measured.
- User's 6-core Mac: not measured.

<!-- librarian {"since":"2026-12-03","evidence":[],"by":["agent"]} -->

## F-mac-brain-05 Intel run 47220778751 (0c5e087): 32-token pieces again; both runs pooled meet the bars; 64-token pieces worse
Intel run 47220778751 on claude/v15-readahead at 0c5e087, same setup as F-mac-brain-04. Pieces of 32 (8 Talks per case, medians of ears + first sound): none 13.13 s, before 8.01 s (5.12 s sooner), during 13.76 s (0.63 s later than none; ears 2.71 vs 0.89). Stop landed 0.09 / 0.15 s. Its time 16.07 s. Brain table later turns first word: default 4.2 / 4.3, 4 threads 6.1 / 12.5; 6 threads again did not finish in 900 s.
Both runs pooled (16 Talks per case): none 13.86, before 8.23 (5.63 s sooner), during 13.40 (0.46 s sooner than none), ears 1.02 none vs 2.26 during. So the run-to-run spread is wider than the during-vs-none gap.
Pieces of 64 (4 Talks per case): none 13.93, before 8.62, during 16.05, ears during 4.17; its time 12.93. Worse than 32 for a Talk during it.
Reading ahead starts 1.46 s (median) before the Watch ends her audio, 23 of 24 while it plays (estimate, back-to-back playback assumed).

<!-- librarian {"since":"2026-12-04","evidence":[],"by":["agent"]} -->

## F-mac-brain-06 Intel run 47236631356 (af020c3): 32-token pieces over three runs meet the bars; 16-token pieces take away his ears' wait
Intel run 47236631356 at af020c3. Pieces of 32 (8 Talks per case): none 13.59, before 10.20 (3.39 s sooner), during 13.15; ears 0.96 none / 2.50 during; stop landed 0.14 / 0.17 s; its time 19.54 s. Brain table later turns first word: default 7.3 / 8.3 (persona read 215.7 s: a slow runner), 4 threads 4.8 / 6.5; 6 threads did not finish in 900 s again.
Three runs pooled (47200257323, 47220778751, 47236631356; 24 Talks per case): none 13.38, before 8.39 (4.99 s sooner), during 13.26, ears 1.02 / 2.26, its time 18.6 s.
Pieces of 16 (same run, 4 Talks per case): none 12.54, before 8.52, during 12.94 (0.4 s later than none), ears 1.41 none / 1.42 during, stop landed 0.05 / 0.17 s, its time 20.17 s. So 16 removes the ~1.2 s his ears waited with 32 at about the same time to finish; default set to 16 and measured with 4 rounds next.

<!-- librarian {"since":"2026-12-04","evidence":[],"by":["agent"]} -->

## F-mac-brain-07 Final Intel run 47251226029 (c98798e): pieces of 16 hold the three first-sound bars; brain table misses, independent of
Pieces of 16 (8 Talks per case, 4 rounds), ears + first sound medians: none 13.7, before 8.31 (5.39 s sooner), during 13.0 (0.7 s sooner than none); ears none/during 0.80/1.38; stop landed 0.07/0.18 s; its time 16.4 s. Pieces of 32 beside it (4 Talks): none 12.37, before 6.92, during 13.18, ears 0.93/2.98, stop 0.04/0.10. Brain table later turns' first word 6.0/8.8 default, 5.7/7.0 4 threads (bar 5.4 misses); amika_brain.measure never reads ahead, so pieces can't move it; persona read 186.4 s (slow host). Round 3 Talk 6 read-ahead took 148 s: pieces read at 3.9 s/token and whisper stalled at once: runner stall. Reading ahead starts 1.48 s median before her audio ends, 24 of 24. 16 stays the default (docs/PERF.md).

<!-- librarian {"since":"2026-12-04","evidence":[],"by":["agent"]} -->

## F-mac-brain-08 Barge-in judge: Ollama reports no slot state, so 'model idle' is CPU-based
Ollama 0.40.19 has no slot-state readout. testkit/barge_check.py measures the model as idle when Ollama's model process uses under half a core over 0.3 s. Dry run on this PC with the tests' fake model: the idle reading was not a real model's CPU, so it is not measured.

<!-- librarian {"since":"2026-12-04","evidence":["53353387:L333 agent"],"by":["claude-code"]} -->

## F-mac-brain-09 Intel barge-in run 47281991485 (8a4a831, barge_in only): 7 of 8 on each bar
Intel run 47281991485 on claude/v15-barge-in at 8a4a831 (barge: only, before the harness change in 225380c): history holds only what he heard 7 of 8; answer quotes nothing unheard 7 of 8; model idle within 1 s of the cut 7 of 8. Round 8 was "not cut: her reply ended within 1 s of her voice". Her model was still writing at the cut (over one core) in 0 of 8. Not 8 of 8, so it was fixed and re-run.

<!-- librarian {"since":"2026-12-04","evidence":["53353387:L542 tool","53353387:L544 agent"],"by":["claude-code"]} -->

## F-mac-brain-10 barge_check think rounds: a fast reply is not cut while thinking
On the fake model dry run (2 voice rounds and 1 think round, L580), the think round printed "not cut: she spoke before her model was seen working". The cut while thinking needs Ollama's model process to show work first; a reply that starts before that is not cut. Fake-model output is not a measurement.

<!-- librarian {"since":"2026-12-04","evidence":["53353387:L580 tool"],"by":["claude-code"]} -->

## F-mac-brain-11 Intel run 47284581160 (225380c): think-round cuts dropped 3 of 3 but model idle within 1 s 0 of 3
Intel run 47284581160 on claude/v15-barge-in at 225380c (barge_in=true; 8 voice cuts plus 3 think cuts; gemma3:4b on CPU). Voice cuts: history holds only what he heard 8 of 8; answer quotes nothing unheard 7 of 8 (round 4 continued the story); model idle within 1 s of the cut 7 of 8 (round 8 late Stop at 2.30 s). Think cuts: dropped 3 of 3; model busy at the cut 3 of 3 (2.9 to 4.0 cores); model idle within 1 s 0 of 3 (1.06 s, 1.8 s, over 3 s). Reading: llama-server finishes the 512-token batch under way, so idle comes late. Not 8 of 8, so the cut note was tightened in fb9a286 and run 47287942131 was dispatched. num_batch 32 was rejected earlier (F-mac-brain-04).

<!-- librarian {"since":"2026-12-04","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-mac-brain-12 Ollama has no built-in speculative decoding for Intel
Checked by web search on 2026-12-04: the only built-in speculative form in Ollama is multi-token prediction on Apple's MLX backend, for Apple Silicon (https://ollama.com/blog/faster-gemma-4-mlx-mtp). A separate draft model needs llama.cpp's own server beside Ollama. Not used on Intel; not measured.

<!-- librarian {"since":"2026-12-04","evidence":["fc50b39d:L553 tool","fc50b39d:L555 agent"]} -->

## F-mac-brain-13 Ollama refuses keep_alive sent as the string "-1"; send the number -1
Ollama 0.40.19 refuses `keep_alive` sent as the string `"-1"` with HTTP 400 'missing unit in duration'. Sent as the number -1, it works. With the string, her brain never loaded on the Intel runner (run 47005251901), so she would have stayed waiting on an Intel Mac. Tests' fake Ollama now refuses a unitless string too.

<!-- librarian {"since":"2026-12-03","evidence":["ca86516d:L11997 agent","ca86516d:L12003 agent"],"by":["claude-code"]} -->

## F-mac-brain-14 Any non-Talk call evicts her persona from the prompt cache when Ollama has one slot
With one Ollama slot, any non-Talk call to her model between Talks (learn calls, mail sorting, the journal) pushes her persona out of the prompt cache. Her next reply then re-reads about 1,870 tokens: 85 s on the Apple-silicon CI runner against 7.8 s when the cache held. Her warm-up also ran twice under load. Measured only on a CPU-only runner. The suspected cause on Apple silicon is that background requests do not carry context size 8192, so Ollama reloads; not confirmed. Sent to mac-brain to fix and measure on the Intel runner.

<!-- librarian {"since":"2026-12-03","evidence":["ca86516d:L12232 agent","ca86516d:L13057 agent","ca86516d:L13066 agent"],"by":["claude-code"]} -->

## F-mac-brain-15 Intel run 47172521947 (lead b49bd711): reading ahead finishes first saves 4.4 s; if they speak into it, first sound costs
Measured on the GitHub macos-15-intel runner: gemma3:4b on CPU, ears base.en, Kokoro ONNX; medians of 8 Talks per case (amika-brain/tools/first_sound.py), ears plus first sound.
- No read-ahead: 12.9 s.
- Read-ahead finished before they spoke: 8.53 s.
- They spoke while it was still reading ahead: 14.3 s. Their speech-to-text waited about 6.6 s for the CPU, against 0.8 s normally. An earlier run showed no slowdown in this case; 8 tries each is too few to tell.
- First evening: warm-up 238.0 s (load 146.8 s, persona read 90.5 s for 2282 tokens).
- Later turns: first word 4.9 s median (5.9 worst); 4 threads 5.5 s; 6 threads did not finish within 900 s.
- Not measured: the user's own 6-core Mac; real devices. The read-ahead-then-learn-call order was not measured.
A readahead worker branch (claude/v15-readahead) was briefed to make a stop of the read-ahead land at once.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-15","evidence":["ca86516d:L17673 agent","ca86516d:L17683 agent","ca86516d:L17721 agent","ca86516d:L17851 agent"],"by":["claude-code","person"]} -->

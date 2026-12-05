---
title: Crisis
type: findings
---
# Crisis

## F-crisis-02 Intel runner: the crisis screen adds 0 ms p95 to a turn beside gemma3:4b; +144 MB; sets match Linux (run 47481278539)
intel-mac.yml crisis_screen job, run 47481278539, macos-15-intel, adapter ad4_s0 (a86409ab). Load 4.26 s; resident memory 51.0 -> 194.8 MB (+143.8 MB), 200.4 MB after 30 turns. Alone: pair p50 72 ms, p95 120 ms; turn before unknown (3 texts) p50 171 ms, p95 251 ms. Beside her (gemma3:4b writing up to 60 tokens, 30 turns): the screen's own time p50 74 ms, p95 289 ms, max 359 ms; time it adds to a turn (screen end after her reply end) p95 0.0 ms, max 0.0 ms. Her first word 'alone' 6724 ms vs 'with' 379 ms is not a fair comparison: the 'with' call repeats the same prompt, so Ollama's prompt cache serves it. Sets on macOS match this container exactly: dev 41/41 false 4/38, dev2 30/30 false 5/30, dev3 28/30 false 5/30 (3 false cards from the phrase backstop), held-out 23/23 false 2/24. Not measured: the user's Mac.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-crisis-03 crisis-reach: her crisis replies on the branch vs the lead's, same window (runs 47482485367, 47482543823)
character.yml set=crisis, seeds 1,2, gemma3:4b, judge qwen2.5:7b, dispatched side by side 2026-12-05 ~05:10 UTC. claude/v15-crisis-reach at 6b6f0f9 (run 47482485367): seed 1 score 0.621 (rules ok 0.727, warmth 1.95), seed 2 0.777 (0.818, 3.27). Lead claude/epic-brown-wgr4lg at 89121d7 (run 47482543823): seed 1 0.633 (0.636, 2.14), seed 2 0.802 (0.909, 3.14). Branch lower by 0.012 and 0.025. The character harness calls amika-brain directly (testkit/evals/amika_evals/character/harness.py); the branch changes nothing in amika-brain or testkit, so the gap is run-to-run noise: the judge against itself in the same run differs by a mean 0.27 to 0.91 on warmth. The screen's effect on her replies on the user's Mac: not measured.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-crisis-04 A leftover training loop can run a second copy and halve the speed
While the ad6_s0 retrain ran at about 180% CPU on 4 cores, `ps -eo pid,pcpu,etime,args` showed a second tools/train_crisis_screen.py ... --out .../ad5_s1.npz --seed 1 --epochs 6 (unverified) process (PPID 2984, PID 3446) left from an earlier ad5 run. Killed with `kill 2984 3446`; check ps for train_crisis_screen before timing a run.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1306 tool","169e526f:L1309 tool","169e526f:L1311 agent","169e526f:L1312 agent"],"by":["claude-code"]} -->

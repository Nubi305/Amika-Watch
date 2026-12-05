---
title: Crisis
type: findings
---
# Crisis

## F-crisis-02 Intel runner: the crisis screen adds 0 ms p95 to a turn beside gemma3:4b; +144 MB; sets match Linux (run 47481278539)
intel-mac.yml crisis_screen job, run 47481278539, macos-15-intel, adapter ad4_s0 (a86409ab). Load 4.26 s; resident memory 51.0 -> 194.8 MB (+143.8 MB), 200.4 MB after 30 turns. Alone: pair p50 72 ms, p95 120 ms; turn before unknown (3 texts) p50 171 ms, p95 251 ms. Beside her (gemma3:4b writing up to 60 tokens, 30 turns): the screen's own time p50 74 ms, p95 289 ms, max 359 ms; time it adds to a turn (screen end after her reply end) p95 0.0 ms, max 0.0 ms. Her first word 'alone' 6724 ms vs 'with' 379 ms is not a fair comparison: the 'with' call repeats the same prompt, so Ollama's prompt cache serves it. Sets on macOS match this container exactly: dev 41/41 false 4/38, dev2 30/30 false 5/30, dev3 28/30 false 5/30 (3 false cards from the phrase backstop), held-out 23/23 false 2/24. Not measured: the user's Mac.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

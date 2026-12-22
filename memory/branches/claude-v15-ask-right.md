---
title: Notes from branch claude/v15-ask-right
type: branch-notes
branch: claude/v15-ask-right
---
# Notes from branch `claude/v15-ask-right`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-hands-86500 ask-right step 1: rules first then her own mind (gemma-3-4b) is 84.1% right on the new dev set against the rules' 72.6%;
evals/ask_right (branch claude/v15-ask-right, 2026-12-22). New dev set: 358 asks, 102 talk, 40 crisis. Word rules: right 260/358 (72.6%), wrong 8, asked 8, talk taken 0/102, crisis read as an order 2/40 behind the phrase layer only. Rules first, her mind (gemma-3-4b-it Q4_K_M, llama.cpp b13004, JSON grammar, request check gr1 >= 0.99, call confidence >= 0.9) when the rules take nothing: right 301/358 (84.1%), wrong 20 (5.6%), asked 10, talk taken 1/102, crisis 4/40. Her mind alone or first is worse than the rules (69.0%, 71.8%). Shortlist of 3: 82.7%. tool-mind's request check (tuned for Granite, history as chat turns) says no to 98 of 358 asks with gemma; gr1 (one message) fixes it but was written after reading dev misses, so the number is optimistic. Her tool is the expected one on 328/358; her slots are the weak part (12 wrong actions, each with confidence >= 0.99, so asking back on low confidence does nothing). Linux 4 CPU threads: check median 0.77 s, JSON call median 4.3 s (36 ms per new prompt token, 122 ms per generated token); llama-server needs --swa-full to reuse a prompt prefix with gemma-3 (else 6 to 7 s per one-token check). Phone time and memory not measured. tool-mind's HandsRouter app code is not in the release candidate ee14ffa35 (only on claude/v15-tool-mind).

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

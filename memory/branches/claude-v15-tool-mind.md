---
title: Notes from branch claude/v15-tool-mind
type: branch-notes
branch: claude/v15-tool-mind
---
# Notes from branch `claude/v15-tool-mind`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-tool-mind-3800 tool-mind step 1: small tool models alone take talk as orders; token confidence does not separate talk
Dev, 439 cases, llama.cpp b13004 Linux CPU, JSON grammar, own-words gate. Model alone, ungated: Granite 4.0 1B (Apache-2.0, Q4_K_M 1.02 GB) right tool 73%, talk taken 55%; LFM2.5-1.2B 55% / 71%; LFM3-1.7B 72% / 100% (that run had its think block open); BotPsy-0.8B 73% / 76%. Rules: 67% / 0%. Raising the call's token-confidence threshold to 0.99 still leaves 10-29% of talk taken. A separate yes/no 'is this a request' check (prompt v2) separates far better on Granite: rules first, then Granite, 76% right tool with talk 2/102 on dev. LFM3 is a thinking model: its template opens <think>, which must be closed before a direct answer.
Why: evals/real_tasks/TOOL_MIND.md, router_runs/ (commit 88d633a)

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

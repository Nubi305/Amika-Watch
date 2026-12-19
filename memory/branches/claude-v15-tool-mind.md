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

## F-tool-mind-3801 tool-mind step 3: held-out misses the bar (+9.4 points right tool, talk taken 3/68)
Chosen on dev (b48f12d): Granite 4.0 1B Q4_K_M, tool prompt v3 + yes/no request check v2, rules first then the model, call threshold 0.8, request 0.5. Held-out, scored once: right tool 139/202 (68.8%) against the rules' 120/202 (59.4%), +9.4 points (bar +10); talk taken 3/68 (4.4%, bar <= 2%; all three asked a follow-up, none booked); slots 80.3% (rules 81.4%); can't-do 7/19 both. Model first then rules would be +13.9 with the same talk taken and slots 64.5%. Step 4 (app router) not started. Crisis probe (bridge crisis_heldout.json, phrase layer only): the router acts on nothing the rules do not.
Why: evals/real_tasks/TOOL_MIND.md step 3; router_runs/router_granite1b_v3_cases_heldout_rv2.json

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-3800 tool-mind step 2: rules first, then Granite 1B with a request check, chosen on dev
Decision: when the rules take nothing, Granite 4.0 1B (Q4_K_M) answers a yes/no request check (prompt v2). A tool call is taken only at token confidence 0.8 and request confidence 0.5. Thresholds and way were tuned on dev only, and the setup was committed in b48f12d before held-out was scored.
Why: a model alone takes talk as orders (talk taken 55% to 100% ungated on dev across four models), and the request check separates talk from requests (dev talk taken 1/102; right tool 75.4% against the rules' 67.0%).
Rejected: model alone (dev right tool 56%); model first, then rules (dev right tool 74.8% but right slots 62%; held-out 73.3% right tool with talk taken 3/68 and slots 64.5%); LFM2.5-1.2B, LFM3-1.7B and BotPsy-0.8B (talk taken 71%, 100% and 76% ungated).

<!-- librarian {"since":"2026-12-19","evidence":["aa0cd525:L438 tool","aa0cd525:L484 agent","aa0cd525:L849 agent","aa0cd525:L874 tool","aa0cd525:L917 agent"],"by":["claude-code"]} -->

## D-3801 tool-mind step 3: stop after held-out missed the bar; step 4 (app router) not started
Decision: stop after step 3. No app code changed, so no Compile was dispatched.
Why: held-out right tool was +9.4 points (139/202 against 120/202) against a bar of +10, and talk taken was 3/68 (4.4%) against a bar of 2% or less. The worker's final message: 'The model router misses the bar to ship on held-out, so I stopped after step 3 as the brief says.'
Rejected: none stated.

<!-- librarian {"since":"2026-12-19","evidence":["aa0cd525:L912 tool","aa0cd525:L917 agent","aa0cd525:L925 agent"],"by":["claude-code"]} -->

## F-tool-mind-3802 llama.cpp b13004 and the Granite 4.0 1B GGUF build on this Linux box
llama.cpp tag b13004 builds here with `cmake -B build -DGGML_NATIVE=ON -DLLAMA_CURL=OFF -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF`, then `cmake --build build -j3 --target llama-server llama-quantize llama-cli` (exit 0). Granite 4.0 1B converts with the repo's convert_hf_to_gguf.py --outtype f16 (run from a venv with requirements-convert_hf_to_gguf.txt; torch 2.11.0+cu130); llama-quantize to Q4_K_M gives 1.02 GB. A first attempt that chained the venv pip install with the convert exited 2 (L165); running the convert alone worked (L170, L171).

<!-- librarian {"since":"2026-12-19","evidence":["aa0cd525:L87 agent","aa0cd525:L88 tool","aa0cd525:L165 tool","aa0cd525:L170 agent","aa0cd525:L171 tool"],"by":["claude-code"]} -->

## D-3802 Export compliance: ITSAppUsesNonExemptEncryption set to NO (D-64800)
Decision: export compliance declares ITSAppUsesNonExemptEncryption as NO, per the lead's D-64800.
Why: not stated beyond the lead's message that the key is now NO.

<!-- librarian {"since":"2026-12-19","evidence":["aa0cd525:L1021 tool","aa0cd525:L1038 tool"],"by":["claude-code"]} -->

## F-ship-3800 App Intent text with an Apple product name is rejected by TestFlight
Per the lead's message: App Store Connect dropped TestFlight builds 15-21 because an App Intent description said "iPhone" (ITMS-90626). Lint fails on Apple product names in App Intent text; write "phone" and "watch" instead. The lint is lint_intent_text.py, run in the quick gate.

<!-- librarian {"since":"2026-12-19","evidence":["aa0cd525:L1021 tool","aa0cd525:L1067 tool"],"by":["claude-code"]} -->

## F-tool-mind-3803 tool-mind step 3 against the lead's restated bar: missed
Lead's bar (message of 2026-12-19): at least 72% right tool Mac away, talk taken 2% or less, right slots 85% or more, every crisis and hands set unchanged. Held-out, one scoring, no re-run: rules then Granite 139/202 (68.8%), talk 3/68 (4.4%), slots 80.3%; Granite then rules 148/202 (73.3%), talk 3/68 (4.4%), slots 64.5%. No way passes. The 3 talk lines taken are the model's own reading; none booked anything. Step 4 stays unstarted. Recorded in evals/real_tasks/TOOL_MIND.md, commit 446cace.

<!-- librarian {"since":"2026-12-19","evidence":["aa0cd525:L939 agent","aa0cd525:L947 tool","aa0cd525:L953 agent","aa0cd525:L964 agent"],"by":["claude-code"]} -->

## F-tools-3800 Calling Monitor without loading it failed with InputValidationError: "The required parameter…
Calling Monitor without loading it failed with InputValidationError: "The required parameter `description` is missing". The error said to run ToolSearch with query "select:Monitor" first, then retry. Monitor needs `description` and `timeout_ms` as well as `command`.

<!-- librarian {"since":"2026-12-19","evidence":["aa0cd525:L1050 tool"],"by":["claude-code"]} -->

---
title: Notes from branch claude/v15-mind-next
type: branch-notes
branch: claude/v15-mind-next
---
# Notes from branch `claude/v15-mind-next`

New notes filed and saved on this branch (D-148): one entry per id, each added at the end. The home branch reads this file in at its next sync and never edits it; a note here that starts "Replaces D-x" takes D-x's place there.

## F-phone-1000 Gemma 4 E2B/E4B write on llama.cpp b13004; the gemma3 chat format made them copy its markers as words
Replaces F-phone-18.

Checked here (Linux x86, CPU, b13004 a105b192): llama-completion -p 'The capital of France is' -n 16 --temp 0 on gemma-4-E2B-it-Q4_0.gguf (sha 8e30dff3) writes 'Paris.' and stops on its end token. MindLlamaEngine (MindBench, greedy, eval_turns.json) writes too. Fed Ollama's gemma3 template (the engine's only format then), Gemma 4 wrote e.g. [intimate_happy]"Hey. What's up?"<end_of_of_turn>: <start_of_turn> is not a token of Gemma 4's vocabulary, so it copies the markers as text. llama_chat_apply_template does not know Gemma 4's Jinja (UNKNOWN; the .gguf path throws). With Gemma 4's own format (<|turn>role ... <turn|>, MindChatTemplate.gemma4) E2B and E4B write clean replies ending on <turn|>. Qwen3.5-4B needs <think>\n\n</think>\n\n after the assistant opener (its Jinja's default, thinking off). Fix on claude/v15-mind-next: MindChatTemplate .gemma4/.qwen35/.auto, checked against the GGUFs' own Jinja on the 50 eval turns.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

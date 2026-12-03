---
title: Intel keep alive
type: findings
---
# Intel keep alive

## F-intel-keep-alive-01 Bridge Ollama calls on her model can undo keep_alive -1 (D-71)
From reading the code, not measured. On Intel, setup-mac.sh sets the Bridge's OLLAMA_MODEL to her model. The Bridge's triage_llm.py and journal.py call /api/chat with no keep_alive and no num_ctx; crisis.py sends keep_alive 30m. Per Ollama's documentation, each request sets the loaded model's expiry: the server default is 5 minutes or OLLAMA_KEEP_ALIVE. A num_ctx different from hers (4096) reloads the model and loses her read persona. Suggested to mac-setup: OLLAMA_KEEP_ALIVE=-1 and OLLAMA_CONTEXT_LENGTH=4096 on the Intel Ollama server. Brain side done at 6d2419c.

<!-- librarian {"since":"2026-12-03","evidence":[],"by":["agent"]} -->

## F-intel-keep-alive-02 Linux test runners count as Intel, so tests that expected "30m" failed
Linux test runners report chip x86_64, so the Intel tier's keep_alive -1 applies there. The check in tests/test_main.py asserted `"keep_alive 30m" in items["model"]["detail"]` and failed with detail 'qwen3:8b is pulled (num_ctx 4096, keep_alive -1)'. Fixed by comparing with the test machine's tier keep_alive instead (6d2419c).

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L2468 tool","984b05f9:L2477 agent","984b05f9:L2481 agent"],"by":["claude-code"]} -->

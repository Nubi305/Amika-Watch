---
title: Intel keep alive
type: findings
---
# Intel keep alive

## F-intel-keep-alive-01 Bridge Ollama calls on her model can undo keep_alive -1 (D-71)
From reading the code, not measured. On Intel, setup-mac.sh sets the Bridge's OLLAMA_MODEL to her model. The Bridge's triage_llm.py and journal.py call /api/chat with no keep_alive and no num_ctx; crisis.py sends keep_alive 30m. Per Ollama's documentation, each request sets the loaded model's expiry: the server default is 5 minutes or OLLAMA_KEEP_ALIVE. A num_ctx different from hers (4096) reloads the model and loses her read persona. Suggested to mac-setup: OLLAMA_KEEP_ALIVE=-1 and OLLAMA_CONTEXT_LENGTH=4096 on the Intel Ollama server. Brain side done at 6d2419c.

<!-- librarian {"since":"2026-12-03","evidence":[],"by":["agent"]} -->

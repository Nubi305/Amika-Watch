---
title: Setup mac
type: findings
---
# Setup mac

## F-setup-mac-01 Intel run 47023882878 (7f1557a): launchctl setenv reaches a launchd-started Ollama; brain ready 109 s after setup; three
macos-15-intel, workflow_dispatch on claude/v15-mac-setup-c. launchctl getenv after setup-mac.sh: OLLAMA_KEEP_ALIVE -1, OLLAMA_CONTEXT_LENGTH 4096, OLLAMA_NUM_PARALLEL 1. Ollama started by brew services (launchd) logged server config OLLAMA_CONTEXT_LENGTH:4096 OLLAMA_KEEP_ALIVE:2562047h47m16.854775807s OLLAMA_NUM_PARALLEL:1; setup's 'Ollama setup' line read ok. /api/ps: gemma3:4b expires_at 2319, context_length 4096. setup-mac.sh's health line then said 'warming reading her persona, 93 s so far'; no restart was needed (no 'started again' line). Ready 109 s after setup finished; persona_read seconds 203.9 (load 104.2, read 99.3, 1748 tokens, 56.8 ms/token). Talks with TALK_TIMEOUT_S=20: 17.9 s, 15.6 s, 16.4 s, all HTTP 200, fallback False, sound 3.4/4.5/3.4 s. Not measured: the Ollama Mac app (only brew services), the user's Mac. The Talks sit 2 to 4 s under the 20 s limit on this 4-core runner.

<!-- librarian {"since":"2026-12-03","evidence":[],"by":["agent"]} -->

---
title: Setup
type: findings
---
# Setup

## F-setup-03 Sandbox cannot reach the Ollama registry
From the Linux sandbox, `registry.ollama.ai` returned 403 Forbidden (agent proxy: no rule or network setting allows this host), and api.github.com for the Ollama release returned 403. Ollama model tags (gemma3:4b, qwen3:8b, gemma3:12b) and sizes are therefore unverified. Hugging Face and PyPI are reachable from the sandbox.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["984b05f9:L159 tool","984b05f9:L656 tool"],"by":["claude-code","person"]} -->

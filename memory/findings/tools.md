---
title: Tools
type: findings
---
# Tools

## F-tools-01 A foreground sleep chained with a command is blocked
The harness blocked `sleep 240` chained with a gh api call: "Blocked: sleep 240 followed by". Waits longer than a short sleep have to be started with run_in_background, not chained.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["3fb22bc2:L431 tool","3fb22bc2:L443 agent"],"missed":["2026-12-03 known_failure","2026-12-02 known_failure","2026-12-02 known_failure"],"by":["claude-code","person"]} -->

## F-notes-01 save gave amika-brain's decision D-023, which D-023 already uses
`node .context-librarian/cli.mjs save --kind decision` saved amika-brain's decision as D-023 in memory/decisions.md. D-023 already names the setup-mac decision (D-023, on the mac-setup branch). The ids collide on merge and the lead must renumber.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["984b05f9:L568 agent","984b05f9:L569 tool","984b05f9:L929 agent"],"by":["claude-code"]} -->

## F-git-01 The session stop hook refuses to end a turn with unpushed commits
This session's stop hook requires unpushed commits to be pushed before a turn may end, so a push cannot be held to a set time. The agent's planned 20:15 UTC push went at 19:42 UTC instead.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["984b05f9:L929 agent"],"by":["claude-code"]} -->

## F-tools-03 A background watcher stops when the container restarts; the CI run it watched keeps going
Finding: a background `until` loop that polled run 46999733841 stopped when the container restarted. The run itself was not affected and was still queued. The watcher was started again with run_in_background, which gave a new task id. After a restart, check the run's status with `gh api` before assuming the watcher is still running.

<!-- librarian {"since":"2026-12-03","evidence":["3fb22bc2:L953 tool","3fb22bc2:L956 agent","3fb22bc2:L958 tool","3fb22bc2:L960 agent"],"by":["claude-code"]} -->

## F-setup-03 Sandbox cannot reach the Ollama registry
From the Linux sandbox, `registry.ollama.ai` returned 403 Forbidden (agent proxy: no rule or network setting allows this host), and api.github.com for the Ollama release returned 403. Ollama model tags (gemma3:4b, qwen3:8b, gemma3:12b) and sizes are therefore unverified. Hugging Face and PyPI are reachable from the sandbox.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["984b05f9:L159 tool","984b05f9:L656 tool"],"by":["claude-code"]} -->

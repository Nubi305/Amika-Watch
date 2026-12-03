---
title: Tools
type: findings
---
# Tools

## F-tools-01 A foreground sleep chained with a command is blocked
The harness blocked `sleep 240` chained with a gh api call: "Blocked: sleep 240 followed by". Waits longer than a short sleep have to be started with run_in_background, not chained.

<!-- librarian {"since":"2026-12-02","evidence":["984b05f9:L557 tool","984b05f9:L559 agent"],"missed":["2026-12-03 known_failure","2026-12-02 known_failure"],"by":["claude-code"]} -->

## F-notes-01 save gave amika-brain's decision D-023, which D-023 already uses
`node .context-librarian/cli.mjs save --kind decision` saved amika-brain's decision as D-023 in memory/decisions.md. D-023 already names the setup-mac decision (D-023, on the mac-setup branch). The ids collide on merge and the lead must renumber.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["984b05f9:L568 agent","984b05f9:L569 tool","984b05f9:L929 agent"],"by":["claude-code"]} -->

## F-git-01 The session stop hook refuses to end a turn with unpushed commits
This session's stop hook requires unpushed commits to be pushed before a turn may end, so a push cannot be held to a set time. The agent's planned 20:15 UTC push went at 19:42 UTC instead.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["984b05f9:L929 agent"],"by":["claude-code"]} -->

## F-tools-02 the Swift image cannot be pulled in this sandbox
`docker pull -q swift:6.2-noble` from Docker Hub failed: "request to https://registry-1.docker.io/v2/library/swift/manifests/6.2-noble: 429 Too Many Requests". The public.ecr.aws mirror's layer download returned "Forbidden (agent proxy: no rule or network setting allows this host)". Swift code therefore runs only in CI (amika-brain.yml honesty-swift job), not in the sandbox.

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L1889 tool","984b05f9:L1903 tool","984b05f9:L1906 agent","984b05f9:L1933 tool"],"by":["claude-code"]} -->

## F-tools-03 The sandbox has no Bridge venv; amika-brain tests need their own scratch venv
`python3 -m pytest -q -x` in the sandbox fails with "ModuleNotFoundError: No module named 'aiohttp'" while loading tests/conftest.py. There is no amika-watch-bridge/.venv in the sandbox. What worked: `uv venv` in the scratchpad, then uv pip install -r amika-brain/requirements.txt pytest==9.2.0 httpx==0.28.1 (unverified). Counts: amika-brain with its own pins 308 passed, 4 skipped; with the Bridge's requirements and pytest 324 passed, 1 skipped. Importing bridge.triage_llm and bridge.journal in a venv with only amika-brain's pins fails with "No module named 'cryptography'" and then "No module named 'fastapi'"; the Bridge's requirements.txt pins both.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L2455 tool","984b05f9:L2459 tool","984b05f9:L2467 agent","984b05f9:L2488 tool","984b05f9:L2491 agent","984b05f9:L2742 tool","984b05f9:L2779 agent","984b05f9:L2780 tool","984b05f9:L2802 tool"],"by":["claude-code"]} -->

## F-tools-04 from the sandbox, api.github.com returns 403 and git clone of GitHub repos works
From the sandbox, api.github.com returned 403 (release lookup), and a raw.githubusercontent.com path for Ollama's cache.go returned 404. `git clone` of https://github.com/ollama/ollama.git and https://github.com/ggml-org/llama.cpp.git (depth-limited, no blobs) worked, so source is read from a clone in the scratchpad.

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L2604 agent","984b05f9:L2605 tool","984b05f9:L2616 agent","984b05f9:L2636 agent"],"by":["claude-code"]} -->

## F-tools-05 the Bridge's pytest has no -n option
Running the Bridge suite with `-n` fails with: python -m pytest: error: unrecognized arguments: -n. Run it without -n: `python -m pytest tests -q -p no:cacheprovider` in amika-watch-bridge/, about 4 minutes.

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L2683 tool","984b05f9:L2685 agent","984b05f9:L2688 tool"],"by":["claude-code"]} -->

## F-setup-03 Sandbox cannot reach the Ollama registry
From the Linux sandbox, `registry.ollama.ai` returned 403 Forbidden (agent proxy: no rule or network setting allows this host), and api.github.com for the Ollama release returned 403. Ollama model tags (gemma3:4b, qwen3:8b, gemma3:12b) and sizes are therefore unverified. Hugging Face and PyPI are reachable from the sandbox.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["984b05f9:L159 tool","984b05f9:L656 tool"],"by":["claude-code"]} -->
## F-tools-02 A merge of memory/ can drop this branch's Done lines in STATE.md
Taking the lead's memory/ files in the merge of 5b9e5fa removed six Done lines from memory/STATE.md. They were restored with a script that re-adds this branch's old Done (recent) lines that were missing, and committed as 4de2cbc with [skip ci]. After any memory/ merge, check the Done (recent) section of memory/STATE.md.

<!-- librarian {"since":"2026-12-03","evidence":["e544daad:L937 tool","e544daad:L941 agent","e544daad:L945 tool","e544daad:L949 tool"],"by":["claude-code"]} -->

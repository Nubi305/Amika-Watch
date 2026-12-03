---
title: Tools
type: findings
---
# Tools

## F-tools-01 A foreground sleep chained with a command is blocked
The harness blocked `sleep 240` chained with a gh api call: "Blocked: sleep 240 followed by". Waits longer than a short sleep have to be started with run_in_background, not chained.

<!-- librarian {"since":"2026-12-02","evidence":["984b05f9:L557 tool","984b05f9:L559 agent"],"missed":["2026-12-02 known_failure"],"by":["claude-code"]} -->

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
`python3 -m pytest -q -x` in the sandbox fails with "ModuleNotFoundError: No module named 'aiohttp'" while loading tests/conftest.py. There is no amika-watch-bridge/.venv in the sandbox. What worked: `uv venv` in the scratchpad, then uv pip install -r amika-brain/requirements.txt pytest==9.2.0 httpx==0.28.1 (unverified) into it, then pytest on amika-brain/tests (308 passed, 3 skipped after D-71). Adding the Bridge's requirements-dev.txt gave 322 passed, 1 skipped.

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L2455 tool","984b05f9:L2459 tool","984b05f9:L2467 agent","984b05f9:L2488 tool","984b05f9:L2491 agent"],"by":["claude-code"]} -->

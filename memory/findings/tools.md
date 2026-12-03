---
title: Tools
type: findings
---
# Tools

## F-tools-01 A foreground sleep chained with a command is blocked
The harness blocked `sleep 240` chained with a gh api call: "Blocked: sleep 240 followed by". Waits longer than a short sleep have to be started with run_in_background, not chained.

<!-- librarian {"since":"2026-12-02","evidence":["984b05f9:L557 tool","984b05f9:L559 agent"],"missed":["2026-12-03 known_failure","2026-12-02 known_failure","2026-12-02 known_failure"],"by":["claude-code","person"]} -->

## F-notes-01 save gave amika-brain's decision D-023, which D-023 already uses
`node .context-librarian/cli.mjs save --kind decision` saved amika-brain's decision as D-023 in memory/decisions.md. D-023 already names the setup-mac decision (D-023, on the mac-setup branch). The ids collide on merge and the lead must renumber.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["984b05f9:L568 agent","984b05f9:L569 tool","984b05f9:L929 agent"],"by":["claude-code"]} -->

## F-git-01 The session stop hook refuses to end a turn with unpushed commits
This session's stop hook requires unpushed commits to be pushed before a turn may end, so a push cannot be held to a set time. The agent's planned 20:15 UTC push went at 19:42 UTC instead.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["984b05f9:L929 agent"],"by":["claude-code"]} -->

## F-tools-04 from the sandbox, api.github.com returns 403 and git clone of GitHub repos works
From the sandbox, api.github.com returned 403 (release lookup), and a raw.githubusercontent.com path for Ollama's cache.go returned 404. `git clone` of https://github.com/ollama/ollama.git and https://github.com/ggml-org/llama.cpp.git (depth-limited, no blobs) worked, so source is read from a clone in the scratchpad.

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L2604 agent","984b05f9:L2605 tool","984b05f9:L2616 agent","984b05f9:L2636 agent"],"by":["claude-code"]} -->

## F-tools-06 the Swift image cannot be pulled in this sandbox
`docker pull -q swift:6.2-noble` from Docker Hub failed: "request to https://registry-1.docker.io/v2/library/swift/manifests/6.2-noble: 429 Too Many Requests". The public.ecr.aws mirror's layer download returned "Forbidden (agent proxy: no rule or network setting allows this host)". Swift code therefore runs only in CI (amika-brain.yml honesty-swift job), not in the sandbox.

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L1889 tool","984b05f9:L1903 tool","984b05f9:L1906 agent","984b05f9:L1933 tool"]} -->

## F-tools-08 sync --allow-deletions applied held deletions the agent had not checked
Running `node .context-librarian/cli.mjs sync --allow-deletions` to drop four duplicated STATE.md task lines (T-042..T-045) also removed decisions D-039..D-043 from memory/decisions.md, which other sessions had written (design's D-041 among them). The agent restored memory/decisions.md from the previous commit (41 entries). Flagged with `cli.mjs flag`. Check the held deletions before using sync --allow-deletions.

<!-- librarian {"since":"2026-12-03","evidence":["e2f266b5:L1430 agent","e2f266b5:L1431 tool","e2f266b5:L1448 tool","e2f266b5:L1465 tool","e2f266b5:L1469 agent","e2f266b5:L1519 agent","e2f266b5:L1520 tool"],"by":["claude-code"]} -->

## F-tools-09 GitHub artifact downloads are refused in this sandbox; job logs are readable
`gh api repos/nubi305/amika-watch/actions/artifacts/$id/zip` failed with `Forbidden (agent proxy: no rule or network setting allows this host)` for `productionresultssa30.blob.core.windows.net` and `productionresultssa10.blob.core.windows.net`. Job logs work: `gh api repos/nubi305/amika-watch/actions/jobs/$J/logs` returned the full step output of a finished job; the shard logs of runs 46988554721 and 46989686815 (78 shard jobs) were read that way.

<!-- librarian {"since":"2026-12-03","evidence":["15d24ad3:L99 agent","15d24ad3:L100 tool","15d24ad3:L103 agent","15d24ad3:L110 tool","15d24ad3:L114 agent","15d24ad3:L142 tool"],"by":["claude-code"]} -->

## F-tools-10 check_all.sh piped to tail hides its failure: gate the push on check_all's own exit code
On 2026-12-03 (character-c) 'check_all.sh | tail -1 && git push' pushed 7237548 although check_all printed FAILED: amika-brain pytest: the pipe's exit code is tail's. amika-brain pytest then passed 5 times in a row (352) and the failing test was not identified (a flaky test somewhere in amika-brain/tests). Run check_all.sh with its output saved to a log, check its own exit code, then push; or set -o pipefail.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["15d24ad3:L370 agent","15d24ad3:L371 tool","15d24ad3:L378 tool","15d24ad3:L382 tool"],"missed":["2026-12-03 known_failure"],"by":["agent","claude-code"]} -->

## F-tools-11 Flaky: test_she_is_warmed_when_ollama_and_the_model_arrive_after_her_brain (test_ollama.py:217)
In check_all's full run on claude/v15-character-c (2026-12-03), amika-brain pytest failed twice in about 7 runs, once at test_ollama.py:217: after host.stop(url), mind.ready did not turn false within _until's 5 s. Alone it passed 8 of 8, and the full amika-brain suite passed 4 of 4 by itself. keep_warm and this test are mac-brain's; the character branch did not change keep_warm (warm() now sends the persona's examples after her character). Not fixed here; reported to the lead.

<!-- librarian {"since":"2026-12-03","evidence":[],"by":["agent"]} -->

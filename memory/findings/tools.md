---
title: Tools
type: findings
---
# Tools

## F-tools-01 A foreground sleep chained with a command is blocked
The harness blocked `sleep 240` chained with a gh api call: "Blocked: sleep 240 followed by". Waits longer than a short sleep have to be started with run_in_background, not chained.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["a6386375:L761 agent","a6386375:L762 tool"],"missed":["2026-12-03 known_failure","2026-12-02 known_failure","2026-12-02 known_failure"],"by":["claude-code","person"]} -->

## F-notes-01 save gave amika-brain's decision D-023, which D-023 already uses
`node .context-librarian/cli.mjs save --kind decision` saved amika-brain's decision as D-023 in memory/decisions.md. D-023 already names the setup-mac decision (D-023, on the mac-setup branch). The ids collide on merge and the lead must renumber.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["984b05f9:L568 agent","984b05f9:L569 tool","984b05f9:L929 agent"],"by":["claude-code"]} -->

## F-git-01 The session stop hook refuses to end a turn with unpushed commits
This session's stop hook requires unpushed commits to be pushed before a turn may end, so a push cannot be held to a set time. The agent's planned 20:15 UTC push went at 19:42 UTC instead.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["984b05f9:L929 agent"],"by":["claude-code"]} -->

## F-tools-02 A merge of memory/ can drop this branch's Done lines in STATE.md
Taking the lead's memory/ files in the merge of 5b9e5fa removed six Done lines from memory/STATE.md. They were restored with a script that re-adds this branch's old Done (recent) lines that were missing, and committed as 4de2cbc with [skip ci]. After any memory/ merge, check the Done (recent) section of memory/STATE.md.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["a6386375:L1920 tool","a6386375:L1922 agent","a6386375:L1880 agent"],"by":["claude-code","person"]} -->

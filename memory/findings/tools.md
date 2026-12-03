---
title: Tools
type: findings
---
# Tools

## F-tools-01 The Bash tool blocks a sleep chained before another command
Finding: the Bash tool refused 'sleep 40' chained before a gh api call: 'Blocked: sleep 40 followed by'. Use run_in_background for any wait longer than a few seconds, and do not chain shorter sleeps.

<!-- librarian {"since":"2026-12-02","evidence":["a6386375:L761 agent","a6386375:L762 tool"],"missed":["2026-12-02 known_failure"],"by":["claude-code"]} -->

## F-tools-02 Actions artifacts cannot be downloaded from this environment
Finding: downloading the apple-results artifact with gh api repos/Nubi305/Amika-Watch/actions/artifacts/15666760163/zip failed with '(agent proxy: no rule or network setting allows this host)'. Use the job log instead: save it with gh api repos/Nubi305/Amika-Watch/actions/jobs/<job id>/logs, then run python3 -I .github/scripts/screens_from_log.py on the saved file to rebuild the screenshots.

<!-- librarian {"since":"2026-12-02","evidence":["a6386375:L1920 tool","a6386375:L1922 agent","a6386375:L1880 agent"],"by":["claude-code"]} -->

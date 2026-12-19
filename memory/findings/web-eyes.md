---
title: Web eyes
type: findings
---
# Web eyes

## F-web-eyes-3000 check_guards non_goals refuses 'instagram' anywhere in Bridge code (DM sources are v2, spec 16.16)
The web-eyes brief names Instagram as a site to read; the repository guard .github/scripts/check_guards.py non_goals (DM_NAMES) fails on the name in any amika-watch-bridge/bridge/*.py. web-eyes therefore reads X, Reddit and YouTube only; adding Instagram needs the lead to narrow the guard to DM sources (it is a feed reader, not a DM source). Recorded in docs/KNOWN_ISSUES.md, Web-eyes.

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-web-eyes-3001 On /talk/stream the learn verdict ran before web-eyes answered
In bridge/streaming.py the LearnVerdict.follow block ran before web-eyes' answer block. A search turn web-eyes answered therefore sent her brain a flagged settle for a turn it never got. Fixed by moving the block after the web-eyes block with the same `seen is None` guard (web-eyes efdc036d).

<!-- librarian {"since":"2026-12-18","evidence":["f1e513cd:L2062 agent","f1e513cd:L2068 agent","f1e513cd:L2070 tool","f1e513cd:L2075 agent","f1e513cd:L2148 agent"],"by":["claude-code"]} -->

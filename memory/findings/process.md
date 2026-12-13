---
title: Process
type: findings
---
# Process

## F-process-1900 Blind test sets are written by subagents and the current rule is scored before any fix
Seen on 2026-12-06 (L1566, stated by the assistant, not as a user instruction): subagents write blind test sets and see only a class description, never the patterns. The current rule is scored on those sets before anything is fixed. The same blind-round pattern recurs throughout the notes (for example the blind rounds on hands, his-life, talk-flow and crisis sets), so it is recorded as a seen way of working, not as a rule.

<!-- librarian {"since":"2026-12-12","evidence":["1636f301:L1566 agent"],"by":["claude-code"]} -->

## F-process-23600 Messages from the lead can reach this session hours late
Three send_message notifications from the lead, queued at 00:59, 01:07 and 01:20 UTC on 2026-12-13, reached this session only at 03:01 UTC (ReadNotifications). By then the agent had already pushed crisis-reach (d) at 043f1cb4, so the lead's order crossed it. Check ReadNotifications queue times before acting on a stale order.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L11752 tool","169e526f:L11769 agent"],"by":["claude-code"]} -->

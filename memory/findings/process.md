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

## F-process-23601 A push chained after check_all.sh with ; pushed on a failed gate (b19aa238)
On 2026-12-13 the merge of the lead's ce1639ba (2e29eda1) was pushed as b19aa238 although check_all.sh had exited 1 (AmikaCore swift test crashed: glibc malloc assertion, signal 6). The push ran in a command that printed the gate's exit file and then pushed regardless. Read the exit code before any push; chain the push with && on 'grep -q "^exit 0"' or push in a separate step.

<!-- librarian {"since":"2026-12-13","evidence":[],"by":["agent"]} -->

## F-process-23602 A push chained after check_all.sh with ; pushed on a failed gate (b19aa238)
On 2026-12-13 the merge of the lead's ce1639ba (2e29eda1) was pushed as b19aa238 although check_all.sh had exited 1. The push ran in the same command that printed the gate's exit file, joined with ';' not '&&'. Read the exit code in its own step before any push, and push only after it reads 0.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L12692 tool","169e526f:L12695 agent"],"by":["claude-code"]} -->

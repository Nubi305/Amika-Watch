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
On 2026-12-13 the merge of the lead's ce1639ba (2e29eda1) was pushed as b19aa238 although check_all.sh had exited 1 (AmikaCore swift test crashed: glibc malloc assertion, signal 6). The push ran in a command that printed the gate's exit file and then pushed regardless. Read the exit code in its own step before any push, and push only with `grep -q '^exit 0' <exit file> && git push`, so the push cannot run after a failed gate.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":[],"by":["agent","claude-code"]} -->

## F-process-01 Notes ids collide across parallel sessions
Sessions working in parallel get the same next id. mac-brain and mac-setup each saved a decision as D-023 on their own branches (D-14503 setup-mac already uses D-023), and alive-b reported two different D-020 entries in memory/decisions.md after a merge. Merging keeps both under one id. Flagged to the librarian; do not renumber in place.

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L7833 agent","ca86516d:L7835 tool","ca86516d:L8510 agent"],"by":["claude-code"]} -->

## F-process-02 A wrong session id makes send_message fail; phone worker ids are in phone_workers.txt
A send_message to session_01E2FzvjPvQ2wrWXcp3ZZ4Ej failed with `failed to send message: the requested resource was not found`. phone-ship's session is session_01E2FzvkRcmGX211n4FLZzwD. The ids of the phone-first workers are in /tmp/claude-0/-home-user/ca86516d-f3cf-5583-ae19-4a2f7e3c123e/scratchpad/phone_workers.txt; look them up there before sending.

<!-- librarian {"since":"2026-12-05","evidence":["ca86516d:L25078 tool","ca86516d:L25079 agent","ca86516d:L25082 agent"],"by":["claude-code"]} -->

## F-process-03 Brief names collide: a new brief written as phone-brain.md overwrote the earlier one
Writing a new brief as docs/briefs/phone-brain.md overwrote the earlier phone-brain worker's brief. It was restored with git checkout; the new worker's brief is docs/briefs/phone-turn.md (branch claude/v15-phone-turn). Run ls docs/briefs before choosing a name.

<!-- librarian {"since":"2026-12-05","evidence":["ca86516d:L24563 tool","ca86516d:L24566 agent","ca86516d:L24567 agent"],"by":["claude-code"]} -->

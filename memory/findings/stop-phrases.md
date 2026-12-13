---
title: Stop phrases
type: findings
---
# Stop phrases

## F-stop-phrases-2100 Stop phrases during phone-hands' pending question: who takes what
Seen in the 2026-12-06 messages (reported by the assistant, not a user instruction). While she is waiting on a phone-hands question, or right after a booking or cancel, a bare 'never mind', 'cancel' or 'that's all' goes to phone-hands' rule, and a bare 'stop' falls to the stop-phrase rule. Measured by phone-hands: 11 of 11 bare stop phrases pass their rule untouched and reach the stop rule when nothing is pending. Bug seen: 'that's all' at the timer-cancel question cancelled both timers. phone-hands says it fixed this locally; the fix goes out with their next push. Not confirmed pushed in the transcript.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L545 agent"],"by":["claude-code"]} -->

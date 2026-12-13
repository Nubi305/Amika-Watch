---
title: Deed care
type: findings
---
# Deed care

## F-deed-care-1800 Deed rule must also run on wider recall questions, after the recall check
Seen on 2026-12-07: a false 'I did it' claim got out when the wider recall check took the question first, so the deed rule (she must not claim a deed nothing did) never ran. Example: he says 'I take vitamin D and iron', later asks 'You wouldn't know what vitamins I take, would you?', and she answered with the vitamins plus 'I've set a reminder to take them.' The reviewer's 10 test lines let the claim out 7 times on the agent's branch against 1 on the lead's branch. The fix runs the deed rule on those wider recall questions after the recall check, in both Python and Swift, and also gives it what he told her earlier. On the agent's own 12-line test in that style no false claim got out on either branch, and all 12 replies matched. Recorded as seen in the transcript; the reviewer's 10-line numbers are not re-run here.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L6478 agent","3534add4:L6007 agent"],"by":["claude-code"]} -->

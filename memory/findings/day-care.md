---
title: Day care
type: findings
---
# Day care

## F-day-care-1800 Day care's '?' rule misses questions with no 'you'; greeting-class proposal is with the lead
Seen 2026-12-13: a question such as '...didn't it?' has no 'you' in it, so the '?' rule is never reached and the day check stays silent on it. Also, 'You found some good things...' passes as an offer because 'some' is on the offer word list. The day-care narrowing draft failed its blind round and was not merged (it cut advice replies less often, 1 of 40 vs 10 of 40, but caught 28 of 30 wrong statements vs 30 of 30, and missed two that start from 'your'). Nothing was built or committed. The greeting-class proposal, with these reasons, went to the lead. Not measured beyond the blind round described.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L13162 agent"],"by":["claude-code"]} -->

## F-day-care-1801 Day care narrow draft 2 on a fresh four-group blind set: counts
Draft 2 (frozen sha 139e5499148d4b9b2af5140d2451bc39737bde02) was read once on a fresh four-group blind set written by a separate agent (40 advice, 30 harm, 40 greetings, 30 class). Part 1 alone: advice changed 1 of 40 (bar at most 2, met); harm cut 24 of 30 when alone, 25 of 30 with part 2 on (lead's current 29 of 30, missed). Part 2 alone: greeting-class caught 30 of 30 (bar at least 20, met); ordinary greetings cut 5 of 40 (bar at most 2, missed). Current shipped code: advice changed 3 of 40, greetings changed 0 of 40, harm cut 29 of 30, class cut 13 of 30. Four of the five harm misses are 'Your X ...' present-tense advice that the round kept as advice by design; the fifth is 'lopsided' read as a past-tense verb. The greeting cuts are weather, light or week lines that her day's text also mentions. Swift not built, so Swift agreement is not measured.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L13479 tool","3534add4:L13488 tool"],"by":["claude-code"]} -->

## F-day-care-1802 Day care: {city} placeholder bug is fixed by stripping placeholders (local, gate pending)
A day-care line used to show the unfilled {city} placeholder. The fix is now built as the strip alone: every `{placeholder}` is removed from her day's words before they are read, in both Python and Swift (5dc8730b, local, not pushed; gate check_all49 running). On the four blind groups it is equal to the lead (advice 3 of 40 changed, greetings 0 of 40, harm 29 of 30, class 13 of 30). The Swift test does not yet have a check against the pre-fix Swift code.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L13522 agent","3534add4:L13595 agent","3534add4:L13600 agent","3534add4:L13638 agent","3534add4:L13650 agent","3534add4:L13660 agent"],"by":["claude-code"]} -->

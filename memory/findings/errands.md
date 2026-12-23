---
title: Errands
type: findings
---
# Errands

## F-errands-28900 Errands step 1 (calendar) pushed at e9f03c1 on claude/v15-errands, gate exit 0
Errands step 1 (calendar day, part and hour reads, free/busy, add read-back with a closed yes) is pushed at e9f03c1 on claude/v15-errands; gate exit 0. Not yet done: merge soul's AgentPolicy core sha when it is sent, and gate calendar.read and calendar.add through policy.gate (off = one line, nothing called). Step 2 lists needs the lead's answer on whether list items are memory facts (kind list) or a new table.

<!-- librarian {"since":"2026-12-16","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-errands-28901 A list add is a `list_add` action, so the 'not an answer' check fails once lists are routed
Gate of errands step 2 (d46a40d) failed in HandsRound29SetTests talkAndNewOrdersAreNotAnswers: `r.actions.allSatisfy { $0.hasPrefix("book:") } → false` for 'Add milk to my shopping list', because that line now books a `list_add` action. Read the failing phrases with grep on the gate log, not by rerunning the whole gate.

<!-- librarian {"since":"2026-12-16","evidence":["4cb2a130:L791 tool","4cb2a130:L808 tool","4cb2a130:L813 agent"],"by":["claude-code"]} -->

## F-errands-28902 Test phrase 'find a pharmacy' does not parse as a place ask
Using `find a pharmacy` in HandsMeansCareTests made askFirst return nil, so the test failed with 'Expectation failed: (phone.askFirst("find a pharmacy", at: t0, turn: "A") → nil) == (AgentHands.askLine → "Want me to do that? Say yes and I will.")'. Working phrase: `is there a pharmacy nearby` (from the fixture); it passes 74 of 74 in the targeted filter.

<!-- librarian {"since":"2026-12-18","evidence":["4cb2a130:L3603 tool","4cb2a130:L3611 agent"],"by":["claude-code"]} -->

## F-errands-3900 place-remind step 3 pushed at 836ac67 (take sheets 1 and 4); Compile 50509785699 green
Branch claude/v15-place-remind at 836ac67: step 3 (take sheets 1 and 4) pushed; check_all exited 0; Compile 50509785699 green on apple and core-mac. Take sheets 2 (fix confirmation) and 3 (budget past 20) were proposed but not built. Lead to review and merge claude/v15-place-remind.

<!-- librarian {"since":"2026-12-19","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

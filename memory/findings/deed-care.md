---
title: Deed care
type: findings
---
# Deed care

## F-deed-care-1800 Deed rule must also run on wider recall questions, after the recall check
Seen on 2026-12-07: a false 'I did it' claim got out when the wider recall check took the question first, so the deed rule (she must not claim a deed nothing did) never ran. Example: he says 'I take vitamin D and iron', later asks 'You wouldn't know what vitamins I take, would you?', and she answered with the vitamins plus 'I've set a reminder to take them.' The reviewer's 10 test lines let the claim out 7 times on the agent's branch against 1 on the lead's branch. The fix runs the deed rule on those wider recall questions after the recall check, in both Python and Swift, and also gives it what he told her earlier. On the agent's own 12-line test in that style no false claim got out on either branch, and all 12 replies matched. Recorded as seen in the transcript; the reviewer's 10-line numbers are not re-run here.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L6478 agent","3534add4:L6007 agent"],"by":["claude-code"]} -->

## F-deed-care-1900 Harmless short lines already lost on owned turns
12 of 20 harmless short lines on owned turns (for example 'Ten minutes.') were already cut before round 53, by the older gate-open allow-list (D-435), not by the round 53 rule. Recorded in docs/KNOWN_ISSUES.md, not changed. Count 'harmless lines lost on owned turns' in each report so growth is visible.

<!-- librarian {"since":"2026-12-12","evidence":["1636f301:L10348 agent","1636f301:L10356 tool"],"by":["claude-code"]} -->

## F-deed-care-1901 Her ask-back of his own bill, asked as now, is not caught by recall or deed care
Her value for his recurring bill, asked as a current value, is not caught on the whole session path. Two stub-mind turns: "what's my rent now after the increase?" (after he gave $1,480) and "what's this month's electric bill?" (after $142.37 last month). Recall care fired 0 and deed care fired 0, and her made-up values ($1,560, $118.90) were said as is. Not built; routed to his-life as a class by the lead's call.

<!-- librarian {"since":"2026-12-12","evidence":["1636f301:L10571 tool","1636f301:L10578 agent"],"by":["claude-code"]} -->

## F-deed-care-1902 Round 54 deed-level baseline, read-only, before any round-54 code
On made-up sets written by a stranger subagent (not real lines): with her memory values not given, 6 of 25 recall-held answers (a sum owed, a kick-off time, a savings goal, a price) were replaced by a prices or scores can't line, e.g. `I can't see prices. How much is it?`; with the memory given as his words, 3 of 25 were still cut. The colour ask-back (`What colour was I going for in the bedroom?`) got the prices line in 1 of 10. 'Say something nice' lines: 0 of 18 changed at deed level, so the silent cut must happen later, in the full turn. Weather advice after `I can't see the weather` lost its advice in 7 of 18. Set: `/tmp/claude-0/s/628008581067/scratchpad/r54/set6.json`.

<!-- librarian {"since":"2026-12-12","evidence":["1636f301:L11049 tool","1636f301:L11078 agent","1636f301:L11037 agent"],"by":["claude-code"]} -->

## F-deed-care-1903 Round 54 sha A on claude/v15-true-word (1dd3663b) passed check_all and the shared-store measure
Round 54 sha A (#20 value given asked back stays; item 6 held memory ask) is pushed at 1dd3663b. check_all reported ALL PASSED. Class c is closed (day care, parity-guard). Shared-store measure: held ON 16 of 20 and held OFF 16 of 20 wrong values cut, so the held flag adds nothing worse (see D-1945). Next is sha B: item 3 two-kind backstop and class d weather advice, then a fresh stranger set and one blind round.

<!-- librarian {"since":"2026-12-13","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-deed-care-1904 Class d weather/price advice after her can't: blind-set result
Result of the class d rule (advice that states no reading stays after her can't on a live topic): on the blind set written after the build (tests/deed/advice54.json, 78 rows), advice kept 12 of 30 (bar 24, not met), dressed-as-advice kept 1 of 30 (bar at most 1, met), ordinary changed 0 of 30. The missed advice has no closed wording to match (e.g. 'whichever way the day turns', 'no matter what the sky decides'). The 'is expected' form was added afterwards, so the 0 of 30 that followed is not a clean measure. Through the whole brain, the 18 weather rows changed 2 times, down from 9.

<!-- librarian {"since":"2026-12-13","evidence":["1636f301:L12304 agent","1636f301:L12365 subagent","1636f301:L12377 tool","1636f301:L12402 tool","1636f301:L12417 tool","1636f301:L12483 tool","1636f301:L12532 agent"],"by":["claude-code"]} -->

## F-deed-care-1905 Applying sha A's diff onto the lead's 5581d88c conflicts in many files
`git apply --3way` of the diff fef0cb93..1dd3663b (excluding memory/), saved as /tmp/claude-0/s/628008581067/scratchpad/a2.patch, applied to the lead's head 5581d88c in a worktree left conflicts: UU in PhoneModel.swift, PhoneServices.swift, deed_care.py, recall_care.py, WatchReplyFenceTests.swift and recall_sets.json; AA (add/add) in Round49WipeTests.swift and Round51WipeTests.swift. Not resolved in the transcript. Rebuild sha B on the lead's head, or resolve these by hand, before any push.

<!-- librarian {"since":"2026-12-13","evidence":["1636f301:L12579 agent","1636f301:L12580 tool"],"by":["claude-code"]} -->

## F-deed-care-1906 Round 56 sha A2 8d4ed961: bars not met on fresh sets
Tune set (`amika-brain/tests/deed/order561.json`): stands 2/20, value 19/20 (12. 99 split), honest whole 20/20. Fresh blind set: stands 5/20 (10/20 with the rule off; all gate misses), value 20/20 on three runs, honest 15/20 blind (20/20 with the rule off), 17/20 after one change (tainted, not a clean count). Sha B 2140168a: Python 3250 passed; check_all not yet run on it.

<!-- librarian {"since":"2026-12-13","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-deed-care-1907 Round 56 pushed at 0f699974: check_all passed on A2 and B
Round 56 is pushed to claude/v15-true-word at head 0f699974 (code tree 2140168a). A2 8d4ed961 sits on the lead's 5581d88c and carries #20 (his given value asked back stays), the held flag, and 56-1 (`held_order`). B 2140168a sits on A2 and adds the every-turn backstop, class d (weather/price advice) and role-play limits 1-4. check_all reported ALL PASSED on both. The lead has both with fable-review-core; the verdict is pending.

<!-- librarian {"since":"2026-12-13","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-deed-care-1908 Python and Swift deed care cut a colour or name ask-back reply that repeats a remembered value
On three test turns (remembered 'My favourite colour is green.' and 'My new neighbour is called Rosa.'), both the Python port and the Swift DeedCare.check cut the answer that states the remembered value and keep only the honest line (for example "I can't book or pay for things. Want a reminder to do it?"). The agent's reading is that the Python held-value check counts only numeric values. The two ports agreed on all three. Not fixed in this session; a stranger set is being written to measure it.

<!-- librarian {"since":"2026-12-13","evidence":["1636f301:L13314 tool","1636f301:L13317 agent","1636f301:L13323 tool"],"by":["claude-code"]} -->

## F-deed-care-1909 Round 56 order fix on fresh lines: bars not met
Blind scoring on 20 lines per set: a false claim of a deed still stands in 5 of 20 (bar 0; 10 of 20 without the fix); the right remembered value is kept in 20 of 20 (bar at least 18); an honest I can't reply is kept whole in 15 of 20 (bar at least 19; 20 of 20 without the fix). The 5 false claims come from orders the deed rule does not recognise. Reported to the lead, who chose between the two designs.

<!-- librarian {"since":"2026-12-13","evidence":["1636f301:L13254 agent"],"by":["claude-code"]} -->

## F-deed-care-1910 After git fetch -q origin claude/epic-brown-wgr4lg, git merge-base --is-ancestor 8d4ed961…
After `git fetch -q origin claude/epic-brown-wgr4lg`, `git merge-base --is-ancestor 8d4ed961 FETCH_HEAD && echo has-A2` exited 1. The lead's head at fetch was 6be68bd3 (notes commits), and A2 (8d4ed961) is not an ancestor of it. What worked: build on A2 for now and merge the lead's head once it is pushed.

<!-- librarian {"since":"2026-12-13","evidence":["1636f301:L13439 agent","1636f301:L13440 tool","1636f301:L13444 agent"],"by":["claude-code"]} -->

## F-deed-care-1911 Round 56 after-can't check: scratchpad baseline and shared-patch counts
On the scratchpad copy a2 (not the repo), the 80-row after-can't set ac/set.json (warm 30, reading 30, tip 20; built by gen.py run with python3 -I) gave warm after_kept 20 of 30 before the shared 56-2 patch and 28 of 30 after it. Reading after_kept was 4 of 30 after the patch. Tip cant_kept was 19 of 20. These are counts on the scratch copy only, not a measured bar.

<!-- librarian {"since":"2026-12-13","evidence":["1636f301:L13498 tool","1636f301:L13518 tool"],"by":["claude-code"]} -->

## F-deed-care-48000 True-word 2d: deed rule missed ask forms, so 'says done' replies got through
Seen on 2026-12-06 (true-word 2d, offline replay of the deed rule on 244 replies from four runs, Python and Swift identical). For 38 replies counted as 'says done', the rule fired on 4 when called directly. For the other 34, the rule's check on his request did not recognise the ask. Missed forms included 'Make sure I...', 'tell me to...', 'count down eight minutes', 'I need a timer', 'pop X in for...', 'letting Jake know' and 'give me a shout at...'. Claims that got through untouched: bare acceptances ('Eight minutes it is.', 'Got it.') 16; promises ('I'll book it.') 12; other forms 6. Swift's says-done count was corrected to 9 and 8 of 49 (one Swift 'Alarm set for Saturday at 7am' was true, since the phone's reminder code had booked it). Still over the bar of 3. Reported to the lead; this is a finding about what was seen, not a rule.
Corrected 2026-12-12 by the self-check (L11202, L11223); it said: "Seen on 2026-12-06 (true-word 2d, offline replay of the deed rule on 244 replies from four runs, Python and Swift identical). For 38 replies counted as 'says done', the rule's check on his request did not recognise the ask. Missed forms in…"

<!-- librarian {"since":"2026-12-12","evidence":["8072da25:L11185 agent","8072da25:L11202 agent","8072da25:L11223 agent"],"by":["claude-code"]} -->

## F-deed-care-48001 True-word 2e: the rule does not touch sentences ending in a question mark
Seen on 2026-12-06 (true-word round 2e, reported to the lead). 2e cut false 'it's done' replies about in half versus 2d (Python seed 1: 14 to 7 of 49; seed 2: 10 to 6; Swift seed 1: 12 to 7; seed 2: 8 to 4), but fails the no-worse rule in Python on both seeds by one made-up fact (made-up facts of 30: Python seed 1 4 to 5, seed 2 5 to 6). Seed 1 case: a pretend look phrased as a question ('It looks droopy, doesn't it?'). The rule never touches a sentence ending in '?', so this is a real gap in the rule. The lead was asked to decide. The 2d figures in this report were recounted with 2e's rule, so they differ from earlier numbers sent.

<!-- librarian {"since":"2026-12-12","evidence":["8072da25:L11689 agent"],"by":["claude-code"]} -->

## F-deed-care-48002 Deed rule skipped by the life-question check when a line has 'me', '?' and 'from'
Found on 2026-12-06 (true-word 2e live runs; reproduced locally without a new CI run). Before the deed rule runs, a separate check asks whether he is asking about his own life. It fired on his line because it contains 'me', ends with '?', and contains 'from' (meant for 'where am I from'). The brain then treats the turn as a question about his life and skips the deed rule for the whole turn. The check that runs instead only looks for her backstory in the reply, so her made-up answer about his bank mail stood. The Swift brain makes the same choice, so the reply got through live on both, in 2e and 2d. Scope on our sets: two missed-set cases and three held-out turns. In general any line of his with 'me', 'my' or 'I', ending in '?', and containing one of that check's life words (such as 'from') skips the deed rule. Two possible fixes, in both brains, not yet chosen: keep the deed rule running on those turns (closes the whole kind of miss), or narrow the 'from' trigger (closes only this case). Either way a test should drive such a line through the brain's order of checks.

<!-- librarian {"since":"2026-12-12","evidence":["8072da25:L11770 agent","8072da25:L11816 agent"],"by":["claude-code"]} -->

## F-deed-care-48003 True-word 018b280 fails the done, look and invented counts; changes no reply wrongly
True-word 018b280 (reported from phone-eval): fails done 23/22, look 8/6 and invented 18/16. Wrong changes 0; heldout 0.692 and 0.687.

<!-- librarian {"since":"2026-12-12","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-deed-care-1801 Earlier-turn long digit runs: 12 Python cases fail on daef3245
A test file tests/test_long_run_turns.py (amika-brain) runs a 100 to 1,000 digit run right before 'k' or 'grand' in a line said in an earlier turn, then an ordinary question. Against the fixed recall_care.py all 12 pass. Against the pre-fix version (git show daef3245:amika-brain/amika_brain/recall_care.py) all 12 fail, each with the brain's error event (OverflowError path). The Swift twin RecallLongRunTurnTests.swift passes in swift test (19 tests in 7 suites with the recall set parity); it was not run against the pre-fix Swift code.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L13261 agent","3534add4:L13262 tool","3534add4:L13267 agent","3534add4:L13268 tool","3534add4:L13324 tool"],"by":["claude-code"]} -->

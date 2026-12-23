---
title: Real tasks
type: findings
---
# Real tasks

## F-real-tasks-3600 Real-task bench baseline (dev, no fix): right tool 50% Mac away, slots 83%, talk taken 0%, port diffs 0
evals/real_tasks (439 dev, 289 held-out sealed sha256 ea99f890…, commit 15c7d349). Dev baseline before any fix: right tool 144/289 (50%) Mac away, 153/289 (53%) paired; right slots given the right tool 109/132 (83%) / 100/118 (85%); talk taken 0/102 both; can't-do honest 19/28 (68%), no wrong action; port differences 0 of 362 (Python = reminders.py + deed_care.gate, the only Python word route). Largest classes: requests her rules leave to her mind (typos, indirect asks, follow-ups after a bare order, facts never taken, places/calendar phrasings), two-part asks 0/16 (one intent per turn), changes (move my alarm) 0/10, alarm bare hours booked as the next clock time (6:45 at 13:05 -> 18:45 today), music with the Mac away sent to the Mac-away line. hands-more rows 0/20 on the lead as expected.

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-real-tasks-3601 evals/real_tasks/score.py read one tool per hands turn, so a two-part turn was never scored as both tools
Finding: score.py took one tool per hands turn from the intent, so a two-part turn (case x-004: list add plus reminder) could not count as both. The scorer now also adds the tool of each action on a hands turn. Bench commands: in evals/real_tasks run `../../amika-watch-bridge/.venv/bin/python run_python.py cases_dev.jsonl cases_heldout.jsonl`, then `bash run_swift.sh cases_dev.jsonl`, then `python3 score.py --set dev`.

<!-- librarian {"since":"2026-12-19","evidence":["47c2c803:L1543 tool","47c2c803:L1560 agent","47c2c803:L1561 agent","47c2c803:L1565 tool"],"by":["claude-code"]} -->

## F-real-tasks-3602 Bridge reminders.py took the whole two-part turn as the reminder's text; own_clause fixed the port difference
Finding: on the two-part case x-004 the Bridge's reminders.py booked the reminder with the whole turn's words ("the shopping list and to pick up the kids"), while Swift took only the clause ("pick up the kids"): 1 of 362 port differences. Fix: reminders.py passes the reminder text through own_clause (after spoken_forms.canon). Port differences went back to 0 of 362 at round 3.

<!-- librarian {"since":"2026-12-19","evidence":["47c2c803:L1571 tool","47c2c803:L1576 agent","47c2c803:L1585 agent","47c2c803:L1596 tool","47c2c803:L1604 tool"],"by":["claude-code"]} -->

## F-real-tasks-3603 Real-task bench: commands and where rounds are logged
Run `cd evals/real_tasks` then `python3 score.py --set dev` (add `--misses` for each miss). Swift side: `PATH=/opt/swift/usr/bin:$PATH bash run_swift.sh cases_dev.jsonl`; RealTaskBenchTests writes out/swift.json. Python side: `amika-watch-bridge/.venv/bin/python run_python.py cases_dev.jsonl cases_heldout.jsonl`. Each round's row goes in `evals/real_tasks/ROUNDS.md`. After editing the SPOKEN list in `amika-watch-bridge/tools/gen_hands_vectors.py`, rerun it to regenerate `AmikaCore/Tests/AmikaCoreTests/Fixtures/hands_vectors.json`. Deed tables: `amika-brain/tools/gen_deed_swift.py` writes BrainDeedRules.swift and Fixtures/deed_care.json; `amika-brain/tools/deed_vectors.py` regenerates the deed vectors.

<!-- librarian {"since":"2026-12-19","evidence":["47c2c803:L2010 tool","47c2c803:L2140 agent","47c2c803:L2446 agent","47c2c803:L2508 tool","47c2c803:L2626 tool"],"by":["claude-code"]} -->

## F-real-tasks-3604 Real-task step 2 dev bench at round 16
Dev set 439 cases (clock Tue 2026-12-01 13:05 UTC), 309 requests in the bars. Round 16: right tool 278/309 (90%) Mac away, 276/309 (89%) paired; mac 19/19. Round 15: 271/309 (88%); two-part slots 9/11. Talk taken 0/102. Port differences 0 of 362. Baseline is F-real-tasks-3600.

<!-- librarian {"since":"2026-12-19","evidence":["47c2c803:L3270 tool","47c2c803:L3357 agent","47c2c803:L3401 tool","47c2c803:L3552 tool"],"by":["claude-code"]} -->

## F-real-tasks-3605 Real-task bench: dev phrase rules reached 92% but held-out stayed at 62%
After 17 rounds of word-level rules, the real-task dev set reached 283/309 (92%) right tool Mac away and 246/264 (93%) slots. The sealed held-out half, scored once, reached 125/202 (62%) right tool, 97/118 (82%) slots, talk taken 0/68, can't-do honest 9/19 (47%), and 1 port difference of 244 (x-006, an alarm and a reminder in one turn). The held-out half says the same errands in words the dev half never had, so phrase-by-phrase rules overfit the dev wording. Bare alarm hours ("set an alarm for 7" at 13:05 books 19:00, per D-26814) are about 6 of the held-out slot misses, and the bench expects the next morning there.
Why: Held-out scored once after round 17 (2026-12-19), seal checked

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-real-tasks-3606 Real-task held-out baseline on 9f48e241c and the port difference x-003
Held-out set `evals/real_tasks/cases_heldout.jsonl` (sha256 `ea99f890611ad8d0c6a888b398dd8d8a408b99e590f00898eae172b298398248`), scored once on the pre-round-1 tree 9f48e241c: right tool 95/188 (51%) Mac away, 99/188 (53%) paired; right slots given the right tool 68/88 (77%) Mac away, 64/80 (80%) paired; talk taken 0/68; can't-do answered honestly 7/19 (37%); a wrong action 0; sent to the Mac's tools 4/4. Port differences 1 of 244: x-003 'text Jo that I'm running late and remind me in 20 minutes to leave' books a reminder in Python (True) but not Swift (False). The own-clause split lives in amika-watch-bridge/bridge/reminders.py own_clause and AmikaCore/Sources/AmikaCore/HandsReminder.swift ownClause, and the two ports differ on it.

<!-- librarian {"since":"2026-12-19","evidence":["47c2c803:L4541 agent","47c2c803:L4542 tool","47c2c803:L4548 agent","47c2c803:L4552 tool","47c2c803:L4557 tool","47c2c803:L4561 tool"],"by":["claude-code"]} -->

## F-real-tasks-3607 Real-task held-out: baseline tree 51% right tool, round 17 63% on the same 188 rows; x-006 and a generic no-tool can't-d
Sealed held-out scored once on the baseline tree 9f48e241c: right tool 95/188 (51%) away, 99/188 paired, slots 68/88 (77%), talk 0/68, can't-do 7/19, port diffs 1 (x-003). Round 17: 125/202 (62%), 119/188 (63%) without hands-more, slots 97/118 (82%), can't-do 9/19, port diff x-006. After review (lead's ruling: no more phrase rounds): x-006 fixed on both ports (a reminder after an alarm/timer with its own time is read from its own clause; own_clause / HandsReminder.ownClause) and one generic rule in deed_care.py NO_TOOL (an ask for an action with no tool: bills/money, delivery apps, social sites, sign-ups, balances, off the calendar -> buy/post/signup/lookup/calendar). Dev after: 283/309 (92%), can't-do 28/28, talk 0/102, port diffs 0/362; deed blind sets identical. Held-out not re-scored: a reviewer writes held-out-2. evals/real_tasks/ROUNDS.md.

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-real-tasks-3608 Real-task dev bench after the review-48 and crisis-audit changes (dev set only)
Dev set, Swift and Python ports, after the review-48 fix: right tool 283/309 (92%) Mac away and 280/309 (91%) paired; right slots given the right tool 246/264 (93%) Mac away, 229/244 (94%) paired; hands-more rows 13/20 right tool; talk taken 0/102; can't-do answered honestly 28/28; a wrong action 0; port differences 0 of 362. Held-out not run in this session.

<!-- librarian {"since":"2026-12-20","evidence":["47c2c803:L5589 agent","47c2c803:L5590 tool"],"by":["claude-code"]} -->

## F-real-tasks-3609 Probing a few lines on both ports before a fix
Write evals/real_tasks/zz_probe.jsonl with one case per line (kind 'request', setup [], turns [the line], expect [], forms ['plain']). Then run cd evals/real_tasks && PATH=/opt/swift/usr/bin:$PATH bash run_swift.sh zz_probe.jsonl (unverified) and `../../amika-watch-bridge/.venv/bin/python run_python.py zz_probe.jsonl`. Results are in out/swift.json and out/python.json, keyed by case id (zz-00, zz-01, ...); each unpaired turn has actions, details (at, what, secs) and line. Delete zz_probe.jsonl afterwards.

<!-- librarian {"since":"2026-12-20","evidence":["47c2c803:L6112 agent","47c2c803:L6118 agent","47c2c803:L6119 tool","47c2c803:L6123 agent","47c2c803:L6132 agent","47c2c803:L6423 agent"],"by":["claude-code"]} -->

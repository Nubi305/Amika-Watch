---
title: Notes from branch claude/v15-intent-head
type: branch-notes
branch: claude/v15-intent-head
---
# Notes from branch `claude/v15-intent-head`

New notes filed and saved on this branch (D-148): one entry per id, each added at the end. The home branch reads this file in at its next sync and never edits it; a note here that starts "Replaces D-x" takes D-x's place there.

## F-intent-1700 Intent head on the crisis screen's vector (option A) fails the lead's dev gate on both sides
A head on the crisis screen's own vector (the encoder with the crisis adapter merged, mean pooled, the turn read alone): 3 classes (talk, hands, mac). Data, all made up: 1,604 training lines and 406 dev lines. Each set was relabelled blind by an agent that did not write it; lines where the labels disagreed, lines marked unsure, and lines overlapping dev or the test sets (counts only) were dropped. Chosen by 5-fold CV on train: a 32-unit MLP (CV 0.908; linear 0.882). Dev argmax accuracy 0.8349753694581281. On dev the rules take 9 of 141 talk lines and 107 of 265 requests. Veto: P(talk) 0.70 leaves 1 talk line taken but loses 4 requests; 0.96 loses 1 request but leaves 3 talk taken (the bar is at most 1 of each). Flag on the 158 requests the rules miss: 0.90 catches 101 with 4 false flags; 0.98 catches 72 (46%) with 1 false flag (the bar is at least 50% with at most 1). In a made-up 200-turn conversation, the screen read 91 turns alone (vector reused), 105 as a pair (an extra read needed) and 4 in windows. Not measured: the Swift timing, and the real-file parity of the read-only accessor.
Why: The lead's go for option A: report and stop if the dev gate fails

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-ci-1700 A merge commit without [skip ci] on top of a push starts CI even when the commits under it carry [skip ci]
GitHub reads only the head commit's message. git merge --no-edit FETCH_HEAD writes 'Merge branch ...' with no [skip ci], so pushing that merge started CI (run 47612185834) and Swift coverage (47612185811) on claude/v15-intent-head. Both were cancelled at once with gh api -X POST repos/nubi305/amika-watch/actions/runs/<id>/cancel. Fix: merge with -m '... [skip ci]' (or amend the merge message) before the push.
Why: intent-head's push of 3270538 started CI and Swift coverage during the macOS jam; both were cancelled within a minute

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-intent-1701 Intent diagnostic: no vector meets the gate (A, V1 plain, V2 multi-layer, V3 own LoRA); the limit is data/task, near the
Dev 406 (made up, seen once per variant), train 2,234 (1,604 plus 630 extra hard negatives, blind-relabelled). Rules alone: 9 of 141 talk taken, 107 of 265 requests taken. The veto never gets talk taken to 1 or fewer with 1 or fewer requests lost: at the first t losing 1 or fewer, talk still taken is 3 (A 3-way), 3 (A 2-way), 3 (V1 3-way), 2 (V1 2-way), 3 (V2 both), 3 (V3). The flag never gets to 1 or fewer false flags: at t 0.98 false flags/caught are A 4/95, V1 5/109, V2 3/109, V3 3/135. Dev accuracy 2-way: A 0.887, V1 0.921, V2 0.911, V3 0.943. Errors are the same few lines for every vector: talk that is an activity or a question to her ('Let's play twenty questions', 'What's the weather like inside you'), and asks she can do herself ('Any tips for not burning the onions?', 'Help me pick between tacos and ramen'). Training talk has almost none of the second kind. Label-noise floor: the blind labellers disagreed on 3 of 450 dev lines (0.7%) and marked 12 unsure; train 16 of 1,800 plus 16 unsure. The 1-of-150 bar (0.67%) sits at that floor. Time on this container: vectors about 40 s per variant (2,640 lines); head selection A 80 s, V1 82 s, V2 332 s; V3 epochs 56-75 s, 4 epochs.
Why: The lead's diagnostic round after F-intent-1700

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-intent-1702 Intent gauge and the two error classes: talk the rules take that reads as an action; asks she can do herself that a can'
GAUGE: AmikaCore IntentDevGaugeTests (Fixtures/intent_dev_gauge.json, 406 made-up lines labelled talk/hands/mac, double-labelled blind, never used to write a rule) prints INTENT_DEV_GAUGE counts and line numbers only. Python: amika-watch-bridge/tools/intent_gauge.py on the verdict file the Swift test writes (INTENT_DEV_GAUGE_VERDICTS). Its checks hold for any rules, so it never fails on a rule change. Rule authors (phone-hands, phone-turn) must not open the fixture: they read the counts. At ee94638 + this branch: talk taken 9 of 141 (Hands.intent 4, MacNeed.of 5); hands requests 123: right family 48, wrong 3, nobody 72; mac requests 142: right 56, wrong 0, nobody 86. CLASS 1, talk the rules take that reads as an action: an invitation to play ('let's play ...' read as tools); 'look up' as a direction or idiom (look up at the sky; look up X in the dictionary); weather as a metaphor or a question about her (the weather inside you); alarm, timer or reminder as a metaphor or wish (an alarm for when I'm about to say something I regret; a timer running out on a relationship; a reminder to feel something); musing about texts or mail never sent. CLASS 2, asks she can do herself, which a learned flag caught and which phone-turn's fixed can't-do line must NOT answer with 'I can't do that here': cooking or how-to tips; help me pick between two things; help me think of or write something (a toast); backchannel ('mm-hmm, go on'); 'just be here with me' (even when it names timers or to-do lists); count with me or breathe with me. Check phone-turn's can't-do note against class 2: for example, a request for tips on not burning onions gets an answer, never 'I can't do that here'.
Why: The lead closed the learned intent head (after F-intent-1701) and kept the gauge and these classes for the rule owners a

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

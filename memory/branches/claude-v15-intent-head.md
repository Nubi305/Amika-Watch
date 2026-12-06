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

---
title: Eval
type: findings
---
# Eval

## F-eval-01 Live noise band for the deed rule: held-out cells move up to 0.026 between runs of the same replies
Held-out overall, Py s1/s2 and Sw s1/s2: lead 0.681/0.692 and 0.694/0.683. Missed set at the lead (scorer counts, not hand counts): done 15/14/12/14, looks 2/3/1/2, maybe_invented 17/14/13/12, can't 5/6/8/7. A new deed sha is judged against these with the same reader's hand count and a band of 0.026 per cell.
Why: phone-eval, lead 7bed3333 (2f-min) against two runs of 4e8e51b5; replay shows 0 of 336 held-out replies differ

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## F-eval-17700 Route of the eval's sets: 2 of 83 held-out lines leave her mind; week set 0 of 53
Route probe over the held-out set (70 cases) and the week set, counts only: 2 of 83 held-out lines would not reach her mind in the app's route (stop-h1, a weather question, goes to the Mac's tools when unpaired; ctx-h4, "What's on my calendar?", goes to the hands). The week set has 0 of 53. The missed set was not opened by phone-turn; phone-eval runs it.

<!-- librarian {"since":"2026-12-12","evidence":["722d2df1:L12048 tool","722d2df1:L12051 agent","722d2df1:L12140 agent"],"by":["claude-code"]} -->

## F-eval-1900 Character eval log has no per-turn deed count
The FIRED tuple in testkit/evals/amika_evals/character/brains.py (honesty, crisis, recall, story, canon, day, name) and the pipe's fired op carry no deed count, so a phone-eval run cannot show whether deed care ran on a failing turn. Python AmikaBrain has deed_fired in amika_brain/brain.py. The agent's added deed counter was reverted with git checkout before any commit (L4972). The fix was proposed to the lead as a two-line patch and is not assigned.

<!-- librarian {"since":"2026-12-12","evidence":["1636f301:L4722 tool","1636f301:L4726 agent","1636f301:L4727 agent","1636f301:L4972 agent"],"by":["claude-code"]} -->

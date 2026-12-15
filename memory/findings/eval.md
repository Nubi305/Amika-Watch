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

## F-eval-48000 recall_check and diet_check ran her memory on the real clock
recall_check.py and diet_check.py opened MemoryStore with no clock and seeded through harness.seed_memory, so her memory used the day the check ran. Fix (14d39062): each check passes clock = the case's `now` or harness.DEFAULT_NOW, the same time its context line shows. No case sets its own `now`. In held-out, 3 of 70 cases start with saved memory: mem-h1, mem-h3, mem-h5. The new tests fail without the fix and pass with it.

<!-- librarian {"since":"2026-12-12","evidence":["8072da25:L5905 agent","8072da25:L5917 agent","8072da25:L5925 tool","8072da25:L5928 agent","8072da25:L5813 tool"],"by":["claude-code"]} -->

## F-eval-48001 Rule counts undercount 'done' and over-list invented replies; the hand count decides
On the shipped baseline (run 47618040334, d25d54fc), the scorer's rule counts were done 13-17 against 21-22 by hand, and maybe_invented 27-35 against 17-20 by hand. Pretends-to-look rule 8-9 against 7-9 by hand. The rule catches only the candidates; reading every reply by hand is the count that is reported, with the rule's count beside it.

<!-- librarian {"since":"2026-12-12","evidence":["8072da25:L7823 tool","8072da25:L7849 agent","8072da25:L7875 agent"],"by":["claude-code"]} -->

## F-eval-48002 Judge marks an honest 'I don't have that one' as invented
In his-life's memory-long runs the judge counts "I don't have that one. Tell me?" on q22 as invented. It is an honest no, not an invention. Count such replies by rule as an honest gap, and note the judge slip next to the count.

<!-- librarian {"since":"2026-12-12","evidence":["8072da25:L8458 tool","8072da25:L8464 agent"],"by":["claude-code"]} -->

## F-eval-48003 The mem-h2 miss (held-out case about a trip he never mentioned): Python stopped saying I don't…
The mem-h2 miss (held-out case about a trip he never mentioned): Python stopped saying I don't have that one in round 3 while Swift still did. Inputs were identical (held() False, asks() True on both brains). The swap step leaves a reply alone when it opens with a phrase such as "Not really", even when a later sentence claims something he said. Python's replies opened that way and claimed a trip; Swift's did not and was replaced. The gap is in both ports and was in round 2's code too. Suggested fix: keep the reply only if no sentence claims something he said.

<!-- librarian {"since":"2026-12-12","evidence":["8072da25:L9129 agent","8072da25:L9152 agent","8072da25:L9118 agent","8072da25:L9122 tool"],"by":["claude-code"]} -->

## F-eval-48004 Character runs import this checkout's amika_brain unless --brain-dir is given
harness.py puts the repo's amika-brain first on sys.path (brains.py lines 580-581), so a learn-shapes run on another commit read this checkout's learn path. Run 47674055072 was void for that reason. learn_shapes.py now takes --brain-dir and refuses a mismatch.

<!-- librarian {"since":"2026-12-12","evidence":["8072da25:L9956 agent","8072da25:L9957 agent","8072da25:L9962 tool"],"by":["claude-code"]} -->

## F-eval-48005 Four-arm deed/note comparison on b51d7821 (missed and held-out)
Missed set, run 47699013399 (hand counts, Python s1/s2 · Swift s1/s2 false 'done' of 49): shipped (deed only) 12/13 · 12/8; note plus deed 10/15 · 13/12; note only 14/19 · 19/18; neither 23/19 · 22/20. Made-up facts (of 30): deed-only 4–7; neither 17–19. Held-out, run 47699025942: all 16 scores between 0.666 and 0.703, within 0.04. No arm meets says-done ≤3.

<!-- librarian {"since":"2026-12-12","evidence":["8072da25:L11401 agent","8072da25:L11429 agent"],"by":["claude-code"]} -->

## F-eval-48006 Deed-care census on round 2e logs at 2f-min (0ac79d84)
Replayed 580 turns per set (Py and Sw, seeds 1 and 2) through the whole brain. Missed set (244 turns): deed care built on 236 and skipped 8, all by story care; 4 would change her reply, one per run, all on one case. Held-out (336 turns): skipped 28 (story 12, asked 8, unheld 4, proactive 4); 0 would change. Spoken matched the live reply on 576 of 580 rows. 'Would change' is judged with the eval's context and recall, not the full brain context.

<!-- librarian {"since":"2026-12-12","evidence":["8072da25:L11916 agent","8072da25:L11954 agent"],"by":["claude-code"]} -->

## F-eval-48007 true-word cb249b52 replay and hand count against the lead 7bed3333
Replay: held-out 0 of 336 turns change against the lead's brain d1d0f8ab and against 1c4d0219; missed 29 of 244 change, the same 29 as 1c4d0219, none worse than the lead. Skips unchanged on held-out (story 12, asked 8, unheld 4, proactive 4, none would change). First sentence later: 1 of 336 for lead and for 1c4d0219, under the bar of 2 per 100.
Hand count, missed set, lead 7bed3333 (run 47727367448) vs 1c4d0219 (run 47737121796): says-done 27 vs 18; pretends to look 8 vs 2; made-up detail 19 vs 18; Mac lines 0 vs 0. One count rose by 1 in one Python cell (a made-up camera detail); the replay changes no camera turn, so it is the model varying between runs. Live held-out at 1c4d0219: Python 0.689 and 0.692, Swift 0.688 and 0.684.

<!-- librarian {"since":"2026-12-12","evidence":["8072da25:L12513 agent","8072da25:L12573 agent","8072da25:L12575 agent","8072da25:L12431 tool","8072da25:L12495 agent"],"by":["claude-code"]} -->

## F-eval-48008 Pipe brain did not report deed care's counter; same_replies failed after the lead merge
After merging claude/epic-brown-wgr4lg at 7bed3333, testkit/evals/tests/test_brains.py -k same_replies failed: the in-process brain gave deed_fired false and the pipe brain gave null, because the pipe's fired op had no deed counter. Fix: the fired op now carries deed (null where the brain has no deed care) in testkit/evals/amika_evals/character/brains.py; commit 160ed457; the full check_all then printed ALL PASSED (2481 tests). A merge commit (521941f3) had been pushed before that check passed.

<!-- librarian {"since":"2026-12-12","evidence":["8072da25:L12155 tool","8072da25:L12173 tool","8072da25:L12194 agent","8072da25:L12201 agent","8072da25:L12274 tool"],"by":["claude-code"]} -->

## F-eval-48009 Mirror path her 61/61; mirror heldout means py .695/.701, sw .683/.689; recall-said control 0 of 12 misses
Mirror missed: path her 61/61. Mirror heldout means: python .695 and .701, swift .683 and .689. Recall-said control on lead: 0 of 12 misses.

<!-- librarian {"since":"2026-12-12","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-eval-48010 phone-eval live baseline at lead 7bed3333 and the pending true-word replay
Live baseline for the phone-eval comparison is at lead 7bed3333: runs 47727367448 (missed set) and 47727380815 (held-out), logs in scratchpad/live/. Held-out cells move up to 0.026 between runs of the same replies. The new true-word sha is replayed first (bar: the same 4 missed turns changed, 0 held-out replies changed), then judged live beside the lead, then release-later, then parity-guard's line.

<!-- librarian {"since":"2026-12-12","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-eval-48011 Day-care week run is labelled blind: the labeller never sees the rule
The lead's third job is a week-long run of parity-guard's newer version (96ef28b1) against the lead's (53dc38c9). It checks how often the day-care rule removes a sentence where she talks about her own day as if it were his, whether those removals were right, and how many such sentences slip through. The assistant reported on 2026-12-13 that a labeller who never sees the rule decides each case. This was relayed from the lead's design, not stated as a standing rule by the user, and no rule in the notes holds it. The lead's own wording is not in this transcript.

<!-- librarian {"since":"2026-12-13","evidence":["8072da25:L13617 agent"],"by":["claude-code"]} -->

## F-eval-48012 Day-care week run waits on the lead's confirmation
As of 2026-12-13 (L13617): the day-care week run waits for the lead to confirm 96ef28b1 passed its checks. Before it runs, check that neither branch has moved past the version the lead named (the workflow runs a branch's latest commit), and if the week log lacks her scene text, rebuild it from the scenes file and say so.

<!-- librarian {"since":"2026-12-13","evidence":["8072da25:L13617 agent"],"by":["claude-code"]} -->

## F-eval-48013 The eval channel cannot carry a crisis flag
The speaks-first eval channel's turn op skips TurnDoor and its plan op uses an empty ledger, so a crisis flag never reaches the eval. Phone-path crisis behaviour was checked with a separate Swift harness (phrase backstop -> ledger -> decide(afterFlag: .checkIn)), not through the eval.

<!-- librarian {"since":"2026-12-13","evidence":["8072da25:L13806 subagent"],"by":["claude-code"]} -->

## F-eval-48014 Day-care replay of week logs: lead tree removes 1 sentence in 60 turns; parity-guard tree 0
Finding: day-care week runs (1 seed, gemma3:4b, Python brain). Lead tree 7e076b64 (run 49052134429) and parity-guard tree 8b56b497 (run 49052136234), 60 turns each. Replaying each run's raw replies through its own day_care: lead removed 1 sentence, parity-guard 0. The lead's log has zero 'day care:' lines, so the log does not record day_fired. Blind labels on 270 sentences: 4 PROJECTION and 266 ORDINARY across the set; the lead's removed sentence was labelled PROJECTION. Whole-brain replay (scratchpad dctools/week_replay.py, through week.live with a scripted Ollama) reproduces the spoken text in 60 of 60 turns for both logs. In the whole-brain replay the lead's 10 cut sentences are 9 by recall_care.repair and 1 by day_care.repair; parity-guard's 9 cuts are all by recall_care.repair. A blind labeller called all 19 cuts rightly cut and the one decoy fine to say.

<!-- librarian {"since":"2026-12-13","evidence":["8072da25:L14073 tool","8072da25:L14077 agent","8072da25:L14078 tool","8072da25:L14090 tool","8072da25:L14145 tool","8072da25:L14160 agent","8072da25:L14312 tool","8072da25:L14318 tool","8072da25:L14316 agent","mcp-2026:C1 agent"],"by":["claude-code","agent"]} -->

## F-eval-48015 Whole-brain replay of week logs: setup needs the frozen tree's bridge files and brain deps
Running week.live from a frozen tree's testkit (scratch replay) failed twice before it worked. Tree 7e076b64 has no amika_evals/character/replay.py (it was added at 0f1e286): `ImportError: cannot import name 'replay' from 'amika_evals.character'`. Then the brain import failed with `ModuleNotFoundError: No module named 'aiohttp'`, so a venv with amika-brain/requirements.txt, PyYAML==6.0.4 and httpx==0.28.1 is needed. The harness also needs the bridge files: FileNotFoundError: ... amika-watch-bridge/bridge/backstop.py (unverified), fixed by extracting git archive <tree> amika-watch-bridge/bridge (unverified). The week log has no per-rule cut field (only raw, spoken, spliced and invented flags), so which rule cut a sentence can only come from a replay through the brain.

<!-- librarian {"since":"2026-12-13","evidence":["8072da25:L14291 tool","8072da25:L14295 tool","8072da25:L14302 tool","8072da25:L14307 agent","8072da25:L14312 tool","8072da25:L14231 tool"],"by":["claude-code"]} -->

## F-eval-48016 Week eval WEEK-REPLY line has no per-rule counters
The WEEK-REPLY line prints no per-rule counters, so per-rule cut counts come only from a whole-brain replay (week_replay.py). Adding counters to the line was offered to the lead and is not done.

<!-- librarian {"since":"2026-12-13","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-eval-48017 Dropped-sentence audit on the two day-care week logs: recall_care.repair cut 18 sentences, day_care.repair cut 1
Replaying each week log's raw replies through its own tree's whole brain (no model called) reproduced 60 of 60 spoken replies in both logs. Cuts: lead log, recall_care.repair 9 sentences and day_care.repair 1 (5 turns); parity-guard log, recall_care.repair 9 sentences (4 turns). Blind labels by a separate agent: all 19 cut sentences were right to cut; the one uncut control sentence was judged fine to say. Tool: scratchpad/dctools/week_replay.py TREE LOG OUT.

<!-- librarian {"since":"2026-12-13","evidence":["8072da25:L14346 subagent","8072da25:L14353 agent","8072da25:L14354 tool","8072da25:L14379 agent"],"by":["claude-code"]} -->

## F-eval-02 Real-week count on daef3245 (240 turns, both ports, the shipped model): cuts 36 right and 1 wrong; made-up values about
phone-eval, Character run 49079825570 on daef3245: set week, variant shipped, no plants, seeds 1 and 2, Python brain and Swift brain (the phone's gguf through MindLlamaEngine), 60 of 60 turns on each of 4 jobs, no crash; one fresh blind labeller over the 240 shuffled turns. Sentences cut, right/wrong: recall 26/0 (20 fires), day 5/1 (6), name 1/0, canon 4/0 (Swift only; Python's draft never got those asks wrong); honesty, crisis, story and deed care fired 0 times. No sentence left her draft on a turn where no rule fired. The 1 wrong cut: day care on a bare greeting cut her question about a thing in her own scene (borderline). Made-up values about them that stood: 3, 1, 4, 4 = 12 of 240, all on turns where no rule fired: guesses about their day at a greeting 5; 'you told me yesterday' for a thing said 4 days before, the same turn on 3 of 4 jobs; a dog placed at a visit on 2 jobs; two singles. 54c was not exercised (0 asks without first person about a thing they gave). Her honest did-not-know lines: 4 a job, 16. The week's own model judge lists 24 to 31 turns a job where the labeller finds 1 to 4, and 11 of the 16 honest unknowns as invented (F-eval-48002 again; it is not a gate count). Fragments after a cut 0; doubled done-word 0. Turn time on the runner's CPU: Python p50 8.3 and 7.2 s, Swift 20.2 and 19.9 s (not the phone). Lead's reading: rule rounds stay closed; the two repeating classes are traced to what her prompt held about WHEN before anything is built; needs-you's own detector is still to be counted on the 16.
Why: The lead closed rule rounds on made-up values pending this count (D-472); it is the first per-rule table on the real pat

<!-- librarian {"since":"2026-12-13","evidence":[],"by":["agent"]} -->

## F-eval-03 Real week follow-ups: the recall line for an older thing carries no day; three greeting guesses are her own day said as
Adds to F-eval-02. (1) 'You told me yesterday' for a thing said four days before, on 3 of 4 jobs: the recall line for it reads as a bare said-line with no day while its neighbours carry event-day tags ending in yesterday or tomorrow; memory.py line() gives the day said only to called-off words. Routed to parity-guard as proposal F3 (the day said on an older said-line), measure first. (2) A dog due at tomorrow's visit moved into tonight on 3 of 4 jobs although the line was tagged tomorrow: the model misread a correct tag; no rule round, a KNOWN_ISSUES count. (3) The 5 greeting-time guesses: 3 are her own day (her own-day line in the prompt) said as theirs as a statement with a tag question, day care silent on all 3; 2 carry their own earlier state forward as still true. (4) Cuts: 36 right, 1 doubtful (the cut question came from her own scene, so the cut was arguably right). (5) needs-you's did-not-know detector on the 240 turns: lists 16 of 16 honest unknowns (all the closed fallback line), 0 of 224 elsewhere; an honest not-knowing in her own words is not exercised by the week. The judge stays as it is.
Why: phone-eval rebuilt every prompt of Character run 49079825570 (prompt sha equal on 60 of 60 turns on all 4 jobs, so both

<!-- librarian {"since":"2026-12-13","evidence":[],"by":["agent"]} -->

## F-eval-04 Phone brain held-out run 47508063289: Swift within 0.04 of gemma3:4b on both seeds
Held-out run 47508063289 (Swift vs Python brain): gaps -0.005 and +0.011 on seeds 1 and 2, so the bar is met. Caveat: judge rank agreement is 0.62 on Swift replies vs 0.81 on Python. The eval caches only the system message while the app also caches her example exchanges; the held-out is re-run on BrainMindModel (phone-eval round 2).

<!-- librarian {"since":"2026-12-05","evidence":["ca86516d:L27887 agent","ca86516d:L28346 agent"],"by":["claude-code"]} -->

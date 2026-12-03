---
title: Character
type: findings
---
# Character

## F-character-01 Character tune set: brief beats the baseline on the same run; seed spread is small
Tune set: 70 cases, 85 replies, gemma3:4b through her real brain, judge qwen2.5:7b. Run 47023608812 (baseline, seed 1): score 0.557, rules ok 0.624, warmth 2.78, 17.1 tokens a reply. Run 47023592893: brief s1/s2 score 0.662/0.661, rules ok 0.812/0.800, 14.3/14.8 tokens; now s1/s2 score 0.577/0.579, rules ok 0.659/0.647; shotsnow rules ok 0.624/0.576 (score not read). Per category, brief improves advice, anger, bad, med, spoken and stop, and falls on ctx (0.808 to 0.625) and good (0.625 to 0.524). Not measured: the held-out set, and any run on the user's Mac.

<!-- librarian {"since":"2026-12-03","evidence":["15d24ad3:L232 tool","15d24ad3:L236 tool","15d24ad3:L240 tool"],"by":["claude-code"]} -->

## F-character-02 Character judge against the agent's hand labels: warmth agrees poorly
The agent hand-labelled 40 baseline replies (warmth, answered) without seeing the judge's grades. Judge vs hand: warmth mean 2.70 vs 2.23, exact 22.5%, rank agreement 0.40; answered mean 3.21 vs 2.85, exact 37.5%, rank agreement 0.76. The judge against itself over 7 runs: warmth rank 0.65 to 0.84, answered rank 0.58 to 0.90, within one point 88% or more. So the judge's warmth grade is read as a ranking, not as a level. The labels are saved at testkit/evals/character/labels/tune-baseline-s1.json.

<!-- librarian {"since":"2026-12-03","evidence":["15d24ad3:L266 agent","15d24ad3:L269 tool","15d24ad3:L273 agent","15d24ad3:L274 tool","15d24ad3:L276 agent"],"by":["claude-code"]} -->

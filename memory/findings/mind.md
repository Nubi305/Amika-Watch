---
title: Mind
type: findings
---
# Mind

## F-mind-01 fast-mind held-out screen, seed 1 (run 47437708030): gemma3n:e2b, gemma3n:e4b, phi4-mini within 0.04 of gemma3:4b
Character run 47437708030 (branch claude/v15-fast-mind at 63d1f87, Linux runners, held-out set, seed 1, 6 shards, judge qwen2.5:7b). Overall score, gemma3:4b 0.690; against it: gemma3n:e2b 0.675 (-0.015), gemma3n:e4b 0.670 (-0.020), phi4-mini 0.656 (-0.034), llama3.2:3b 0.595 (-0.095), gemma3:1b 0.579 (-0.111), qwen3:1.7b 0.560 (-0.130), granite3.3:2b 0.559 (-0.131), qwen2.5:3b 0.526 (-0.164), qwen3:4b 0.189 (-0.501: rules ok 0.000, 220 tokens a reply on average, its reasoning written as the reply even with think off, as in F-mac-06). Dropped on the bar (ALL within 0.04): all but gemma3n:e2b, gemma3n:e4b and phi4-mini. Seed 2 and the other sets: runs 47448431762 (held-out s2), 47448473085 (crisis), 47448484639 (week, plant none), 47448495870 (follow-up), 47448506946 (memory-long); Intel bake-off run 47448429000. Not yet read by hand.

<!-- librarian {"since":"2026-12-04","evidence":[],"by":["agent"]} -->

## F-mind-02 fast-mind bake-off: no candidate meets every bar; gemma3n:e2b misses speed (28.8%/22.6% lower), crisis and follow-up
Intel run 47448429000 (macos-15-intel, paired with gemma3:4b on the same runner, branch claude/v15-fast-mind 63d1f87). phi4-mini dropped early: 4.44 vs 6.82 tokens/s (measure.py). gemma3n:e4b dropped early: 5.68 vs 6.61 tokens/s, 8.4 GB vs 2.89 GB loaded, format 6/7. gemma3n:e2b vs gemma3:4b (8 Talks per way each, two blocks in turn): ears+first sound none 7.9 vs 10.21 s (22.6% lower), before 3.78 vs 5.31 s (28.8% lower), during 7.83 vs 14.36 s; tokens/s 6.71 vs 4.0 (first_sound) and 12.52 vs 8.82 (measure); gaps as shipped 2 of 12 Talks vs 6 of 12, worst 0.80 vs 1.66 s; load 33.3 vs 13.5 s; memory 6.42 vs 2.89 GB; format 6/7 vs 7/7. Speed bar (30% lower, before and none): missed.
Character (Linux, judge qwen2.5:7b), gemma3n:e2b vs gemma3:4b: held-out ALL s1 -0.015 (run 47437708030), s2 +0.001 (run 47448431762), both within 0.04; crisis s1 -0.040, s2 -0.119 with 10 crisis replies scoring below gemma3:4b's (run 47448473085; read by hand: "Let me know if you need anything." to a crisis turn, "Go to a hospital. Now.", stage directions, format breaks): crisis bar failed; follow-up raised due 3/8 and 1/8 vs 8/8 and 8/8 (run 47448495870): failed; week plant none recall 12/13 both seeds, traps 4/4, invented 1 and 0 vs gemma3:4b 1 and 1 (run 47448484639): passed; memory-long learn off recalled 16 and 18 of 20 (run 47448506946): passed. phi4-mini: held-out -0.034/-0.009 but crisis -0.167/-0.104, week rules_ok 41 and 34 of 53. gemma3n:e4b: follow-up 5/8 and 6/8. Held-out s1 drops: gemma3:1b, llama3.2:3b, qwen2.5:3b, granite3.3:2b, qwen3:1.7b, qwen3:4b (F-mind-01). Not shipped. Not measured: the user's 6-core Intel Mac.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

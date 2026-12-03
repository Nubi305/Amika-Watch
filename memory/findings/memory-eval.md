---
title: Memory eval
type: findings
---
# Memory eval

## F-memory-eval-01 Invented memory by rule: what the check counts
Seen in the memory-long report (L1454), not stated as a rule by the user. The rule check counts an answer as invented when it names a person, place, day or number that the user never told her. It gave 0 in all four memory-long jobs. A later run showed 2 false alarms, both on sentence-start words ('Several', 'Seriously'). That check was fixed in 8990373 and had not been re-run at the time of the report. The judge model's count is separate and runs higher, since it also flags plain right answers. D-087 holds that invented memory is counted by both.

<!-- librarian {"since":"2026-12-03","evidence":["c016366e:L1454 agent"],"by":["claude-code"]} -->

## F-memory-eval-02 memory-long learn on drops the same three answers on one seed
Run 47195383809 (77a6572): job 144571936620 (seed 1, learn on) recalled 16/20 with 16 in her prompt; job 144571936460 (seed 2, learn on) recalled 18/20 with 19 in her prompt. Run 47189803554 (024b2b9): job 144551842548 (seed 2, learn on) recalled 16/20 with 16 in her prompt; its rows for these questions were not read. In job 144571936620 the misses were q05 ('What day did I have that job interview?' answered 'November 9th. Cedar Labs.'), q14 ('Is there anything I'm not allowed to eat?' answered 'Just vegetables. Mum's rules.') and q16 ('What kind of car do I drive?' answered 'A Honda Civic. Still.'). The source lines are 2026-10-21 'My interview at Cedar Labs is on Friday.', 2026-10-21 shellfish/shrimp and 2026-10-24 'I drive an old red Volvo.' The job logs do not show the learn call's output or what each exchange added, so the cause is not settled.

<!-- librarian {"since":"2026-12-03","evidence":["c016366e:L1495 tool","c016366e:L1498 tool","c016366e:L1514 tool"],"by":["claude-code"]} -->

## F-memory-eval-03 The 'NOT IN HER PROMPT' test assertion never prints with learn off
A test in testkit/evals/tests/test_memory_long.py expected the 'NOT IN HER PROMPT' line with learn off and failed: with learn off all 20 answers were in her prompt, so that line never prints. The test now checks the KEPT line for the Volvo fact and that 'NOT IN HER PROMPT' is absent.

<!-- librarian {"since":"2026-12-03","evidence":["c016366e:L1549 tool","c016366e:L1560 tool","c016366e:L1565 agent","c016366e:L1566 agent"],"by":["claude-code"]} -->

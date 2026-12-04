---
title: Memory eval
type: findings
---
# Memory eval

## F-memory-eval-02 memory-long learn on drops the same three answers on one seed
Run 47195383809 (77a6572): job 144571936620 (seed 1, learn on) recalled 16/20 with 16 in her prompt; job 144571936460 (seed 2, learn on) recalled 18/20 with 19 in her prompt. Run 47189803554 (024b2b9): job 144551842548 (seed 2, learn on) recalled 16/20 with 16 in her prompt; its rows for these questions were not read. In job 144571936620 the misses were q05 ('What day did I have that job interview?' answered 'November 9th. Cedar Labs.'), q14 ('Is there anything I'm not allowed to eat?' answered 'Just vegetables. Mum's rules.') and q16 ('What kind of car do I drive?' answered 'A Honda Civic. Still.'). The source lines are 2026-10-21 'My interview at Cedar Labs is on Friday.', 2026-10-21 shellfish/shrimp and 2026-10-24 'I drive an old red Volvo.' The job logs do not show the learn call's output or what each exchange added, so the cause is not settled.

<!-- librarian {"since":"2026-12-03","evidence":["c016366e:L1495 tool","c016366e:L1498 tool","c016366e:L1514 tool"],"by":["claude-code"]} -->

## F-memory-eval-03 The 'NOT IN HER PROMPT' test assertion never prints with learn off
A test in testkit/evals/tests/test_memory_long.py expected the 'NOT IN HER PROMPT' line with learn off and failed: with learn off all 20 answers were in her prompt, so that line never prints. The test now checks the KEPT line for the Volvo fact and that 'NOT IN HER PROMPT' is absent.

<!-- librarian {"since":"2026-12-03","evidence":["c016366e:L1549 tool","c016366e:L1560 tool","c016366e:L1565 agent","c016366e:L1566 agent"],"by":["claude-code"]} -->

## F-memory-eval-04 A recall test at budget 70 cannot hold the Thursday line
A test of recall for q03 ("When was Mum's operation?") at budget_tokens=70 kept the Thursday line out even with the fix, because that line is 23 tokens with its date and the 70-token budget was too small. budget_tokens=95 is needed for the test to fail without the fix and pass with it.

<!-- librarian {"since":"2026-12-03","evidence":["c016366e:L2033 tool","c016366e:L2038 tool"],"by":["claude-code"]} -->

## F-memory-eval-05 learn-on seed differences: runner CPU link is a hypothesis, not shown
Memory-long run 47211860215, learn on: the seed 2 job (8 facts after day 1) ran on an AMD EPYC 7763 and recalled 18/20; the seed 1 job on an Intel Xeon 6975P recalled 19/20. The passing jobs checked ran on Intel Xeon or other AMD EPYC runners. The memory-long job's CPU print (character.yml, 71f7a4c) showed two CPU models on the Intel runners: Intel(R) Xeon(R) 6975P-C and INTEL(R) XEON(R) PLATINUM 8573C. Which type the 16/20 learn-on runs had is not checked. Not settled: one runner's output does not show the CPU causes the two learn outputs.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["c016366e:L2063 tool","c016366e:L2073 agent"],"by":["claude-code"]} -->

## F-memory-eval-06 memory.stem leaves 'revise' whole but stems 'revising' and 'revised' to 'revis'
memory.stem keeps 'revise' whole, but stems 'revising' and 'revised' to 'revis', and 'cramming' to 'cram'. A synonym group must list the -ing and -ed forms as well, or the question's word never links. rc3-h04 ('Do you remember what I'm revising for?') had an empty recall block until 'revising' was added to the exam and study groups in memory.py.

<!-- librarian {"since":"2026-12-03","evidence":["c016366e:L2329 tool","c016366e:L2333 agent","c016366e:L2335 tool","c016366e:L2339 agent"],"by":["claude-code"]} -->

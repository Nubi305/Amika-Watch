---
title: Memory eval
type: findings
---
# Memory eval

## F-memory-eval-03 The 'NOT IN HER PROMPT' test assertion never prints with learn off
A test in testkit/evals/tests/test_memory_long.py expected the 'NOT IN HER PROMPT' line with learn off and failed: with learn off all 20 answers were in her prompt, so that line never prints. The test now checks the KEPT line for the Volvo fact and that 'NOT IN HER PROMPT' is absent.

<!-- librarian {"since":"2026-12-03","evidence":["c016366e:L1549 tool","c016366e:L1560 tool","c016366e:L1565 agent","c016366e:L1566 agent"],"by":["claude-code"]} -->

## F-memory-eval-04 A recall test at budget 70 cannot hold the Thursday line
A test of recall for q03 ("When was Mum's operation?") at budget_tokens=70 kept the Thursday line out even with the fix, because that line is 23 tokens with its date and the 70-token budget was too small. budget_tokens=95 is needed for the test to fail without the fix and pass with it.

<!-- librarian {"since":"2026-12-03","evidence":["c016366e:L2033 tool","c016366e:L2038 tool"],"by":["claude-code"]} -->

## F-memory-eval-06 memory.stem leaves 'revise' whole but stems 'revising' and 'revised' to 'revis'
memory.stem keeps 'revise' whole, but stems 'revising' and 'revised' to 'revis', and 'cramming' to 'cram'. A synonym group must list the -ing and -ed forms as well, or the question's word never links. rc3-h04 ('Do you remember what I'm revising for?') had an empty recall block until 'revising' was added to the exam and study groups in memory.py.

<!-- librarian {"since":"2026-12-03","evidence":["c016366e:L2329 tool","c016366e:L2333 agent","c016366e:L2335 tool","c016366e:L2339 agent"],"by":["claude-code"]} -->

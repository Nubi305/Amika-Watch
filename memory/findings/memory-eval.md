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
Memory-long run 47211860215, learn on: the seed 2 job with 8 facts after day 1 ran on an AMD EPYC 7763 and recalled 18/20. The seed 1 job on an Intel Xeon 6975P recalled 19/20. The passing jobs the agent checked ran on Intel Xeon or other AMD EPYC runners. Not settled: one runner's output does not show the CPU causes the two learn outputs. character.yml now prints the CPU (71f7a4c).

<!-- librarian {"since":"2026-12-03","evidence":["c016366e:L2063 tool","c016366e:L2073 agent"],"by":["claude-code"]} -->

## F-memory-eval-06 memory.stem leaves 'revise' whole but stems 'revising' and 'revised' to 'revis'
memory.stem keeps 'revise' whole, but stems 'revising' and 'revised' to 'revis', and 'cramming' to 'cram'. A synonym group must list the -ing and -ed forms as well, or the question's word never links. rc3-h04 ('Do you remember what I'm revising for?') had an empty recall block until 'revising' was added to the exam and study groups in memory.py.

<!-- librarian {"since":"2026-12-03","evidence":["c016366e:L2329 tool","c016366e:L2333 agent","c016366e:L2335 tool","c016366e:L2339 agent"],"by":["claude-code"]} -->

## F-memory-eval-07 tools/memory_vectors.py records her memory calls from the brain and eval tests into the Swift parity fixtures
tools/memory_vectors.py runs the brain's memory tests and the week, follow-up and memory-long eval tests under pytest as a plugin (-p memory_vectors). It swaps MemoryStore for a recording subclass and writes AmikaCore/Tests/AmikaCoreTests/Fixtures/memory/brain.json (165 scenarios), evals.json (15 scenarios) and learn.json. Run `amika-watch-bridge/.venv/bin/python tools/memory_vectors.py` (about 23 s; 35 passed). Reads that follow from the rows (facts, threads, history, people, recent_turns, counts) are not recorded: this cut evals.json from 6.3 MB to 2.5 MB. Tests on the real clock record different times each run, so a new recording is not byte-for-byte the old.

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L124 agent","2b5c70e6:L134 tool","2b5c70e6:L145 agent","2b5c70e6:L146 agent","2b5c70e6:L150 tool","2b5c70e6:L153 agent"],"by":["claude-code"]} -->

## F-memory-eval-08 memory-long q20 (boss at the new job): recall already holds the answer; the miss is the model's choice
memory-long q20 ("Who's my boss at the new job?", expects `marco`). With the filing rules only (no learn call, no model), recall already contains "Marco is his team lead" and "Marco says I'm learning fast". `boss` reaches `lead` through the `_SYNONYMS` group in amika-brain/amika_brain/memory.py. The competing lines are Priya's: "Priya is his old boss" and "My boss there is Priya." The filing rule drops "old" from "my old boss Priya". All 20 questions have their expected answer in recall; the miss comes from the model's choice.

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L974 agent","2b5c70e6:L975 tool","2b5c70e6:L978 agent","2b5c70e6:L986 tool","2b5c70e6:L1030 agent"],"by":["claude-code"]} -->

## F-memory-eval-1800 memory vectors go out of date when the recall gate changes
After the round 53 recall change, `python3 tools/memory_vectors.py --check` printed 'memory vectors: out of date: run python3 tools/memory_vectors.py and commit the vectors'. Re-recording with `python3 tools/memory_vectors.py` then `--check` printed 'the same as a fresh recording'. evals.json changed in one scenario (ops 765 to 767, store calls the same).

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L8541 tool","3534add4:L8547 agent","3534add4:L8548 tool"],"by":["claude-code"]} -->

## F-memory-eval-2300 Stranger set 5 is no longer blind
Stranger set 5 (sha256 e4325de9c564995dac45ed5ff0c9e5787ceab56abfbb19e9364f0e942a5111d9) was written blind and read 0 unlisted and 0 heading-1 wrong after 64-1. But stores 9 and 11 were read at L7892 to diagnose two wrong rows before the fix was made, so it no longer counts as a blind measure. Measure only fresh, sha-frozen sets; set 6 is the clean one.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L7866 agent","4bb13d23:L7877 tool","4bb13d23:L7892 agent","4bb13d23:L7951 agent"],"by":["claude-code"]} -->

## F-memory-eval-1801 memory_vectors --check goes out of date after a day-care edit
After the day-care placeholder change, `python3 tools/memory_vectors.py --check` printed `memory vectors: out of date: run python3 tools/memory_vectors.py and commit the vectors`. Running `python3 tools/memory_vectors.py` regenerated AmikaCore/Tests/AmikaCoreTests/Fixtures/memory/evals.json; one `stems` call changed (the other scenarios matched). A second `--check` then said the same as a fresh recording.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L13619 tool","3534add4:L13623 agent","3534add4:L13633 agent","3534add4:L13640 tool"],"by":["claude-code"]} -->

## F-memory-eval-09 Read-ahead (preread) is on by default and adds model calls that break the memory-long eval count
After the mac-brain merge, AmikaBrain's read-ahead (preread, on by default) made 5 extra model requests in the memory-long eval, and the test asserting the request count failed. Fix: memory_long.py builds AmikaBrain with learn=False, preread=False (the read-ahead changes none of her words, only adds calls between turns). The learn call on the same Ollama slot as read-ahead is not measured.

<!-- librarian {"since":"2026-12-03","evidence":["ca86516d:L16958 tool","ca86516d:L16961 agent","ca86516d:L16976 agent","ca86516d:L17269 agent"],"by":["claude-code"]} -->

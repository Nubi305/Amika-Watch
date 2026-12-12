# context-librarian field report

- Project: Amika-Watch
- Period: 2026-12-02 04:34 to 2026-12-12 19:15 UTC
- Build: 0.2.0+897a37282d, Node v22.23.5, linux
- Librarian models: claude-cli:haiku
- Text: left out (--counts-only)
<<<<<<< HEAD
<<<<<<< HEAD
- What the agent forgot: this week your agent lost track 6 times, ran into 81 known failures, compaction summaries named 361 of 2108 open tasks by id, the librarian caught 0 mistakes of its own, and 109 open tasks are at risk
=======
- What the agent forgot: this week your agent lost track 6 times, ran into 86 known failures, compaction summaries named 362 of 2196 open tasks by id, the librarian caught 0 mistakes of its own, and 110 open tasks are at risk
>>>>>>> origin/claude/v15-phone-turn
=======
- What the agent forgot: this week your agent lost track 6 times, ran into 84 known failures, compaction summaries named 361 of 2127 open tasks by id, the librarian caught 0 mistakes of its own, and 108 open tasks are at risk
>>>>>>> origin/claude/v15-phone-ship

## Scorecard
| Part | What is counted | This period | Good | Bad | Reads as |
|---|---|---|---|---|---|
<<<<<<< HEAD
<<<<<<< HEAD
| Reach | compactions of the main session that were followed by the brief | 57 of 57 (100%; between 94% and 100%) | 95% or more | under 80% | can't tell yet |
| Filing | filings that failed | 0 of 334 (0%; between 0% and 1%) | under 2% | over 10% | good |
| Notes read | compactions after which the agent looked in the notes within its next 20 calls (of those with 5 calls or more after them) | 14 of 56 (25%; between 14% and 38%) | 50% or more | under 20% | can't tell yet |
| Handover | briefs after a compaction of which the agent then used a note they named | 11 of 56 (20%; between 10% and 32%) | 30% or more | under 10% | can't tell yet |
| Filing | corrections the librarian's own checks made to what it had just filed, for each filing | 997 in 334 filings (2.99 each; between 2.80 and 3.18) | under 0.2 | over 1 | weak |
| The book | notes that have another note that looks like them | 602 of 1238 (49%; between 46% and 51%) | under 5% | over 15% | weak |
| Known failures | failures a note already records, hit again with the note in the agent's view | 1 (0.7 a week; between 0.0 and 3.7) | none | 2 or more a week | can't tell yet |
| The brief | briefs whose "Where we left off" was more than a day old | 0 of 24 (0%; between 0% and 14%) | under 10% | over 30% | can't tell yet |
| Upkeep | commits that changed nothing but the notes | 565 of 1178 (48%; between 45% and 51%) | under 10% | over 30% | weak |
| By hand | problems a person flagged and notes changed by hand (a person's edit, or an agent's of the files) | 78 (51.5 a week; between 40.7 and 64.2) | none | 5 or more a week | weak |
| Secrets | secrets and private values taken out before the notes or a model saw them | 0 | counted, not judged |  |  |

Weakest part: Filing (corrections the librarian's own checks made to what it had just filed, for each filing): 997 in 334 filings, where under 0.2 is good. Fix that next.
(4 weak, 1 good, 5 can't tell yet, 0 not measured. A part reads as weak or good only when the whole range of its number is in that range; the ranges are first settings, to be moved as use shows.)
=======
| Reach | compactions of the main session that were followed by the brief | 73 of 73 (100%; between 95% and 100%) | 95% or more | under 80% | good |
| Filing | filings that failed | 0 of 353 (0%; between 0% and 1%) | under 2% | over 10% | good |
| Notes read | compactions after which the agent looked in the notes within its next 20 calls (of those with 5 calls or more after them) | 16 of 72 (22%; between 13% and 34%) | 50% or more | under 20% | can't tell yet |
| Handover | briefs after a compaction of which the agent then used a note they named | 13 of 72 (18%; between 10% and 29%) | 30% or more | under 10% | can't tell yet |
| Filing | corrections the librarian's own checks made to what it had just filed, for each filing | 997 in 353 filings (2.82 each; between 2.65 and 3.01) | under 0.2 | over 1 | weak |
| The book | notes that have another note that looks like them | 625 of 1258 (50%; between 47% and 52%) | under 5% | over 15% | weak |
| Known failures | failures a note already records, hit again with the note in the agent's view | 1 (0.7 a week; between 0.0 and 3.7) | none | 2 or more a week | can't tell yet |
| The brief | briefs whose "Where we left off" was more than a day old | 0 of 24 (0%; between 0% and 14%) | under 10% | over 30% | can't tell yet |
| Upkeep | commits that changed nothing but the notes | 921 of 1746 (53%; between 50% and 55%) | under 10% | over 30% | weak |
| By hand | problems a person flagged and notes changed by hand (a person's edit, or an agent's of the files) | 613 (404.3 a week; between 373.0 and 437.7) | none | 5 or more a week | weak |
| Secrets | secrets and private values taken out before the notes or a model saw them | 0 | counted, not judged |  |  |

Weakest part: Filing (corrections the librarian's own checks made to what it had just filed, for each filing): 997 in 353 filings, where under 0.2 is good. Fix that next.
(4 weak, 2 good, 4 can't tell yet, 0 not measured. A part reads as weak or good only when the whole range of its number is in that range; the ranges are first settings, to be moved as use shows.)
>>>>>>> origin/claude/v15-phone-turn
=======
| Reach | compactions of the main session that were followed by the brief | 61 of 61 (100%; between 94% and 100%) | 95% or more | under 80% | can't tell yet |
| Filing | filings that failed | 0 of 342 (0%; between 0% and 1%) | under 2% | over 10% | good |
| Notes read | compactions after which the agent looked in the notes within its next 20 calls (of those with 5 calls or more after them) | 15 of 60 (25%; between 15% and 38%) | 50% or more | under 20% | can't tell yet |
| Handover | briefs after a compaction of which the agent then used a note they named | 10 of 60 (17%; between 8% and 29%) | 30% or more | under 10% | can't tell yet |
| Filing | corrections the librarian's own checks made to what it had just filed, for each filing | 998 in 342 filings (2.92 each; between 2.74 and 3.10) | under 0.2 | over 1 | weak |
| The book | notes that have another note that looks like them | 721 of 1341 (54%; between 51% and 56%) | under 5% | over 15% | weak |
| Known failures | failures a note already records, hit again with the note in the agent's view | 1 (0.7 a week; between 0.0 and 3.7) | none | 2 or more a week | can't tell yet |
| The brief | briefs whose "Where we left off" was more than a day old | 0 of 24 (0%; between 0% and 14%) | under 10% | over 30% | can't tell yet |
| Upkeep | commits that changed nothing but the notes | 816 of 1495 (55%; between 52% and 57%) | under 10% | over 30% | weak |
| By hand | problems a person flagged and notes changed by hand (a person's edit, or an agent's of the files) | 702 (463.1 a week; between 429.4 and 498.6) | none | 5 or more a week | weak |
| Secrets | secrets and private values taken out before the notes or a model saw them | 0 | counted, not judged |  |  |

Weakest part: Filing (corrections the librarian's own checks made to what it had just filed, for each filing): 998 in 342 filings, where under 0.2 is good. Fix that next.
(4 weak, 1 good, 5 can't tell yet, 0 not measured. A part reads as weak or good only when the whole range of its number is in that range; the ranges are first settings, to be moved as use shows.)
>>>>>>> origin/claude/v15-phone-ship

## At a glance
| | this period | the one before |
|---|---|---|
| Times the agent lost track (said again, a note that misled it, forgot) | 6 | 0 |
<<<<<<< HEAD
<<<<<<< HEAD
| Known failures hit again | 81 (1 with the note in view) | 1 (0 with the note in view) |
| Notes put next to a failed command by the failure hook | 8 | 0 |
| Wrong notes or task lines the agent or the person flagged | 0 | 0 |
| Lookups in the notes by the agent | 910 (12 empty) | 5 (0 empty) |
| Compactions | 114 (their summaries named 361 of 2108 open tasks by id; given the notes' focus: 300 of 822; held back: 6 of 894) | 0 |
| Restarts in the transcripts: main-session compactions | 57 (57 with a brief; 0 in subagents; 37 session starts) | 0 (0 with a brief; 0 in subagents; 0 session starts) |
| Subagents that ended (council 9: what each did about the notes) | 11 (given the notes' block 11, in the transcript of 11: a rule named by id in 1, a note looked up in 4, a notes file read whole in 0; held back 0, 0 fetched it themselves (0 by their third call): a rule named by id in 0, a note looked up in 0, a notes file read whole in 0) | 0 |
| Filings by the librarian | 334 (0 failed, $17.79) | 0 (0 failed, $0.00) |
=======
| Known failures hit again | 86 (1 with the note in view) | 1 (0 with the note in view) |
| Notes put next to a failed command by the failure hook | 12 | 0 |
| Wrong notes or task lines the agent or the person flagged | 0 | 0 |
| Lookups in the notes by the agent | 938 (12 empty) | 5 (0 empty) |
| Compactions | 146 (their summaries named 362 of 2196 open tasks by id; given the notes' focus: 301 of 866; held back: 6 of 938) | 0 |
| Restarts in the transcripts: main-session compactions | 73 (73 with a brief; 0 in subagents; 37 session starts) | 0 (0 with a brief; 0 in subagents; 0 session starts) |
| Subagents that ended (council 9: what each did about the notes) | 18 (given the notes' block 18, in the transcript of 18: a rule named by id in 1, a note looked up in 4, a notes file read whole in 0; held back 0, 0 fetched it themselves (0 by their third call): a rule named by id in 0, a note looked up in 0, a notes file read whole in 0) | 0 |
| Filings by the librarian | 353 (0 failed, $18.12) | 0 (0 failed, $0.00) |
>>>>>>> origin/claude/v15-phone-turn
| The librarian's corrections of its own notes | 997 | 0 |
| Your open questions waiting more than 3 days | 4 | |

## How the work went (from the transcripts, no model)
<<<<<<< HEAD
36 sessions, 9755 tool calls, 6 messages from the person.
- Checks (tests, builds, type checks): 11 run, 0 failed (0 of them shown only in their output: a pipe hid the exit code).
- Said done, then the next check failed with nothing edited between: 0 of 3 times the agent said the work was done.
- Failed calls: 148; an error's first line seen before: 7 (0.7 a 1,000 calls).
- Its own uncommitted work undone: 4 (0.4 a 1,000 calls); stretches with one file edited 8 times or more: 19; files edited: 915.
- A note before an edit, in shadow (never given): 301 would have been given, 40 of them already in view, and the failure the note records followed 4 times. It speaks only once that is 1 in 10 or more, over two weeks of sessions.
- A failure line seen before, in shadow (never given): 12 failure lines in failed checks and calls, seen again 0 times (0 first seen before a compaction). It would have spoken 0 times (0.0 a 1,000 calls; 0 with no file edited since the line was first seen, 0 after a check of the same kind had passed), about 0 lines, and 0 later sightings of them came after it had (none a line). The bar: below 0.8 later sightings a line (13 a 16 when first measured) and at most 15 a 1,000 calls; 0 of the 60 lines it is judged after so far.
=======
37 sessions, 10147 tool calls, 6 messages from the person.
- Checks (tests, builds, type checks): 11 run, 0 failed (0 of them shown only in their output: a pipe hid the exit code).
- Said done, then the next check failed with nothing edited between: 0 of 3 times the agent said the work was done.
- Failed calls: 153; an error's first line seen before: 7 (0.7 a 1,000 calls).
- Its own uncommitted work undone: 4 (0.4 a 1,000 calls); stretches with one file edited 8 times or more: 19; files edited: 942.
- A note before an edit, in shadow (never given): 315 would have been given, 40 of them already in view, and the failure the note records followed 4 times. It speaks only once that is 1 in 10 or more, over two weeks of sessions.
- A failure line seen before, in shadow (never given): 13 failure lines in failed checks and calls, seen again 0 times (0 first seen before a compaction). It would have spoken 0 times (0.0 a 1,000 calls; 0 with no file edited since the line was first seen, 0 after a check of the same kind had passed), about 0 lines, and 0 later sightings of them came after it had (none a line). The bar: below 0.8 later sightings a line (13 a 16 when first measured) and at most 15 a 1,000 calls; 0 of the 60 lines it is judged after so far.
>>>>>>> origin/claude/v15-phone-turn
=======
| Known failures hit again | 84 (1 with the note in view) | 1 (0 with the note in view) |
| Notes put next to a failed command by the failure hook | 10 | 0 |
| Wrong notes or task lines the agent or the person flagged | 0 | 0 |
| Lookups in the notes by the agent | 896 (12 empty) | 5 (0 empty) |
| Compactions | 118 (their summaries named 361 of 2127 open tasks by id; given the notes' focus: 300 of 822; held back: 6 of 913) | 0 |
| Restarts in the transcripts: main-session compactions | 61 (61 with a brief; 0 in subagents; 37 session starts) | 0 (0 with a brief; 0 in subagents; 0 session starts) |
| Subagents that ended (council 9: what each did about the notes) | 11 (given the notes' block 11, in the transcript of 11: a rule named by id in 1, a note looked up in 4, a notes file read whole in 0; held back 0, 0 fetched it themselves (0 by their third call): a rule named by id in 0, a note looked up in 0, a notes file read whole in 0) | 0 |
| Filings by the librarian | 342 (0 failed, $17.96) | 0 (0 failed, $0.00) |
| The librarian's corrections of its own notes | 998 | 0 |
| Your open questions waiting more than 3 days | 6 | |

## How the work went (from the transcripts, no model)
37 sessions, 9979 tool calls, 6 messages from the person.
- Checks (tests, builds, type checks): 11 run, 0 failed (0 of them shown only in their output: a pipe hid the exit code).
- Said done, then the next check failed with nothing edited between: 0 of 3 times the agent said the work was done.
- Failed calls: 152; an error's first line seen before: 8 (0.8 a 1,000 calls).
- Its own uncommitted work undone: 4 (0.4 a 1,000 calls); stretches with one file edited 8 times or more: 20; files edited: 943.
- A note before an edit, in shadow (never given): 304 would have been given, 40 of them already in view, and the failure the note records followed 4 times. It speaks only once that is 1 in 10 or more, over two weeks of sessions.
- A failure line seen before, in shadow (never given): 12 failure lines in failed checks and calls, seen again 0 times (0 first seen before a compaction). It would have spoken 0 times (0.0 a 1,000 calls; 0 with no file edited since the line was first seen, 0 after a check of the same kind had passed), about 0 lines, and 0 later sightings of them came after it had (none a line). The bar: below 0.8 later sightings a line (13 a 16 when first measured) and at most 15 a 1,000 calls; 0 of the 60 lines it is judged after so far.
>>>>>>> origin/claude/v15-phone-ship
What one week shows is not evidence of a change: a change in undos or repeated errors needs about 200 sessions a side to be seen (council 10's red team). Counted from Claude Code's transcripts only: other harnesses' are not read for this yet.
- Subagents' reports handed back: 2 in 2 sessions, 2 ending with the notes section the subagent block asks for; of the 11 lines of it in the 2 filed, 7 are in a note (by their words: an estimate).

## Problems flagged (1000)
<<<<<<< HEAD
0 by the person, 3 by the agent, 997 raised by the librarian's own checks (context lost that no note held, its corrections, notes merged from two agents).
- 2026-12-06 00:02 **other** (agent), session 8072da25
- 2026-12-06 03:10 **other** (agent), session 2b5c70e6
- 2026-12-06 22:47 **other** (agent), session f1ed87bd
- The librarian's own checks, 997, by kind:
  - 997× other

<<<<<<< HEAD
## Misses the librarian found (87)
=======
## Misses the librarian found (92)
>>>>>>> origin/claude/v15-phone-turn
=======
0 by the person, 2 by the agent, 998 raised by the librarian's own checks (context lost that no note held, its corrections, notes merged from two agents).
- 2026-12-06 00:02 **other** (agent), session 8072da25
- 2026-12-06 03:10 **other** (agent), session 2b5c70e6
- The librarian's own checks, 998, by kind:
  - 998× other

## Misses the librarian found (90)
>>>>>>> origin/claude/v15-phone-ship
- 2026-12-02 **known_failure**, F-tools-01, the agent had seen its title only, session 984b05f9
- 2026-12-02 **known_failure**, F-tools-01, the agent had seen its title only, session a6386375
- 2026-12-02 **known_failure**, F-ci-02, the agent had seen its title only, session e2f266b5
- 2026-12-03 **known_failure**, F-tools-20
- 2026-12-03 **known_failure**, F-tools-01, the agent had seen its title only, session e544daad
- 2026-12-03 **known_failure**, F-ci-01, the agent had seen its title only, session b6347fd5
- 2026-12-03 **known_failure**, F-tests-01, the agent had seen its title only, session a6386375
- 2026-12-03 **known_failure**, F-tests-01, the agent had seen its title only, session e2f266b5
- 2026-12-03 **repeat**, R-007 (archived), the agent had seen its full text, session 61181598
- 2026-12-03 **known_failure**, F-tests-01, the agent had seen its title only, session 61181598
- 2026-12-03 **known_failure**, F-notes-01 (archived), the agent had seen its title only, session 61181598
- 2026-12-03 **known_failure**, F-tools-01, the agent had seen its title only, session bc738fe8
- 2026-12-03 **known_failure**, F-tools-01, the agent had seen its title only, session e4cc6b9c
- 2026-12-03 **known_failure**, F-tests-01, the agent had seen its title only, session e4cc6b9c
- 2026-12-03 **known_failure**, F-tools-01, the agent had seen its title only, session fc17cccc
- 2026-12-03 **known_failure**, F-apps-01, the agent had seen its title only, session 3fb22bc2
- 2026-12-03 **known_failure**, F-tools-01, the agent had seen its title only, session 351b4f2f
- 2026-12-03 **known_failure**, F-tools-01, the agent had seen its title only, session e3d8b360
- 2026-12-03 **known_failure**, F-ci-12, the agent had seen its title only, session e3d8b360
- 2026-12-03 **known_failure**, F-tools-10 (archived), the agent had seen its title only, session 15d24ad3
- 2026-12-03 **known_failure**, F-ci-16, the agent had seen its title only, session 351b4f2f
- 2026-12-03 **known_failure**, F-tools-01, the agent had seen its title only, session 984b05f9
- 2026-12-03 **known_failure**, F-ci-04, the agent had seen its title only, session e3d8b360
- 2026-12-03 **known_failure**, F-merge-03, the agent had seen its title only, session 984b05f9
- 2026-12-03 **misled**, F-ci-12, the agent had seen its title only, session 351b4f2f
- 2026-12-03 **misled**, D-065 (archived), the agent had seen its title only, session 984b05f9
- 2026-12-03 **known_failure**, F-ci-02, the agent had seen its title only, session 351b4f2f
- 2026-12-03 **known_failure**, F-tools-13, the agent had seen its title only, session 351b4f2f
- 2026-12-03 **known_failure**, F-ci-17 (archived), the agent had seen its title only, session 351b4f2f
- 2026-12-03 **known_failure**, F-build-01, the agent had seen its title only, session e3d8b360
- 2026-12-03 **known_failure**, F-tools-13, the agent had seen its title only, session 9ccb828d
- 2026-12-03 **known_failure**, F-tools-01, the agent had seen its title only, session 4d9f4d9c
- 2026-12-03 **known_failure**, F-tools-01, the agent had seen its title only, session 5104b33b
- 2026-12-03 **known_failure**, F-tests-01, the agent had seen its title only, session 5104b33b
- 2026-12-03 **known_failure**, F-art-proof-01, the agent had seen its title only, session 5104b33b
- 2026-12-03 **known_failure**, F-tools-01, the agent had seen its title only, session c016366e
- 2026-12-03 **known_failure**, F-tools-13, the agent had seen its title only, session c016366e
- 2026-12-03 **known_failure**, F-merge-03, the agent had seen its title only, session 9ccb828d
- 2026-12-03 **known_failure**, F-merge-06, the agent had seen its title only, session 9ccb828d
- 2026-12-03 **known_failure**, F-tools-17, the agent had seen its title only, session 9ccb828d
- 2026-12-03 **known_failure**, F-build-05, the agent had seen its title only, session c91d15d6
- 2026-12-03 **known_failure**, F-tests-01, the agent had seen its title only, session c91d15d6
- 2026-12-03 **known_failure**, F-tools-01, the agent had seen its title only, session c91d15d6
- 2026-12-03 **known_failure**, F-build-19 (archived), the agent had seen its title only, session c91d15d6
- 2026-12-03 **known_failure**, F-tools-01, the agent had seen its title only, session d20d5b29
- 2026-12-03 **misled**, F-ci-11, the agent had seen its title only, session a80d0bf1
- 2026-12-03 **known_failure**, F-ci-12, the agent had seen its title only, session c016366e
- 2026-12-03 **known_failure**, F-tools-17, the agent had seen its title only, session 984b05f9
- 2026-12-03 **known_failure**, F-merge-03, the agent had seen its title only, session c91d15d6
- 2026-12-03 **known_failure**, F-merge-06, the agent had seen its title only, session c91d15d6
- 2026-12-03 **known_failure**, F-build-01, the agent had seen its title only, session 351b4f2f
- 2026-12-03 **known_failure**, F-tools-01, the agent had seen its title only, session 35baa18e
- 2026-12-03 **known_failure**, F-tests-01, the agent had seen its title only, session 35baa18e
- 2026-12-03 **known_failure**, F-merge-06, the agent had seen its title only, session 351b4f2f
- 2026-12-03 **known_failure**, F-tools-13, the agent had seen its full text, session 35baa18e
- 2026-12-03 **known_failure**, F-ci-49, the agent had seen its title only, session 35baa18e
- 2026-12-03 **known_failure**, F-tools-01, the agent had seen its title only, session f81e0230
- 2026-12-03 **misled**, F-tools-13, the agent had seen its title only, session c016366e
- 2026-12-03 **known_failure**, F-build-09, the agent had seen its title only, session 9ccb828d
- 2026-12-04 **misled**, F-character-58
- 2026-12-04 **known_failure**, F-tools-16, the agent had seen its title only, session 35baa18e
- 2026-12-04 **known_failure**, F-tools-04, the agent had seen its title only, session 57109e68
- 2026-12-04 **known_failure**, F-tools-26, the agent had seen its title only, session ddec2ac7
- 2026-12-04 **known_failure**, F-tests-01, the agent had seen its title only, session ddec2ac7
- 2026-12-04 **known_failure**, F-tools-26, the agent had seen its title only, session 01e77706
- 2026-12-04 **known_failure**, F-tools-01, the agent had seen its title only, session 53353387
- 2026-12-04 **known_failure**, F-apps-15, the agent had seen its title only, session 2e57cfcb
- 2026-12-04 **known_failure**, F-tools-01, the agent had seen its title only, session fc50b39d
- 2026-12-04 **known_failure**, D-055, the agent had seen its title only, session 53353387
- 2026-12-04 **known_failure**, F-tools-01, the agent had seen its title only, session 86b3bfb3
- 2026-12-04 **known_failure**, F-tools-01, the agent had seen its title only, session 2e57cfcb
- 2026-12-04 **known_failure**, F-tools-26, the agent had seen its title only, session fc50b39d
<<<<<<< HEAD
<<<<<<< HEAD
- 2026-12-05 **known_failure**, F-tools-26, the agent had seen its title only, session 169e526f
- 2026-12-05 **known_failure**, F-tools-46, the agent had seen its title only, session 722d2df1
- 2026-12-05 **known_failure**, F-tools-32, the agent had seen its title only, session 722d2df1
=======
- 2026-12-05 **known_failure**, F-tools-50
- 2026-12-05 **known_failure**, F-tools-26, the agent had seen its title only, session 169e526f
- 2026-12-05 **known_failure**, F-tools-46, the agent had seen its title only, session 722d2df1
- 2026-12-05 **known_failure**, F-tools-32, the agent had seen its title only, session 722d2df1
- 2026-12-05 **known_failure**, F-tools-47, the agent had seen its title only, session 812182fb
- 2026-12-05 **known_failure**, F-tools-31, the agent had seen its title only, session 812182fb
>>>>>>> origin/claude/v15-phone-turn
=======
- 2026-12-05 **known_failure**, F-tools-26, the agent had seen its title only, session 169e526f
- 2026-12-05 **known_failure**, F-tools-42, the agent had seen its title only, session 5e21f526
- 2026-12-05 **known_failure**, F-tools-46, the agent had seen its title only, session 722d2df1
- 2026-12-05 **known_failure**, F-tools-32, the agent had seen its title only, session 722d2df1
>>>>>>> origin/claude/v15-phone-ship
- 2026-12-05 **known_failure**, F-tools-26, the agent had seen its title only, session fa7f166a
- 2026-12-05 **known_failure**, F-tools-46, the agent had seen its title only, session 8072da25
- 2026-12-05 **known_failure**, F-tools-39, the agent had seen its title only, session 722d2df1
- 2026-12-05 **known_failure**, F-tools-39, the agent had seen its title only, session 169e526f
- 2026-12-05 **known_failure**, F-tools-46, the agent had seen its title only, session fa7f166a
- 2026-12-05 **known_failure**, F-build-01, the agent had seen its title only, session fa7f166a
- 2026-12-05 **known_failure**, F-tools-42, the agent had seen its title only, session 8072da25
- 2026-12-05 **known_failure**, F-tools-31, the agent had seen its title only, session 8072da25
<<<<<<< HEAD
- 2026-12-05 **known_failure**, F-tools-01, the agent had seen its title only, session 722d2df1
- 2026-12-05 **known_failure**, F-tools-50, the agent had seen its title only, session 8072da25
- 2026-12-05 **known_failure**, F-build-71, the agent had seen its title only, session 8072da25
<<<<<<< HEAD
- 2026-12-05 **known_failure**, F-tools-47, the agent had seen its title only, session fa7f166a

## Tasks (Waiting on and Next)
493 tasks opened, 269 done (183 with no line cited), 657 left off the lists with no Done line and held open (12 still held), 619 dropped (by a person, or past the cap of held ones), 581 reopened; 538 rewritten, 45 moved between Waiting on and Next. Open now: 21, the oldest opened 2026-12-02; 0 unchanged for 7 days or more.
Health: 21 open, none worded alike, 0 unchanged 3 days or more; in the period: the librarian reworded or moved a task the agent or a person set 266 times; by hand, 72 closed and 135 taken out.

## Librarian work
- Filing sessions: 334 runs (334 changed the notes, 0 no change, 0 failed); median 83s, slowest 10% over 156s; $11.14
=======
- 2026-12-05 **known_failure**, F-build-74, the agent had seen its title only, session 8072da25
- 2026-12-05 **known_failure**, F-build-63, the agent had seen its title only, session 8072da25
- 2026-12-05 **known_failure**, F-tools-47, the agent had seen its title only, session fa7f166a

## Tasks (Waiting on and Next)
506 tasks opened, 283 done (194 with no line cited), 664 left off the lists with no Done line and held open (12 still held), 624 dropped (by a person, or past the cap of held ones), 584 reopened; 575 rewritten, 47 moved between Waiting on and Next. Open now: 21, the oldest opened 2026-12-02; 0 unchanged for 7 days or more.
Health: 21 open, none worded alike, 0 unchanged 3 days or more; in the period: the librarian reworded or moved a task the agent or a person set 289 times; by hand, 74 closed and 135 taken out.

## Librarian work
- Filing sessions: 353 runs (353 changed the notes, 0 no change, 0 failed); median 76s, slowest 10% over 155s; $11.47
>>>>>>> origin/claude/v15-phone-turn
=======
- 2026-12-05 **known_failure**, F-tools-31, the agent had seen its title only, session 5e21f526
- 2026-12-05 **known_failure**, F-tools-50, the agent had seen its title only, session 5e21f526
- 2026-12-05 **known_failure**, F-tools-01, the agent had seen its title only, session 722d2df1
- 2026-12-05 **known_failure**, F-tools-50, the agent had seen its title only, session 8072da25
- 2026-12-05 **known_failure**, F-build-71, the agent had seen its title only, session 8072da25
- 2026-12-05 **known_failure**, F-tools-47, the agent had seen its title only, session fa7f166a

## Tasks (Waiting on and Next)
514 tasks opened, 276 done (186 with no line cited), 673 left off the lists with no Done line and held open (12 still held), 633 dropped (by a person, or past the cap of held ones), 584 reopened; 558 rewritten, 50 moved between Waiting on and Next. Open now: 27, the oldest opened 2026-12-02; 0 unchanged for 7 days or more.
Health: 27 open, 1 pair worded alike (T-175/T-181), 0 unchanged 3 days or more; in the period: the librarian reworded or moved a task the agent or a person set 270 times; by hand, 72 closed and 136 taken out.

## Librarian work
- Filing sessions: 342 runs (342 changed the notes, 0 no change, 0 failed); median 82s, slowest 10% over 155s; $11.32
>>>>>>> origin/claude/v15-phone-ship
- Tidying: 81 runs (79 changed the notes, 2 no change, 0 failed); median 42s, slowest 10% over 72s; $1.37
- Coverage check (what kept coming up with no note): 4 runs, 2 notes added, 2 subjects left out with a reason; $0.02
- Self-check (done that wasn't, or changed later): 242 runs, 90 corrected something (each correction is flagged above, source librarian); $2.29
- Reconcile (finished work still open): 242 runs, 12 closed something (each closure is flagged above, source librarian); $1.75
- Next action (beside where the session left off): 237 runs, 194 wrote a new next action; $0.99
- Notes filed from flags (what people said was missing): 22 runs, 0 notes filed: none; $0.03
<<<<<<< HEAD
<<<<<<< HEAD
- Cost in all: $17.79
- Changes the checks refused: 53
=======
- Cost in all: $18.12
- Changes the checks refused: 54
>>>>>>> origin/claude/v15-phone-turn
=======
- Cost in all: $17.96
- Changes the checks refused: 53
>>>>>>> origin/claude/v15-phone-ship
  - 19× already in the note, or no room under the length limit
  - 11× <id> was shown by title only, so it can't be rewritten
  - 5× <id> changed while the librarian was working
  - 5× held back: …
  - 3× <id> was shown by title only, so it can't be retired
  - 3× update changes nothing
  - 2× add needs kind, title and body
  - 2× unknown handle "…"
  - 1× claims more than its lines show: …
  - 1× quotes text not in the notes: AmikaCore Honesty.swift
  - 1× quotes text not in the notes: amika-brain/amika_brain/persona/now.md
<<<<<<< HEAD
<<<<<<< HEAD

## What agents were given
- Sessions: 81 seen, 36 of them filed in this period
- Notes put next to messages or promoted in a brief: 94 times in 30 sessions (a compaction clears what a session was shown, so this is a floor)
- Shown most: D-010 (11), D-009 (9), F-tools-17 (7), F-openamika-01 (6), F-ci-09 (5)
- Brief at session start: 6021 characters
- Injected 2426652 chars over 79 sessions (median 29481/session); Stop blocked 247 times. Notes injected then used: 12/128; ranked but not injected, then used: 0/48 (once a window). A correlation, not an effect. To subagents at their start: 24754 chars in 12 blocks.
- Recall: 1 of 64 notes cut short opened by the agent's call 3 (under D-143's bar of 1 in 2: the step to open them is out); 13 of 158 notes given named later before the person's next message (3 of 59 before D-143), 1 of the 1 opened; 0 of 249 listed as left out for room opened by call 3.

## What agents looked up
- 910 lookups in 42 sessions: `show` (id) 590, `search` (notes) 248, `brief` (subagent) 52, `search` (exact) 9, `search` (history) 6, `brief` (brief) 3, `brief` (topic) 2
- 12 found nothing
- After a compaction: 61 sessions compacted; 19 looked something up afterwards, 7 searched the exact lines from before it

## The notes now
- 1238 entries: 10 rules, 477 decisions, 751 findings in 39 topics (largest: 135); 98 archived
- 54 entries carry a quote the librarian couldn't match to the transcript ("(unverified)")
- INDEX.md: 128772 bytes
- Queue: 1 pending, 0 running, 0 failed
=======
  - 1× update needs a body

## What agents were given
- Sessions: 82 seen, 37 of them filed in this period
- Notes put next to messages or promoted in a brief: 96 times in 32 sessions (a compaction clears what a session was shown, so this is a floor)
- Shown most: D-010 (11), D-009 (9), F-tools-17 (7), F-openamika-01 (6), F-ci-09 (5)
- Brief at session start: 6005 characters
- Injected 2933782 chars over 80 sessions (median 29541/session); Stop blocked 303 times. Notes injected then used: 1/491; ranked but not injected, then used: 0/49 (once a window). A correlation, not an effect. To subagents at their start: 40686 chars in 19 blocks.
- Recall: 1 of 65 notes cut short opened by the agent's call 3 (under D-143's bar of 1 in 2: the step to open them is out); 14 of 161 notes given named later before the person's next message (3 of 59 before D-143), 1 of the 1 opened; 0 of 254 listed as left out for room opened by call 3.

## What agents looked up
- 938 lookups in 43 sessions: `show` (id) 603, `search` (notes) 258, `brief` (subagent) 53, `search` (exact) 12, `search` (history) 6, `brief` (topic) 3, `brief` (brief) 3
- 12 found nothing
- After a compaction: 62 sessions compacted; 22 looked something up afterwards, 10 searched the exact lines from before it

## The notes now
- 1258 entries: 10 rules, 497 decisions, 751 findings in 39 topics (largest: 135); 98 archived
- 54 entries carry a quote the librarian couldn't match to the transcript ("(unverified)")
- INDEX.md: 128772 bytes
- Queue: 11 pending, 0 running, 0 failed
>>>>>>> origin/claude/v15-phone-turn
=======

## What agents were given
- Sessions: 81 seen, 37 of them filed in this period
- Notes put next to messages or promoted in a brief: 94 times in 30 sessions (a compaction clears what a session was shown, so this is a floor)
- Shown most: D-010 (11), D-009 (9), F-tools-17 (7), F-openamika-01 (6), F-ci-09 (5)
- Brief at session start: 6224 characters
- Injected 2514912 chars over 79 sessions (median 29481/session); Stop blocked 258 times. Notes injected then used: 5/255; ranked but not injected, then used: 0/50 (once a window). A correlation, not an effect. To subagents at their start: 24549 chars in 12 blocks.
- Recall: 1 of 63 notes cut short opened by the agent's call 3 (under D-143's bar of 1 in 2: the step to open them is out); 13 of 159 notes given named later before the person's next message (3 of 59 before D-143), 1 of the 1 opened; 0 of 249 listed as left out for room opened by call 3.

## What agents looked up
- 896 lookups in 42 sessions: `show` (id) 573, `search` (notes) 250, `brief` (subagent) 52, `search` (exact) 10, `search` (history) 6, `brief` (brief) 3, `brief` (topic) 2
- 12 found nothing
- After a compaction: 61 sessions compacted; 20 looked something up afterwards, 8 searched the exact lines from before it

## The notes now
- 1341 entries: 10 rules, 571 decisions, 760 findings in 37 topics (largest: 140); 98 archived
- 65 entries carry a quote the librarian couldn't match to the transcript ("(unverified)")
- INDEX.md: 123121 bytes
- Queue: 4 pending, 0 running, 0 failed
>>>>>>> origin/claude/v15-phone-ship

_Bring this file to the context-librarian repository: each problem in it becomes a case (docs/FIELD.md)._

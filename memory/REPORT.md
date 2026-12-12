# context-librarian field report

- Project: Amika-Watch
- Period: 2026-12-02 04:34 to 2026-12-12 18:28 UTC
- Build: 0.2.0+897a37282d, Node v22.23.5, linux
- Librarian models: claude-cli:haiku
- Text: left out (--counts-only)
- What the agent forgot: this week your agent lost track 6 times, ran into 67 known failures, compaction summaries named 333 of 1903 open tasks by id, the librarian caught 147 mistakes of its own, and 93 open tasks are at risk

## Scorecard
| Part | What is counted | This period | Good | Bad | Reads as |
|---|---|---|---|---|---|
| Reach | compactions of the main session that were followed by the brief | 58 of 58 (100%; between 94% and 100%) | 95% or more | under 80% | can't tell yet |
| Filing | filings that failed | 0 of 265 (0%; between 0% and 1%) | under 2% | over 10% | good |
| Notes read | compactions after which the agent looked in the notes within its next 20 calls (of those with 5 calls or more after them) | 10 of 57 (18%; between 9% and 30%) | 50% or more | under 20% | can't tell yet |
| Handover | briefs after a compaction of which the agent then used a note they named | 8 of 57 (14%; between 6% and 26%) | 30% or more | under 10% | can't tell yet |
| Filing | corrections the librarian's own checks made to what it had just filed, for each filing | 695 in 265 filings (2.62 each; between 2.43 and 2.83) | under 0.2 | over 1 | weak |
| The book | notes that have another note that looks like them | 402 of 946 (42%; between 39% and 46%) | under 5% | over 15% | weak |
| Known failures | failures a note already records, hit again with the note in the agent's view | 1 (0.7 a week; between 0.0 and 3.7) | none | 2 or more a week | can't tell yet |
| The brief | briefs whose "Where we left off" was more than a day old | 0 of 24 (0%; between 0% and 14%) | under 10% | over 30% | can't tell yet |
| Upkeep | commits that changed nothing but the notes | 295 of 551 (54%; between 49% and 58%) | under 10% | over 30% | weak |
| By hand | problems a person flagged and notes changed by hand (a person's edit, or an agent's of the files) | 53 (35.1 a week; between 26.3 and 45.9) | none | 5 or more a week | weak |
| Secrets | secrets and private values taken out before the notes or a model saw them | 0 | counted, not judged |  |  |

Weakest part: Filing (corrections the librarian's own checks made to what it had just filed, for each filing): 695 in 265 filings, where under 0.2 is good. Fix that next.
(4 weak, 1 good, 5 can't tell yet, 0 not measured. A part reads as weak or good only when the whole range of its number is in that range; the ranges are first settings, to be moved as use shows.)

## At a glance
| | this period | the one before |
|---|---|---|
| Times the agent lost track (said again, a note that misled it, forgot) | 6 | 0 |
| Known failures hit again | 67 (1 with the note in view) | 1 (0 with the note in view) |
| Notes put next to a failed command by the failure hook | 6 | 0 |
| Wrong notes or task lines the agent or the person flagged | 4 | 4 |
| Lookups in the notes by the agent | 694 (12 empty) | 5 (0 empty) |
| Compactions | 114 (their summaries named 333 of 1903 open tasks by id; given the notes' focus: 272 of 710; held back: 6 of 801) | 0 |
| Restarts in the transcripts: main-session compactions | 58 (58 with a brief; 0 in subagents; 33 session starts) | 0 (0 with a brief; 0 in subagents; 0 session starts) |
| Subagents that ended (council 9: what each did about the notes) | 20 (given the notes' block 20, in the transcript of 20: a rule named by id in 1, a note looked up in 4, a notes file read whole in 0; held back 0, 0 fetched it themselves (0 by their third call): a rule named by id in 0, a note looked up in 0, a notes file read whole in 0) | 0 |
| Filings by the librarian | 265 (0 failed, $16.42) | 0 (0 failed, $0.00) |
| The librarian's corrections of its own notes | 695 | 0 |
| Your open questions waiting more than 3 days | 4 | |

## How the work went (from the transcripts, no model)
32 sessions, 7929 tool calls, 6 messages from the person.
- Checks (tests, builds, type checks): 11 run, 0 failed (0 of them shown only in their output: a pipe hid the exit code).
- Said done, then the next check failed with nothing edited between: 0 of 3 times the agent said the work was done.
- Failed calls: 119; an error's first line seen before: 6 (0.8 a 1,000 calls).
- Its own uncommitted work undone: 4 (0.5 a 1,000 calls); stretches with one file edited 8 times or more: 15; files edited: 763.
- A note before an edit, in shadow (never given): 258 would have been given, 37 of them already in view, and the failure the note records followed 2 times. It speaks only once that is 1 in 10 or more, over two weeks of sessions.
- A failure line seen before, in shadow (never given): 9 failure lines in failed checks and calls, seen again 0 times (0 first seen before a compaction). It would have spoken 0 times (0.0 a 1,000 calls; 0 with no file edited since the line was first seen, 0 after a check of the same kind had passed), about 0 lines, and 0 later sightings of them came after it had (none a line). The bar: below 0.8 later sightings a line (13 a 16 when first measured) and at most 15 a 1,000 calls; 0 of the 60 lines it is judged after so far.
What one week shows is not evidence of a change: a change in undos or repeated errors needs about 200 sessions a side to be seen (council 10's red team). Counted from Claude Code's transcripts only: other harnesses' are not read for this yet.
- Subagents' reports handed back: 2 in 2 sessions, 2 ending with the notes section the subagent block asks for; of the 11 lines of it in the 2 filed, 7 are in a note (by their words: an estimate).

## Problems flagged (753)
53 by the person, 5 by the agent, 695 raised by the librarian's own checks (context lost that no note held, its corrections, notes merged from two agents).
- 2026-12-02 04:41 **other** (user), session 78a7cfa8
  - notes the session had been shown: D-001, F-openamika-01
- 2026-12-02 05:32 **other** (user), session 78a7cfa8
  - notes the session had been shown: D-001, F-openamika-01
- 2026-12-02 11:51 **other** (user), session ca86516d
- 2026-12-02 14:32 **other** (user), session ca86516d
- 2026-12-02 15:14 **other** (user), session ca86516d
- 2026-12-02 18:21 **other** (user), session 1e1fa50b
  - notes the session had been shown: D-009, D-012, D-020
- 2026-12-02 18:25 **other** (user), session ba4fd036
  - notes the session had been shown: D-011, D-019
- 2026-12-02 19:33 **other** (user), session ca86516d
- 2026-12-02 22:29 **other** (user), session ca86516d
- 2026-12-02 22:33 **other** (user), session ca86516d
- 2026-12-03 00:49 **other** (user), session ca86516d
- 2026-12-03 00:50 **other** (user), session e2f266b5
  - notes the session had been shown: D-007, F-heart-01, F-merge-02
- 2026-12-03 00:52 **other** (user), session ca86516d
- 2026-12-03 01:22 **other** (user), session ca86516d
- 2026-12-03 01:42 **other** (user), session e2f266b5
  - notes the session had been shown: D-007, F-heart-01, F-merge-02
- 2026-12-03 01:56 **other** (user), session 61181598
- 2026-12-03 03:50 **other** (user), session a6386375
  - notes the session had been shown: D-007, D-009, F-heart-01, F-merge-02, F-openamika-01, F-tools-01
- 2026-12-03 03:58 **other** (user), session bc738fe8
  - notes the session had been shown: F-ci-09, F-mac-04, R-005
- 2026-12-03 04:10 **other** (user), session ca86516d
- 2026-12-03 04:16 **other** (user), session e2f266b5
  - notes the session had been shown: D-007, F-heart-01, F-merge-02
- 2026-12-03 04:20 **other** (user), session ca86516d
- 2026-12-03 04:24 **other** (user), session 61181598
- 2026-12-03 05:03 **other** (user), session e2f266b5
  - notes the session had been shown: D-007, F-heart-01, F-merge-02
- 2026-12-03 05:36 **missing_note** (agent), session 15d24ad3
  - notes the session had been shown: D-010, F-ci-09, R-005
- 2026-12-03 06:05 **other** (user), session ca86516d
- 2026-12-03 13:28 **other** (user), session 9ccb828d
- 2026-12-03 13:55 **other** (user), session ca86516d
- 2026-12-03 14:03 **other** (user), session 4d9f4d9c
  - notes the session had been shown: F-tools-13
- 2026-12-03 14:34 **other** (user), session ca86516d
- 2026-12-03 16:38 **other** (user), session ca86516d
- 2026-12-03 16:47 **wrong_note** (user), session 984b05f9
- 2026-12-03 17:00 **other** (user), session ca86516d
- 2026-12-03 17:23 **other** (user), session ca86516d
- 2026-12-03 18:20 **other** (user), session 351b4f2f
- 2026-12-03 18:20 **other** (user), session 9ccb828d
- 2026-12-03 20:30 **other** (user), session ca86516d
- 2026-12-03 22:27 **other** (user), session 35baa18e
  - notes the session had been shown: D-010, D-098, F-tools-13, F-tools-17
- 2026-12-04 00:21 **other** (user), session f81e0230
- 2026-12-04 04:28 **other** (user), session 35baa18e
  - notes the session had been shown: D-010, D-098, F-tools-13, F-tools-17
- 2026-12-04 07:09 **wrong_note** (user), session 86b3bfb3
  - note: F-ci-65
  - notes the session had been shown: D-010, F-merge-08, F-tools-13, F-tools-17
- 2026-12-04 12:07 **other** (user), session ca86516d
- 2026-12-04 13:42 **other** (user), session a5fab8da
- 2026-12-04 13:48 **other** (user), session 01e77706
  - notes the session had been shown: F-ci-45, F-merge-08, F-tools-17
- 2026-12-04 13:59 **other** (user), session ca86516d
- 2026-12-04 15:35 **wrong_note** (agent), session a5fab8da
  - note: D-226
- 2026-12-04 16:07 **wrong_note** (agent), session a5fab8da
  - note: F-build-41
- 2026-12-04 16:07 **other** (user), session 01e77706
  - notes the session had been shown: F-ci-45, F-merge-08, F-tools-17
- 2026-12-04 19:55 **other** (user), session 01e77706
- 2026-12-05 00:39 **other** (user), session 01e77706
  - notes the session had been shown: F-ci-45, F-merge-08, F-tools-17
- 2026-12-05 02:19 **other** (user), session ca86516d
- 2026-12-05 03:22 **other** (user), session ca86516d
- 2026-12-05 03:50 **other** (agent), session f42112dc
  - note: F-build-49
  - notes the session had been shown: F-merge-03, F-tools-13
- 2026-12-05 04:30 **other** (user), session 169e526f
- 2026-12-05 05:33 **other** (user), session ca86516d
- 2026-12-05 08:25 **other** (user), session 01e77706
- 2026-12-05 13:44 **other** (user), session 58cc6f4e
- 2026-12-05 13:47 **other** (user), session fa7f166a
  - notes the session had been shown: F-tools-13
- 2026-12-05 14:26 **other** (agent), session fa7f166a
  - notes the session had been shown: F-tools-13
- The librarian's own checks, 695, by kind:
  - 548× other
  - 116× Self-check, kept what a later line changed
  - 14× Self-check, stated more than the transcript shows
  - 7× Reconcile, kept a finished step open
  - 4× Self-check, filed as done what wasn't
  - 3× Reconcile, kept a wait that was over open
  - 1× Reconcile, kept an answered question open
  - 1× Reconcile, kept an item that was called off open
  - 1× Reconcile, kept a task left off the lists open

## Misses the librarian found (73)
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
- 2026-12-05 **known_failure**, F-tools-50

## Tasks (Waiting on and Next)
394 tasks opened, 216 done (156 with no line cited), 587 left off the lists with no Done line and held open (12 still held), 553 dropped (by a person, or past the cap of held ones), 566 reopened; 457 rewritten, 36 moved between Waiting on and Next. Open now: 18, the oldest opened 2026-12-02; 0 unchanged for 7 days or more.
Health: 18 open, none worded alike, 0 unchanged 3 days or more; in the period: the librarian reworded or moved a task the agent or a person set 220 times; by hand, 66 closed and 123 taken out.

## Librarian work
- Filing sessions: 265 runs (265 changed the notes, 0 no change, 0 failed); median 98s, slowest 10% over 157s; $9.78
- Tidying: 81 runs (79 changed the notes, 2 no change, 0 failed); median 42s, slowest 10% over 72s; $1.37
- Coverage check (what kept coming up with no note): 4 runs, 2 notes added, 2 subjects left out with a reason; $0.02
- Self-check (done that wasn't, or changed later): 242 runs, 90 corrected something (each correction is flagged above, source librarian); $2.29
- Reconcile (finished work still open): 242 runs, 12 closed something (each closure is flagged above, source librarian); $1.75
- Next action (beside where the session left off): 237 runs, 194 wrote a new next action; $0.99
- Notes filed from flags (what people said was missing): 22 runs, 0 notes filed: none; $0.03
- Cost in all: $16.42
- Changes the checks refused: 46
  - 19× already in the note, or no room under the length limit
  - 6× <id> was shown by title only, so it can't be rewritten
  - 5× held back: …
  - 4× <id> changed while the librarian was working
  - 3× <id> was shown by title only, so it can't be retired
  - 3× update changes nothing
  - 2× add needs kind, title and body
  - 1× unknown handle "…"
  - 1× claims more than its lines show: …
  - 1× quotes text not in the notes: AmikaCore Honesty.swift
  - 1× quotes text not in the notes: amika-brain/amika_brain/persona/now.md

## What agents were given
- Sessions: 77 seen, 32 of them filed in this period
- Notes put next to messages or promoted in a brief: 94 times in 30 sessions (a compaction clears what a session was shown, so this is a floor)
- Shown most: D-010 (11), D-009 (9), F-tools-17 (7), F-openamika-01 (6), F-ci-09 (5)
- Brief at session start: 6254 characters
- Injected 2630634 chars over 75 sessions (median 26355/session); Stop blocked 175 times. Notes injected then used: 0/742; ranked but not injected, then used: 0/100 (once a window). A correlation, not an effect. To subagents at their start: 45238 chars in 21 blocks.
- Recall: 1 of 61 notes cut short opened by the agent's call 3 (under D-143's bar of 1 in 2: the step to open them is out); 13 of 154 notes given named later before the person's next message (3 of 59 before D-143), 1 of the 1 opened; 0 of 239 listed as left out for room opened by call 3.

## What agents looked up
- 694 lookups in 38 sessions: `show` (id) 410, `search` (notes) 215, `brief` (subagent) 45, `search` (exact) 14, `search` (history) 5, `brief` (brief) 3, `brief` (topic) 2
- 12 found nothing
- After a compaction: 57 sessions compacted; 17 looked something up afterwards, 7 searched the exact lines from before it

## The notes now
- 946 entries: 10 rules, 370 decisions, 566 findings in 21 topics (largest: 100); 91 archived
- 52 entries carry a quote the librarian couldn't match to the transcript ("(unverified)")
- INDEX.md: 94577 bytes
- Queue: 1 pending, 0 running, 0 failed

_Bring this file to the context-librarian repository: each problem in it becomes a case (docs/FIELD.md)._

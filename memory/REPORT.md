# context-librarian field report

- Project: Amika-Watch
- Period: 2026-12-20 14:40 to 2026-12-27 20:31 UTC
- Build: 0.2.0+2f52188e1d, Node v22.23.5, linux
- Librarian models: claude-cli:haiku
- Text: left out (--counts-only)
- What the agent forgot: this week your agent lost track 0 times, ran into 73 known failures, compaction summaries named 1450 of 1520 open tasks by id, the librarian caught 0 mistakes of its own, and 14 open tasks are at risk

## Scorecard
| Part | What is counted | This period | Good | Bad | Reads as |
|---|---|---|---|---|---|
| Reach | compactions of the main session that were followed by the brief | 141 of 141 (100%; between 97% and 100%) | 95% or more | under 80% | good |
| Filing | filings that failed | 0 of 298 (0%; between 0% and 1%) | under 2% | over 10% | good |
| Notes read | compactions after which the agent looked in the notes within its next 20 calls (of those with 5 calls or more after them) | 21 of 136 (15%; between 10% and 23%) | 50% or more | under 20% | can't tell yet |
| Handover | briefs after a compaction of which the agent then used a note they named | 57 of 136 (42%; between 34% and 51%) | 30% or more | under 10% | good |
| Filing | corrections the librarian's own checks made to what it had just filed, for each filing | 0 in 298 filings (0.00 each; between 0.00 and 0.01) | under 0.2 | over 1 | good |
| The book | notes that have another note that looks like them | 1715 of 3260 (53%; between 51% and 54%) | under 5% | over 15% | weak |
| Known failures | failures a note already records, hit again with the note in the agent's view | 0 | none | 2 or more a week | good |
| The brief | briefs whose "Where we left off" was more than a day old | 2 of 2 (100%; between 16% and 100%) | under 10% | over 30% | can't tell yet |
| Upkeep | commits that changed nothing but the notes | 401 of 951 (42%; between 39% and 45%) | under 10% | over 30% | weak |
| By hand | problems a person flagged and notes changed by hand (a person's edit, or an agent's of the files) | 0 | none | 5 or more a week | good |
| Secrets | secrets and private values taken out before the notes or a model saw them | 0 | counted, not judged |  |  |

Weakest part: The book (notes that have another note that looks like them): 1715 of 3260, where under 5% is good. Fix that next.
(2 weak, 6 good, 2 can't tell yet, 0 not measured. A part reads as weak or good only when the whole range of its number is in that range; the ranges are first settings, to be moved as use shows.)

## At a glance
| | this period | the one before |
|---|---|---|
| Times the agent lost track (said again, a note that misled it, forgot) | 0 | 1 |
| Known failures hit again | 73 (0 with the note in view) | 46 (0 with the note in view) |
| Notes put next to a failed command by the failure hook | 34 | 13 |
| Wrong notes or task lines the agent or the person flagged | 0 | 0 |
| Lookups in the notes by the agent | 440 (60 empty) | 269 (6 empty) |
| Compactions | 150 (their summaries named 1450 of 1520 open tasks by id; given the notes' focus: 1352 of 1405; held back: 0 of 0) | 71 (their summaries named 749 of 937 open tasks by id; given the notes' focus: 749 of 937; held back: 0 of 0) |
| Restarts in the transcripts: main-session compactions | 141 (141 with a brief; 5 in subagents; 22 session starts) | 68 (68 with a brief; 0 in subagents; 18 session starts) |
| Subagents that ended (council 9: what each did about the notes) | 25 (given the notes' block 25, in the transcript of 25: a rule named by id in 1, a note looked up in 8, a notes file read whole in 0; held back 0, 0 fetched it themselves (0 by their third call): a rule named by id in 0, a note looked up in 0, a notes file read whole in 0) | 42 (given the notes' block 42, in the transcript of 42: a rule named by id in 5, a note looked up in 19, a notes file read whole in 0; held back 0, 0 fetched it themselves (0 by their third call): a rule named by id in 0, a note looked up in 0, a notes file read whole in 0) |
| Filings by the librarian | 298 (0 failed, $7.85) | 243 (0 failed, $20.52) |
| The librarian's corrections of its own notes | 0 | 89 |
| Your open questions waiting more than 3 days | 6 | |

## How the work went (from the transcripts, no model)
27 sessions, 15935 tool calls, 0 messages from the person.
- Checks (tests, builds, type checks): 1412 run, 281 failed (271 of them shown only in their output: a pipe hid the exit code).
- Said done, then the next check failed with nothing edited between: 0 of 9 times the agent said the work was done.
- Failed calls: 161; an error's first line seen before: 7 (0.4 a 1,000 calls).
- Its own uncommitted work undone: 11 (0.7 a 1,000 calls); stretches with one file edited 8 times or more: 17; files edited: 1046.
- A note before an edit, in shadow (never given): 463 would have been given, 28 of them already in view, and the failure the note records followed 19 times. It speaks only once that is 1 in 10 or more, over two weeks of sessions.
- Failures a note already records, seen in a tool's output: 1701 (91 in a failed call, the only kind a failure hook sees; 1619 in a shell command; 23 with the note in view).
- A failure line seen before, in shadow (never given): 393 failure lines in failed checks and calls, seen again 52 times (21 first seen before a compaction). It would have spoken 28 times (1.8 a 1,000 calls; 5 with no file edited since the line was first seen, 16 after a check of the same kind had passed), about 41 lines, and 11 later sightings of them came after it had (0.27 a line). The bar: below 0.8 later sightings a line (13 a 16 when first measured) and at most 15 a 1,000 calls; 41 of the 60 lines it is judged after so far.
What one week shows is not evidence of a change: a change in undos or repeated errors needs about 200 sessions a side to be seen (council 10's red team). Counted from Claude Code's transcripts only: other harnesses' are not read for this yet.
- Subagents' reports handed back: 10 in 4 sessions, 10 ending with the notes section the subagent block asks for; of the 48 lines of it in the 8 filed, 32 are in a note (by their words: an estimate).

## Problems flagged (7)
0 by the person, 7 by the agent, 0 raised by the librarian's own checks (context lost that no note held, its corrections, notes merged from two agents).
- 2026-12-20 16:06 **other** (agent), session ca86516d
- 2026-12-20 16:06 **other** (agent), session ca86516d
- 2026-12-20 16:48 **other** (agent), session ca86516d
- 2026-12-20 16:48 **other** (agent), session ca86516d
- 2026-12-20 16:48 **other** (agent), session ca86516d
- 2026-12-20 16:48 **other** (agent), session ca86516d
- 2026-12-21 02:49 **missing_note** (agent), session a9cf9f7b

## Misses the librarian found (73)
- 2026-12-20 **known_failure**, F-tools-50, the agent had seen its title only, session fe57f5e4
- 2026-12-20 **known_failure**, F-ci-3706 (no such entry), the agent had seen its title only, session 9c526a77
- 2026-12-20 **known_failure**, F-tools-26804, the agent had seen its title only, session fe57f5e4
- 2026-12-20 **known_failure**, F-tools-3000, the agent had seen its title only, session 18cd707e
- 2026-12-20 **known_failure**, F-tools-47, the agent had seen its title only, session fe57f5e4
- 2026-12-20 **known_failure**, F-tests-12201 (no such entry), the agent had seen its title only, session fe57f5e4
- 2026-12-20 **known_failure**, F-tools-1900, the agent had seen its title only, session cd54363b
- 2026-12-20 **known_failure**, F-tools-97201, the agent had seen its title only, session 9c526a77
- 2026-12-20 **known_failure**, F-tools-3200, the agent had seen its title only, session 93275b4f
- 2026-12-20 **known_failure**, F-tools-3000, the agent had seen its title only, session cd54363b
- 2026-12-20 **known_failure**, F-tools-50, the agent had seen its title only, session b81a74c1
- 2026-12-21 **known_failure**, F-tools-50, the agent had seen its title only, session b81a74c1
- 2026-12-21 **known_failure**, F-tools-47, the agent had seen its title only, session d6068725
- 2026-12-21 **known_failure**, F-tools-3000, the agent had seen its title only, session b81a74c1
- 2026-12-21 **known_failure**, F-tools-47, the agent had seen its title only, session a9cf9f7b
- 2026-12-21 **known_failure**, F-tools-3000, the agent had seen its title only, session b6165ddf
- 2026-12-21 **known_failure**, F-tools-3000, the agent had seen its title only, session 81242ab8
- 2026-12-21 **known_failure**, F-build-31200 (no such entry), the agent had seen its title only, session 9e13c75c
- 2026-12-21 **known_failure**, F-tools-3000, the agent had seen its title only, session 383d3e74
- 2026-12-21 **known_failure**, F-tools-3000, the agent had seen its title only, session a9cf9f7b
- 2026-12-21 **known_failure**, F-tools-3200, the agent had seen its title only, session 47456756
- 2026-12-21 **known_failure**, F-tools-3000, the agent had seen its title only, session 47456756
- 2026-12-21 **known_failure**, F-tools-97201, the agent had seen its title only, session f944ee1c
- 2026-12-21 **known_failure**, F-gate-92700 (no such entry), the agent had seen its title only, session 383d3e74
- 2026-12-21 **known_failure**, F-build-65, the agent had seen its title only, session b6165ddf
- 2026-12-21 **known_failure**, F-tools-50, the agent had seen its title only, session b6165ddf
- 2026-12-21 **known_failure**, F-tools-50, the agent had seen its title only, session 47456756
- 2026-12-21 **known_failure**, F-tools-3000, the agent had seen its title only, session 065c717f
- 2026-12-21 **known_failure**, F-float-92701 (no such entry), the agent had seen its title only, session 383d3e74
- 2026-12-21 **known_failure**, F-tools-3000, the agent had seen its title only, session 7eb367e1
- 2026-12-21 **known_failure**, F-tools-3200, the agent had seen its title only, session 7eb367e1
- 2026-12-21 **known_failure**, F-build-56403 (no such entry), the agent had seen its title only, session b6165ddf
- 2026-12-21 **known_failure**, F-build-65, the agent had seen its title only, session d6068725
- 2026-12-21 **known_failure**, F-tools-97201, the agent had seen its title only, session d6068725
- 2026-12-21 **known_failure**, F-tools-3000, the agent had seen its title only, session f944ee1c
- 2026-12-21 **known_failure**, F-build-65, the agent had seen its title only, session 7eb367e1
- 2026-12-21 **known_failure**, F-ci-12205 (no such entry), the agent had seen its title only, session fe57f5e4
- 2026-12-21 **known_failure**, F-build-46501 (no such entry), the agent had seen its title only, session a9cf9f7b
- 2026-12-21 **known_failure**, F-tools-3000, the agent had seen its title only, session d6068725
- 2026-12-21 **known_failure**, F-build-2600, the agent had seen its title only, session 81242ab8
- 2026-12-21 **known_failure**, F-tools-26804, the agent had seen its title only, session 81242ab8
- 2026-12-21 **known_failure**, F-tools-2300, the agent had seen its title only, session f944ee1c
- 2026-12-21 **known_failure**, F-ci-56401 (no such entry), the agent had seen its title only, session b6165ddf
- 2026-12-22 **known_failure**, F-tools-17700, the agent had seen its title only, session b6165ddf
- 2026-12-22 **known_failure**, F-tools-3001, the agent had seen its title only, session b6165ddf
- 2026-12-22 **known_failure**, F-tools-87801 (no such entry), the agent had seen its title only, session 3f48a690
- 2026-12-22 **known_failure**, F-build-2602, the agent had seen its title only, session f944ee1c
- 2026-12-22 **known_failure**, F-build-2600, the agent had seen its title only, session 3f48a690
- 2026-12-22 **known_failure**, F-tests-2701, the agent had seen its title only, session 3f48a690
- 2026-12-22 **known_failure**, F-tools-48, the agent had seen its title only, session 7e5dfe6a
- 2026-12-22 **known_failure**, F-tools-26804, the agent had seen its title only, session 64a08754
- 2026-12-22 **known_failure**, F-tools-3000, the agent had seen its title only, session 3f48a690
- 2026-12-22 **known_failure**, F-process-23601, the agent had seen its title only, session 59bbbead
- 2026-12-22 **known_failure**, F-tools-3000, the agent had seen its title only, session b5c1150d
- 2026-12-22 **known_failure**, F-build-2600, the agent had seen its title only, session 7e5dfe6a
- 2026-12-22 **known_failure**, F-build-34701 (no such entry), the agent had seen its title only, session 7e5dfe6a
- 2026-12-22 **known_failure**, F-ci-56407 (no such entry), the agent had seen its title only, session b6165ddf
- 2026-12-22 **known_failure**, F-merge-12200 (no such entry), the agent had seen its title only, session fe57f5e4
- 2026-12-22 **known_failure**, F-build-12201 (no such entry), the agent had seen its title only, session fe57f5e4
- 2026-12-22 **known_failure**, F-ci-55, the agent had seen its title only, session d6068725
- 2026-12-22 **known_failure**, F-tests-46501 (no such entry), the agent had seen its title only, session a9cf9f7b
- 2026-12-22 **known_failure**, F-tools-49201 (no such entry), the agent had seen its title only, session b5c1150d
- 2026-12-22 **known_failure**, F-build-65, the agent had seen its title only, session b5c1150d
- 2026-12-22 **known_failure**, F-build-2706, the agent had seen its title only, session b5c1150d
- 2026-12-22 **known_failure**, F-tools-23605, the agent had seen its title only, session 7e5dfe6a
- 2026-12-22 **known_failure**, F-release-51201 (no such entry), the agent had seen its title only, session 4a4609a7
- 2026-12-22 **known_failure**, F-tools-3000, the agent had seen its title only, session 065c717f
- 2026-12-23 **known_failure**, F-build-2606, the agent had seen its title only, session 64a08754
- 2026-12-23 **known_failure**, F-build-65, the agent had seen its title only, session c4cabdc5
- 2026-12-23 **known_failure**, F-tools-3000, the agent had seen its title only, session c4cabdc5
- 2026-12-23 **known_failure**, F-tests-2200, the agent had seen its title only, session c4cabdc5
- 2026-12-23 **known_failure**, F-tools-3000, the agent had seen its title only, session ca81eade
- 2026-12-23 **known_failure**, F-build-2602, the agent had seen its title only, session c4cabdc5

## Tasks (Waiting on and Next)
0 tasks opened, 0 done (0 with no line cited), 0 left off the lists with no Done line and held open (8 still held), 0 dropped (by a person, or past the cap of held ones), 0 reopened; 0 rewritten, 0 moved between Waiting on and Next. Open now: 27, the oldest opened 2026-12-02; 10 unchanged for 7 days or more.
Health: 27 open, none worded alike, 11 unchanged 3 days or more; in the period: the librarian reworded or moved a task the agent or a person set 0 times; by hand, 0 closed and 0 taken out.

## Librarian work
- Filing sessions: 298 runs (274 changed the notes, 24 no change, 0 failed); median 58s, slowest 10% over 86s; $7.76
- Self-check (done that wasn't, or changed later): 5 runs, 0 corrected something (each correction is flagged above, source librarian); $0.05
- Next action (beside where the session left off): 5 runs, 5 wrote a new next action; $0.02
- Notes filed from flags (what people said was missing): 3 runs, 0 notes filed: none; $0.01
- Cost in all: $7.85
- Changes the checks refused: 30
  - 16× <id> was shown by title only, so it can't be rewritten
  - 1× unknown handle null
  - 1× <id> wasn't shown, so it can't be rewritten
  - 1× Rewriting a rule needs a line of the person's that states it or says yes to it (L3689 is a tool's output, L3676 is a tool's output)
  - 1× Rewriting a rule needs a line of the person's that states it or says yes to it (L31 is the agent's, L89 is a tool's output)
  - 1× Rewriting a rule needs a line of the person's that states it or says yes to it (L384 is a tool's output)
  - 1× Rewriting a rule needs a line of the person's that states it or says yes to it (L51 is a tool's output)
  - 1× Retiring a rule needs a line of the person's that states it or says yes to it (L78 is a tool's output)
  - 1× Retiring a rule needs a line of the person's that states it or says yes to it (L1873 is the agent's, L1875 is a tool's output)
  - 1× Retiring a rule needs a line of the person's that states it or says yes to it (L1322 is a tool's output, L1357 is a tool's output)
  - 1× Rewriting a rule needs a line of the person's that states it or says yes to it (L2448 is the agent's, L2457 is the agent's, L2471 is the agent's)
  - 1× Rewriting a rule needs a line of the person's that states it or says yes to it (L1101 is a tool's output, L1187 is the agent's)
  - 1× Rewriting a rule needs a line of the person's that states it or says yes to it (it cites no line)
  - 1× held back: …
  - 1× already in the note, or no room under the length limit

## What agents were given
- Sessions: 25 seen, 25 of them filed in this period
- Notes put next to messages or promoted in a brief: 12 times in 12 sessions (a compaction clears what a session was shown, so this is a floor)
- Shown most: F-tools-2701 (7), D-33602 (1), D-2605 (1), F-character-40 (1), F-merge-03 (1)
- Brief at session start: 6571 characters
- Injected 1454162 chars over 28 sessions (median 36259/session); Stop blocked 24 times. Notes injected then used: 4/554; ranked but not injected, then used: 0/0 (once a window). A correlation, not an effect. To subagents at their start: 301607 chars in 35 blocks.

## What agents looked up
- 440 lookups in 28 sessions: `show` (id) 292, `search` (notes) 121, `brief` (given) 18, `brief` (subagent) 4, `brief` (brief) 2, `brief` (topic) 2, `search` (exact) 1
- 60 found nothing
- After a compaction: 26 sessions compacted; 19 looked something up afterwards, 1 searched the exact lines from before it

## The notes now
- 3260 entries: 30 rules, 1324 decisions, 1906 findings in 61 topics (largest: 315); 152 archived
- 128 entries carry a quote the librarian couldn't match to the transcript ("(unverified)")
- INDEX.md: 309535 bytes
- Queue: 2 pending, 0 running, 0 failed

_Bring this file to the context-librarian repository: each problem in it becomes a case (docs/FIELD.md)._

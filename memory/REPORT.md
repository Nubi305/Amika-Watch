# context-librarian field report

- Project: Amika-Watch
- Period: 2026-12-20 12:24 to 2026-12-27 21:48 UTC
- Build: 0.2.0+3d1178df0d, Node v22.23.5, linux
- Librarian models: claude-cli:haiku
- Text: left out (--counts-only)
- What the agent forgot: this week your agent lost track 0 times, ran into 15 known failures, compaction summaries named 121 of 121 open tasks by id, the librarian caught 0 mistakes of its own, and 14 open tasks are at risk

## Scorecard
| Part | What is counted | This period | Good | Bad | Reads as |
|---|---|---|---|---|---|
| Reach | compactions of the main session that were followed by the brief | 13 of 13 (100%; between 75% and 100%) | 95% or more | under 80% | can't tell yet |
| Filing | filings that failed | 0 of 45 (0%; between 0% and 8%) | under 2% | over 10% | can't tell yet |
| Notes read | compactions after which the agent looked in the notes within its next 20 calls (of those with 5 calls or more after them) | 2 of 10 (20%; between 3% and 56%) | 50% or more | under 20% | can't tell yet |
| Handover | briefs after a compaction of which the agent then used a note they named | 3 of 10 (30%; between 7% and 65%) | 30% or more | under 10% | can't tell yet |
| Filing | corrections the librarian's own checks made to what it had just filed, for each filing | 0 in 45 filings (0.00 each; between 0.00 and 0.08) | under 0.2 | over 1 | good |
| The book | notes that have another note that looks like them | 1690 of 3219 (53%; between 51% and 54%) | under 5% | over 15% | weak |
| Known failures | failures a note already records, hit again with the note in the agent's view | 0 | none | 2 or more a week | good |
| The brief | briefs whose "Where we left off" was more than a day old | not measured: no brief with a "Where we left off" in the period | under 10% | over 30% | not measured |
| Upkeep | commits that changed nothing but the notes | 66 of 139 (47%; between 39% and 56%) | under 10% | over 30% | weak |
| By hand | problems a person flagged and notes changed by hand (a person's edit, or an agent's of the files) | 0 | none | 5 or more a week | good |
| Secrets | secrets and private values taken out before the notes or a model saw them | 0 | counted, not judged |  |  |

Weakest part: The book (notes that have another note that looks like them): 1690 of 3219, where under 5% is good. Fix that next.
(2 weak, 3 good, 4 can't tell yet, 1 not measured. A part reads as weak or good only when the whole range of its number is in that range; the ranges are first settings, to be moved as use shows.)

## At a glance
| | this period | the one before |
|---|---|---|
| Times the agent lost track (said again, a note that misled it, forgot) | 0 | 1 |
| Known failures hit again | 15 (0 with the note in view) | 43 (0 with the note in view) |
| Notes put next to a failed command by the failure hook | 6 | 13 |
| Wrong notes or task lines the agent or the person flagged | 0 | 0 |
| Lookups in the notes by the agent | 97 (4 empty) | 316 (7 empty) |
| Compactions | 14 (their summaries named 121 of 121 open tasks by id; given the notes' focus: 121 of 121; held back: 0 of 0) | 67 (their summaries named 707 of 895 open tasks by id; given the notes' focus: 707 of 895; held back: 0 of 0) |
| Restarts in the transcripts: main-session compactions | 13 (13 with a brief; 0 in subagents; 8 session starts) | 63 (63 with a brief; 0 in subagents; 16 session starts) |
| Subagents that ended (council 9: what each did about the notes) | 3 (given the notes' block 3, in the transcript of 3: a rule named by id in 1, a note looked up in 2, a notes file read whole in 0; held back 0, 0 fetched it themselves (0 by their third call): a rule named by id in 0, a note looked up in 0, a notes file read whole in 0) | 42 (given the notes' block 42, in the transcript of 42: a rule named by id in 5, a note looked up in 19, a notes file read whole in 0; held back 0, 0 fetched it themselves (0 by their third call): a rule named by id in 0, a note looked up in 0, a notes file read whole in 0) |
| Filings by the librarian | 45 (0 failed, $1.58) | 239 (0 failed, $20.45) |
| The librarian's corrections of its own notes | 0 | 125 |
| Your open questions waiting more than 3 days | 6 | |

## How the work went (from the transcripts, no model)
11 sessions, 4337 tool calls, 0 messages from the person.
- Checks (tests, builds, type checks): 381 run, 73 failed (73 of them shown only in their output: a pipe hid the exit code).
- Said done, then the next check failed with nothing edited between: 0 of 1 times the agent said the work was done.
- Failed calls: 27; an error's first line seen before: 0 (0.0 a 1,000 calls).
- Its own uncommitted work undone: 5 (1.2 a 1,000 calls); stretches with one file edited 8 times or more: 3; files edited: 337.
- A note before an edit, in shadow (never given): 128 would have been given, 5 of them already in view, and the failure the note records followed 8 times. It speaks only once that is 1 in 10 or more, over two weeks of sessions.
- Failures a note already records, seen in a tool's output: 347 (16 in a failed call, the only kind a failure hook sees; 331 in a shell command; 5 with the note in view).
- A failure line seen before, in shadow (never given): 99 failure lines in failed checks and calls, seen again 22 times (7 first seen before a compaction). It would have spoken 7 times (1.6 a 1,000 calls; 0 with no file edited since the line was first seen, 5 after a check of the same kind had passed), about 16 lines, and 6 later sightings of them came after it had (0.38 a line). The bar: below 0.8 later sightings a line (13 a 16 when first measured) and at most 15 a 1,000 calls; 16 of the 60 lines it is judged after so far.
What one week shows is not evidence of a change: a change in undos or repeated errors needs about 200 sessions a side to be seen (council 10's red team). Counted from Claude Code's transcripts only: other harnesses' are not read for this yet.

## Problems flagged (0)
None. Flag one when it happens: `context-librarian flag --kind forgot "what happened"`, or ask the agent to (MCP tool `flag_problem`).

## Misses the librarian found (15)
- 2026-12-20 **known_failure**, F-tests-57100 (no such entry), the agent had seen its title only, session 18cd707e
- 2026-12-20 **known_failure**, F-ci-3706 (no such entry), the agent had seen its title only, session 9c526a77
- 2026-12-20 **known_failure**, F-tools-3000, the agent had seen its title only, session 18cd707e
- 2026-12-20 **known_failure**, F-tools-1900, the agent had seen its title only, session cd54363b
- 2026-12-20 **known_failure**, F-tools-97201, the agent had seen its title only, session 9c526a77
- 2026-12-20 **known_failure**, F-tools-3200, the agent had seen its title only, session 93275b4f
- 2026-12-20 **known_failure**, F-tools-3000, the agent had seen its title only, session cd54363b
- 2026-12-20 **known_failure**, F-tools-50, the agent had seen its title only, session b81a74c1
- 2026-12-21 **known_failure**, F-tools-50, the agent had seen its title only, session b81a74c1
- 2026-12-21 **known_failure**, F-tools-3000, the agent had seen its title only, session b81a74c1
- 2026-12-21 **known_failure**, F-tools-3000, the agent had seen its title only, session b6165ddf
- 2026-12-21 **known_failure**, F-build-31200 (no such entry), the agent had seen its title only, session 9e13c75c
- 2026-12-21 **known_failure**, F-build-65, the agent had seen its title only, session b6165ddf
- 2026-12-21 **known_failure**, F-tools-50, the agent had seen its title only, session b6165ddf
- 2026-12-22 **known_failure**, F-tools-47, the agent had seen its title only, session fa14f5f7

## Tasks (Waiting on and Next)
0 tasks opened, 0 done (0 with no line cited), 0 left off the lists with no Done line and held open (8 still held), 0 dropped (by a person, or past the cap of held ones), 0 reopened; 0 rewritten, 0 moved between Waiting on and Next. Open now: 27, the oldest opened 2026-12-02; 10 unchanged for 7 days or more.
Health: 27 open, none worded alike, 11 unchanged 3 days or more; in the period: the librarian reworded or moved a task the agent or a person set 0 times; by hand, 0 closed and 0 taken out.

## Librarian work
- Filing sessions: 45 runs (45 changed the notes, 0 no change, 0 failed); median 67s, slowest 10% over 92s; $1.58
- Cost in all: $1.58
- Changes the checks refused: 3
  - 3× <id> was shown by title only, so it can't be rewritten

## What agents were given
- Sessions: 9 seen, 9 of them filed in this period
- Notes put next to messages or promoted in a brief: 4 times in 4 sessions (a compaction clears what a session was shown, so this is a floor)
- Shown most: F-tools-2701 (3), D-33602 (1)
- Brief at session start: 6449 characters
- Injected 204618 chars over 11 sessions (median 14211/session); Stop blocked 4 times. Notes injected then used: 1/242; ranked but not injected, then used: 0/0 (once a window). A correlation, not an effect. To subagents at their start: 42775 chars in 5 blocks.

## What agents looked up
- 97 lookups in 12 sessions: `show` (id) 54, `search` (notes) 33, `brief` (given) 7, `brief` (brief) 2, `search` (exact) 1
- 4 found nothing
- After a compaction: 8 sessions compacted; 4 looked something up afterwards, 1 searched the exact lines from before it

## The notes now
- 3219 entries: 30 rules, 1305 decisions, 1884 findings in 59 topics (largest: 313); 150 archived
- 133 entries carry a quote the librarian couldn't match to the transcript ("(unverified)")
- INDEX.md: 309535 bytes
- Queue: 0 pending, 1 running, 1 failed

_Bring this file to the context-librarian repository: each problem in it becomes a case (docs/FIELD.md)._

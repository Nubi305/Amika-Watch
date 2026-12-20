# context-librarian field report

- Project: Amika-Watch
- Period: 2026-12-13 09:02 to 2026-12-20 14:40 UTC
- Build: 0.2.0+ef00e06530, Node v22.23.5, linux
- Librarian models: claude-cli:haiku
- Text: left out (--counts-only)
- What the agent forgot: this week your agent lost track 1 time, ran into 29 known failures, compaction summaries named 424 of 588 open tasks by id, the librarian caught 73 mistakes of its own, and 51 open tasks are at risk

## Scorecard
| Part | What is counted | This period | Good | Bad | Reads as |
|---|---|---|---|---|---|
| Reach | compactions of the main session that were followed by the brief | 36 of 36 (100%; between 90% and 100%) | 95% or more | under 80% | can't tell yet |
| Filing | filings that failed | 0 of 169 (0%; between 0% and 2%) | under 2% | over 10% | can't tell yet |
| Notes read | compactions after which the agent looked in the notes within its next 20 calls (of those with 5 calls or more after them) | 4 of 35 (11%; between 3% and 27%) | 50% or more | under 20% | can't tell yet |
| Handover | briefs after a compaction of which the agent then used a note they named | 6 of 35 (17%; between 7% and 34%) | 30% or more | under 10% | can't tell yet |
| Filing | corrections the librarian's own checks made to what it had just filed, for each filing | 89 in 169 filings (0.53 each; between 0.42 and 0.65) | under 0.2 | over 1 | can't tell yet |
| The book | notes that have another note that looks like them | 1689 of 3203 (53%; between 51% and 54%) | under 5% | over 15% | weak |
| Known failures | failures a note already records, hit again with the note in the agent's view | 0 | none | 2 or more a week | good |
| The brief | briefs whose "Where we left off" was more than a day old | 2 of 8 (25%; between 3% and 65%) | under 10% | over 30% | can't tell yet |
| Upkeep | commits that changed nothing but the notes | 234 of 398 (59%; between 54% and 64%) | under 10% | over 30% | weak |
| By hand | problems a person flagged and notes changed by hand (a person's edit, or an agent's of the files) | 97 (93.9 a week; between 76.1 and 114.5) | none | 5 or more a week | weak |
| Secrets | secrets and private values taken out before the notes or a model saw them | 0 | counted, not judged |  |  |

Weakest part: The book (notes that have another note that looks like them): 1689 of 3203, where under 5% is good. Fix that next.
(3 weak, 1 good, 6 can't tell yet, 0 not measured. A part reads as weak or good only when the whole range of its number is in that range; the ranges are first settings, to be moved as use shows.)

## At a glance
| | this period | the one before |
|---|---|---|
| Times the agent lost track (said again, a note that misled it, forgot) | 1 | 1 |
| Known failures hit again | 29 (0 with the note in view) | 24 (0 with the note in view) |
| Notes put next to a failed command by the failure hook | 11 | 0 |
| Wrong notes or task lines the agent or the person flagged | 0 | 1 |
| Lookups in the notes by the agent | 192 (1 empty) | 285 (3 empty) |
| Compactions | 38 (their summaries named 424 of 588 open tasks by id; given the notes' focus: 424 of 588; held back: 0 of 0) | 8 (their summaries named 0 of 0 open tasks by id; given the notes' focus: 0 of 0; held back: 0 of 0) |
| Restarts in the transcripts: main-session compactions | 36 (36 with a brief; 0 in subagents; 10 session starts) | 9 (9 with a brief; 0 in subagents; 1 session starts) |
| Subagents that ended (council 9: what each did about the notes) | 39 (given the notes' block 39, in the transcript of 39: a rule named by id in 5, a note looked up in 19, a notes file read whole in 0; held back 0, 0 fetched it themselves (0 by their third call): a rule named by id in 0, a note looked up in 0, a notes file read whole in 0) | 14 (given the notes' block 14, in the transcript of 14: a rule named by id in 0, a note looked up in 0, a notes file read whole in 0; held back 0, 0 fetched it themselves (0 by their third call): a rule named by id in 0, a note looked up in 0, a notes file read whole in 0) |
| Filings by the librarian | 169 (0 failed, $18.23) | 31 (0 failed, $2.39) |
| The librarian's corrections of its own notes | 89 | 165 |
| Your open questions waiting more than 3 days | 6 | |

## How the work went (from the transcripts, no model)
12 sessions, 20588 tool calls, 68 messages from the person.
- Checks (tests, builds, type checks): 1482 run, 255 failed (251 of them shown only in their output: a pipe hid the exit code).
- Said done, then the next check failed with nothing edited between: 0 of 18 times the agent said the work was done.
- Failed calls: 224; an error's first line seen before: 53 (2.6 a 1,000 calls).
- Its own uncommitted work undone: 6 (0.3 a 1,000 calls); stretches with one file edited 8 times or more: 15; files edited: 942.
- A note before an edit, in shadow (never given): 422 would have been given, 40 of them already in view, and the failure the note records followed 17 times. It speaks only once that is 1 in 10 or more, over two weeks of sessions.
- A failure line seen before, in shadow (never given): 412 failure lines in failed checks and calls, seen again 45 times (19 first seen before a compaction). It would have spoken 35 times (1.7 a 1,000 calls; 6 with no file edited since the line was first seen, 25 after a check of the same kind had passed), about 37 lines, and 8 later sightings of them came after it had (0.22 a line). The bar: below 0.8 later sightings a line (13 a 16 when first measured) and at most 15 a 1,000 calls; 37 of the 60 lines it is judged after so far.
What one week shows is not evidence of a change: a change in undos or repeated errors needs about 200 sessions a side to be seen (council 10's red team). Counted from Claude Code's transcripts only: other harnesses' are not read for this yet.
- Subagents' reports handed back: 25 in 2 sessions, 23 ending with the notes section the subagent block asks for; of the 109 lines of it in the 25 filed, 49 are in a note (by their words: an estimate).

## Problems flagged (92)
0 by the person, 3 by the agent, 89 raised by the librarian's own checks (context lost that no note held, its corrections, notes merged from two agents).
- 2026-12-15 17:50 **other** (agent), session ca86516d
- 2026-12-15 18:20 **other** (agent), session ca86516d
- 2026-12-18 22:43 **other** (agent), session ca86516d
  - notes the session had been shown: D-070, D-1925, F-character-03, F-character-1901, R-015
- The librarian's own checks, 89, by kind:
  - 46× Self-check, kept what a later line changed
  - 16× other
  - 13× Self-check, stated more than the transcript shows
  - 4× Reconcile, kept a finished step open
  - 4× Reconcile, kept a task left off the lists open
  - 2× Reconcile, kept a wait that was over open
  - 2× Reconcile, kept an item that was called off open
  - 1× Self-check, filed as done what wasn't
  - 1× Reconcile, kept an answered question open

## Misses the librarian found (30)
- 2026-12-15 **known_failure**, F-tools-26804, the agent had seen its title only, session 169e526f
- 2026-12-16 **known_failure**, F-hands-2600, the agent had seen its title only, session 4cb2a130
- 2026-12-16 **known_failure**, F-tools-75401, the agent had seen its title only, session 7cf8833f
- 2026-12-16 **known_failure**, F-general-75401, the agent had seen its title only, session 7cf8833f
- 2026-12-16 **known_failure**, F-ci-2600, the agent had seen its title only, session 7cf8833f
- 2026-12-16 **repeat**, D-009, the agent had seen its title only, session f14b39fe
- 2026-12-17 **known_failure**, F-testing-26800 (archived), the agent had seen its title only, session 4cb2a130
- 2026-12-17 **known_failure**, F-tools-47, the agent had seen its title only, session f1e513cd
- 2026-12-17 **known_failure**, F-tools-75401, the agent had seen its title only, session 7cf8833f
- 2026-12-17 **known_failure**, F-tests-2701, the agent had seen its title only, session 4d16afd1
- 2026-12-17 **known_failure**, F-tools-97201, the agent had seen its title only, session f14b39fe
- 2026-12-17 **known_failure**, F-tools-2701, the agent had seen its title only, session f14b39fe
- 2026-12-17 **known_failure**, F-tests-2302, the agent had seen its title only, session 5a4b1d65
- 2026-12-17 **known_failure**, F-tools-2202, the agent had seen its title only, session f14b39fe
- 2026-12-17 **known_failure**, F-tools-2701, the agent had seen its title only, session 4d16afd1
- 2026-12-17 **known_failure**, F-tools-55, the agent had seen its title only, session 4d16afd1
- 2026-12-18 **known_failure**, F-tools-50, the agent had seen its title only, session f1e513cd
- 2026-12-18 **known_failure**, F-tools-75401, the agent had seen its title only, session 7cf8833f
- 2026-12-18 **known_failure**, F-tools-2701, the agent had seen its title only, session f14b39fe
- 2026-12-18 **known_failure**, F-tools-2701, the agent had seen its title only, session 5a4b1d65
- 2026-12-18 **known_failure**, F-tools-50, the agent had seen its title only, session f14b39fe
- 2026-12-18 **known_failure**, F-tools-2202, the agent had seen its title only, session 5a4b1d65
- 2026-12-18 **known_failure**, F-tools-2801, the agent had seen its title only, session 5a4b1d65
- 2026-12-18 **known_failure**, F-parity-75400, the agent had seen its title only, session 7cf8833f
- 2026-12-19 **known_failure**, F-tools-75401, the agent had seen its title only, session 7cf8833f
- 2026-12-19 **known_failure**, F-tools-50, the agent had seen its title only, session 9c526a77
- 2026-12-19 **known_failure**, F-tools-29, the agent had seen its title only, session ffbb743a
- 2026-12-19 **known_failure**, F-tools-47, the agent had seen its title only, session ffbb743a
- 2026-12-19 **known_failure**, F-build-2606, the agent had seen its title only, session 9c526a77
- 2026-12-20 **known_failure**, F-build-73504, the agent had seen its title only, session ffbb743a

## Tasks (Waiting on and Next)
81 tasks opened, 40 done (28 with no line cited), 58 left off the lists with no Done line and held open (8 still held), 37 dropped (by a person, or past the cap of held ones), 2 reopened; 243 rewritten, 25 moved between Waiting on and Next. Open now: 27, the oldest opened 2026-12-02; 10 unchanged for 7 days or more.
Health: 27 open, none worded alike, 11 unchanged 3 days or more; in the period: the librarian reworded or moved a task the agent or a person set 4 times; by hand, 0 closed and 0 taken out.

## Librarian work
- Filing sessions: 169 runs (155 changed the notes, 14 no change, 0 failed); median 64s, slowest 10% over 253s; $14.22
- Tidying: 1 run (1 changed the notes, 0 no change, 0 failed); median 39s, slowest 10% over 39s; $0.02
- Coverage check (what kept coming up with no note): 8 runs, 4 notes added, 5 subjects left out with a reason; $1.48
- Self-check (done that wasn't, or changed later): 64 runs, 26 corrected something (each correction is flagged above, source librarian); $1.55
- Reconcile (finished work still open): 39 runs, 9 closed something (each closure is flagged above, source librarian); $0.79
- Next action (beside where the session left off): 2 runs, 2 wrote a new next action; $0.01
- Cost in all: $18.23
- Changes the checks refused: 28
  - 8× <id> was shown by title only, so it can't be rewritten
  - 8× held back: …
  - 5× add needs kind, title and body
  - 2× already in the note, or no room under the length limit
  - 1× Rewriting a rule needs a line of the person's that states it or says yes to it (L1279 is the person's, and doesn't state it or say yes to it)
  - 1× <id> was recorded after this session (<date>)
  - 1× Retiring a rule needs a line of the person's that states it or says yes to it (L58771 is a tool's output, L58780 is the agent's)
  - 1× <id> was shown by title only, so it can't be retired
  - 1× unknown handle "…"

## What agents were given
- Sessions: 12 seen, 12 of them filed in this period
- Notes put next to messages or promoted in a brief: 18 times in 3 sessions (a compaction clears what a session was shown, so this is a floor)
- Shown most: F-merge-03 (1), D-070 (1), R-015 (1), D-1925 (1), F-character-03 (1)
- Brief at session start: 6600 characters
- Injected 1442583 chars over 12 sessions (median 38800/session); Stop blocked 9 times. Notes injected then used: 4/167; ranked but not injected, then used: 0/0 (once a window). A correlation, not an effect. To subagents at their start: 362460 chars in 44 blocks.
- Recall: 0 of 17 notes cut short opened by the agent's call 3 (no step asks for it since D-149: D-143's bar of 1 in 2 was missed); 4 of 94 notes given named later before the person's next message (3 of 59 before D-143).

## What agents looked up
- 192 lookups in 12 sessions: `show` (id) 95, `search` (notes) 73, `brief` (subagent) 10, `brief` (given) 9, `brief` (brief) 2, `brief` (topic) 1, `search` (history) 1, `search` (exact) 1
- 1 found nothing
- After a compaction: 11 sessions compacted; 9 looked something up afterwards, 1 searched the exact lines from before it

## The notes now
- 3203 entries: 31 rules, 1310 decisions, 1862 findings in 59 topics (largest: 321); 157 archived
- 128 entries carry a quote the librarian couldn't match to the transcript ("(unverified)")
- INDEX.md: 309535 bytes
- Queue: 0 pending, 1 running, 0 failed

_Bring this file to the context-librarian repository: each problem in it becomes a case (docs/FIELD.md)._

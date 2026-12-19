# context-librarian field report

- Project: Amika-Watch
- Period: 2026-12-02 04:34 to 2026-12-19 14:35 UTC
- Build: 0.2.0+ae86f7dd27, Node v22.23.5, linux
- Librarian models: claude-cli:haiku
- Text: left out (--counts-only)
- What the agent forgot: this week your agent lost track 2 times, ran into 27 known failures, compaction summaries named 267 of 993 open tasks by id, the librarian caught 61 mistakes of its own, and 31 open tasks are at risk

## Scorecard
| Part | What is counted | This period | Good | Bad | Reads as |
|---|---|---|---|---|---|
| Reach | compactions of the main session that were followed by the brief | 25 of 25 (100%; between 86% and 100%) | 95% or more | under 80% | can't tell yet |
| Filing | filings that failed | 0 of 101 (0%; between 0% and 4%) | under 2% | over 10% | can't tell yet |
| Notes read | compactions after which the agent looked in the notes within its next 20 calls (of those with 5 calls or more after them) | 3 of 24 (13%; between 3% and 32%) | 50% or more | under 20% | can't tell yet |
| Handover | briefs after a compaction of which the agent then used a note they named | 4 of 24 (17%; between 5% and 37%) | 30% or more | under 10% | can't tell yet |
| Filing | corrections the librarian's own checks made to what it had just filed, for each filing | 179 in 101 filings (1.77 each; between 1.52 and 2.05) | under 0.2 | over 1 | weak |
| The book | notes that have another note that looks like them | 35 of 203 (17%; between 12% and 23%) | under 5% | over 15% | can't tell yet |
| Known failures | failures a note already records, hit again with the note in the agent's view | 0 | none | 2 or more a week | good |
| The brief | briefs whose "Where we left off" was more than a day old | 0 of 7 (0%; between 0% and 41%) | under 10% | over 30% | can't tell yet |
| Upkeep | commits that changed nothing but the notes | 293 of 557 (53%; between 48% and 57%) | under 10% | over 30% | weak |
| By hand | problems a person flagged and notes changed by hand (a person's edit, or an agent's of the files) | 275 (110.5 a week; between 97.8 and 124.4) | none | 5 or more a week | weak |
| Secrets | secrets and private values taken out before the notes or a model saw them | 0 | counted, not judged |  |  |

Weakest part: Filing (corrections the librarian's own checks made to what it had just filed, for each filing): 179 in 101 filings, where under 0.2 is good. Fix that next.
(3 weak, 1 good, 6 can't tell yet, 0 not measured. A part reads as weak or good only when the whole range of its number is in that range; the ranges are first settings, to be moved as use shows.)

## At a glance
| | this period | the one before |
|---|---|---|
| Times the agent lost track (said again, a note that misled it, forgot) | 2 | 0 |
| Known failures hit again | 27 (0 with the note in view) | 1 (0 with the note in view) |
| Notes put next to a failed command by the failure hook | 0 | 0 |
| Wrong notes or task lines the agent or the person flagged | 0 | 4 |
| Lookups in the notes by the agent | 297 (4 empty) | 5 (0 empty) |
| Compactions | 80 (their summaries named 267 of 993 open tasks by id; given the notes' focus: 266 of 406; held back: 0 of 514) | 0 |
| Restarts in the transcripts: main-session compactions | 25 (25 with a brief; 0 in subagents; 14 session starts) | 0 (0 with a brief; 0 in subagents; 0 session starts) |
| Subagents that ended (council 9: what each did about the notes) | 8 (given the notes' block 8, in the transcript of 8: a rule named by id in 1, a note looked up in 3, a notes file read whole in 0; held back 0, 0 fetched it themselves (0 by their third call): a rule named by id in 0, a note looked up in 0, a notes file read whole in 0) | 0 |
| Filings by the librarian | 101 (0 failed, $6.85) | 0 (0 failed, $0.00) |
| The librarian's corrections of its own notes | 179 | 0 |
| Your open questions waiting more than 3 days | 5 | |

## How the work went (from the transcripts, no model)
14 sessions, 3778 tool calls, 6 messages from the person.
- Checks (tests, builds, type checks): 0 run, 0 failed (0 of them shown only in their output: a pipe hid the exit code).
- Said done, then the next check failed with nothing edited between: 0 of 2 times the agent said the work was done.
- Failed calls: 58; an error's first line seen before: 4 (1.1 a 1,000 calls).
- Its own uncommitted work undone: 3 (0.8 a 1,000 calls); stretches with one file edited 8 times or more: 6; files edited: 354.
- A note before an edit, in shadow (never given): 91 would have been given, 18 of them already in view, and the failure the note records followed 2 times. It speaks only once that is 1 in 10 or more, over two weeks of sessions.
- A failure line seen before, in shadow (never given): 4 failure lines in failed checks and calls, seen again 0 times (0 first seen before a compaction). It would have spoken 0 times (0.0 a 1,000 calls; 0 with no file edited since the line was first seen, 0 after a check of the same kind had passed), about 0 lines, and 0 later sightings of them came after it had (none a line). The bar: below 0.8 later sightings a line (13 a 16 when first measured) and at most 15 a 1,000 calls; 0 of the 60 lines it is judged after so far.
What one week shows is not evidence of a change: a change in undos or repeated errors needs about 200 sessions a side to be seen (council 10's red team). Counted from Claude Code's transcripts only: other harnesses' are not read for this yet.
- Subagents' reports handed back: 1 in 1 session, 1 ending with the notes section the subagent block asks for; of the 5 lines of it in the 1 filed, 1 are in a note (by their words: an estimate).

## Problems flagged (204)
24 by the person, 1 by the agent, 179 raised by the librarian's own checks (context lost that no note held, its corrections, notes merged from two agents).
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
- The librarian's own checks, 179, by kind:
  - 118× other
  - 50× Self-check, kept what a later line changed
  - 4× Self-check, stated more than the transcript shows
  - 3× Self-check, filed as done what wasn't
  - 3× Reconcile, kept a finished step open
  - 1× Reconcile, kept a wait that was over open

## Misses the librarian found (29)
- 2026-12-02 **known_failure**, F-tools-01, the agent had seen its title only, session 984b05f9
- 2026-12-02 **known_failure**, F-tools-01, the agent had seen its title only, session a6386375
- 2026-12-02 **known_failure**, F-ci-02, the agent had seen its title only, session e2f266b5
- 2026-12-03 **known_failure**, F-tools-01, the agent had seen its title only, session e544daad
- 2026-12-03 **known_failure**, F-ci-01, the agent had seen its title only, session b6347fd5
- 2026-12-03 **known_failure**, F-tests-01, the agent had seen its title only, session a6386375
- 2026-12-03 **known_failure**, F-tests-01, the agent had seen its title only, session e2f266b5
- 2026-12-03 **repeat**, R-007, the agent had seen its full text, session 61181598
- 2026-12-03 **known_failure**, F-tests-01, the agent had seen its title only, session 61181598
- 2026-12-03 **known_failure**, F-notes-01 (archived), the agent had seen its title only, session 61181598
- 2026-12-03 **known_failure**, F-tools-01, the agent had seen its title only, session bc738fe8
- 2026-12-03 **known_failure**, F-tools-01, the agent had seen its title only, session e4cc6b9c
- 2026-12-03 **known_failure**, F-tests-01, the agent had seen its title only, session e4cc6b9c
- 2026-12-03 **known_failure**, F-tools-01, the agent had seen its title only, session fc17cccc
- 2026-12-03 **known_failure**, F-apps-01, the agent had seen its title only, session 3fb22bc2
- 2026-12-03 **known_failure**, F-tools-01, the agent had seen its title only, session e3d8b360
- 2026-12-03 **known_failure**, F-ci-12 (archived), the agent had seen its title only, session e3d8b360
- 2026-12-03 **known_failure**, F-tools-10 (archived), the agent had seen its title only, session 15d24ad3
- 2026-12-03 **known_failure**, F-tools-01, the agent had seen its title only, session 984b05f9
- 2026-12-03 **known_failure**, F-ci-04, the agent had seen its title only, session e3d8b360
- 2026-12-03 **known_failure**, F-merge-03, the agent had seen its title only, session 984b05f9
- 2026-12-03 **misled**, D-065 (archived), the agent had seen its title only, session 984b05f9
- 2026-12-03 **known_failure**, F-build-01, the agent had seen its title only, session e3d8b360
- 2026-12-03 **known_failure**, F-build-05, the agent had seen its title only, session c91d15d6
- 2026-12-03 **known_failure**, F-tests-01, the agent had seen its title only, session c91d15d6
- 2026-12-03 **known_failure**, F-tools-01, the agent had seen its title only, session c91d15d6
- 2026-12-03 **known_failure**, F-build-19 (archived), the agent had seen its title only, session c91d15d6
- 2026-12-03 **known_failure**, F-merge-03, the agent had seen its title only, session c91d15d6
- 2026-12-03 **known_failure**, F-merge-06, the agent had seen its title only, session c91d15d6

## Tasks (Waiting on and Next)
169 tasks opened, 78 done (61 with no line cited), 230 left off the lists with no Done line and held open (12 still held), 161 dropped (by a person, or past the cap of held ones), 395 reopened; 223 rewritten, 13 moved between Waiting on and Next. Open now: 58, the oldest opened 2026-12-02; 0 unchanged for 7 days or more.
Health: 58 open, 13 pairs worded alike (T-077/T-069, T-077/T-063, T-075/T-053, T-031/T-053, T-031/T-078, T-030/T-073, T-030/T-052, T-069/T-063, T-037/T-067, T-060/T-065, T-073/T-052, T-053/T-078, T-076/T-064), 0 unchanged 3 days or more; in the period: the librarian reworded or moved a task the agent or a person set 87 times; by hand, 31 closed and 91 taken out.

## Librarian work
- Filing sessions: 101 runs (101 changed the notes, 0 no change, 0 failed); median 105s, slowest 10% over 167s; $4.02
- Tidying: 40 runs (40 changed the notes, 0 no change, 0 failed); median 38s, slowest 10% over 62s; $0.57
- Coverage check (what kept coming up with no note): 1 run, 1 note added, 0 subjects left out with a reason; $0.00
- Self-check (done that wasn't, or changed later): 101 runs, 37 corrected something (each correction is flagged above, source librarian); $1.00
- Reconcile (finished work still open): 101 runs, 4 closed something (each closure is flagged above, source librarian); $0.75
- Next action (beside where the session left off): 96 runs, 80 wrote a new next action; $0.41
- Notes filed from flags (what people said was missing): 4 runs, 0 notes filed: none; $0.01
- Cost in all: $6.85
- Changes the checks refused: 14
  - 8× already in the note, or no room under the length limit
  - 4× <id> changed while the librarian was working
  - 1× add needs kind, title and body
  - 1× unknown handle "…"

## What agents were given
- Sessions: 57 seen, 14 of them filed in this period
- Notes put next to messages or promoted in a brief: 71 times in 22 sessions (a compaction clears what a session was shown, so this is a floor)
- Shown most: D-009 (9), F-openamika-01 (6), D-010 (6), F-ci-09 (5), D-007 (4)
- Brief at session start: 5040 characters
- Injected 1613273 chars over 55 sessions (median 26559/session); Stop blocked 74 times. Notes injected then used: 1/37; ranked but not injected, then used: 0/47 (once a window). A correlation, not an effect. To subagents at their start: 17025 chars in 9 blocks.
- Recall: 1 of 48 notes cut short opened by the agent's call 3 (under D-143's bar of 1 in 2: the step to open them is out); 12 of 121 notes given named later before the person's next message (3 of 59 before D-143), 1 of the 1 opened; 0 of 184 listed as left out for room opened by call 3.

## What agents looked up
- 297 lookups in 20 sessions: `show` (id) 160, `search` (notes) 89, `brief` (subagent) 36, `search` (exact) 6, `brief` (brief) 3, `search` (history) 2, `brief` (topic) 1
- 4 found nothing
- After a compaction: 45 sessions compacted; 8 looked something up afterwards, 4 searched the exact lines from before it

## The notes now
- 203 entries: 8 rules, 78 decisions, 117 findings in 11 topics (largest: 22); 66 archived
- 3 entries carry a quote the librarian couldn't match to the transcript ("(unverified)")
- INDEX.md: 21407 bytes
- Queue: 1 pending, 1 running, 1 failed

_Bring this file to the context-librarian repository: each problem in it becomes a case (docs/FIELD.md)._

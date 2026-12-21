# memory-max: whatever they tell her, she notes, keeps and can find again

The brief: docs/briefs/memory-max.md (R-27804). This file holds what each step measured.

## The eval (step 1)

`python -m amika_evals.character.memory_max --set dev|heldout|both [--full]` (from `testkit/evals`, with
`PYTHONPATH=.:../../amika-brain`). No model and no judge: it scores what her memory hands her mind for each question
(the recall block and the newest turns of her history), so a run is the same on every machine and day (R-024).

Two made-up cases, one invented person each, over 13 days: 100 messages and 60 questions in each (200 and 120 in
all). Every message goes through her real brain's archive with a crisis verdict id, as the Bridge sends it; four per
case are flagged (two before she answers, two by a late verdict) and must leave no note. Questions: exact details,
by meaning (other words than they used), "when did I tell you", updates and contradictions, plans ("what's on this
weekend"), and things never said (or said only in a flagged turn), where she must have nothing to answer with.

Scores: capture (durable messages noted, from that very turn), false notes (from small talk), crisis notes (must be
0), correct recall (answerable questions), false recall (a stale or invented line held as true, over all questions),
"don't know" right (unknown questions), latency of recall and of the archive. Tune on `dev` only; `heldout` is
scored once per step it gates. The Swift port replays every store call of the dev run (tools/memory_vectors.py,
`evals` suite), so the two ports agree on it row for row.

Words only: recall by meaning through embeddings (phone-memory, K=3) is not in this run (no embedding model here).

## Step 1: the lead, measured (claude/epic-brown-wgr4lg at be10843)

| | dev | held-out |
|---|---|---|
| capture | 66/67 (0.985) | 65/67 (0.970) |
| false notes (small talk noted) | 19/29 | 20/29 |
| crisis notes | 0 | 0 |
| correct recall (bar 0.85) | 0.792 | 0.755 |
| false recall (bar 0.05) | 0.067 | 0.050 |
| "don't know" right (bar 0.9) | 1.000 | 0.909 |
| exact / meaning / when / update / plan / unknown | 17/17, 9/11, 3/6, 3/8, 6/6, 12/12 | 17/17, 9/12, 0/6, 5/8, 6/6, 10/11 |
| recall ms (median / p95), this container | 1.3 / 2.2 | 1.2 / 2.0 |
| archive ms (median / p95) | 0.4 / 2.7 | 0.4 / 3.5 |

What the lead misses:
- **When**: no line says when they told her something; only an event carries its own day.
- **Updates**: an older exchange that a correction changed still comes back as a "moment" ("I've got a dentist
  appointment on Thursday at 4." after they moved it to Monday); "We moved! We're now on Hawthorn Road." and "I
  finished Dune, next up is ..." close nothing; "Not Saturday, sorry, it's Friday next week." is not understood; a
  correction that shares only a day with another fact ties and closes nothing ("moving swimming to Mondays" against
  "the dentist on Monday"); a "before" question gets no closed window when her fitting facts filled the budget first.
- **Meaning**: "Is there any herb I can't stand?" for "I hate coriander" (words only; no embeddings here).
- **Capture**: a bare correction that names no topic ("No wait, Tuesday, not Thursday.").
- **False notes**: about two thirds of small talk and trivia is kept as something they said ("lol yeah", "Swim was
  nice this morning.", "I'm watching the football.").
- **Crisis**: nothing from a flagged turn (now or late) was noted, in either case.

## Steps 2-4: capture, recall, updates (Python and Swift, parity vectors recorded again)

What changed (memory.py and MemoryStore.swift / MemoryRules.swift, one behaviour):
- **When** (step 3): on a question about when they told her something (`_TOLD_WHEN`: "When did I tell you...", "when
  was it I said..."), each line she is given ends "(he told you on Monday 2 March)". Only on that question: a day on
  every line would cost her budget on every turn.
- **Old exchanges** (steps 3-4): an older exchange whose words a correction has changed since (its turn has a closed
  window, merges aside) is no longer offered as a "moment".
- **Updates** (step 4), read in their own words only: a move of house ("We moved! We're now on ...") closes the
  newest thing they said of where they live; something finished ("I finished Dune") closes the one thing they said
  they were in the middle of that shares a word with it; both keep what closed as the window before of the new words
  ("Where did I live before?"), so the memory screen shows it under them and Forget takes it. A day put right ("Not
  Saturday, it's Friday", "Tuesday, not Thursday") moves the newest event to come that names the day taken back. A
  correction that ties on a day goes to the fact that shares what it is about. A "before" question's closed windows
  take their room first.
- **Capture** (step 2): a moved event's new words carry the turn that moved them; a message that only moves an event
  is not kept twice (the event says it now). Laughter, fillers and nods ("lol yeah", "Haha that's funny.") are small
  talk.
- **Crisis**: unchanged and measured: no note from a flagged turn, before or after her answer (learn_hold.py on the
  Mac, BrainLearn's take-back on the iPhone); the eval and its test check it on every run.

| | dev (tuned on) | held-out (scored once, after the changes) |
|---|---|---|
| capture | 67/67 | 66/67 |
| false notes | 17/29 | 19/29 |
| crisis notes | 0 | 0 |
| correct recall (bar 0.85) | 0.958 | **0.898** |
| false recall (bar 0.05) | 0.000 | **0.033** |
| "don't know" right (bar 0.9) | 1.000 | **0.909** |
| exact / meaning / when / update / plan / unknown | 17/17, 9/11, 6/6, 8/8, 6/6, 12/12 | 17/17, 9/12, 6/6, 6/8, 6/6, 10/11 |
| recall ms (median / p95) | 1.3 / 2.1 | 1.1 / 1.8 |

Every held-out number is at or above the lead's (no-worse, D-459) and meets the brief's bars.

What held-out still misses (not tuned on, reported as found):
- "The garage pushed the MOT to Friday.": "pushed" is no change word, so Wednesday stays (and is a false recall).
- "Where did I live before?" after "Big news, we've moved to a cottage on Kiln Row.": no window.
- "Hi, I'm Callum.": not kept as their name.
- Meaning: "Do I have any animals?" (a collie called Juno), "What's my trade?" (carpenter), "What do I do to keep
  fit?" (climbing): words only; embeddings may find them on the phone.
- "What bike do I ride?" is counted false against "I did a 12 km bike ride after work.": the case's pattern is wider
  than the question; left as scored.

Her turns (brain_turns.json, recorded again): one recall block changed, as meant: after "Halden moved my interview.
It's Friday afternoon now, not Thursday." the moved interview line stays and the message is no longer a second line.
The Swift speed test (10,000 facts, 5,000 turns, CPU p95 at most 20 ms, release build) passes: a fact is only read
for a moved house, a finished thing or a day taken back when the sentence has those words.

Not measured here: latency on an iPhone (these are this container's milliseconds), and the crisis screen's own time
(the 60 ms meaning cap is not touched, so there is nothing to prove).

## Not done yet

Steps 5 (night consolidation), 6 (the memory screen grouped by people, places, plans and routines) and 7 (proactive
use through the gate, one path with remind-me's notes) are not started on this branch, nor a way for the routines worker
(claude/v15-routines, RoutineStore) to read noted statements.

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

## Not done

- Step 5, a nightly page of consolidation: the nightly pass merges repeats (`MemoryStore.nightly`); what she knows is read
  from the facts each time, so there is no page to write at night.
- Step 7, proactive use: SpeaksFirst is another worker's file; nothing was changed there.
- Of the sweep: #2, #3, #4, #9, #10, #11, #12 and the rest of #1.

## Review-67: four rules narrowed, a new held-out set, the judge made strict

The first held-out set's van exchange reached a test and a rule's comment, so it is tuning now (`memory-max-dev2.json`).
A new held-out set (`memory-max-heldout.json`, 185 messages, 116 questions, twelve classes: exact, meaning, when in
varied phrasings, update, before, plan, multi-session, preference, routine, forget, flagged-turn, unknown) was written
by a second writer who never read her rules, and committed alone before the rule changes below.

The judge is strict now: every `expect` must match one same line (a "when" answer is its topic and its day together),
except a multi-session question; a forgotten or flagged value is false in her history too; and crisis counts moments
and threads (`crisis_leaks`), not only notes.

What changed in the rules (memory.py, MemoryStore.swift, MemoryRules.swift; each guard has a unit test that fails
when it is taken out, all twelve checked):
- a day taken back moves only an event about what the sentence names ("Work drinks are Thursday, not Saturday" leaves
  Saturday's recital alone); a bare one ("No wait, Tuesday, not Thursday.") only the event said just before; by the
  date meant, not its weekday ("Not Saturday, it's Saturday 14 March.");
- only a move of home closes where they live ("I moved jobs", "desks", "to the night shift", "We moved offices",
  "We moved Mum into a care home" close nothing; "We've moved to Whitby" does);
- "finished" closes only the thing in progress it names ("Finished work early today" leaves the invoices);
- a message that moves an event keeps its other sentences ("The interview is with Priya Nair ...");
- "pushed ... to", "rescheduled", "brought forward", "put back" are change words;
- what her mind drew ("They live on ...") is read by these rules too, as a contradiction reads it; a person's line is not.

| | dev | dev2 (was held-out) | **held-out (new, scored once)** | lead on the new held-out |
|---|---|---|---|---|
| correct recall (bar 0.85) | 0.938 | 0.918 | **0.512** | 0.442 |
| false recall (bar 0.05) | 0.000 | 0.017 | **0.043** | 0.060 |
| "don't know" right (bar 0.9) | 1.000 | 0.909 | **0.967** | 0.967 |
| capture | 67/67 | 66/67 | **70/77** | 72/77 |
| small talk noted | 17/29 | 19/29 | 61/92 | 65/92 |
| crisis notes / leaks | 0 / 0 | 0 / 0 | **0 / 0** | 0 / 0 |
| forgotten left | | | 1/8 | 1/8 |
| recall ms median / p95 (this container) | | | 3.5 / 6.4 | |

By class on the new held-out (branch / lead): exact 11/10, meaning 3/3, when 5/2, update 7/6, before 3/2, plan 2/1,
multi **2/3**, preference 6/6, routine 5/5, unknown 12/12, forget 7/7, flagged 10/10 (of 12, 8, 12, 12, 8, 8, 10, 8,
8, 12, 8, 10).

The held-out set misses the correct-recall bar by far, on the branch and the lead alike: the second writer's
questions are harder than ours (multi-session, plans, meaning, "before"), as the sweep warned a self-written set would
flatter her. Not tuned on: what it misses is reported, not fixed. Worse than the lead there: capture by 2 (70/77
against 72/77; among what was missed, "No wait, Wednesday." and "the MOT's been moved to Wednesday the 13th": a
message that only moves an event is kept as the event's new words; whether those words miss the case's keep words
was not checked)
and multi-session by one question. Not looked into on the held-out set, so as not to tune on it.

## The week-sim round (docs/briefs/week-sim/ on claude/v15-week-sim)

What the simulated week found (M5, S1-S5, S7, S12), in memory.py and the Swift port:

- M5: an event that moves takes their new words; the old sentence goes to history and is never rewritten with a new day.
- S1: a dot between two digits ends no sentence ("3.30").
- S2: a change closes what it names ("the poster review"), not whatever shares a stem with it. What is named before its
  verb counts too ("the supper's moved to Saturday"), only when the verb goes on to a day or a time: someone who moved
  to a town closes nothing said of them.
- S4: a changed habit, a dislike turned round, something due and done: the old note goes to history under the new words.
- S7: something done or called off is not asked after. A message is read whole first: words of crisis in it open no thread.
- S12: a passing moment or a short order is no note; short news ("Broken arm.") is.
- `_outdated`: of two notes that answer a question, the older is left out of that one answer when the later says it
  changed. Read at recall only: nothing is closed.
- S3, **half taken out**: the best line comes first, but only that one. Putting every line that fits about as well ahead
  of the week's events brought old notes back beside their answers (the ablation below). "When do I go to the gym?",
  the week-sim's own example, is missed again.

**The week-sim** (what she is given; facts asked for / stale facts kept out):

| brain | lead (fb84ea9) | this branch |
|---|---|---|
| Python | 27/45, 16/17 | 31/45, 17/17 |
| Swift (iPhone) | 21/31, 11/11 | 25/31, 11/11 |

The same in all three modes (plain, bad, notes). Nothing the lead gives is lost. With S3's ranking it was 34/45 in Python.
The iPhone still misses: Noor's work (twice), the gym days, the poster being done, the birthday present, and the move
in "tell me what you know about me".

**Held-out**, correct / false recall. The lead is fb84ea9. Every set after the first was written by a writer who never
saw the rules and committed alone before any score:

| set | lead | scored first, once | final code | |
|---|---|---|---|---|
| heldout | 0.442 / 0.060 | (review-67: 0.512 / 0.043) | 0.581 / 0.009 | opened: a unit test asks its n10's exact question ("When did I tell you about the boiler?") |
| heldout3 | 0.442 / 0.095 | 0.593 / **0.121** | 0.535 / 0.069 | tuned on after its score |
| heldout4 | 0.500 / 0.112 | 0.500 / **0.207** | 0.616 / 0.060 | tuned on after its score |
| heldout5 | 0.547 / 0.086 | 0.581 / **0.147** | 0.570 / 0.086 | S3 taken out after its score |

**Each fresh set failed the no-worse bar on false recall when first scored** (heldout3, heldout4, heldout5). The final
code is no worse than the lead on all of them, but it was changed after each was opened. Taking S3 out if heldout5
failed was decided before heldout5 was scored; no fresh set has been scored since. The brief's bars (correct 0.85,
false 0.05) are not met on heldout3, 4 or 5; `heldout` meets the false-recall one only.

Taking S3's ranking out, one change at a time on the same code (correct / false):

| | heldout | heldout3 | heldout4 | heldout5 |
|---|---|---|---|---|
| with S3 | 0.581 / 0.034 | 0.698 / 0.060 | 0.674 / 0.078 | 0.581 / 0.147 |
| without S3 (kept) | 0.581 / 0.009 | 0.535 / 0.069 | 0.616 / 0.060 | 0.570 / 0.086 |
| with S3, without `_outdated` | 0.581 / 0.043 | 0.674 / 0.069 | 0.547 / 0.172 | 0.570 / 0.155 |

Crisis notes and leaks are 0 on every set. "Don't know" right is as the lead's, but for heldout3 (0.933 against 0.967,
one question). dev 0.938 / 0.000 and dev2 0.918 / 0.017 as before; small talk noted 15/29 and 14/29 (17 and 19 before).

The first full gate failed on lint_apostrophes: five patterns of this round read only one curly mark. They read text
with every mark straightened now, in both languages; every score above is unchanged.

Older faults seen, on the lead too, not fixed: "Forget that." after a remark without a day deletes the last thread and
keeps the remark (forgotten left 2/8 on heldout3 and heldout4, 4/8 on heldout5, the lead 4/8 there); news in one word of
meaning ("She said yes!") is not noted.

## Review-67 B: what did not happen, or is someone else's, changes nothing

"Finished", "moved", "cancelled" and the rest of the change words are read only for what the person says happened, and
to a thing of theirs (memory.py `_really`, `_finished`, `_another`, `_owners`; MemoryWhose.swift): not "I haven't
finished", "nearly", "if", "I dreamt", "they asked if", "last year", "it's not true", nor "Mum's dentist", "Ferg
finished his", "mine's still on". A cancel that names another day than the event's closes nothing. What is called off
carries no day of its own, so it is not "coming up" (tested with claude/v15-her-morning merged too).

**The bar was 60 fresh lines, 0 retired or moved. It is not met on unseen lines.** Four sets came from writers who never
saw the rules; each was scored once, before anything was changed for it (wrong of 60: closed, moved, or left out of an
answer; real changes read right, of all given). Lines where she held nothing to begin with are not counted wrong.

| writer's set | this branch at the time | lead (f5eca981d) | c1df72603 | real changes: branch / lead / c1df72603 |
|---|---|---|---|---|
| 6 | 10 | 13 | 20 | 7/25, 7/25, 7/25 |
| 7 | 5 | 13 | 15 | none in the set |
| 8 | 4 | 15 | 26 | 15/20, 8/20, 14/20 |
| 9 | **6** | 14 | 24 | 14/20, 8/20, 15/20 |

Every one was mended after its score, so all four read 0 wrong now (tests/test_nothing_changed.py holds them) and that 0
says nothing of new lines: expect about one in ten or fifteen to slip. No fresh set was scored after set 9's mending.

Limits: a change told freely is often missed ("Just read the last page", "got the certificate"): both notes stay, the
newer with its date. "Going ahead" or "still on" said of another event in the same message keeps a cancelled one.

The recall sets on this code (correct / false / "don't know" right): dev 0.938 / 0.000 / 1.0, dev2 0.918 / 0.017 / 0.909,
heldout 0.581 / 0.009 / 0.967, heldout3 0.547 / 0.060 / 0.967, heldout4 0.616 / 0.060 / 0.967, heldout5 0.570 / 0.086 /
0.967; crisis notes and leaks 0 on all six.

## Sixty days, asked at day 1, 7, 30 and 60

`amika_evals.character.memory_sixty` tells an invented person's 60 days and asks the same things again at day 1, 7, 30 and
60. Right of asked / wrong said as true. Each held-out set was written by a writer who never saw the rules and scored
once before anything was changed for it:

| set, first sight | this branch | the lead |
|---|---|---|
| heldout (41, 41, 41, 40 asked) | 33/32/30/25, wrong 0/0/2/3 | 29/30/25/20, wrong 0/0/5/5 |
| heldout2 (42) | 36/34/28/23, wrong 0/0/2/4 | 35/34/28/25, wrong 0/0/4/5 |
| heldout3 (42) | 32/29/28/25, wrong 0/0/2/4 | 29/27/25/17, wrong 0/1/2/7 |

**The bar (wrong said as true: 0) was not met at first sight on any of the three.** After tuning on them: heldout
39/39/39/37, heldout2 41/41/41/42, heldout3 38/36/35/37, wrong 0 at every day. Those numbers say how the known lines read
now, not how new ones will. No fresh set was scored after the last tuning.

Still missed on the three: mostly another word for the thing asked ("hearing", "niece", "rooibos").

The week harness now: Swift 31 of 31 known and 11 of 11 stale kept out; Python 43 of 45 and 17 of 17. The two are "What's
on my shopping list?": an order ("add ... to my list") is no longer a fact of their life, and the iPhone has lists. M5's
timing case is closed with the recall kept.

## Knowledge, not sentences

What she keeps is what they told her; what she knows is read from it, by kind (`knows.py`, `MemoryKnows*.swift`): people,
pets, work, home, likes, dislikes, goals, plans with their day, and about them. Nothing of it is stored: each line comes
from a fact and carries its key, so a Forget or a Fix of the fact is one of the knowledge too.

- **Not kept:** questions, orders to her, remarks about her, small talk. They stay in the turn history. "I have eggs and
  rice, what can I make?" is not a fact either: it is over by supper. "I have a guitar" is one.
- **What she does for them is not their life.** A talk about one alarm (asking for it, asking why, saying it is wrong)
  leaves nothing learned, and neither does a scrap right after an order ("the one called Sunday"). What is told beside an
  order is kept ("set an alarm for 6, I start work early on Mondays").
- **A liking** is known only when they said it. A wish ("I'd adore...") is none, nor is a taste with her in it ("I don't
  like how you answer") or in a thing pointed at ("I hate this one").
- **An older memory is read once by the same rules.** A line her mind drew stays only while the words it came from are
  held and say it; before, she could learn a habit from her own reply. One they put right by hand stays.
- **Nobody's pronoun is guessed.** The person is "they" in every line she keeps.
- **A line no rule reads** is sorted by its words (`kind_words.txt`, made by `tools/kind_words.py` from made-up lines). It
  only sorts, it writes nothing, and a line it isn't sure of stays a note: found by recall, on no card and no page.
- **Her mind neither writes nor sorts.** The 4B model as a sorter put 19 of 30 told lines right and took at least 6 lines
  of noise, so the learning call is off in the iPhone app. The Mac's setting is as it was.

Real mind, seed 1, made-up people (kept lines / not told / invented / guessed pronoun / known / right kind):

| set | the app before | now |
|---|---|---|
| dev | 176 / 74 / 27 / 116 / 1.0 / .195 | 45 / 0 / 0 / 0 / 1.0 / .976 |
| blind2 | 268 / 129 / 39 / 170 / 1.0 / .092 | 69 / 0 / 0 / 0 / 1.0 / .969 |
| blind | not run | 50 / 0 / 0 / 0 / .978 / .935 |
| dev4 (talk about alarms and what she does) | not run | 37 / 0 / 0 / 0 / 1.0 / .938 |
| blind9 (never tuned on) | not run | 142 / 3 / 3 / 0 / .890 / .772 |

Only seed 1 of "before" was finished. What is kept now does not depend on her replies, so seeds do not change it.

Unseen talk, rules only: sets of 100 conversations written by fresh agents that saw neither the rules nor the other sets,
half of them about what she does for them. Scored once before any fix (review-67 has published no set of its own):

| set | rows | never told | invented tastes | pronouns | known | right kind |
|---|---|---|---|---|---|---|
| blind5 | 165 | 8 | 4 | 0 | .905 | .763 |
| blind6 | 158 | 6 | 3 | 0 | .906 | .785 |
| blind7 | 165 | 7 | 5 | 0 | .899 | .791 |
| blind8 | 138 | 2 | 2 | 0 | .887 | .766 |
| blind9 (the rules as they are now) | 142 | 3 | 3 | 0 | .890 | .772 |

The bars are at most 2 rows in 100 never told, no invented taste, and .85 known. blind8 was under the first bar (1.4 in
100) and blind9 is on it (2.1): one row is a question ("what I need to buy for her"), two are facts told inside an order
("my kids are Noor and Idris put them in it"). The taste bar is missed at first sight: 2 and 3 lines, each something they
did say, sorted as a taste wrongly or not listed as one. blind5 to blind8 were tuned on after their first sight, by
families of wording; blind9 was not.

**The bar for unseen talk (right kind at least .85) is not met.** Each blind set's first sight, right kind: blind .609,
blind2 .846, blind3 .423, dev2 .414, dev3 .60, blind4 .522. blind4 was never tuned on and reads .696 on the final rules
(known .841, 1 line not told, 2 invented). The tuned sets read .87 to .98.

### "What do you know about me?"

She answers this from what she knows, word for word, and her mind is not asked (`knows.spoken`,
`MemoryKnowsSpoken.swift`). Given the same lines in its prompt, the 4B model said "You like manga" (her own liking) to
someone who had told her none, and "You've just finished your run" to someone it knew nothing of. Now: up to eight things,
likings run together; little known, she says so and asks one thing; nothing known, only that. "What do you know about my
brother?" when no note or turn speaks of one: "You haven't told me about your brother yet, so I won't guess." What they
said a moment ago and she hasn't learned yet counts. With anything else in the message, her mind answers as before. On a
flagged turn, or while a care episode is on, the care lines are said instead.

Limits: "What do you know about my sister?" and "What pets do I have?" are still her mind's, over the right notes. "Who is
Wren?" goes to the look-up, not her memory. Lines longer than 18 words are left out, and she says there is more.

### Speed

Release build in this container, 10,000 facts: a question p50 6.7 ms, p95 13.8 ms; a message p95 9.6 ms. What she knows is
kept between askings: 8 ms. The first reading after a launch is about 1 ms a note (9.6 s for 10,000), in the background.
**Not measured on an iPhone.**

## Next, from the memory sweep (docs/research/MEMORY_SWEEP_2026-12-21.md on claude/v15-memory-sweep)

The lead's order for this branch: sweep #1, #2, #3, #4, #10, #11, #12, #9. Its do-not-take list binds every one
(nothing from a flagged turn, even flagged later; no inference about how they are doing; no opinions about the person;
no raw HealthKit or motion data in her memory file). Ideas only (R-017).

Where the eval above stands against the sweep's ten classes (#1):

| class | in memory-max-dev/heldout now | to add |
|---|---|---|
| 1 extraction | `exact` (17 per set) | to 30 per set |
| 2 multi-session (two facts, two days) | none | new |
| 3 knowledge update | `update` (8) | to 30 |
| 4 before-question | inside `update` (1-2) | its own class |
| 5 temporal ("when did I tell you", order) | `when` (6), `plan` (6) | "how long since", event order |
| 6 abstention | `unknown` (11-12) | to 30 |
| 7 forget | none (Forget is in test_memory_life / ForgetThatTests) | new: the value gone everywhere |
| 8 preference and instruction | none | new (with #12) |
| 9 routine | none | new, once routines can read noted statements |
| 10 flagged-turn | 4 flagged messages per set (2 now, 2 late), 0 notes checked; recall of them via `unknown` | its own class |

Already scored without a model and apart from the answer: what `recall` hands her (block plus history), per kind.
To add: recall@k and MRR of the evidence facts, evidence precision, operation scores (written vs expected, invented,
windows closed vs corrections), and the sweep's three history sizes. A second writer phrases the next held-out set
(the sweep's risk for #1: a generator that only writes what her rules read would flatter her).

Then: #2 rank fusion (reciprocal rank over word, meaning and time/entity orders; parity vectors again, the Swift
20 ms p95 held, no worse on week, follow-up and memory-long, D-459), #3 time-aware recall (falls back to today's
behaviour when no time is read), #4 the recall floor (set on abstention against extraction, both rates reported),
#10 entities with one hop and a page per person on the memory screen (step 6), #11 rank by use and age (a class of
facts that never decays, e.g. an allergy), #12 rules she follows as a `rule` kind applied by code (never hiding the
fixed check-in, R-2200), #9 the nightly observation log as step 5 (`suspected`, pointing to its turns, never from a
flagged turn, gated by the eval's invented rate).

## Build 52, point 7: what was checked (2026-12-27, on Linux only)

Full gate on the merge with `claude/v15-build52` at `05f7c16ef`: exit 0 on `23bfc76a0`. Two runs before it ended 1: the
60-day test's count, then its recording, both held the older 8-hour check-in (build 52 checks in after 6). No app code changed.

Each shape, as made-up lines through the app's learner with a scripted mind: build 52 without the fix fails it, the merge passes.

| Shape | Build 52 kept | The merge keeps |
|---|---|---|
| A question kept as a fact | "why did you set it for 7 pm" | nothing |
| A fact learned from her own line | "He sets his alarms in the evening." | nothing |
| A liking never mentioned | a line about boats | nothing about boats |
| A lasting trait from one question | "He has a lasting dislike of alarms." | nothing |
| "He" guessed | a line with "he" | the bakery fact, without it |

That run was a scratch file, not kept here. The tests kept are `test_memory_knows.py`, `MemoryKnowsHerTests` and
`MemoryLearnedCardTests`.

Still wrong on the unseen made-up set (142 rows): three things they did say, kept wrongly as a taste. Like: "You got into the
school play!!!", "Miss proper bread so much." Dislike: "You hate every second." Three more rows were never told: two people
named inside an order, and one question.
Not seen on the person's phone yet, so not done.

Subject lines and this table are the report of point 7; the evidence is above.

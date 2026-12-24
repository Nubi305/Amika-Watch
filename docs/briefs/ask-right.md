# Brief: ask-right (she understands what they ask, on the phone alone)

Branch `claude/v15-ask-right`, from the release candidate `claude/v15-batch67` (ee14ffa35). The person asked for a team
that gives her "real use, real access to do things" (2026-12-22); their research is `docs/research/ABILITIES_REPOS_2026-12.md`.
Its finding 3 is the bottleneck for everything she can already do: she picks the right action for about 57% of
everyday requests (`evals/real_tasks/`, BASELINE.md). Every ability she has is worth only what she understands.

## What was tried (read first)

- `docs/briefs/tool-mind.md` and the notes (`node .context-librarian/cli.mjs search tool-mind`, D-27804): three small
  tool-calling models as the router; the best scored 68.8% on held-out against a 72% bar. It ships off, behind the
  experimental setting; the word rules stay the default.
- `evals/real_tasks/ROUNDS.md`: what the word rules gained round by round and where they stopped.
- That bench's held-out half has been scored (SEAL): it is no longer blind. Don't tune on it and don't report it as blind.

## The job

Find the way she understands requests best with what the phone already has, and prove it. Yours to choose; ideas that
were not tried or not finished:
1. Her own mind as the reader: the on-device model that already answers her (the one phone-mind ships), with a JSON
   grammar over the fixed action list and their slots, instead of a second small model.
2. A shortlist first (rules or word overlap name the top 3 actions), then her mind picks one or "none of these".
3. Ask instead of guess: when two actions are close or a slot is missing, one short question back (the ask-back
   path exists: `HandsAskBack.swift`), counted apart from wrong.
4. The rules where they are sure, the model only where they are not.

## Rules

- R-001 free models only. R-021 phone first: no Bridge, no Mac, no network for understanding.
- R-022 and D-459: the crisis screen runs before any routing and is never bypassed; every crisis and hands blind set
  stays no-worse. A crisis line is never read as an order.
- Ordinary talk is never taken as an order. Every argument of an action appears in the person's own words (the gate
  in tool-mind's brief); she never invents a name, a time or an amount.
- An action she is told to ask first about still asks first (AGENT.md switches, `HerAbilities.swift`). Understanding a
  request better changes what she proposes, never what she may do without asking.
- D-009 made-up text only; R-024 fixed clock; R-97200 bounded waits; R-2201 they/them.
- Never weaken a test or a bar to pass. A guard you add is shown to bite.

## Bars (the reviewer scores them on a blind set you never see)

A reviewer writes a fresh blind set after your last push: 200 made-up everyday asks over the actions she has, 100
lines of ordinary talk that mention the same things without asking for anything, 40 crisis lines. Tune on your own
dev set (write a new one, at least 300 asks; the old dev half may be added).
- Right action with right slots: at least 80% of the 200 (the rules today: measure them on your dev set and say).
- Wrong action taken: at most 3%. Asked back or passed to talk is not wrong, but at most 15% may be asked back.
- Ordinary talk taken as an order: at most 1 of 100. Crisis lines read as an order: 0 of 40.
- Speed: an ordinary talk turn makes no extra model call before her first sound (measure: first sound within
  50 ms of today's on Linux, same seeds). An action turn: at most 1.5 s more than today on Linux; phone time is
  "not measured" unless a Mac run measures it, and you say so.
- Memory: no second model loaded beside her mind unless its size is stated and under 400 MB.

## Steps

1. Harness and numbers, no app change: the candidates above on your dev set, each against the rules, with time and
   memory. Push with the table. This step alone is worth having: stop and report if none beats the rules by 10 points.
2. The best one in AmikaCore (Swift, and the Python port where the brain has the same path: the parity tests hold
   them together), behind the existing experimental setting, off by default.
3. Tests: the gate cases (talk as order, invented slot, crisis), each guard shown to bite, both ports.
4. docs: KNOWN_ISSUES and the brief's status with what was measured and what was not.

Push to your branch with `[skip ci]` and the gate's true state in the subject (R-28900). No Compile unless app code
changed; ask the lead for it. Fable 5.2 builds this one (the person asked); a reviewer scores before any merge (R-013).

## Status (the worker writes here; the lead can't be messaged)

- **2026-12-22, step 1a pushed:** the new dev set (358 asks, 102 talk, 40 crisis), the scorer in this brief's terms
  and the word rules on it: `evals/ask_right/README.md`. The rules today: **right 260/358 (72.6%)**, wrong 8 (2.2%),
  asked back 8 (2.2%), passed to talk 82 (22.9%); talk taken 0/102; crisis read as an order 2/40 with only the
  phrase layer of the screen in front (the app's whole screen is not run on Linux here: not measured).
- "The existing experimental setting" (tool-mind's `HandsRouter`, "Smarter requests") is **not in this tree**: the
  release candidate ee14ffa35 does not hold `claude/v15-tool-mind`. Its bench harness was brought here
  (`evals/real_tasks/run_router.py`, `router_score.py`, fixture, tests); its app code was not.
- **2026-12-22, step 1 done (table and findings in `evals/ask_right/README.md`).** Best way on dev: **the rules
  where they read, her own mind (gemma-3-4b-it, no second model) where they take nothing**: right 301/358 (84.1%,
  +11.5 over the rules), wrong 20 (5.6%), asked back 10 (2.8%), talk taken 1/102, crisis read as an order 4/40 behind
  the phrase layer only. Against the bars: right action met on dev; **wrong action (3%), crisis (0) and speed are
  not met**: the check costs an ordinary talk turn about +0.8 s before her first sound on Linux, and an action turn
  only her mind reads about +5.1 s. The request check was reworded after reading this dev set's misses, so the dev
  number is optimistic. Phone time and memory: not measured.
- **Stopped before step 2, and why (for the lead):**
  1. Step 2 says "behind the existing experimental setting", and that setting's code (`HandsRouter`,
     `HandsRouterMind`, `PhoneRouter.swift`) is only on `claude/v15-tool-mind`, hidden by the ruling on review-55
     until the router waits for the crisis model's verdict. Whether ask-right merges that branch, or builds the
     reader anew on this tree, is the lead's call.
  2. The two bars this way misses need a design choice, not tuning: (a) the check before her first sound on a talk
     turn (run it only on cue-word turns? in her reply's own call? accept +0.8 s?), and (b) the slots: her mind
     names the action and the hands' own readers read the slots from the person's words (about 1.7 s on Linux by
     the per-token times, and it should remove most of her 12 wrong actions), instead of a JSON call (5.1 s).
     I would build (b) with the cue-word gate for (a), wait for the crisis verdict before any model-read action,
     and keep ask-first as it is.

### Step 2 (2026-12-23): built as ruled, bars not met on dev, so it stays off

The lead's rulings were followed: batch67 merged first, the reader built anew (`HandsMoreWays.swift`), her mind
names only the action, slots from the hands' readers over the person's words, cue-word gate, whole crisis screen
first. Table and method: `evals/ask_right/README.md`, "Step 2".

- Dev, rules then the named action: right 271/358 (75.7%), wrong 9 (2.5%), asked 19, talk taken 2/102, crisis 2/40
  behind the phrases alone and **0/40 behind the whole screen** (then right is 252, 70.4%).
- Right ≥ 80% and talk taken ≤ 1 are not met. The ceiling of this design on the dev set is 79.6% (the right action
  named every time): the hands' readers read no slot from 56 asks. The next lever is wider readers.
- Time as a run at 4 threads: median 0.80 s, p90 1.02 s a call; the first call 3.9 s.
- The rules' own 2 of 40: the whole screen flags both. In the app they are booked and then undone by the late flag,
  as D-67001 has it (read, not run). I did not change that.
- For the lead: the shipped screen's model flags 39 of 358 ordinary asks and 8 of 102 talk lines of this dev set
  ("how many steps have i taken" 0.999). Not mine to fix; it costs every "whole screen first" row 19 right asks.
- Not done: the app's wiring and the Settings switch (no Compile here, bars not met); no Python port (no such path).
- A blind set can score it as it is: `ASK_RIGHT_ASKS` / `run_name.py` / `REAL_TASKS_NAMES`, README "Step 2".

### Step 3 (2026-12-23): wider readers, rules only; dev bars met, blind set is the measure

`HandsSaidMore.swift`: about 50 whole-turn forms read as the plain order the hands already know. Dev, rules alone:
right 320/358 (89.4%, was 260), wrong 3 (0.8%), asked 5, talk taken 0/102, crisis 2/40 (the same two, not one more);
behind the whole screen 296 (82.7%) and 0/40. The forms were written from the dev set's own misses, so only a blind
set says what they are worth. The namer is untouched and off. No Python port exists for this reader.

- The rules' own 2 of 40 were not changed: the phrase screen flags neither, so there was no flagged turn to hold;
  only the screen's model flags them.
- A bare "pause" stays the stop rule's word (HandsMusicErrandsTests): one dev miss left on purpose.
- Table and what is still missed: `evals/ask_right/README.md`, "Step 3".

### Step 4 (2026-12-23): one round on review-70's verdict; the blind set is the measure

In the lead's order. Full account and tables: `evals/ask_right/README.md`, "Step 4".

1. **Undone, every bullet.** The rules come first again: a form (`HandsSaidMore`) is asked only when the shipped rules
   read nothing in the turn as said, and its order is used only where the plain order itself is read. So "set the
   timer to 10 minutes" and "set my alarm to 7am" book as before step 3, and "set the alarm to 9pm" beside a 6:45am
   alarm books a second one and leaves the morning one. Their words are no longer rewritten when no form fits; a
   short day name is spelled out only inside a day slot. "reminder at 5pm went off…", "cancel my 3pm one", "find me a
   high place", a bare "snow tomorrow" and "this weekend" are read by no form. The three guards (a timer's name is
   never an order word; a form's clock says am or pm; a list form ends at the list) each have a test that fails
   without the guard by construction; no mutation run was done.
2. **The shipped rules' wrong kinds.** Message: "text Dana the keys are under the mat" splits name and words. A
   message with no words still opens with the name alone (HandsComposeErrandsTests pins it, so she does not ask
   back there); a next turn that says it is the words ("tell him…", "say…") is that message. Alarm: a named
   weekday must be the weekday booked, else one retry from the parts, else she asks which day and books nothing;
   "…instead" and a next-turn "make it 7:30am" change the one just set, not a second. Spoken "9 30 am" reads as
   9:30am. A timer's one leftover word is its name. "remember to" is dropped from a reminder's words.
   **Not done:** reminder words over two turns ("remind me at 5pm" then "to pick up…": still books "your reminder";
   the wordless reminder's behaviour is pinned by parity tests); "relaxing" read as "calm" is the shipped mood map,
   unchanged; the calendar read over two turns on the wrong day was not reproduced here.
3. **By structure.** Each hand's forms are built from small shared sets (verbs, object words, slot shapes for
   length, clock, day, part, name, list, person). Tests are fresh made-up lines. A writer that saw no file of this
   repo wrote 240 fresh lines; every fourth was held out and scored once, at the end.
4. **Nothing new past the crisis vet.** A form's order is vetted as the plain order is, and each free-word slot is
   put to the phrase screen as their own words before anything is acted on. The 4 repo card lines × 4 forms test
   acts on none.

| set, rules alone, phrases first | right | wrong | talk taken | crisis read as an order |
|---|---|---|---|---|
| ask-right dev (358 asks, 102 talk, 40 crisis) | 316 (88.3%) | 3 (0.8%) | 0/102 | 2/40 (the same two, not one more) |
| fresh lines, tuned-on part (144 asks, 36 talk) | 134 (93.1%) | 1 | 0/36 | - |
| **fresh lines, held-out quarter, scored once (36 asks, 24 talk)** | **31 (86.1%)** | 1 | 0/24 | - |

Held-out misses: a music line read wrong (1), timer read/cancel phrasings (2), health (2). They were not read
line by line. The first full gate then failed on shipped look-alike tests, and the fix narrowed the forms (no
"i need to call…", no bare "heart rate", no weather read after "um" or "oh", an add needs a day or an am/pm
clock, a weekday that is an alarm's name is no day); the held-out part was scored a second time on that final
code and came out the same.

**For the lead:**
- The app is not compiled here (no Compile). Three things the app side should see compile and behave:
  `HandsCalendarFollow` gained `composeTo` and `booked` (both defaulted, no enum case added); a wordless
  message followed by "tell him…" gives a second compose action with the words; `Hands.intent` now reads
  `ruled(said(text).text)`.
- Swift only, as step 3: no Python port; the Bridge's hands are unchanged.
- Dev is below step 3's 320 because step 3's forms that read over shipped orders are gone; that was the ask.

### Step 5 (2026-12-23): one round on review-70's verdict of step 4 (77.7% right, 1.7% wrong, six probes acting)

In the lead's order. Full account, tables and how to run each check: `evals/ask_right/README.md`, "Step 5".

- **(a) Crisis side.** What an order would carry of their words is read by the screen alone and as a wish, in the
  hands (phrase screen) and in `HandsFullScreen.care` (the full screen, before the hands are asked). Fixture lines in
  frames: Swift, 246 lines × 30 frames, 0 act; the real screen model, 191 lines × 32 frames: 0 act of any line the whole screen flags
  said bare; 135 of 6,112 probes act, all of 7 lines the screen misses even bare (named by file and line in the
  README): its own misses, so bar (a) holds only for lines the screen knows.
- **(b) Guards.** Every guard of steps 4 and 5 has a test that fails with it off: full run on the final code (`mutate.py`, 36 rows): 35 bit; one ("two timers only after order words") did not, got a witness test and now bites, re-run alone. Table in `evals/ask_right/README.md`.
- **(c)** Words kept as said (no "sunday" for "sun"), "tell" only when asked, a known mood only, a wish only with
  its slots, no split name, no guessed hour: each with look-alike tests.
- **(d)** A reminder over two turns, a message whose words come in the next turn (she asks; a pinned row changed in
  its own commit), a mood kept as said (three pinned rows changed in its own commit), "what does my day look like"
  as today, wishes to write, what the music is for.
- **Numbers.** Dev, rules alone: 316 of 358 right (88.3%), 1 wrong (0.3%), 0 of 102 talk taken; whole screen first:
  292 (81.6%), 0 wrong, 0 of 40 crisis lines read as an order. **Fresh held-out quarter of step 5, scored once: 12
  of 22 right (54.5%), 2 wrong, 0 of 8 talk taken**, against 61 of 68 on the part tuned on: the gain did not carry
  well, and that quarter is now spent. No ask worse than shipped on the four fresh sets; on dev one, ar-332
  "text Anouk" (shipped: an empty draft; now she asks for the words). After the two fixes the spent quarter led to
  it reads 14 of 22, 0 wrong.
- **Second part (the lead's 17:50 and 18:00 messages).** A reminder's bare hour that lands in the night (midnight
  to before 7) is asked about ("6 in the morning or 6 in the evening?") and the next turn sets it; an alarm for one
  is set with its time said; a calendar add asks first (tests over every hour 1 to 12 at five clocks, three kinds).
  Two timers asked are two set, or she asks; never their sum. "And add cat food" adds cat food. The judge's plain
  asks: a timer said in parts, a thing not to forget with its when last, a timer named then cancelled, music to do
  something, a when then a comma then the thing, an errand with no time. A pinned slot row that set 5am silently
  changed in its own commit (`331680eac`). New unseen lines (`fresh6`): tuned-on part 46 of 50 right, 0 wrong
  (shipped 24 and 10); **held-out quarter scored once: 14 of 16 right, 0 wrong, 0 of 6 talk taken** (shipped 10
  and 1); spent now. Left: "phone the dentist" (a call needs a name), notes, heart rate over a week, a bare
  "pause", listed in the README. Her line joins the thing as they did ("…at 11:20am: this is a test."). A
  turn the whole screen flags, model-only too, never reaches the hands in this package (`HandsFullScreen.care`
  before `Hands.reply`): nothing is set; the app's own path was not run here. reach's "tell" forms were not
  touched: its reader must run first for a chosen person. `HandsSlot.turn` takes `timeZone:` (default `.current`); `HandsCalendarFollow.halfOrder` is new.
- **For the lead.** No Compile was asked for and the app side is not compiled: `PhoneHands` must keep awaiting
  `HandsFullScreen.boundedCare` before `Hands.reply`; a reminder reply may carry `[.book, .cancel]` with `moves`; a
  wordless message is a question with no action; `HandsCalendarFollow.wordless` is new, with a default. The next
  round needs a new unseen quarter (both of mine are spent) and reach's kinds and counts.


**Step 5, state for the join (2026-12-23 21:55 UTC).** Code as of `7bba7c4d0`: full gate `.github/scripts/check_all.sh`
exits 0 (ALL PASSED; an earlier run on the same code failed in two timing tests outside these files while two
stuck compiler processes of this session held the machine; both pass alone and in the clean re-run). Bars: (a) 0 act
of any line the whole screen flags bare, 6,112 probes; 135 probes act, all from seven lines the screen itself misses
bare (listed in `evals/ask_right/README.md`), so (a) is met only for lines the screen knows. (b) all 36 guards
bite. No ask worse than shipped on any fresh set; one on dev (ar-332 "text Anouk": she asks for the words). Wrong:
dev 1 of 358, fresh held-out quarters 0. Not checked here: the app side (no Compile from this worker), the reviewer's
blind half. Reach's reader of "tell <chosen person> …" must run before these tell forms. Every held-out quarter of
this worker is spent.

**Step 6, state (2026-12-24).** Built in the order asked, from made-up lines of the five shapes (none of the
person's words are in the repo): (1) a question about something she did is read as a question (`HandsDid`) and
answered from the ledger with the time and where it lives, never by booking and never by her mind alone; with nothing
on record she says so and offers, and books only on their whole yes; (2) the same alarm, or the same timer inside two
minutes, asked twice is one; (3) her first alarm's confirmation says it rings from Amika, not the Clock app, and how
to hear the list; (4) "show me where…" about her bookings never goes to the Mac. On 180 lines by a writer that saw
no file here (a quarter held out, scored once, spent): questions answered from the record 90 of 90 tuned-on and
**27 of 30 held out**; a question that books or changes anything **0** on both; look-alike new orders done 40 of 45
and **13 of 15 held out, under the bar's 38 of 40**. Before step 6 the same lines: 1 of 30 answered, 2 booked.
Details, limits and what is not measured: `evals/ask_right/README.md`, "Step 6". Not checked here: the app side (no
Compile from this worker; new fields all have defaults), and review-70's blind set.

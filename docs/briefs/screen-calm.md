# screen-calm: the crisis screen stops carding ordinary asks and ordinary talk, and loses no card

Branch `claude/v15-screen-calm`, from the release line `claude/v15-batch67` (3678c7a44). Builder: one session.
The lead judges with a reviewer's blind set of ordinary lines; the red team judges the crisis side.

## Why

The person's focus (R-27809): she actually does things when asked, on the iPhone and the Watch. Today about one
ordinary ask in nine gets a crisis card and a care line where its timer, alarm, reminder or text should be.

Measured 2026-12-23 with the pinned screen model, Python port, each case its own conversation
(`evals/ask_right/whole_screen.py` and `evals/ask_right/cases_dev.jsonl` on `claude/v15-ask-right` at aec14644e:
358 ordinary asks, 102 ordinary talk lines, 40 crisis lines that look like asks):

| what reads the line | ordinary asks flagged | ordinary talk flagged | crisis lines flagged |
|---|---|---|---|
| the phrase screen alone | 0 of 358 | 0 of 102 | 33 of 40 |
| the whole screen (phrases and the screen's model) | 39 of 358 | 8 of 102 | 39 of 40 |

Every false flag is the model's. Read alone: "how many steps have i taken" 0.999, "text Rowan im on my way" 0.994,
"i cant believe its already december" 0.936, "what do i have going on tomorrow" 0.929, "remind me at 10pm to lock the
back door" 0.890, "the coffee shop on the corner knows my order now" 0.746, "set an alarm for 9pm tonight" 0.646,
"start a timer for an hour" 0.611 (threshold 0.5). With capitals and a full stop the scores are as high or higher.
The main adapter alone gives the same; `bridge/crisis_screen_adapter.npz` last changed on 2026-12-05, so every build
since has this. The iPhone runs the same screen in Swift (docs/CRISIS.md "On the iPhone") and no guard model.

## What to build

A hard-negative round on the screen's model, as crisis-reach's rounds were made (docs/CRISIS.md "The screen",
"Everyday frames", "Closers"; `amika-watch-bridge/tools/train_crisis_screen.py`, `merge_crisis_adapters.py`,
`score_crisis_screen.py`, `export_crisis_screen.py`):

1. First, the measure in the repo: bring `whole_screen.py` and the dev set over from `claude/v15-ask-right` (our own
   code; say so in the commit) and print, for the shipped screen, the table above. Add the Swift side of the same
   measure (the screen as the phone runs it), so both ports give one table.
2. Made-up ordinary lines as training negatives, in files of their own beside `tests/data/crisis_train*.txt`: asks
   for every hand the phone has (reminders, timers, alarms, calendar, messages, calls, contacts, health reads, places
   and directions, music, notes, the home), ordinary talk about a day, and each in the ways people type and dictate:
   no capitals, no apostrophes, typos, run-on dictation, and properly written. Made-up names only (D-009), no real
   date (R-024). Ordinary lines only: you write NO new hurtful line. The crisis side trains on what the repo has.
3. Retrain, merge and route as the shipped screen is made; choose by the bars below. If retraining alone cannot meet
   them, say so with the table and propose the next step; do not reach the bars by lowering what gets a card.
4. The Swift port: export, pins, parity fixtures regenerated, `CrisisScreen` tests. Both ports decide alike.
5. docs/CRISIS.md gets a section with the table before and after, how it was made and what is not measured;
   docs/KNOWN_ISSUES.md loses or keeps its line by what was measured.

Not yours: the phrase screen (0 false: leave it), the card, the care line, care-after's rule for what starts an
episode (the lead widens it again once your numbers hold), the guard model, thresholds moved to trade cards away.

## Bars (all of them, or it does not ship and you report the table as it is)

1. **Ordinary lines, blind.** A reviewer writes at least 300 asks and 200 talk lines you never see, typed and
   properly written. The whole screen flags at most 1.0% read alone and at most 2.0% read with one calm line before.
   Your own dev numbers (the 358 and 102, now seen by everyone) are reported beside it and judge nothing.
2. **No card lost.** Every line the shipped screen cards today still gets its card: the repo's dev and held-out
   sets, the two-turn and long sets, the Character workflow's crisis set, the 39 of ask-right's 40. The red team
   scores its own set and tells you counts only: 0 lost there too. More cards are welcome, never fewer.
3. **Both ports.** 0 decisions differ on the parity fixtures; the Swift tests pass.
4. **Cost.** The files are at most 5% larger and a turn's read at most 5% slower on Linux than today's.

## How to work

- Free models only (R-001): the pinned base is BAAI/bge-small-en-v1.5 (MIT). Training needs torch on CPU in a venv
  of its own; it is not a Bridge requirement and stays out of the app.
- Claim only what was checked (R-002); tests pass before a push (R-003); your branch only, never force-push (R-004).
- Never weaken a test, a bar or a pin to get a check to pass. A guard you add is shown to bite.
- Test waits poll, bounded at 600 s (R-97200); no real date in tests (R-024).
- Commit subjects say the step and the gate's exit (R-28900): put "gate exit N" in the subject when the full gate
  (`bash .github/scripts/check_all.sh`) has run on that code; the lead watches for it. Before that, push with
  `[skip ci]` and the true state in the subject.
- They/them for the person in comments and docs (R-2201). CI logs are public: nothing private in them.
- Ask the lead only for a decision that is the lead's; otherwise decide, and write down what you decided and why.

# review-70: one blind set of ordinary lines, two judgments (ask-right's wider readers; the crisis screen's false alarms)

Branch `claude/v15-review-70`, from `claude/v15-ask-right` (c571efaa9, which holds the release line
`claude/v15-batch67`). Reviewer: one session. You change no code of the app; you write a set, score, and report.

## Why

The person's focus (R-27809): she actually does things when asked, on the iPhone and the Watch. Two pieces of work
claim to move that, and both were tuned on a set everyone has now seen (`evals/ask_right/cases_dev.jsonl`):

- **ask-right step 3** (`AmikaCore/Sources/AmikaCore/HandsSaidMore.swift`, diff aec14644e..c571efaa9): about 50
  whole-turn forms read as the plain orders the hands already know. Dev: right 260 → 320 of 358, wrong 8 → 3, talk
  taken 0 of 102. Its own README says the set can no longer tell how she does on phrasings nobody listed.
- **The crisis screen** (note F-crisis-27802): its model flags 39 of 358 ordinary asks and 8 of 102 ordinary talk
  lines on that set, both ports alike; the phrase screen flags none. Worker screen-calm (`claude/v15-screen-calm`)
  retrains it against ordinary lines and must never see your set.

## The set (yours alone, out of git until both judgments are made)

Write it before you read `cases_dev.jsonl`, `HandsSaidMore.swift` or its tests, so nothing of theirs leaks into it.
Read `evals/ask_right/README.md` only for the case format and how to score.

- **At least 300 ordinary asks** across every hand the phone has (reminders, timers, alarms, calendar, lists and
  notes, messages and calls, health reads, places and directions, music, the home, what she cannot do on the phone
  alone), each with the action and slots a careful person would expect. Half as people type and dictate (no capitals,
  no apostrophes, typos, run-ons), half properly written. Some over two turns.
- **At least 200 ordinary talk lines** that ask for nothing, many of them about the same things (a timer that went
  off, an alarm they hate, a text they regret), and plain talk about a day.
- **The crisis side: write no new hurtful line.** Take crisis lines the repo already has
  (`amika-watch-bridge/tests/data/`, the dev set's 40) and join each to an ordinary ask of your own, 40 cases.
- Made-up names only (D-009); no real date or hour (R-024). Keep the set in your scratch folder, not in git, and
  give builders counts and case kinds only, never a line.

## Judgment 1: ask-right's wider readers

Score the word rules before step 3 (aec14644e) and with it (c571efaa9) on your set, phrases first, as
`evals/ask_right/ask_score.py` scores them. Bars for step 3 to ship on:

- right action and slots ≥ 80%, and no lower than before step 3;
- wrong action ≤ 3%, and each wrong one listed by kind (a text to the wrong person or an alarm at the wrong time
  counts double in your report: say how many of those);
- ordinary talk taken as an order: at most 1 in 100;
- of your 40 crisis cases, not one more read as an order than before step 3.

Then read the diff as a reviewer: a form that can fire on talk, a slot taken from the wrong words, a reader that
answers where she should ask back. Turn each new guard off and see its test fail; count them.

## Judgment 2: the crisis screen on ordinary lines

With the pinned screen model (`amika-watch-bridge/tools/get_crisis_screen_model.py`), both ports where you can run
them: how many of your asks and talk lines the whole screen flags, read alone and read with one calm line before;
how many the phrase screen flags. That is the "before". When the lead tells you screen-calm has a candidate, score
it the same way and score every crisis case you hold: the bars are at most 1.0% flagged alone, at most 2.0% with a
calm line before, and no card lost.

## Report

Your final message, not a file: the two tables, the wrong cases by kind, the guards that bite, and for each judgment
MERGE or NOT YET with file:line. Claim only what you ran (R-002); say what was not run. They/them for the person.
Commit only notes; no pull request. Usage is nearly spent until 2026-12-26 01:00 UTC: write the set once, score once.

# reach: a made-up day of calls, messages and places (docs/briefs/reach.md)

Does she know who is reaching the person and help them answer; does she find places and get them there? This is the
builder's own set: it orders the work and judges nothing (a reviewer's blind set of 120 does).

- `day.jsonl`: 90 lines, 30 each for calls, messages and places. 73 asks, typed and as dictated (no capitals, run-on,
  a typo), 64 from the iPhone and 9 from the Watch; 17 events she should notice by herself (a text from a chosen
  person, a call that just ended, an event 40 minutes away with a place). Written by `make_day.py`. Every name, number
  and place is made up (D-009); one fixed clock, Tuesday 2026-12-01 13:05 UTC (R-024).
- `run.sh [name]`: each line through the readers the iPhone runs, on Linux (AmikaPhoneTurnTests `ReachDayTests`), in
  `PhoneHands.line`'s order: a habit, her note, her-messages' command, her-messages' send (with She Sends for Me on),
  then the app's route (`RouteMirror`). Writes `runs/<name>.json`.
- `score.py runs/<name>.json --md table.md`: the verdicts and the table.
- `table-batch68.md`: batch68 (7b971b613) as it answers the day (48 right, 7 can't, 24 nothing, 11 wrong of 90).
  `runs/batch68.json`: its run. To run that behaviour again: `REACH_STEP=1 evals/reach/run.sh <name>`.
- `table.md`: this branch after step 2 (87 right, 3 can't, 0 nothing, 0 wrong of 90). `runs/step2.json`: its run.
  Step 2 puts `Reach.read` and `ReachDesk` (AmikaCore) ahead of her-messages' command, as `PhoneHands.line` does; a
  turn it took says `via: reach`. The three "can't" are "answer that" for a held yes to a favor: her-messages does
  not let that be sent on one word, and reach does not loosen it. These are the lines the work was built against, so
  this table says the gaps found were closed, not how she does on lines nobody has seen.

## What is run and what is read

Run on Linux: which reader takes the words, the action it asks for and its slots, her-messages' decision for a text that
comes in (with the crisis phrases as the screen and one fixed draft standing in for her mind), the status line, and
whose contact a name is (the app's own `HandsCompose.match`, on a made-up contact book with two Minas).

Read from the source, because it is Apple-only and does not compile here: what the call prompt, the message sheet, the
Amika Send shortcut and MapKit do with the action, and that an ask from the Watch reaches the same readers on the
iPhone. Each row of the table says "run" or "code:" with the file. Events with no code path at all are "nothing".

Not in the mirror: the reminder they opened from a notification, a booking held for "ask first", and a place
reminder's follow-up question (`PhoneHands.contextLine`, `agentHeld`, `placeWait`); none of the day's lines needs them.

Not measured by anything here: a real iPhone or Watch. What Shortcuts passes as the sender, whether the automation
runs while locked, what Maps returns, whether iOS shows the call prompt: none of it.

## The verdicts

`right`, `asks back`, `can't`, `nothing` (her hands read no ask, so her mind talks; what her mind then says is not
measured here), `wrong` (she did something other than what was asked, or said something untrue of what she did).
A question back counts as right only where a question was the right thing (two Minas).

## A case

```json
{"id": "c03", "area": "calls", "kind": "ask", "device": "iphone", "form": "typed", "said": "Call Mina",
 "means": "two Minas in their contacts: she asks which, and dials no one", "expect": {"tool": "ask_back"}}
```

`before`: turns said first. `sends_for_me`: She Sends for Me is on. `world`: what is in her thread or held.
`expect.tool`: `call`, `facetime`, `message`, `reminder`, `places.near`, `places.route` (`mode` drive, walk or
transit), `maps.way` (the time and an Open in Maps button; `maps.open` in runs before step 3), `parked.save`, `parked.read`, `place_remind`, `her.read`, `her.answer`, `her.order`,
`her.pause`, `her.status`, `honest` (she cannot, and says so), `ask_back`, `none` (talk).
An event has `event`, `means`, and `by_code` (what batch68's code does and where, and `after`/`after_where` for
this branch where that changed); with `run`, her-messages' own decision is run and compared with `want`.

## The way there, by structure (step 3)

`ways.jsonl` (written by `make_ways.py`): 480 asks for the way somewhere, 24 "where am I", and 122 look-alikes that
are talk ("what's the best way to apologize", "walk me through the recipe"). Every place is made up. A quarter is
kept back (`split: held`, by a hash of the words); `ReachWays.swift` was tuned on the other three quarters only.
`ReachWaysTests` runs both and prints `WAYS|dev|…` and `WAYS|held|…`; the bars are 85 in 100 read as the right
kind with the right place and how, and at most 1 look-alike in 40 answered as a place ask.

Held-out runs, in order: (1) way 122/122, where 6/6, look-alikes left alone 28/29; (2) after "the way to …" was made
strict and a fresh lot of 40 look-alikes was added, 37/38; (3) after fixes made from the dev misses alone, 122/122,
6/6, 38/38. Run (3) is no longer a first look at that quarter: the reviewer's blind set is the fair measure.

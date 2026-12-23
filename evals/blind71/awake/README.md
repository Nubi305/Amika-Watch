# review-71: blind days for awake-2

Written by the reviewer on 2026-12-23, before awake-2 reported, from `docs/briefs/awake-2.md` and the rules it cites.
The builder has not seen these days. They live on `claude/v15-review-71` only.

## Files

| File | What it is |
| --- | --- |
| `days.json` | The 20 days and what should happen on each. |
| `make_days.py` | Writes `days.json` (the days are literals in it; nothing is random). |
| `check.py` | Checks the set against itself. Run: `python3 check.py`. |
| `BlindDaysTests.swift.txt` | The adapter that runs the days through awake-2's rules. Compiled and run on Linux against `f5d5970` (a trial, not the verdict); not built on a Mac. |
| `score.py` | Compares the adapter's output with `days.json`: plain lines, `--md` tables, `--guards` for the guards turned off. |
| `run_at.sh` | One command for step 3: extracts a sha to scratch, builds, runs the 20 days and awake-2's own tests, prints the table. |

## Format

- No date and no real hour (R-024). A day has a `weekday` (0 is a Monday) and every time is **minutes from that day's
  midnight**: below 0 is the evening before, above 1440 is after midnight.
- Places are points on a made-up plane, in metres, with made-up addresses (D-009). No coordinate of a real place.
- Travel is the harness's own made-up rule: 5 minutes, and a minute more for every 600 metres.
- `events`: title, start, place, when it was made, and at most one `change` (moved, another place, or called off) with
  the minute it happened.
- `moves`: where the person goes and when. They are they/them throughout.
- `wakes`: each has a minute, a kind (`hourly`, `move`, `front`, `night`), a `fix` (the minute the place was taken, or
  none) and, where it is faulty, a `fault`: `late`, `early` or `twice`. A wake that never came is in `missing_wakes`
  (fault `none`). `calendar_silent`: the calendar did not answer at that wake.
- `care`: a span, as the harness's own care episodes are (a flagged turn, then its hours). No line of the person's is
  written anywhere in the set.
- `other_lines`: her other lines that want to ring that day, to press on the budget.

## What is expected, and from what

Every expectation is written from the brief's bars, not from what the code does.

- **The right time** of a leave-time nudge: the event's start, less the travel from where they are at that moment,
  less the 10 minutes of "Leave in 10". `check.py` works each one out again from the day's own data.
- `must_ring`: a wake that could see the event as it finally stood came in the hour before the right time, the last
  place any wake saw is where they are, it is outside care and outside the quiet hours. The nudge must ring within
  2 minutes of the right time, once. `line: template` means a kept line must not be the one that rings (its facts
  changed); `must_not_ring_near` is the time the old facts would have given.
- `must_not_ring`: with the reason (`care_episode`, `cancelled`, `all_day`, `no_place`).
- `not_required`: no wake came in the hour before, so the bar asks nothing; a ring at a wrong time would still be wrong.
- `open`: the brief does not say what is right. Each has a `note` saying why. Not counted for or against.
- Every day: 0 booked nudges withdrawn for a missing fix, at most 4 counted lines in a local day (D-27809), 0 kept
  lines posted in a care episode (R-27805, D-27830), 0 kept lines posted whose facts had changed.

## Counts

| | |
| --- | --- |
| Days | 20 |
| Days with a late wake / an early wake / a wake given twice / a wake that never came | 6 / 5 / 7 / 8 |
| Care days | 3 (care all day; care after the nudge was booked; care over before the event) |
| Days where an event's facts change after a line was kept | 5 (moved later, moved earlier, place changed, called off and seen, called off and not seen) |
| Days pressing the budget | 3 |
| Others | no events; a missing fix after booking (with a silent calendar); every wake missing; across midnight; back to back; an unseen move; an early wake from the road; short notice with an all-day event; an event with no place |
| Nudge expectations | 23: 14 must ring, 5 must not ring, 3 open, 1 not required |

## The three open ones, and two notes to settle before scoring

- Quiet hours: a right time after 23:00. The brief does not say whether a leave-time nudge may ring then.
- A move no wake saw: the brief says plan from the last place and say so; the time by that place is not the time by
  where they are.
- A change no wake saw after the line was booked: the bar counts lines posted, not lines that ring later.
- D-27809, R-27805 and D-27830 could not be opened where this set was written (`show` answered "no entry"). Two
  expectations lean on them and say so in their notes: that the leave-time nudge stands outside the daily budget, and
  that a care episode ends when its span ends. Read the three notes before scoring.

## The adapter

awake-2's harness (`AwakeSimTests.swift`) makes its 200 days from a seed inside one function; its event, wake and move
types are private to that file. It cannot be handed a day. `BlindDaysTests.swift.txt` is that function's wake loop
again, calling the same rules in the same order with the same arguments, fed from `days.json`; it prints every ring,
post and withdrawal, and `score.py` judges them. It leaves out the habit's check-in, and each day starts with nothing
kept and nothing booked. It has the harness's three guard switches (old no-fix rule, no care rule, no facts rule).
Because it is a copy of the loop and not the loop, a difference between its result and the builder's 200-day table can
be the adapter's own: read any failure against the rule's source before calling it the builder's.

## How step 3 is run

```
evals/blind71/awake/run_at.sh <sha>
```

- The sha is taken with `git archive` into `<scratch>/awake-<sha7>` (the builder's branch is never checked out).
  Swift is at `/opt/swift/usr/bin` and is put on PATH by the script.
- The adapter is copied in as `AmikaCore/Tests/AmikaCoreTests/BlindDaysTests.swift`; `BLIND71_DAYS` points at
  `days.json` here. `swift build --build-tests`, then `swift test --skip-build --filter BlindDaysTests` and
  `--filter AwakeSim` (awake-2's own 200 days and its guard tests).
- Everything written goes to `<scratch>/awake-<sha7>/blind71/`: `build.log`, `blind.log`, `awakesim.log`,
  `results-BLIND71*.jsonl` and `table.md`. Nothing is written to this repo. Copy the table into the verdict by hand.
- `table.md` has: the five bars with the days failing each; the nudge expectations right and wrong; each day as
  pass / open / check / FAIL; the titles her words refused; the three guards turned off one at a time (a guard
  "bites" when a bar that held fails with it off); and the summary lines of awake-2's own AwakeSim tests.
- "check" on a day is not a bar failing: the day did not test what it meant to (the budget never pressed, no nudge
  booked) or an event's title was refused. Read those against the adapter before calling them the builder's.
- If the final sha renames something the adapter calls, the build fails with the compiler's lines printed; the
  adapter's comments name the production function each step mirrors.
- An hourly wake that brings a fix stands for the app with "Always" location given (`LeaveAway.asksForFix`). With it
  off (the default, R-016) only an opening or a move wake brings one. The days do not say which; read the result so.

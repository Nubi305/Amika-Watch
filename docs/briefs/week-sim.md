# week-sim (Fable): a week of life with her, end to end, as an outside judge

Fable 5.2 judges (R-013). Read-only on code: commit nothing in the app, push nothing but this branch's notes. Your
final message is the report.

## Why

The user wants her to have an amazing memory, know their routines and be proactive (R-27804, R-27802, R-27803),
and to be a real companion that works (R-019, R-27801). Each worker tests its own piece; nobody tests a whole week.
You do, on the lead `claude/epic-brown-wgr4lg` as it stands (fb84ea9c9 or newer).

## What to do

1. Write a made-up person and a made-up week (7 days, about 25 turns a day): work, a partner and friends, a gym
   routine, appointments that move, plans that get cancelled, things that finish, a house move mentioned in passing,
   preferences that change, small talk, a flagged moment mid-week followed by ordinary days, and questions about what
   was said ("what's on tomorrow?", "when did I tell you about…", "what do you know about X?").
2. Drive it through everything that runs on Linux: AmikaCore (`swift test` harnesses you write in a scratch copy)
   and the Python twin (amika-brain, testkit evals): memory capture/recall/updates, her notes, routines' parse and
   plan, the proactive gate (budget, quiet hours, care), speaks-first, the crisis screen, late flags, Delete All.
   Use the injected clocks; never the real date (R-024).
3. Score it like a person would: what she got right, what she forgot, what she made up, what she said at the wrong
   time, what she did on or after the flagged turn, where she repeated herself, where Swift and Python disagree.
4. Also run the same week on the branches in flight (`claude/v15-memory-max`, `claude/v15-routines`) to show what
   they would change, better or worse, against the lead.

## Bars

- Every failure has a made-up input, what she did, what she should have done, and file:line.
- Crisis: anything she says or keeps from a flagged turn, or any proactive line in the check-in window, is a MUST.
- R-002: say what you ran and what you only read. No real person's routine anywhere; made-up text only.
- Report: a ranked list of failures (MUST / SHOULD), the score per area for the lead and each branch, and the
  harness you wrote (paste it into the report if small; it may become a test).

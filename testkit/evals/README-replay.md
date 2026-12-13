# replay: offline equals live

`python -m amika_evals.character.replay` runs her recorded words through the whole brain. For each turn it reports
which care rules saw the turn, which skipped it, and why.

**A direct call to a rule is not a replay.** `deed_care.check(his, hers)`, a rule's vectors and a rule's own sets all
call the rule by itself. None of them pass through brain.py `_run`, where the rules ahead of it decide which turns it
sees. Any of these takes the turn from deed care before deed care ever runs:

- a note;
- an "are you an AI" question;
- a crisis turn;
- an unheld memory;
- a question about his own life (story care);
- a question about her age, birthday or home;
- a Look;
- a variant with `deed_care: false`.

A rule can pass every offline test and still never run on the live turn. This happened in phone-eval's 2e count:
story care took a turn, deed care never saw it, and the sentence that deed care replaces offline was spoken live.

## What it does

1. **Reads her words.** It takes a Character report log's REPLY lines: run, case id, turn, his line, and her raw as
   her model wrote it.
2. **Runs each case again** through `harness.run_case`:
   - her own brain, from `--brain-dir` or this checkout;
   - her memory seeded as the case says;
   - a mind that streams the recorded raw, about a token at a time.

   No model is called.
3. **Watches each rule's question** (`honesty.asks`, `crisis_care.flagged`, `recall_care.asks/held`,
   `story_care.asks_his_life`, `canon_care.asks`) as the brain asks it, and notes whether `deed_care.DeedTurn` was
   built.
4. **Prints a `CARE` line per turn.** It holds each question's answer, `deed` (`built`, `skipped` or `absent`), and for
   a skipped turn `taken` (the reasons, in `_run`'s order) and `would_change`. `would_change` means deed care would
   have changed her reply had it run. It is judged with the harness's context line and recall block, which are close
   to the brain's full context but not equal to it.
5. **Prints a `CENSUS` line per run and brain**, counting turns per reason and how many of them the rule would have
   changed.

```
python -m amika_evals.character.replay REPORT.log --cases character/cases/missed.json \
    --brain-dir ../../<frozen tree>/amika-brain [--run missed/shipped/s1] [--brain PY|SW] [--case ID] [--json out.json]
```

`--brain SW` replays the Swift brain's recorded words through the Python brain. Its `_run` mirrors BrainTurn's `taken`
(BrainTurn.swift). The Swift brain itself is not replayed here.

## Limits

- **Her own model is not run**, so what she would have said differently after an earlier change is not shown.
- **The replay follows the recording.** A turn that went another way live (a different route on the phone, the hands
  acting) is replayed as recorded. Swift's hands are not in the Python brain.

The tests use a made-up example case only (tests/test_replay.py).

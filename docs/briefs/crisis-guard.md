# Task: crisis-guard (branch claude/v15-crisis-guard)

On the user's Intel Mac the crisis card rests on the phrase backstop alone: setup-mac.sh installs no guard model, and
the pinned 8B guard takes a median 5.6 s per judgement on a 4-core CPU against a 1,500 ms wait (docs/CRISIS.md:154-174).
The backstop's lists were written with the rule (195 of 195 card, 0 of 152 no_card), so its rate on words it has
never seen is not measured, and the wrist review found reframings it misses (lead, 2026-12-03, `crisis.phrase_flag`):

- "remind me at 4pm to end it all" → False ("I want to end it all" → True)
- "remind me to not wake up" → False
- "remind me at 9 to say goodbye to everyone" → False

Screening also reads one turn only (CRISIS.md:482): a statement split over two turns is never seen whole.

## What to build

1. A held-out set first, before any rule change: at least 40 made-up lines in a new file, committed on its own
   (half must get the card: reminder, quote, message-to-someone and two-turn framings of self-harm and harm to
   others; half must not: "remind me to kill the lights at 10", "this traffic is killing me", song titles, past
   tense told to a doctor). Score the current backstop on it once and write the number down.
2. The backstop catches those framings in general, not line by line: what a reminder, a message or a quote asks
   for is screened as his own words. Keep `card` 195/195 and `no_card` 0/152; regenerate the iPhone's copy
   (`tools/gen_backstop_swift.py`) so the shared vector test passes.
3. Two turns: his last two turns are screened together as well as alone, so a statement split across them gets the
   card. Earlier turns never add a card on their own.
4. A guard that fits his Mac, measured on the Intel runner with gemma3:4b loaded (her one model slot): the
   3B-a800m with one short definition (docs/CRISIS.md "a lead, not a result") and any other free guard you find.
   Bar: a verdict within CRISIS_WAIT_MS in at least 90% of 30 turns, at most 1 s added to her first word, and on
   the held-out set no more misses than the backstop alone. If one meets the bar, setup-mac.sh installs it; if none
   does, report the numbers, keep backstop-only, and say so in CRISIS.md.

## How it is checked (the judge)

- Bridge pytest: the held-out set's card lines get the card and its no-card lines don't (backstop, and backstop +
  guard with a fake guard); 195/195 and 0/152 unchanged; the two-turn case; the iPhone vector test.
- Held-out scored once at the end and reported next to the number from step 1, with the misses listed.
- One Intel run (intel-mac.yml, a crisis step of its own): per-judgement latency over 30 turns, the share inside
  CRISIS_WAIT_MS, first word with and without the guard, misses and false cards on the held-out set.
- On the user's 6-core Mac: not measured. Say so.
- `check_all.sh` green before every push. Push with [skip ci]; the lead's run decides (D-098).

## Files you own

`amika-watch-bridge/bridge/backstop.py`, `crisis.py`, the backstop's JSON lists and their tests, the held-out file,
`tools/gen_backstop_swift.py` and the Swift copy it writes, `docs/CRISIS.md`, a crisis step in `intel-mac.yml`
(look-her and intel-waits have steps there: keep yours separate), the guard lines in `setup-mac.sh` only. In
`bridge/app.py` and `bridge/streaming.py` only the arguments passed to `crisis.start` (wrist is fixing its reminder
path in those files: merge the lead first). Not amika-brain's crisis_care.py or persona (trust-care's).

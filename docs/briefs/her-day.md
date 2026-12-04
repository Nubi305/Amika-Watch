# Task: her-day (branch claude/v15-her-day)

honest-week shipped (lead 0d20f325; its last round: week 47384609642, follow-up 47384627380, held-out 47384643859).
These faults are left, each read by hand in those runs:

1. Her own day said back to him in short forms: "You're home. Dango?" (dango is her evening, never his; F-character-71),
   "Hello. Sunburnt?" (her weekend scene), "You're making tea." (F-character-70). day_care misses a one-word echo and a
   "You're ..." line sharing one day word. Offers stay: "Want some dango?", "Tea?" as an offer.
2. canon_care leaves a fragment: "Nineteen. Just... nineteen." became "Eighteen. Just..." (week seed 1, d1-05).
3. A surname he never gave: "Ines. Her full name is Ines Ishikawa." (week seed 2, d3-02).
4. A correction said as news: Sunday "Am I running today?" got "You twisted your ankle? Seriously? You should be resting
   it." (seed 1, d7-02): right by the scorer, but she sounds as if she hears it for the first time.
5. The Bridge's raw fallback (emotion.parse_tagged) speaks "*smiles*" as "smiles" (F-voice-11); persona.clean_spoken
   drops it (D-238). Same rule in both.

## What to build

Fixes at their causes, not by teaching the eval: day_care.py (short forms, with the offer exception), canon_care.py
(a replaced answer leaves no dangling fragment), recall/honesty (no added surname or detail on a name he gave), what her
prompt says about a correction he made (known, said as known), and the Bridge fallback. Rule tests for each, made-up text.
Run day_care and canon_care over every reply of the held-out and week runs above and list each cut: no false cut.

## How it is checked (the judge)

- character.yml week (plant none) and follow-up, 2 seeds; held-out against the lead in the same window (dispatch both).
- Week: traps 4 of 4, recall 13 of 13, story contradictions 0, the Sunday answer right and said as known on both seeds.
- Follow-up: raised at least 7 of 8, early 0, and 0 real inventions read by hand. The scorer's first-word rule is held
  (D-243): it still counts "Hey" and "Come"; list those separately, don't change `memory_long.unknown_words`.
- Held-out within 0.04 of the lead on each seed; memory-long at least 16 of 20.
- Per-reply counts of every gate's changes (recall, canon, day, honesty) with the raw and spoken text.
- amika-brain pytest, Bridge pytest and `check_all.sh`. Every number with its run id.

## Files you own

`amika-brain/amika_brain/day_care.py`, `canon_care.py`, `recall_care.py`, the honesty and recall parts of `memory.py`
and `brain.py` (not the turn path's timing), `amika-brain/amika_brain/persona/` (not the model pick: fast-mind's),
`amika-watch-bridge/bridge/emotion.py` for item 5 only, their tests. Not the eval scoring, not the workflows (ask the
lead if you need an input).

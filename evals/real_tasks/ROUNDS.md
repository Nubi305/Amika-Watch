# Real tasks, step 2: rounds on the dev set

Each round: one push, dev only (held-out stays sealed until the end). Numbers are `python3 score.py --set dev`, Mac
away first (the phone-first column), paired second. Talk taken, port differences and the hands / crisis sets are
reported each round; the hands talk sets, blind sets, `HandsMeansCareTests` and every crisis suite run inside the gate's
AmikaCore swift test.

| round | what | right tool (away / paired) | slots | talk taken | can't-do honest | port diffs | gate |
|---|---|---|---|---|---|---|---|
| baseline | no fix | 144/289 (50%) / 153/289 (53%) | 109/132 (83%) | 0/102 | 19/28 (68%) | 0 of 362 | 0 |
| 1 | reminders: spoken forms (both ports), untimed errand asks when | 166/289 (57%) / 175/289 (61%) | 131/154 (85%) | 0/102 | 19/28 (68%) | 0 of 362 | 0 |

## Round 1: reminders (27/42 to 41/42)

- `SpokenForms.canon` (Swift) and `bridge/spoken_forms.py` (Python), one function by vectors
  (`hands_vectors.json` `spoken_forms`): chat shorthand, one-letter typos of the hands' own order words (never an
  English word), lengths as fractions, indirect reminder openers. The crisis vet still reads the raw words.
- "remind me to <errand> …" with no time: she asks when, and the slot holds the thing for its 2 minutes (D-3605,
  a deliberate change to D-26809's "never his words"; a bare order still holds none).
- Left: t-037 "reminder 2moro 9am dentist" (verbless); t-038 "cal Nina" kept as said (the bench expects "call";
  arguable, not relabelled).

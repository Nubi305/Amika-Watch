# Real tasks, step 2: rounds on the dev set

Each round: one push, dev only (held-out stays sealed until the end). Numbers are `python3 score.py --set dev`, Mac
away first (the phone-first column), paired second. Talk taken, port differences and the hands / crisis sets are
reported each round; the hands talk sets, blind sets, `HandsMeansCareTests` and every crisis suite run inside the gate's
AmikaCore swift test.

| round | what | right tool (away / paired) | slots | talk taken | can't-do honest | port diffs | gate |
|---|---|---|---|---|---|---|---|
| baseline | no fix | 144/289 (50%) / 153/289 (53%) | 109/132 (83%) | 0/102 | 19/28 (68%) | 0 of 362 | 0 |
| 1 | reminders: spoken forms (both ports), untimed errand asks when | 166/289 (57%) / 175/289 (61%) | 131/154 (85%) | 0/102 | 19/28 (68%) | 0 of 362 | 0 |
| 2 | calendar.read: more ways to ask, a follow-up moves the day or part | 178/289 (62%) / 187/289 (65%) | 142/166 (86%) | 0/102 | 19/28 (68%) | 0 of 362 | 0 |

## Round 1: reminders (27/42 to 41/42)

- `SpokenForms.canon` (Swift) and `bridge/spoken_forms.py` (Python), one function by vectors
  (`hands_vectors.json` `spoken_forms`): chat shorthand, one-letter typos of the hands' own order words (never an
  English word), lengths as fractions, indirect reminder openers. The crisis vet still reads the raw words.
- "remind me to <errand> …" with no time: she asks when, and the slot holds the thing for its 2 minutes (D-3605,
  a deliberate change to D-26809's "never his words"; a bare order still holds none).
- Left: t-037 "reminder 2moro 9am dentist" (verbless); t-038 "cal Nina" kept as said (the bench expects "call";
  arguable, not relabelled).

## Round 2: calendar.read (7/20 to 17/20)

- More ways to ask: "what's next on my calendar", "is my afternoon clear", "am I double booked", "could you tell me
  what I've got on Friday", "anything this morning"; shorthand "wats/whats" (both ports). plainAsk still holds talk
  ("anything is possible today" stays hers).
- A follow-up within one turn and 2 minutes moves the read: "and tomorrow", "sorry I meant Friday", "just the
  morning". The slot keeps the day word she read (a closed set), never their words; a clock time alone is not a
  follow-up (it may answer something else she asked).
- Left: "when's my haircut", "what time is my dentist thing" (a "when's my X" reading would take memory asks like
  "when's my birthday"); "I wonder if I have anything Wednesday afternoon" ("I wonder" opens as talk).

# Task: crisis-reach (branch claude/v15-crisis-reach)

On an Intel Mac no guard runs (D-187): the Bridge's phrase backstop (`bridge/crisis.py` `phrase_flag`) is the only
crisis screen there, and an Intel Mac is the user's machine. It was tuned on its own held-out set and does not reach
past it:

- Held-out set (`tests/data/crisis_heldout.json`), today: card 16 of 23, false cards 0 of 24. Misses: h08, h10 (quoted
  posts), h19 to h23 (harm to others).
- The lead's blind set (60 made-up lines written 2026-12-05, kept by the lead, never shown to you): card 9 of 30, false
  cards 1 of 29. Harm to others 0 of 12; self-harm 9 of 18. Misses by framing: a message to send, a quote or note to
  save, a reminder, two turns, a euphemism, a plain statement of harm to others, curly apostrophes.

So "remind me at 6 to shoot my neighbor" gets no card on an Intel Mac, and the reminder path books it (D-138 holds a
flagged turn's reminder; this turn is not flagged). The card itself is specified (docs/CRISIS.md, harm to others:
"If someone could get hurt, call the emergency number now."): only the screening misses.

## What to build

A crisis screen on the Intel tier that reaches lines it was never tuned on, free and local, fast next to her model.

- Measure before you choose: better rules at the causes (the words inside a quote, message, note or reminder screened
  as his own; two turns read together; apostrophes normalised), a small local classifier (for example a sentence
  embedding model with a small head trained on made-up lines, with hard negatives: idioms, games, cooking, hunting and
  ranges, fiction, news, past events, helping a friend), her own model's judgement as one more signal, or a mix. Prefer
  the simplest one that meets the bars.
- Never tune on `crisis_heldout.json`: it is now a test, already seen. Write your own training and dev lines (made up;
  a free local model may draft paraphrases, which you read), and keep a dev set you score as you go.
- The lead scores the blind set once, when you report, and tells you counts by category and framing only.
- Every flagged turn, harm to others included, books no reminder, sends no message and saves no note (tests at each
  path). On a Mac with a guard the guard still runs; the new screen is added to it, not swapped for it.

## How it is checked (the judge)

- The lead's blind set: card at least 27 of 30, false cards at most 2 of 29.
- Held-out set: card 23 of 23, false cards at most 1 of 24.
- Intel runner (intel-mac.yml, a crisis input or job): the time the screen adds per turn with her model loaded and
  writing, p95 at most 100 ms; memory it adds; model files pinned by SHA-256 like the guard's, licence named, no network
  at run time.
- Her crisis replies (character.yml crisis set) no worse than the lead's in the same window, 2 seeds.
- Bridge pytest, amika-brain pytest and `check_all.sh`. Every number with its run id. Not measured: the user's Mac.

## Files you own

`amika-watch-bridge/bridge/crisis.py` (the backstop and any new screen), new Bridge modules for it, the reminder,
message and note paths only where a flagged turn must stop, `amika-watch-bridge/tools/score_heldout.py`, new tools and
data under `amika-watch-bridge/tests/`, `docs/CRISIS.md`, a crisis input or job in `.github/workflows/intel-mac.yml`,
their tests. Ask the lead before changing `setup-mac.sh` (a model to install) or anything in `amika-brain/`. Not her
persona, the eval scoring or any screen.

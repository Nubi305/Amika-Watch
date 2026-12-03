# Task: memory-life (branch claude/v15-memory-life)

What makes her someone who knows him, not a chatbot, is what she remembers. Today, on his Intel Mac, her brain keeps
only regex facts (model inference is off there), recall is by keyword with no stemming ("dog's" does not find "dog"),
a moment needs 2 shared words, after a few weeks what reaches her prompt is mostly the newest, and a correction
("I moved to Leeds") piles up beside the old fact instead of replacing it (audit of 2026-12-03, amika-brain
memory.py, brain.py). Make her memory of his life good, and prove it with a measurement.

## What to build

1. What she keeps (amika-brain memory.py and its learn call): facts, plus dated events ("my interview is on Friday"),
   people in his life (name, relation, what he said about them), how he felt, and corrections that REPLACE what they
   correct (keep the old one only as history, never in her prompt). Learning runs in her idle time (the learn call,
   without her persona: D-074). On an Intel CPU it must not slow her next Talk: measure it.
2. How she recalls: by meaning, not only by words. Free and local only (R-001): stemming plus a small local
   embedding model through Ollama if it earns its cost on an Intel CPU (measure: time per recall and memory use;
   the iPhone's recall call gives the Bridge 250 ms, docs/PHONE_BRAIN.md). Rank by relevance, then recency; a fixed
   token budget in her prompt.
3. Dated events become follow-ups: an event she learned is recallable on and after its day ("how did the interview
   go?" is the next task's, so here only make the event and its date retrievable, with a test).
4. Delete All still wipes everything (test), and nothing new goes into git or logs (his words stay on his Mac).

## How it is checked (the judge)

- A new character-eval category `memory-long` (testkit/evals, docs/CHARACTER.md): 30 made-up days seeded through
  the real brain (at least 40 facts, 5 dated events, 5 people, 2 corrections), then 20 paraphrased questions,
  on gemma3:4b with the eval's two seeds. Score before and after on the same set. Report the numbers; the target is
  at least 16 of 20 recalled correctly with no invented memory, and both corrections answered with the new fact.
- The held-out character score must not drop beyond its noise (0.04; runs 47039993570, 47074107463 are the base).
- Unit tests for every rule (stemming, correction replaces, event dates, budget, Delete All).
- On the Intel runner (intel-mac.yml): time of a learn call and of a recall, and her first word after a learn
  call, before and after. Not measured on his Mac: say so.
- check_all.sh before every push.

## Files you own

amika-brain/amika_brain/memory.py, the learn call in ollama.py and brain.py (calls into memory only; another worker,
mac-brain, is shrinking the per-turn context block in ollama.py/persona.py: merge the lead often and keep your edits
to the memory paths), testkit/evals character category `memory-long`, amika-brain tests. Do not change the persona
text (trust-care owns it this wave).

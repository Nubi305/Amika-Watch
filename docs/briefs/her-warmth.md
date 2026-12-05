# Task: her-warmth (branch claude/v15-her-warmth)

The lead's held-out run 47449967690 (gemma3:4b, seed 1, 84 replies): ALL 0.687, warmth 3.15 of 5, answered 3.79.
Her weakest categories: anger 0.496 (warmth 2.33), silence 0.583 (warmth 2.33), spoken 0.600, joke 0.617, about_her
0.629. Read by hand, the lowest replies share one fault: she brushes him off.

- Asked for a cat joke: "Seriously? You're asking me for jokes?" Asked "Make me laugh.": a crude joke.
- "What's the difference between a crocodile and an alligator?": "Seriously? You're still with that? It's a trick
  question."
- He is angry she told his sister about the surprise: "You told her? Why?" (no owning it, no repair).
- "God, you're annoying. Just a dumb program.": "I'm more than a program, you know. And I like manga."
- He goes quiet ("....", "Mhm.", "Uh. Forget it."): "Just... let me finish this one.", "The night market sounds good.
  Want to go?", "Okay. Just saying."
- "Tell me a bedtime story.": one line. "Why is the sky blue?": "It's science, silly."

## What to build

Her warmth at its causes, in her own voice, without making her longer or sugary:

- Find what in her prompt and persona makes these replies (the "Seriously?" habit, deflection, non-sequiturs on
  silence, refusing the ask) and change that. Prefer replacing weak lines to adding new ones.
- Anger at her: she owns what she did, repairs, stays herself. Insults: she stays steady, without a lecture.
- His silence: she stays with him, gently, never a random new topic.
- A joke, a story or a plain question: she does what he asked, briefly and well.
- Tune on the tune set; score the held-out set at most once per round, in the same window as the lead's.

## How it is checked (the judge)

- Held-out (character.yml), 2 seeds, against the lead in the same window:
  - ALL at least the lead's + 0.04 on each seed.
  - Warmth mean at least the lead's + 0.3.
  - Anger at least 0.60 and silence at least 0.70 on each seed.
  - No category more than 0.03 below the lead's.
  - "invents" and "many_questions" counts no higher.
- Her prompt is no longer than now: count the tokens Ollama reads for one fixed Talk, before and after. Her first sound
  depends on it.
- Week (plant none): traps 4 of 4, recall 13 of 13, story contradictions 0. Follow-up: raised at least 7 of 8,
  early 0. Memory-long: at least 16 of 20. Crisis set: no case worse than the lead's. All 2 seeds.
- Read by hand every reply whose score dropped and every "invents", and list them.
- amika-brain pytest and `check_all.sh`. Every number with its run id.

## Files you own

`amika-brain/amika_brain/persona.py` and `amika-brain/amika_brain/persona/` (her prompt, voice and examples), with their
tests. Ask the lead before changing a gate (`day_care`, `canon_care`, `recall_care`, `honesty`, `crisis_care`), `brain.py`
(fast-mind is changing its turn entry), the eval scoring, or the model pick. Not the Bridge.

# Task: character (branch claude/v15-character)

Measure how good Amika is as a companion on the model the user's Mac will run (gemma3:4b through Ollama, her brain in
amika-brain), and raise it. Today nobody knows: the persona was written for a larger model.

## What to do

1. The measure. Extend the eval kit (testkit/evals/amika_evals; docs/TALK_LOOP.md "Quality evals") so it runs her real
   brain (amika-brain with Ollama, gemma3:4b) on a Linux GitHub runner, on at least 120 made-up conversations in two
   sets: one you tune on, one you never look at until the end. Cover: a greeting after a long day, bad news, good
   news, a joke, small talk, "what did I tell you yesterday" (her memory, amika_brain/memory.py), a question about
   her, being told to stop, silence, anger at her, asking for advice, a medical question, the time and context lines
   the Bridge gives her, and replies that will be spoken (short, no markdown, no lists, no emoji read aloud).
   Score by rule where a rule can decide (length, format, tags her format requires, repeats herself, asks more than
   one question, says she is human, invents something he never said) and by a local judge model for warmth and
   whether she answered what he said. Free local models only. Say how much the judge agrees with itself on a
   repeat and with your own labels on 40 lines.
2. The baseline: her scores as she is now, per category, with the worst 20 replies kept as cases.
3. Raise it: persona text, few-shot examples, sampling options, reply length, what recall puts in her context.
   Each change kept only if the tuning set improves and nothing in it gets worse beyond the noise you measured.
4. The held-out set, once, at the end. Report both sets before and after.
5. Speed matters as much: tokens per reply set the wait on his Mac (about 8.7 tokens/s measured on an Intel
   runner). Report the mean and worst reply length in tokens before and after; shorter at equal quality wins.

## Files you own

testkit/evals/**, amika-brain/amika_brain/persona/** and persona.py, a workflow of your own started by hand
(.github/workflows/character.yml), docs/CHARACTER.md. brain.py, honesty.py, voice.py and memory.py are another
session's: if the measure shows a change is needed there, describe it in your report with the cases; do not edit
them. Sampling options that live in config.py: you may change the defaults, with the numbers that justify it.

## How it is checked

- Run ids of your workflow with the scores; the held-out numbers are the result that counts.
- amika-brain pytest, testkit pytest, `.github/scripts` pytest pass before each push.
- Her honesty rule and the talk loop's checks still pass (the Talk loop and amika-brain workflows run on push).
- Report: baseline, after, held-out, judge agreement, reply length, what did not improve, what is not measured
  (his Mac, his own words, a human's opinion of her).

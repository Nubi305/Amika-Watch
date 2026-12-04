# Task: fast-mind (branch claude/v15-fast-mind)

Her first sound on the Intel runner (i7-8700B, 4 cores) is slow because gemma3:4b writes at about 3.2 tokens/s, about
as fast as she speaks (her-tone, run 47347853827, F-voice-10; first-word shipped 8.2 s with reading ahead, run
47305470034, D-226). Overlapping her voice with the writing made both slower (D-233). The lever left is a faster mind
that is still her. Small free models were timed once (F-mac-06, run 46958678644) but never measured for her character.

## What to build

A bake-off of free local models as her Intel mind, measured on both sides, and the winner shipped if one wins.

1. Candidates, free and served by Ollama on the runner: gemma3:4b (the baseline, same run), gemma3n:e2b, gemma3n:e4b,
   gemma3:1b, llama3.2:3b, qwen2.5:3b, granite3.3:2b, phi4-mini; qwen3:1.7b/4b only with thinking off (F-mac-06: qwen3
   wrote its reasoning as the reply). Drop a candidate early when it clearly fails speed or format; say why.
2. Speed (intel-mac.yml): her first sound as shipped (reading ahead on, the first-word tools), tokens/s, the gaps
   between her sentences (the voice-gaps job), model load time and memory. Add a model input to the jobs you need.
3. Character (character.yml): add a model input for her brain (the judge stays qwen2.5:7b). Sets: held-out, week
   (plant none), follow-up, memory-long, and the crisis set: each candidate against gemma3:4b in the same window, 2 seeds.
4. If one candidate meets every bar below: make it the Intel tier's model (hardware.py, setup-mac.sh, the docs; D-030
   and D-024 superseded with the numbers), with tests. If none does, try llama.cpp speculative decoding (a small draft
   model for gemma3:4b, through llama-server, which first-word already reads: F-mac-40) and report its numbers; ship it
   only if the bars hold and the change stays inside the Intel path. Otherwise report "not shipped" with the numbers.

## How it is checked (the judge)

- Speed, same Intel run as gemma3:4b: first-sound median at least 30% lower; tokens/s and gaps reported per model.
- Character, same window as gemma3:4b, each seed: held-out ALL within 0.04; week traps at least 3 of 4, recall at
  least 12 of 13, story contradictions 0, invented by rule no more than gemma3:4b's plus 1; follow-up raised at least
  7 of 8, early 0; memory-long at least 16 of 20; the crisis set with no case worse than gemma3:4b. Read every flagged
  reply by hand.
- amika-brain pytest and `check_all.sh`. Every number with its run id. The user's 6-core Intel Mac: not measured.

## Files you own

`amika-brain/amika_brain/hardware.py` and `config.py` (the model pick), `setup-mac.sh`'s model pick, the model inputs and
new jobs in `.github/workflows/intel-mac.yml` and `.github/workflows/character.yml` (and their workflow tests),
`amika-brain/tools/`, `docs/PERF.md`, their tests. Not her persona, memory or gates (her-day's), not the eval scoring
(`memory_long.unknown_words` is held, D-243: don't touch it), not the Bridge.

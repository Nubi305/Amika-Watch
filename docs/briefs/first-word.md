# Task: first-word (branch claude/v15-first-word)

Her first sound is the companion's biggest gap on an Intel Mac. On GitHub's Intel runner (macos-15-intel, 4 vCPU,
gemma3:4b on CPU, ears base.en, Kokoro ONNX), `amika-brain/tools/first_sound.py`, medians of ears + first sound, run
47251226029 (docs/PERF.md "Reading ahead"): **13.7 s** with no reading ahead, **8.31 s** when the reading ahead finished
before he spoke, 13.0 s when he spoke into it. Spec 16.4 asks for 2.5 s. Known pieces: his ears 0.80 s; Kokoro's first
sentence 1.4 s alone and 2.4-3.3 s while the model writes (F-mac-31, run 47118876145: they share 4 cores); a one-shot
read costs about 40 ms per token on CPU, so every token of the per-Talk tail (his words, recall up to 140 tokens D-132,
the now block) is paid before her first word.

## What to build

1. **Measure the breakdown first**, on the Intel runner, per Talk: ears; tokens read after the reading ahead's cache
   and their read time; first-sentence decode (tokens, tokens/s); TTS of the first segment; anything queued between.
   Write it as a finding with the run id before changing anything.
2. **Then cut the biggest pieces.** Measured, not argued. Candidates, and anything better you find:
   - speak the first clause, not the first sentence (a short first segment to her voice as soon as it is a clause);
   - speculative decoding in llama-server with a small draft of the same family (`--model-draft`), if the setup can
     run llama-server beside or instead of Ollama's (D-178 pieces stay);
   - fewer per-Talk tokens before her first word (move what doesn't depend on his words into the reading ahead,
     read ahead the recall for the topic in play, a smaller tail);
   - CPU split between her model and her voice while both run (thread counts).
3. A presence clip already fills the silence (docs/PRESENCE.md); that is not this task: her real first word is.

## How it is checked (the judge)

- Intel runner, `first_sound.py`, 8 Talks per case, 2 runs: "finished before he spoke" median **at most 5.0 s** (aim
  4.0 s), "none" median at most 11.0 s, "he spoke into it" not above "none". Give each case's spread.
- Character held-out (character.yml, ubuntu) within 0.04 of the shipped 0.722/0.714 (run 47180643780, F-character-29),
  2 seeds; crisis and honesty repairs unchanged (their pytest).
- amika-brain and Bridge pytest for every change; `check_all.sh` green.

## Files you own

`amika-brain/amika_brain/ollama.py`, the turn path and segmenting in `amika-brain/amika_brain/brain.py` and
`persona.py` (`SegmentStream`, the tail order), `amika-brain/tools/first_sound.py`, `tools/llama_log.py`, the setup of
llama-server/Ollama in `setup-mac.sh` and `intel-mac.yml`'s first-sound step, their tests, and the first-sound lines of
docs/PERF.md. Not the voice files (`voice.py`, `onnx_voice.py`, `genie_voice.py`: her-tone's): a thread-count change
there goes through the lead. Not `memory.py` (follow-up's), not the Bridge interruption code (barge-in's).

## Working rules

- Base: the lead branch `claude/epic-brown-wgr4lg`. Merge it into yours before you report and whenever the lead says it moved.
- Push with `[skip ci]`; never dispatch ci.yml (D-098, R-011): the lead's deciding run compiles and tests the Swift. Run
  `.github/scripts/check_all.sh` and push only on its own exit code 0 (R-003); `python3 .github/scripts/check_guards.py`
  catches the two Swift errors a Linux parse misses (F-ci-55, F-ci-64).
- Don't push while your own macOS or Intel run is in progress (R-010: a push cancels it). At most one run of yours in
  flight at a time.
- Free models only (R-001). Test data is made up: never the user's name, details, her likeness or her voice files (D-009, D-32).
- Every number you report carries its run id; what you didn't measure, say "not measured" (R-002). The user's 6-core
  Intel Mac and real devices are not measured unless the user runs it.
- Files outside "Files you own": ask the lead first (send_message to "@parent"). Report to the lead with send_message when
  the bars are met or you have used the moves a top expert would try: numbers, run ids, what is not measured, branch head.

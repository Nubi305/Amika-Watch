# Task: readahead (branch claude/v15-readahead)

Her model reads ahead of his next words in the quiet after her reply (D-100, `OllamaMind.preread`, amika-brain
`brain.py` `_read_ahead`). On the Intel runner it pays off when it finishes and costs when he speaks into it
(run 47172521947, lead b49bd711, gemma3:4b on CPU, `tools/first_sound.py`, 8 Talks per case, medians, ears + first
sound):

- no reading ahead 12.9 s; reading ahead finished before he spoke 8.53 s (4.37 s sooner);
- a Talk 2 s into it 14.27 s (1.37 s later than none). There her ears took 6.61 s (0.78 s otherwise) although the
  reading ahead's request was closed at 2.19 s ("its time").

The likely cause, not established: closing the HTTP request does not stop llama-server's work on the batch under
way (the read-ahead reads about 190-250 tokens, one batch at Ollama's default size), so his speech-to-text shares
the CPU with it until it ends. F-mac-brain-01 and F-mac-brain-02 have the numbers.

## What to build

1. Settle the cause first, from what is already recorded: run 47172521947's first-sound step prints llama-server's
   per-call reading (`tools/llama_log.py`): compare each stopped call's tokens read and read time with "its time".
   Write the finding with the run id, whatever it shows.
2. Make a stop land fast: his voice being heard ends the reading ahead within about half a second of the CPU, not
   at the end of the batch. Candidates, measured, not argued: read ahead in prefix pieces of N tokens (separate
   requests; llama-server's prefix cache keeps what was read, as the reading ahead already relies on), stopping
   between pieces; a smaller batch (in Ollama a load option: a different value reloads the model, and it applies to
   every call, so measure her persona read and her first word too); anything better you find. Say what each piece
   costs.
3. Report when the reading ahead starts relative to the end of her last audio in a Talk, and whether it already runs
   while the Watch is still playing her voice.

## How it is checked (the judge)

- amika-brain pytest with a fake Ollama: a stop lands between pieces; the reading ahead still reads the guarded
  context (D-101); a Talk, his voice or a wipe still ends it. `check_all.sh` green before every push.
- Intel runner (intel-mac.yml dispatched on your branch, `models=gemma3:4b`; its first-sound step), same 4 rounds:
  - during: ears + first sound median not above the same run's "none";
  - before: at least 3.5 s sooner than "none";
  - "none" within 1 s of 12.9 s; later turns' first word in the brain table not slower than 4.9 s + 0.5 s.
  Report every case's numbers, met or not. 8 Talks per case is small: give the spread, and run twice if a bar is
  close.
- The user's 6-core Mac: not measured. Say so.

## Files you own

`amika-brain/amika_brain/ollama.py` (preread and its client), the reading-ahead part of `amika-brain/amika_brain/brain.py`
(`_read_ahead`, `_stop_preread`, `_preread_later`, `activity`), `amika-brain/tools/first_sound.py`, `tools/llama_log.py`,
their tests, and the reading-ahead lines of `docs/PERF.md`. Not the persona, `memory.py`, `context_guard.py` or the learn
call (trust-care and memory-life areas). A first-sound step change in `intel-mac.yml` is yours; other steps are not.

## Working rules

Push with [skip ci]; never dispatch ci.yml (D-098, R-011). Don't push while your own Intel run is in progress (R-010:
a push cancels it). Report to the lead with send_message (session "@parent") when the bars are met or you have used
the moves an expert would try: the numbers, the run ids, what is not measured, your branch head.

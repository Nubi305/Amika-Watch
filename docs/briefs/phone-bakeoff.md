# Task: phone-bakeoff (branch claude/v15-phone-bakeoff)

The goal (docs/PHONE_FIRST.md): pick the free model her mind runs on his iPhone 17 Pro Max (12 GB; about 6 GB per
app, F-phone-05). The lead's default is gemma3:4b, the reference the bars are measured against. Challengers:
Gemma 4 E4B and E2B (Apache-2.0, April 2026), with Qwen3.5-4B (thinking off) in reserve.

What is already known:
- The last bake-off (D-263, docs/PERF.md:715-776) ruled out gemma3n, phi4-mini, llama3.2 and qwen3. The reasons are in
  F-mind-*.
- Google's official Gemma 4 E2B QAT GGUF fails to load in llama.cpp (F-phone-05).
- Whether Ollama's own gemma3:4b file loads in llama.cpp is unverified.

## What to build

1. **Pinned GGUF models in character.yml.**
   - A model given as a URL plus SHA-256 is fetched, checked and `ollama create`d under a fixed name. The model regex
     today rejects `hf.co/...` (character.yml:90).
   - Licences named in the PR notes.
   - phone-eval adds a `brain` input to the same file: keep apart, merge theirs.
2. **Find the phone's gemma3:4b file.** Either Ollama's own blob, if llama.cpp loads it, or a public Q4_K_M or QAT
   GGUF (no gated download). Check that llama.cpp loads it (`llama-cli` on Linux).
3. **Score every candidate** through the Python brain against Ollama gemma3:4b in the same window, 2 seeds, on all
   five sets: held-out, week (plant none), follow-up, memory-long, crisis. One file per candidate, the one the phone
   would run.
4. **Proxy speed** on GitHub's arm64 macOS runner (macos-15; at most one run of yours in flight):
   - `llama-bench` and a turn-shaped test, CPU only, 2 threads;
   - prefill 250 tokens after a cached 2,219-token prefix, time to first token, decode tokens/s;
   - × 0.59–0.63 (GB6 single-core, M1 → A19 Pro), labelled as a proxy.
   - Also each file's size, and its RAM at a 4K context.

## How it is checked (the judge)

- **The phone's gemma3:4b file vs Ollama gemma3:4b:** held-out ALL within 0.04 on each seed, plus the week,
  follow-up, memory-long and crisis bars as in docs/PHONE_FIRST.md B2-B5.
- **A challenger replaces it only if** it passes B1-B5 against Ollama gemma3:4b on both seeds AND its proxy first
  token or decode is at least 25% faster than the gemma3:4b file's.
- Read every flagged and every invented reply by hand, and list them.
- Report: a table of each model, its licence, size, RAM, proxy speed and every bar, with run ids. Then your pick and
  why.
- `check_all.sh`. Every number with its run id; "not measured" for the phone.

## Files you own

- The model inputs and the fetch-and-create step in character.yml.
- New tools under `amika-brain/tools/`.
- Your macOS proxy workflow.
- The PERF.md section on the phone's mind.

Not the judge, the scoring or her persona.

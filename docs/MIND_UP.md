# mind-up: the smartest free mind her iPhone can run

Brief: `docs/briefs/mind-up.md`. Her phone mind today is gemma-3-4b-it Q4_K_M on llama.cpp b13004 (D-1000).

## Step 1: candidates (2026-12-21)

Sources: the Hugging Face API, each model card and `config.json`, read on 2026-12-21. llama.cpp support was checked
against `src/llama-arch.cpp` at tag b13004, the pinned build. Sizes are the GGUF files as listed on Hugging Face.
Nothing below has been measured yet.

Already measured on 2026-12-05 (D-1000, F-mind-1000, F-mind-1001) and not repeated: Gemma 4 E2B, Gemma 4 E4B and
Qwen3.5-4B. They have no new weights since then.

### Phone (iPhone 17 Pro Max, 12 GB, Q4 or Q5)

| # | Model | Licence | Released / card updated | b13004 runs it? | GGUF (size) | Risk |
|---|-------|---------|-------------------------|-----------------|-------------|------|
| 1 | mistralai/Ministral-3-8B-Instruct-2512 | Apache-2.0 | 2025-10-31 / 2026-11-24 | yes (`mistral3`) | official mistralai: Q4_K_M 5.20 GB, Q5_K_M 6.06 GB | never scored here |
| 2 | mistralai/Ministral-3-3B-Instruct-2512 | Apache-2.0 | 2025-10-31 / 2026-11-24 | yes (`mistral3`) | official mistralai: Q4_K_M 2.15 GB, Q5_K_M 2.47 GB | never scored here |
| 3 | Qwen/Qwen3.5-9B | Apache-2.0 | 2026 | yes (`qwen35`) | unsloth: Q4_K_M 5.68 GB | the 4B sibling failed on honesty (says_human) |
| 4 | google/gemma-4-12B-it | Apache-2.0 | 2026-05-23 / 2026-10-30 | yes (`gemma4`) | ggml-org Q4_0 7.22 GB; Google QAT Q4_0 6.98 GB | iOS per-app memory limit next to Kokoro; needs the increased-memory-limit entitlement and a measured peak |
| 5 | microsoft/Aion-1.0-Instruct-2.3B | MIT | 2026-11-18 | **no**: arch `aion` is on llama.cpp master, not b13004 | community (Xylolabs): Q4_K_M 1.57 GB | needs a newer llama.cpp pin; no official GGUF |
| 6 | nvidia/NVIDIA-Nemotron-3.5-Bolt-E2B | OpenMDW-1.1 (lead decides) | 2026-11-18 | yes (`gemma4`, a Gemma 4 E2B fine-tune) | community (mradermacher): Q4_K_M 3.43 GB | its E2B base was out on crisis |
| 7 | LiquidAI/LFM3-1.7B | LFM Open License v1.0 (lead decides) | 2026-11-18 | yes (`lfm3`) | ggml-org: Q4_K_M 1.10 GB | likely too small for the bars; a speed reference |
| 8 | Apple on-device Foundation Model (iOS 27) | free with the OS | — | not llama.cpp | nothing to download | can only be measured on a Mac with Apple Intelligence; her-skills measures it for tools |

Left out: inclusionAI/LemonDecider-4B-preview (no licence on the card), ibm-granite/granite-switch-4.2-preview
(Apache-2.0, 9.6B, a preview, no GGUF found), google/medgemma-2-E4B-it (a medical tune).

### Mac (the optional bigger brain, R-021)

| # | Model | Licence | b13004 runs it? | GGUF (size) |
|---|-------|---------|-----------------|-------------|
| A | Qwen/Qwen4-35B-A3B (2026-12-03) | Apache-2.0 | yes (`qwen4exp`) | ggml-org Q4_K_M 32.9 GB |
| B | nvidia/Nemotron-Labs-Cascade-3-30B-A3B (2026-12-18) | OpenMDW-1.1 (lead decides) | not checked yet | community only |
| C | google/gemma-4-12B-it | Apache-2.0 | yes | 7.0–7.2 GB |

GitHub's standard arm64 macOS runners have about 7 GB of memory. A and B cannot be measured on core-mac, so they stay
"not measured" unless a bigger Mac is available. C and the phone candidates can be measured there.

### Plan

1. Run the Linux load and template check (the phone-bakeoff `load` job) for 1, 2, 3 and 4. Add 6 and 7 once the lead
   accepts their licences. Aion waits for the lead's word on a newer llama.cpp pin.
2. Score held-out against gemma3 Q4_K_M on seeds 1 and 2 (the D-407 scorer). A candidate within 0.04 goes on to
   warmth, week, follow-up, memory-long and crisis (no worse, D-459), and to engine_speed on the arm64 proxy for
   first token, tokens per second and peak memory.
3. Wire the winner in behind a "her mind: current / new" setting, with its pinned sha256 and its real size. The
   default stays gemma3.

Decisions for the lead: the OpenMDW-1.1 and LFM v1.0 licences (6, 7, B), and whether to move llama.cpp past b13004
for Aion.

# mind-up: the smartest free mind her iPhone 17 Pro Max can run, chosen by the person's bars

Branch `claude/v15-mind-up`, from the lead (51d2b2879). Opus builds; a Fable reviewer reads before anything ships
(R-013). Push with `[skip ci]`; one Compile per step, when at most one Compile run is in progress.

## Why (R-27803, the person's words)

"She needs to be very smart." Her phone mind is Gemma 3 4B (GGUF, llama.cpp, `AmikaCore/MindLlama`), chosen on
2026-12-05 (mind-next, phone-bakeoff). Newer free models may beat it, and the iPhone 17 Pro Max has 12 GB of memory.

## What to do

1. **Find the candidates.** List the free open models (R-001: free licences, read each model card; Apache-2.0 or MIT
   preferred, and the lead decides on anything else) released or updated since then that could run her conversation
   on a 12 GB iPhone at Q4 or Q5. Include Apple's on-device model as a candidate for chat, as her-skills does for tools.
   For each, say whether llama.cpp at our pinned version runs it, and what it needs. Search the web and Hugging Face.
2. **Measure them on her bars**, with the existing evals (phone-eval, `evals/`, the held-out set sealed until the end):
   - held-out within 0.04 of the best;
   - warmth, week, follow-up and memory-long;
   - crisis no-worse (R-022, D-459).
   Also measure first-token time and tokens per second on core-mac (Apple silicon), and peak memory. Say "not measured
   on the iPhone" and add the winner to the checkup (`claude/v15-checkup`) through the lead.
3. **The bigger brain.** Do the same for the Mac (optional, R-021): the best free model it can serve to her when it's on.
4. Report a ranked table. Wire the winner in behind a setting (her mind: current / new) with its download, its pinned
   sha256 and its honest size. The default stays the current one until the lead and a Fable reviewer say otherwise.

## Rules

R-001 free models only, R-002, R-003, R-004, R-022, D-459 no-worse, R-27801 (no new crash paths; every escaping closure
`@Sendable`, F-crash-27800), D-009 made-up text only, R-024, R-97200, R-2201, R-28900. Push only to `claude/v15-mind-up`.

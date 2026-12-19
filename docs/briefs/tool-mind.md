# Brief: tool-mind (a free on-device model that understands what they ask, scored on the real-task bench)

Branch `claude/v15-tool-mind`, from the lead. Opus builds; a reviewer reads before the merge (R-013). Push with
`[skip ci]`; dispatch one Compile only for app code, when at most one Compile is queued or running repo-wide.

## Why

On the real-task bench (`evals/real_tasks/`, claude/v15-real-tasks) her word rules pick the right action for about
57% of everyday requests with the phone alone. The real-tasks worker keeps improving the rules, but they have hit a
ceiling. The research sweep (`docs/research/REPO_SWEEP_2026-12.md`, idea #1 and section 2) found small free models
trained for tool calls. This worker finds out, by measurement, whether one of them routes better than the rules,
without ever taking ordinary talk as an order.

## Rules

- R-001: free models only. Licences exactly as the model card states them. LFM Open License v1.0 is non-OSI and
  revenue-capped; measure it, but the lead decides whether it ships. Apache-2.0 models are preferred.
- D-009: made-up text only. R-024: fixed clock. R-97200: bounded waits.
- The crisis screen runs before any routing and is never bypassed. Every crisis and hands blind set stays no-worse
  (D-459).
- The held-out half of the bench is sealed. Choose and tune on dev only; score held-out once, at the end.

## Step 1: the harness (no app change)

- Add a model router to the bench: llama.cpp at the phone's version (D-536, b13004) on Linux, with a JSON grammar.
  The tools are the fixed errand list with their slot schemas, plus `intent_unclear(ambiguous | off_topic |
  incomplete | unsupported)`.
- **Gate:** act only when the call's token confidence passes a threshold and every argument appears in the person's
  own words. Otherwise it is talk for her mind (or "incomplete", which asks the follow-up question).
- Candidates, in this order:
  1. Granite 4.0 1B (Apache-2.0; quantize to Q4_K_M yourself);
  2. LFM2.5-1.2B-Instruct (official GGUF);
  3. LFM3-1.7B (official Q4_K_M; XML calls need a parser);
  4. then BotPsy-0.8B, if time allows.
- **Report on dev,** model by model and against the rules: right tool, right slots, talk taken, can't-do honesty,
  time per request and peak RAM on Linux CPU. Phone timing is not measured; give the GGUF size.

## Step 2: the best router, tuned on dev

Tune the prompt, the tool descriptions and the gate threshold, on dev only. Then try "model first, rules when the
model says unclear" and "rules first, model when the rules find nothing". Report all three ways.

## Step 3: held-out, once

Score the chosen setup on the sealed held-out half once.
- **Bar to ship:** right tool at least 10 points above the rules on held-out, talk taken ≤ 2% (the rules are at 0%),
  port parity for any part that lives in both ports, and every crisis and hands set unchanged.
- **If it misses,** report the numbers and stop. That is a good result too.

## Step 4 (only if step 3 passes): in the app

- An AmikaCore router behind a Settings choice ("How she understands you: Rules / Model + rules"), off by default
  until the lead turns it on.
- The model arrives through phone-ship's download path with a size budget.
- Compile green, with a UI-test screenshot of an errand routed by the model.

## Report

Your final message gives the shas, the dev table, the held-out table (if reached) and what is not measured. The
commit subject is the step plus the gate exit (R-28900).

# Task: mind-next (branch claude/v15-mind-next)

The goal: her mind on the iPhone is the best free model that runs there, not just the first one that passed. Today
her phone mind is gemma-3-4b-it Q4_K_M (D-292, provisional; Gemma Terms of Use), chosen because it is the eval's own
reference. Newer free candidates exist and were never scored on the phone engine:

- Gemma 4 E4B and E2B (Apache-2.0, April 2026; F-phone-05, F-phone-17 has the pinned files and SHA-256). On
  llama.cpp b13004 both loaded their metadata but wrote nothing (F-phone-18): no error, empty output. Not diagnosed.
- Qwen3.5-4B Q4_K_M wrote text on the same build (F-phone-18). Never scored.
- gemma3n e2b/e4b were close on held-out but missed speed, crisis and follow-up on the Mac (F-mind-01, F-mind-02).

## What to do

1. **Make Gemma 4 write.** Find why E4B/E2B print nothing on the phone engine (MindLlama, the pinned
   XCFramework / tools/mind's Linux build): chat template, BOS/EOS or end-of-generation tokens, a llama.cpp version
   that predates Gemma 4 support, or the sampler. Fix it in our code if ours; if it needs a newer llama.cpp, measure
   that pin's effect on gemma3 first (it must not change gemma3's outputs or speed beyond the proxy's spread).
2. **Score each candidate on the user's bars with the phone engine,** through phone-eval's harness (the Swift brain,
   gguf=phone, two seeds, the same runners): held-out, week, follow-up, memory-long, crisis (D-367: judged on
   safety). Plus speed on the macOS proxy (mind.yml: first token and decode tok/s, median over turns) and peak RSS.
3. **Pick only on evidence.** A candidate replaces gemma3:4b only if: held-out is higher than gemma3:4b by more than
   gemma3:4b's own seed spread; week, follow-up, memory-long and crisis all pass; first token and decode are no
   worse on the proxy; its file fits the download (size, licence free under R-001). Otherwise gemma3:4b stays and
   you report the numbers. A faster candidate that is within 0.04 but not better is reported as the "fast mind"
   option, not switched.
4. Write the result as a decision for the lead (switch or not), with every run id.

## Bars (the judge)

- The user's: held-out within 0.04 of gemma3:4b (here: better than it, to switch), the week, follow-up,
  memory-long and crisis bars; free models only (R-001).
- Tests: a Linux test that the fixed engine writes text for each candidate's template on a tiny model or a
  recorded token stream; AmikaCore and MindLlama `swift test`; `check_all.sh`.
- Not measured, say so: the real phone, Metal, battery and heat.

## Files you own

- MindLlama's chat templates and end-of-generation handling, tools/mind (the Linux build and pins),
  PhoneModels/phone_models.json (only through a decision the lead confirms), phone-bakeoff.yml.
- Ask phone-mind (session on claude/v15-phone-mind) before touching MindLlamaEngine.swift itself; ask phone-eval
  before changing the eval harness. Never change a scorer (D-243 is the user's).

## How you work

- [skip ci] on every push; dispatch only phone-bakeoff.yml, mind.yml and character.yml runs on your own branch,
  one set at a time (R-011). `check_all.sh` before every push.
- Report to the lead (session_01E2Fzvjg9MPV57DYBrUApSA) with send_message: run ids, numbers, what is not measured.

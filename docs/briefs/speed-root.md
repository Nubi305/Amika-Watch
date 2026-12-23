# speed-root (Fable): why her words come at a quarter of the speed the same machine can write them

Branch `claude/v15-speed-root`, from `claude/v15-batch68` (7b971b613). One session: find the cause with evidence
first, then fix what is proven. A reviewer the lead starts checks the fix.

## Why

The person waits on her. On GitHub's Macs the app took 56.9 s to her first reply in setup (limit 30 s), and in the
texting journeys 24 of 50 turns ran over 30 s in the last full rehearsal. Reading was fixed where it was a bug
(D-27835, D-27836). What is not explained (F-general-27800): release-gate read two texting turns of rehearsal
51255795556 and found the app writing about 10 tokens a second where those Macs write 44 to 47 alone; crash-storm saw
the same Mac read 83 tokens a second before the cases and 393 after. A four-times gap in writing is the largest speed
fault we know of and nobody has looked for its cause.

## Find the cause (evidence before any fix)

1. **On Linux, with the real engine** (`AmikaCore/MindLlama`, llama.cpp as pinned; the suite is
   `cd AmikaCore/MindLlama && swift build --build-tests && swift test --skip-build`): measure tokens a second for the
   same prompt and the same sampling (a) from the engine alone, (b) through `MindGovernor.reply`, (c) through the
   whole turn as the phone runs it (`BrainTurn`, the stream callbacks, the repairs and checks that run on streamed
   text, the learn call beside it). Report the three numbers and where the time goes between them. Look hard for work
   done per token that grows with the reply so far (a repair, a check or a split run over the whole reply on every
   token), for locks held across a token, and for the thread count the policy gives the engine against the cores there.
2. **In the app's code, by reading** (it does not compile on Linux): what the main thread does per token
   (`AmikaPhone/Services/PhoneHerMind.swift`, `PhonePocket.swift`, the chat views' streaming path, the mouth and voice
   that follow her words, the crisis screen on streamed text). Name each per-token cost with file and line.
3. **What a Mac must print to settle it:** add stage marks (`TurnStages`) that a Release probe prints per turn:
   tokens written, the engine's own write time, the time between tokens seen by the app, main-thread time per token,
   threads used, cores. The lead runs one probe; you say which lines to read.

## Fix what is proven

One fix per commit, each with the number before and after on Linux and a test that fails without it. Her words are the
same words (the same tokens for the same seed): pin that. The crisis screen still reads every word before it is shown or
spoken, and no card comes later than today (R-022). Stop still stops within the time it does today.

## Bars

- The cause of the gap named, with numbers that add up to it, or an honest "not found on Linux: the Mac probe must show
  X" with the marks in place.
- On Linux, the whole turn writes at least 90% of the engine's own tokens a second on the same prompt.
- No test weakened; a guard you add is shown to bite; the full gate (`.github/scripts/check_all.sh`) exits 0.

## Rules for this work

Free models only (R-001). Claim only what was measured, and say on what machine (R-002). No Compile or Stability request
from you: the lead dispatches one. Commit and push after each step, `[skip ci]`, the honest gate state in the subject.
No real date in a test (R-024); waits poll (R-97200).

## Not yours

The prime and load-ahead (D-27832, D-27836: on batch68, read them, do not redo them), the model choice (mind-up), the
crisis screen's rules.

## Reply once, with

The three numbers, the causes ranked by seconds won, each fix with before and after, the sha, the marks a Mac probe
must read, and what is not measured (an iPhone's GPU is not measured until someone holds one).

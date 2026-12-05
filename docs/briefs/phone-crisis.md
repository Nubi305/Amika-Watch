# Task: phone-crisis (crisis-reach, round 2; branch claude/v15-crisis-reach)

The goal (docs/PHONE_FIRST.md): crisis screening runs on his iPhone with no Mac, with no regression from the Mac's.
Your round 1 built the Intel screen: bge-small-en-v1.5 (MIT) with a LoRA head in numpy, scored on held-out and blind.
On the phone the only screen today is the phrase backstop (`AmikaCore CrisisBackstop.swift`). It scores 9 of 30 on
the blind set, and 0 of 12 on harm to others.

## What to build

1. **Your screen in Swift, in AmikaCore:**
   - the LoRA merged into the weights;
   - bge-small's WordPiece tokenizer;
   - the forward pass with Accelerate on Apple platforms, and plain Swift on Linux for the tests. Core ML on the CPU
     is fine if you prove it equal.
   - CPU only: the Neural Engine in the background needs an iOS 27 entitlement (F-phone-01).
   - Pinned by SHA-256.
2. **The same decision rule as the Bridge's,** run beside the phrase backstop exactly as the Mac runs them.
3. **A flagged turn on the phone path books no reminder, sends no message and saves no note.** Work with phone-hands:
   they port the reminders.
4. **Size:** weights int8 or fp16 if the decisions stay identical. Otherwise fp32.

## How it is checked (the judge)

- **Identical card decisions** to your Python screen on every line of held-out, your dev sets and the lead's blind
  set. The lead scores blind once and tells you counts only. Probabilities within 0.02.
- **Speed:** p95 ≤ 50 ms per turn on GitHub's arm64 macOS runner CPU, labelled a proxy. Not measured on the phone.
- **Offline and in the background:** no network at run time (test); CPU compute only.
- Size reported.
- AmikaCore `swift test` on Linux, Bridge pytest, `check_all.sh`, `check_guards.py`.

## Files you own

- New AmikaCore `CrisisScreen*.swift` with tests and vectors.
- The exported weights and your export tool.
- docs/CRISIS.md's phone section.

Not `CrisisBackstop.swift`'s generated rules.

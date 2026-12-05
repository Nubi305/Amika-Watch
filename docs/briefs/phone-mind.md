# Task: phone-mind (branch claude/v15-phone-mind)

The goal (docs/PHONE_FIRST.md): her mind runs on the user's iPhone 17 Pro Max (iOS 27.2.1, 12 GB), with no Mac. Today the
iPhone's only model is Apple's Foundation Models with a 1,600-character prompt (F-phone-04). The lead chose llama.cpp
(MIT): the same GGUF runs on the phone and in Linux CI, so the score CI gives is the phone's score (F-phone-05). Her
first model is gemma3:4b as a Q4_K_M GGUF; phone-bakeoff may replace it with a Gemma 4 file. Your code must not
care which.

## What to build

1. **An AmikaCore `Mind` protocol, and a llama.cpp engine behind it.**
   - The protocol: a prompt in, streamed tokens out, Stop, and the counts (prompt tokens read, cached, generated).
     On Linux, the engine runs llama.cpp itself or `llama-server`, the same engine. Its tests run in `swift test` on
     Linux with a tiny made-up or public test GGUF of a few MB, pinned by SHA-256.
   - On iOS, the engine is the llama.cpp XCFramework, pinned by version and SHA-256 as a binary target. Add it to
     project.yml.
2. **Her prompt, token for token.**
   - Render her messages with the GGUF's own chat template.
   - Prove that the tokens equal what Ollama feeds gemma3:4b in the eval: the same messages give the same token ids.
     Record about 50 eval turns' messages from a character.yml artifact or a local Ollama run.
   - Sampling follows the brain's: temperature 0.8, 220 tokens at most, the seeds as the eval sets them
     (`amika-brain/amika_brain/ollama.py`).
3. **The persona prefix, cached.**
   - Save the KV state of her fixed prefix (persona and examples, about 2,219 tokens, F-character-06) to a file with
     `llama_state_seq_save_file`. Restore it, so each Talk reads only the new tokens.
   - The saved file is keyed by the model's SHA-256 and the prefix's hash. A change to either rebuilds it.
   - It lives in Application Support, readable after first unlock.
4. **Foreground and background.**
   - Metal in the foreground. iPhone apps get no GPU in the background (F-phone-01), and ggml aborts if Metal is
     revoked.
   - So on resign-active, finish or cancel GPU work before the app leaves the foreground; a background turn uses the
     CPU. Do this behind an AmikaCore policy that is tested on Linux.
5. **Memory.**
   - Add the `com.apple.developer.kernel.increased-memory-limit` entitlement.
   - Weights memory-mapped. KV sized for a 4K context.
   - Unload after an idle time the policy sets.
   - Report the static budget: weights, KV and buffers.

## How it is checked (the judge)

- **Token parity:** for 50 recorded eval turns, the token ids the Swift path feeds llama.cpp equal Ollama's for
  gemma3:4b (or the bake-off's file).
- **Greedy parity:** at temperature 0, the reply with a restored prefix equals the reply from a cold prefill, on 20
  turns. Only the new tokens are read (llama.cpp's own counters).
- **Policy tests:** no Metal call after resign-active (a fake engine records the calls); the CPU is used in the
  background.
- **Proxy speed** on GitHub's arm64 macOS runner (macos-15; a small workflow of your own, at most one run in flight):
  - the same Swift engine as a macOS command-line tool, CPU only, 2 threads;
  - prefill of 250 new tokens after a restored prefix, time to first token and decode tokens/s, over 5 runs;
  - stated as runner time × 0.59–0.63 (Geekbench 6 single-core, M1 → A19 Pro), labelled as a proxy, not the phone
    (F-phone-03).
  - The simulator can't use the GPU: say so.
- **Not measured:** anything on the user's phone. The Lab gets it (phone-pocket).
- AmikaCore `swift test` on Linux, `check_all.sh`, `check_guards.py`, `swiftc -parse` on app files you touch.

## Files you own

- New AmikaCore files `Mind*.swift` with their tests and test data.
- New AmikaPhone `Services/PhoneMind*.swift`.
- project.yml (the llama.cpp package and the entitlement only).
- AmikaPhone.entitlements (that key only).
- Your workflow and tools.

**Shared:**
- The model download and its screen are phone-ship's: take a GGUF at a path.
- The app-state policy is phone-pocket's: expose what it needs.
- In shared app files add calls only (F-voice-02).
- Not `PhoneModel.swift`'s turn flow: the lead wires it at integration.

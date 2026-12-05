---
title: Phone
type: findings
---
# Phone

## F-phone-01 No iPhone GPU in the background: a Watch-woken app can't run Metal
Apple's Metal docs: a backgrounded app's new command buffers fail with notPermitted; DTS (forum 802789, Oct 2025): background GPU via BGContinuedProcessingTask is iPad-only; one unverified iOS 27.2.1 iPhone report says otherwise (zachhannum/vale#796). A Watch sendMessage wakes the iOS app in the background for an undocumented window (beginBackgroundTask: up to ~30 s, not guaranteed, forum 807588). So llama.cpp/MLX on Metal cannot answer a Watch turn while the phone is locked; CPU (reported 4-10x slower in background), the Neural Engine (iOS 27: needs com.apple.developer.background-tasks.continued-processing.inference) or Foundation Models (rate-limited, 4K context) can. A suspended app over 150-200 MB is a prime jetsam target (DTS, forum 828150): a 3 GB model must expect a reload. Not measured on a device.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-02 The character eval drives only the Python brain; a Swift port needs an adapter
testkit/evals/amika_evals/character/harness.py:259-309 builds AmikaBrain, MemoryStore and Persona in-process, calls store.recall, reads the gates' fired counters and seeds memory directly; week/follow-up/memory-long set its clocks. character.yml:90's model regex rejects hf.co GGUF names, so scoring an exact phone quant needs a SHA-256-pinned ollama create. Every gate and the filing are word rules: one streamed model call per turn (brain.py:645). Crisis care fires only when the Bridge's CRISIS_NOTE is in the context (crisis_care.py:18,38), so the phone must port the context line (openamika.py:63-98). Eval artifacts keep context, recalled, raw and spoken but not the prompt.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-03 CI can't run MLX or Foundation Models; llama.cpp is CPU-only in the simulator
mlx-swift running-on-ios.md: MLX can't run in the iOS simulator (needs a modern MTLGPUFamily). llama.cpp's own iOS example sets n_gpu_layers=0 under targetEnvironment(simulator). Foundation Models in a macOS VM: the host reports deviceNotEligible and the simulator fails on missing assets (forum 787199). Hosted arm64 runners: 3 vCPU M1, 7 GB, paravirtual GPU, MPS unsupported (runner-images #9918, #11899); larger runners are billed even for public repos. Honest proxy: the same Swift inference as a macOS CLI on the arm64 runner, CPU only, 2 threads, times GB6 single-core ratio A19 Pro/M1 ~1.58-1.70, labelled a proxy.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-04 Today's phone brain is Foundation Models with a 1,600-char prompt, never scored, and files nothing locally
PhoneBrain.swift and LiteAmika.swift use only SystemLanguageModel.default; the prompt is PhonePrompt.build, at most 1,600 chars of persona excerpts (BrainChoice.swift:533-573), not her prompt. Recall, filing, the crisis guard (POST /brain/screen, BrainChoice.swift:898), the probe and the persona summary (refreshPersona, PhoneModel.swift:753) all go to the Bridge; without it the phone has only 12 cached core facts and a 50-turn outbox, and never writes memory itself. Kokoro (95.9 MB) downloads from the Bridge only (LiteVoice.swift:75-104). MacNeed sends reminders, timers, alarms and calendar to the Mac (BrainChoice.swift:219-222). answerOnIPhone returns false under -AmikaUITest (PhoneModel.swift:1331): no UI test reaches it. iPhone UIBackgroundModes: audio, fetch; no increased-memory-limit entitlement.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-05 Free on-device candidates: Gemma 3 4B (same weights as the eval), Gemma 4 E4B/E2B; Apple's model is free but unscorable
Model survey 2026-12-05: llama.cpp b13004 ships an iOS XCFramework (MIT) with prefix save/restore (llama_state_seq_save_file) and runs the same GGUF as Ollama in Linux CI; its XCFramework has no speculative loop (LLAMA_BUILD_COMMON=OFF). mlx-swift-lm (MIT) has savePromptCache, speculative/MTP drafts, gemma4 and qwen3_5. Gemma 4 E2B/E4B are Apache-2.0 (Apr 2026); Gemma 3 4B Q4_K_M 2.49 GB under the Gemma terms. iPhone 17 Pro, Gemma 4 E2B (john-rocky/apple-silicon-llm-bench, Jul 2026): decode LiteRT-LM 61.1, MLX 49.1, llama.cpp Q4_K_M 38.8 tok/s; MLX 45.7->25.1 tok/s over 10 min unplugged; Google's official E2B QAT GGUF fails to load in llama.cpp. Apple Foundation Models: no fee, closed weights, no version pinning, guardrails throw on self-harm by default, adapters unsupported from OS 27, can't run on hosted runners. Per-app memory about 6,144 MB on a 12 GB iPhone 17 Pro Max even with increased-memory-limit (forum 834805, one developer). No published phone speed for Gemma 3 4B.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-06 Swift MemoryStore matches memory.py row for row; the vectors come from tools/memory_vectors.py
Her memory on the iPhone is `AmikaCore/Sources/AmikaCore/Memory*.swift` (`MemoryStore`, `MemoryRules`, `MemorySQLite`, `MemorySHA256`, `MemoryLearnCall`).

**SQLite access:**
- On Apple it uses `import SQLite3`.
- On Linux it uses `dlopen("libsqlite3.so.0")`, because swift:6.2-noble has the library but no header.
- Package.swift is unchanged.

**Parity:** `MemoryParityTests` replays every MemoryStore call that the brain's memory tests and the week, follow-up and memory-long eval tests make. The vectors are the brain.json, evals.json and learn.json files in `AmikaCore/Tests/AmikaCoreTests/Fixtures/memory/`, recorded by `python3 tools/memory_vectors.py`, which uses a pytest plugin with a frozen clock, TZ=America/New_York and PYTHONHASHSEED=0. After each call it compares:
- a SHA-256 of every row;
- the return value.

To debug a mismatch:
1. Record the rows as text: `MEMORY_VECTORS_TEXT=1 python3 tools/memory_vectors.py --out <dir>`.
2. Run `MEMORY_PARITY_VECTORS=<dir> swift test --filter MemoryParity`. It prints the first differing row lines.

**Left out by name** (`notOnThePhone`): `test_it_refuses_to_live_in_the_repository` and the wipe test that patches `Path.unlink`. The second one's behaviour is covered by the `wipeThatFails` test in `MemoryStoreTests.swift`. Ops that use recall by meaning (embed) are skipped.

**Speed:** recall uses a `FactIndex` (an inverted index on fact row ids) that is kept in step through TEMP triggers (`facts_written`, on the connection only, never in the file). It gives the same sums in the same order as memory.py's loop. Measure it with `swift test -c release --filter MemoryStoreTests/speed`; the release build takes about 8 minutes on this container.
Why: How the phone's memory port is checked and how to debug a parity mismatch

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

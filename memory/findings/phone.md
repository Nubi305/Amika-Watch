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

## F-phone-06 Pinned GGUF candidates for her phone mind: files, sizes and SHA-256 (fetched and checked here)
Fetched from Hugging Face and checked against the X-Linked-Etag hashes in this container: ggml-org `gemma-3-4b-it-Q4_K_M.gguf` 2489757856 bytes, sha256 882e8d2db44dc554fb0ea5077cb7e4bc49e7342a1f0da57901c0802ea21a0863; ggml-org `gemma-3-4b-it-qat-Q4_0.gguf` 2526080992 bytes, sha256 ee91c3e7a4ab95d8c95672f9fcb58bf236b257e9f217966bcf53a5a6df4ab49a; ggml-org `gemma-4-E2B-it-Q4_0.gguf` 2841481184 bytes, sha256 8e30dff3ac4c8434c49a7036fa15564bdbb6044e42bf04550bf1a096ad7e6a52; ggml-org `gemma-4-E4B-it-Q4_0.gguf` 4590807392 bytes, sha256 a555b900214b477d8880e7832e0b8925e139b0159640036b09fe472b6f2097f2; unsloth `Qwen3.5-4B-Q4_K_M.gguf` 2740937888 bytes, sha256 00fe7986ff5f6b463e62455821146049db6f9313603938a70800d1fb69ef11a4 (Apache-2.0). gemma3 files use the gemma license. The gemma-3 Q4_K_M chat template hash is 7de1c58e208e; the Gemma 4 files share 0a2c8073c878.

<!-- librarian {"since":"2026-12-05","evidence":["5426e97a:L62 tool","5426e97a:L126 tool","5426e97a:L129 tool","5426e97a:L202 tool","5426e97a:L209 agent","5426e97a:L273 tool"],"by":["claude-code"]} -->

## F-phone-07 llama.cpp b13004 local test: gemma3 files write text; Gemma 4 files printed nothing
Built llama.cpp at tag b13004 (commit a105b192467c08611c1a00aec4f322bb947275ee) on Linux x86, CPU only. llama-completion -m FILE -p ... -n 12 -no-cnv -t 4 --temp 0 (unverified) wrote text for gemma-3-4b-it-Q4_K_M.gguf, gemma-3-4b-it-qat-Q4_0.gguf and Qwen3.5-4B-Q4_K_M.gguf. For gemma-4-E2B-it-Q4_0.gguf and gemma-4-E4B-it-Q4_0.gguf the output was empty and no error was shown. Their load is not confirmed. The GGUF metadata reads correctly for all five.

<!-- librarian {"since":"2026-12-05","evidence":["5426e97a:L201 agent","5426e97a:L202 tool","5426e97a:L209 agent","5426e97a:L199 tool"],"by":["claude-code"]} -->

## F-phone-08 Local speed of gemma3 Q4_K_M in llama-server: a background job makes it 10x slower
On this x86 container (4 threads, nothing else running): first token 2.313 s, decode 8.023 tok/s, read 110 tok/s, prefix restore 0.043 s over 2 turns. The first run overlapped a background llama-bench (-t 2) and gave first token 6.5 to 11.4 s and decode 0.23 to 0.80 tok/s. Run speed tests alone. These numbers are not the phone's.

<!-- librarian {"since":"2026-12-05","evidence":["5426e97a:L231 tool","5426e97a:L241 agent","5426e97a:L242 tool","5426e97a:L368 agent","5426e97a:L369 tool"],"by":["claude-code"]} -->

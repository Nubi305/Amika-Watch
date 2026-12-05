---
title: Phone
type: findings
---
# Phone

## F-phone-01 No iPhone GPU in the background: a Watch-woken app can't run Metal
Apple's Metal docs: a backgrounded app's new command buffers fail with notPermitted; DTS (forum 802789, Oct 2025): background GPU via BGContinuedProcessingTask is iPad-only; one unverified iOS 27.2.1 iPhone report says otherwise (zachhannum/vale#796). A Watch sendMessage wakes the iOS app in the background for an undocumented window (beginBackgroundTask: up to ~30 s, not guaranteed, forum 807588). So llama.cpp/MLX on Metal cannot answer a Watch turn while the phone is locked; CPU (reported 4-10x slower in background), the Neural Engine (iOS 27: needs com.apple.developer.background-tasks.continued-processing.inference) or Foundation Models (rate-limited, 4K context) can. A suspended app over 150-200 MB is a prime jetsam target (DTS, forum 828150): a 3 GB model must expect a reload. Not measured on a device.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-02 The character eval drives only the Python brain; a Swift port needs an adapter
testkit/evals/amika_evals/character/harness.py:259-309 builds AmikaBrain, MemoryStore and Persona in-process, calls store.recall, reads the gates' fired counters and seeds memory directly; week/follow-up/memory-long set its clocks. character.yml's model regex rejects hf.co GGUF names, so scoring an exact phone quant needs a SHA-256-pinned ollama create. Every gate and the filing are word rules: one streamed model call per turn (brain.py:645). Crisis care fires only when the Bridge's CRISIS_NOTE is in the context (crisis_care.py:18,38), so the phone must port the context line (openamika.py:63-98). Eval artifacts keep context, recalled, raw and spoken but not the prompt.
Updated 2026-12-05: the adapter now exists. `--brain python|python-pipe|swift` (brains.py) runs the same flows through the channel; the Swift brain (amika-phone-turn) is stub pieces until phone-mind, phone-memory and phone-turn land. Not yet run on CI.

<!-- librarian {"since":"2026-12-05","updated":"2026-12-05","evidence":["8072da25:L145 agent","8072da25:L272 agent","8072da25:L406 agent"],"by":["agent","claude-code"]} -->

## F-phone-03 CI can't run MLX or Foundation Models; llama.cpp is CPU-only in the simulator
mlx-swift running-on-ios.md: MLX can't run in the iOS simulator (needs a modern MTLGPUFamily). llama.cpp's own iOS example sets n_gpu_layers=0 under targetEnvironment(simulator). Foundation Models in a macOS VM: the host reports deviceNotEligible and the simulator fails on missing assets (forum 787199). Hosted arm64 runners: 3 vCPU M1, 7 GB, paravirtual GPU, MPS unsupported (runner-images #9918, #11899); larger runners are billed even for public repos. Honest proxy: the same Swift inference as a macOS CLI on the arm64 runner, CPU only, 2 threads, times GB6 single-core ratio A19 Pro/M1 ~1.58-1.70, labelled a proxy.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-04 Today's phone brain is Foundation Models with a 1,600-char prompt, never scored, and files nothing locally
PhoneBrain.swift and LiteAmika.swift use only SystemLanguageModel.default; the prompt is PhonePrompt.build, at most 1,600 chars of persona excerpts (BrainChoice.swift:533-573), not her prompt. Recall, filing, the crisis guard (POST /brain/screen, BrainChoice.swift:898), the probe and the persona summary (refreshPersona, PhoneModel.swift:753) all go to the Bridge; without it the phone has only 12 cached core facts and a 50-turn outbox, and never writes memory itself. Kokoro (95.9 MB) downloads from the Bridge only (LiteVoice.swift:75-104). MacNeed sends reminders, timers, alarms and calendar to the Mac (BrainChoice.swift:219-222). answerOnIPhone returns false under -AmikaUITest (PhoneModel.swift:1331): no UI test reaches it. iPhone UIBackgroundModes: audio, fetch; no increased-memory-limit entitlement.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-05 Free on-device candidates: Gemma 3 4B (same weights as the eval), Gemma 4 E4B/E2B; Apple's model is free but unscorable
Model survey 2026-12-05: llama.cpp b13004 ships an iOS XCFramework (MIT) with prefix save/restore (llama_state_seq_save_file) and runs the same GGUF as Ollama in Linux CI; its XCFramework has no speculative loop (LLAMA_BUILD_COMMON=OFF). mlx-swift-lm (MIT) has savePromptCache, speculative/MTP drafts, gemma4 and qwen3_5. Gemma 4 E2B/E4B are Apache-2.0 (Apr 2026); Gemma 3 4B Q4_K_M 2.49 GB under the Gemma terms. iPhone 17 Pro, Gemma 4 E2B (john-rocky/apple-silicon-llm-bench, Jul 2026): decode LiteRT-LM 61.1, MLX 49.1, llama.cpp Q4_K_M 38.8 tok/s; MLX 45.7->25.1 tok/s over 10 min unplugged; Google's official E2B QAT GGUF fails to load in llama.cpp. Apple Foundation Models: no fee, closed weights, no version pinning, guardrails throw on self-harm by default, adapters unsupported from OS 27, can't run on hosted runners. Per-app memory about 6,144 MB on a 12 GB iPhone 17 Pro Max even with increased-memory-limit (forum 834805, one developer). No published phone speed for Gemma 3 4B.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-06 Phone-first worker branches had no code pushed as of 2026-12-05
As of 2026-12-05, claude/v15-phone-turn, claude/v15-phone-memory and claude/v15-phone-mind hold only docs and briefs (docs/PHONE_FIRST.md, docs/briefs/phone-*.md) beyond origin/claude/epic-brown-wgr4lg; no Swift code exists to shape the Swift brain's adapters to. Checked with git log --oneline origin/claude/epic-brown-wgr4lg..origin/claude/v15-phone-<x> (unverified) and git diff --stat origin/claude/epic-brown-wgr4lg...origin/claude/v15-phone-<x> (unverified).

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L525 agent","8072da25:L526 tool","8072da25:L529 agent"],"by":["claude-code"]} -->

## F-phone-07 llama_release.py lives on claude/v15-phone-bakeoff, not the phone-eval branch
`amika-brain/tools/llama_release.py` (fetches a pinned llama.cpp release by tag, `b\d{3,6}`, for a platform such as ubuntu-x64) is on claude/v15-phone-bakeoff only. claude/v15-phone-eval's `.github/scripts/swift_brain.sh` uses it when the file is in the checkout; otherwise it builds the same tag from source. The lead has not yet merged that tool in.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L530 agent","8072da25:L534 tool","8072da25:L547 agent","8072da25:L558 agent"],"by":["claude-code"]} -->

## F-phone-08 Restored-prefix prefill differs from one-pass prefill on gemma3 (sliding-window cache)
The phone always runs from a restored prefix: MindLlamaEngine saves, clears and restores the prompt cache, even on a fresh build. Because of the sliding-window cache, a restored prefix differs slightly from a one-pass prefill: the same top token, but a logit gap of about 1.2 to 1.5. llama-server uses one-pass prefill, so its scores are not the phone's engine path. Source: the lead, via a cross-session message to the phone-eval session.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L617 tool"],"by":["claude-code"]} -->

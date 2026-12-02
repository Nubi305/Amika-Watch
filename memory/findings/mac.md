---
title: Mac
type: findings
---
# Mac

## F-mac-01 The user's Mac: Intel 2019 MacBook Pro, no Tahoe, Xcode 26.3 at most
User, 2026-12-02 (About This Mac): 15-inch 2019 MacBook Pro, Intel Core i7 6-core 2.6 GHz, 16 GB, Radeon Pro 555X 4 GB + Intel UHD 630, macOS Sequoia 15.4. Apple's Tahoe list omits the 15-inch 2019 model; Xcode 26.4+ needs Tahoe 26.2; Xcode 26.3 runs on Sequoia 15.6+ with iOS/watchOS/macOS 26.2 SDKs (Apple's Xcode requirements table, via search). Ollama docs: x86 Macs CPU only. PyTorch: last macOS x86_64 wheels 2.2.2 (PyPI, checked 2026-12-02). onnxruntime: 1.23.2 has a macOS 13+ build (PyPI, checked 2026-12-02); amika-brain's Intel set uses it. Whether Xcode 26.3 installs on devices running 26.4+ or 27: not measured. Led to D-61.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["984b05f9:L656 tool","984b05f9:L751 agent"],"by":["agent","claude-code"]} -->

## F-mac-03 The user's iPhone is an iPhone 17 Pro Max on iOS 27 (he wrote 27.2.1, 24B156)
The user's iPhone: iPhone 17 Pro Max, iOS 27 (his words: iOS 27.2.1 (24B156)). It has Apple's on-device model (Foundation Models), so Lite Amika can run and the iPhone can be her fast mind (docs/DECISIONS.md D-70). The Mac runs Xcode 26.3 at most (F-mac-01), and Apple does not support Xcode 26 against iOS 27 devices: web search on 2026-12-02 found reports that install and launch work and debugging does not; not measured. The Watch was said to be on watchOS 26.1 earlier the same day; not restated.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-mac-04 Intel runner numbers for amika-brain (run 46958678644, 5ebc293)
Runner: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19 official build, all models on CPU. Not the user's Mac.
gemma3:4b: load 16.6 s; first turn 112.4 s (1819 prompt tokens, 1.4 tokens/s); later turns 7.7 to 11.6 s; one reply missed the format. Talk turns with speech run past the Bridge's 10 s limit.
qwen3:4b wrote its reasoning as the reply on every turn (cause not found). qwen3:8b: first turn 191.2 s, later turns 32 to 40 s.
Voice and ears: see the Intel decisions. Source: the run's log and the measure JSON.

<!-- librarian {"since":"2026-12-02","evidence":["984b05f9:L1215 agent","984b05f9:L1222 tool","984b05f9:L1335 tool","984b05f9:L1385 agent"],"by":["claude-code"]} -->

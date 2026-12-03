---
title: Mac
type: findings
---
# Mac

## F-mac-01 The user's Mac: Intel 2019 MacBook Pro, no Tahoe, Xcode 26.3 at most
User, 2026-12-02 (About This Mac): 15-inch 2019 MacBook Pro, Intel Core i7 6-core 2.6 GHz, 16 GB, Radeon Pro 555X 4 GB + Intel UHD 630, macOS Sequoia 15.4. Apple's Tahoe list omits the 15-inch 2019 model; Xcode 26.4+ needs Tahoe 26.2; Xcode 26.3 runs on Sequoia 15.6+ with iOS/watchOS/macOS 26.2 SDKs (Apple's Xcode requirements table, via search). Ollama docs: x86 Macs CPU only. PyTorch: last macOS x86_64 wheels 2.2.2 (PyPI, checked 2026-12-02). onnxruntime: 1.23.2 has a macOS 13+ build (PyPI, checked 2026-12-02); amika-brain's Intel set uses it. Whether Xcode 26.3 installs on devices running 26.4+ or 27: not measured. Led to D-61.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["984b05f9:L656 tool","984b05f9:L751 agent"],"by":["agent","claude-code"]} -->

## F-mac-04 Installing on the user's iPhone (iOS 27) from Xcode 26.3: unknown; no free tool installs the Watch app
The user's iPhone: iPhone 17 Pro Max, iOS 27 (his words: iOS 27.2.1 (24B156)); it has Apple's on-device model (D-70 in docs/DECISIONS.md). His Mac runs Xcode 26.3 at most (F-mac-01). Whether Xcode 26.3 can install onto iOS 27: not known, not measured (Apple's requirements table gives no upper device version; one report seen only as a search summary says Xcode 26.2 had no developer services for an iOS 27.2 beta phone; devicectl install fails when the developer disk image cannot be mounted). If refused: Sideloadly strips Watch apps on a free Apple ID and AltStore does not sign them, so the Watch app has no free route found yet; being checked: sign on the Mac, install with Apple Configurator, ideviceinstaller or pymobiledevice3. A paid Apple Developer account with TestFlight does not depend on the Mac (the user's decision). The Watch's OS version was not restated (26.1 was said earlier that day). Sources: docs/INSTALL.md once the device-day branch merges.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["984b05f9:L1215 agent","984b05f9:L1222 tool","984b05f9:L1335 tool","984b05f9:L1385 agent"],"by":["agent"]} -->

## F-mac-05 Fresh install on an Intel Mac: her first three Talks time out at 20 s (persona prefill, no re-warm)
Run 46991146148 (macos-15-intel, 4 cores, setup-mac.sh for real, Ollama installed after her brain, as the docs order it): three POST /talk each 503 openamika_timeout after 20.0 s, brain_ms about 19990, no sound. Her brain logged 'model not loaded yet: Ollama is not answering' at start and never warmed later. The first reply pays her persona's prefill (105.9 s in run 46958678644). Fix in amika-brain (f706844, 1ed5f57, ecf0b95): Talks during the warm-up are answered at once with the waking-up line, and /api/evo/health gives mind_state. Not measured on the user's 6-core Mac. The first-evening replay on the Intel runner (run 46999575919) is not measured yet.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["984b05f9:L2262 tool","984b05f9:L2305 agent","984b05f9:L2359 agent","984b05f9:L2372 agent"],"by":["agent","claude-code"]} -->

## F-mac-06 Intel runner numbers for amika-brain (run 46958678644, 5ebc293)
Runner: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19 official build, all models on CPU. Not the user's Mac.
gemma3:4b: load 16.6 s; first turn 112.4 s (1819 prompt tokens, 1.4 tokens/s); later turns 7.7 to 11.6 s; one reply missed the format. Talk turns with speech run past the Bridge's 10 s limit.
qwen3:4b wrote its reasoning as the reply on every turn (cause not found). qwen3:8b: first turn 191.2 s, later turns 32 to 40 s.
Voice and ears: see the Intel decisions. Source: the run's log and the measure JSON.

<!-- librarian {"since":"2026-12-02","evidence":["984b05f9:L1215 agent","984b05f9:L1222 tool","984b05f9:L1335 tool","984b05f9:L1385 agent"]} -->

## F-mac-07 Intel run 46977029603 gave no numbers; its Measure step ran past the job's limit
Run 46977029603 (3e51690, dispatched by hand) was cancelled. Job 143807308108 ran from 2026-12-02T21:44:12Z to 2026-12-02T23:49:12Z with the Measure step still running and no table written. Agent's guess, not confirmed: the 6-thread row on the runner's 4 logical CPUs. Fix: each model's measure run is capped at --budget 900 s and stopped with how far it got, and the thread rows run last (1ed5f57). Run 46999575919 is the retest.

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L2262 tool","984b05f9:L2265 agent","984b05f9:L2271 tool","984b05f9:L2274 agent","984b05f9:L2286 agent","984b05f9:L2291 agent"],"by":["claude-code"]} -->

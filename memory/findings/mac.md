---
title: Mac
type: findings
---
# Mac

## F-mac-01 The user's Mac: Intel 2019 MacBook Pro, no Tahoe, Xcode 26.3 at most
User, 2026-12-02 (About This Mac): 15-inch 2019 MacBook Pro, Intel Core i7 6-core 2.6 GHz, 16 GB, Radeon Pro 555X 4 GB + Intel UHD 630, macOS Sequoia 15.4. Apple's Tahoe list omits the 15-inch 2019 model; Xcode 26.4+ needs Tahoe 26.2; Xcode 26.3 runs on Sequoia 15.6+ with iOS/watchOS/macOS 26.2 SDKs (Apple's Xcode requirements table, via search). Ollama docs: x86 Macs CPU only. PyTorch: last macOS x86_64 wheels 2.2.x. onnxruntime: x86_64 macOS builds reportedly end after 1.23 (not checked on PyPI). Whether Xcode 26.3 installs on devices running 26.4+ or 27: not measured. Led to D-61.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-mac-04 Installing on the user's iPhone (iOS 27) from Xcode 26.3: unknown; no free tool installs the Watch app
The user's iPhone: iPhone 17 Pro Max, iOS 27 (his words: iOS 27.2.1 (24B156)); it has Apple's on-device model (D-70 in docs/DECISIONS.md). His Mac runs Xcode 26.3 at most (F-mac-01). Whether Xcode 26.3 can install onto iOS 27: not known, not measured (Apple's requirements table gives no upper device version; one report seen only as a search summary says Xcode 26.2 had no developer services for an iOS 27.2 beta phone; devicectl install fails when the developer disk image cannot be mounted). If refused: Sideloadly strips Watch apps on a free Apple ID and AltStore does not sign them, so the Watch app has no free route found yet; being checked: sign on the Mac, install with Apple Configurator, ideviceinstaller or pymobiledevice3. A paid Apple Developer account with TestFlight does not depend on the Mac (the user's decision). The Watch's OS version was not restated (26.1 was said earlier that day). Sources: docs/INSTALL.md once the device-day branch merges.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-mac-05 Fresh install on an Intel Mac: her first three Talks time out at 20 s (persona prefill, no re-warm)
Run 46991146148 (macos-15-intel, 4 cores, setup-mac.sh for real, Ollama installed after her brain, as the docs order it): three POST /talk each 503 openamika_timeout after 20.0 s, brain_ms about 19990, no sound. Her brain logged 'model not loaded yet: Ollama is not answering' at start and never warmed later; Ollama had gemma3:4b in memory from a direct call, so a check on /api/ps reads warm when her brain is not. The first reply pays her persona's prefill (105.9 s in run 46958678644) and later Talks queue behind it. Being fixed by mac-brain (background re-warm with a real prefill, a warming/ready status, a true 'still waking up' line from the Bridge, stable prompt prefix) and mac-setup (wait on her brain's readiness). Not measured on the user's 6-core Mac.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-setup-01 The user has a Mac laptop and no Windows PC; OpenAmika's host is not decided
User, 2026-12-02: 'I have a Mac laptop' and, asked which computer runs OpenAmika and the Bridge, 'Not sure, I don't have a PC windows'. Spec 17.4 and the docs assumed a Windows PC with NVIDIA. Consequences: D-52 (native macOS companion app, browser interface paused), the Mac builds/installs the apps with Xcode, OpenAmika-on-Mac feasibility under study, laptop sleep means Lite fallback. The user declined a self-hosted CI runner on the Mac.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-setup-02 OpenAmika on a Mac: probable on Apple Silicon; full persona needs 32 GB+; B-hybrid for 16-24 GB
Study 2026-12-02 (docs/OPENAMIKA_ON_MAC.md): OpenAmika eaf2a641 has Apple Silicon paths, 205/209 pins have macOS 14 arm64 wheels, no CUDA-only code; macOS untested by its authors. Persona needs a 26B+ model (~30 GB total), so real OpenAmika needs 32 GB+. Default Mac route B-hybrid: OpenAmika's voice server (her exact voice) + amika-brain on Ollama (session mac-brain), installed by setup-mac.sh (session mac-setup). OpenAmika's default LLM route is OpenRouter (paid): never use it (R-001). Mac setup bug: setup_core.py leaves speech/embedder on cuda for device mac.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

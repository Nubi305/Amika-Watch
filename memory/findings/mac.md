---
title: Mac
type: findings
---
# Mac

## F-mac-01 The user's Mac: Intel 2019 MacBook Pro, no Tahoe, Xcode 26.3 at most
User, 2026-12-02 (About This Mac): 15-inch 2019 MacBook Pro, Intel Core i7 6-core 2.6 GHz, 16 GB, Radeon Pro 555X 4 GB + Intel UHD 630, macOS Sequoia 15.4. Apple's Tahoe list omits the 15-inch 2019 model; Xcode 26.4+ needs Tahoe 26.2; Xcode 26.3 runs on Sequoia 15.6+ with iOS/watchOS/macOS 26.2 SDKs (Apple's Xcode requirements table, via search). Ollama docs: x86 Macs CPU only. PyTorch: last macOS x86_64 wheels 2.2.x. onnxruntime: x86_64 macOS builds reportedly end after 1.23 (not checked on PyPI). Whether Xcode 26.3 installs on devices running 26.4+ or 27: not measured. Led to D-61.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-mac-03 The user's iPhone is an iPhone 17 Pro Max on iOS 27 (he wrote 27.2.1, 24B156)
The user's iPhone: iPhone 17 Pro Max, iOS 27 (his words: iOS 27.2.1 (24B156)). It has Apple's on-device model (Foundation Models), so Lite Amika can run and the iPhone can be her fast mind (docs/DECISIONS.md D-70). The Mac runs Xcode 26.3 at most (F-mac-01), and Apple does not support Xcode 26 against iOS 27 devices: web search on 2026-12-02 found reports that install and launch work and debugging does not; not measured. The Watch was said to be on watchOS 26.1 earlier the same day; not restated.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-setup-01 The user has a Mac laptop and no Windows PC; OpenAmika's host is not decided
User, 2026-12-02: 'I have a Mac laptop' and, asked which computer runs OpenAmika and the Bridge, 'Not sure, I don't have a PC windows'. Spec 17.4 and the docs assumed a Windows PC with NVIDIA. Consequences: D-52 (native macOS companion app, browser interface paused), the Mac builds/installs the apps with Xcode, OpenAmika-on-Mac feasibility under study, laptop sleep means Lite fallback. The user declined a self-hosted CI runner on the Mac.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-setup-02 OpenAmika on a Mac: probable on Apple Silicon; full persona needs 32 GB+; B-hybrid for 16-24 GB
Study 2026-12-02 (docs/OPENAMIKA_ON_MAC.md): OpenAmika eaf2a641 has Apple Silicon paths, 205/209 pins have macOS 14 arm64 wheels, no CUDA-only code; macOS untested by its authors. Persona needs a 26B+ model (~30 GB total), so real OpenAmika needs 32 GB+. Default Mac route B-hybrid: OpenAmika's voice server (her exact voice) + amika-brain on Ollama (session mac-brain), installed by setup-mac.sh (session mac-setup). OpenAmika's default LLM route is OpenRouter (paid): never use it (R-001). Mac setup bug: setup_core.py leaves speech/embedder on cuda for device mac.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

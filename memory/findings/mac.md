---
title: Mac
type: findings
---
# Mac

## F-mac-01 The user's Mac: Intel 2019 MacBook Pro, no Tahoe, Xcode 26.3 at most
User, 2026-12-02 (About This Mac): 15-inch 2019 MacBook Pro, Intel Core i7 6-core 2.6 GHz, 16 GB, Radeon Pro 555X 4 GB + Intel UHD 630, macOS Sequoia 15.4. Apple's Tahoe list omits the 15-inch 2019 model; Xcode 26.4+ needs Tahoe 26.2; Xcode 26.3 runs on Sequoia 15.6+ with iOS/watchOS/macOS 26.2 SDKs (Apple's Xcode requirements table, via search). Ollama docs: x86 Macs CPU only. PyTorch: last macOS x86_64 wheels 2.2.x. onnxruntime: x86_64 macOS builds reportedly end after 1.23 (not checked on PyPI). Whether Xcode 26.3 installs on devices running 26.4+ or 27: not measured. Led to D-61.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-mac-02 The user's iPhone and Watch are on 26.1
User, 2026-12-02: iPhone on iOS 26.1, Watch on watchOS 26.1. Xcode 26.3 (the newest the user's Mac runs, D-61) ships the 26.2 SDKs and the apps require 26.0, so the versions allow an install; not measured on the devices. A later OS update on either device (26.4+, 27) may break installing from Xcode 26.3: not measured; the user was advised to keep automatic updates off until the apps are installed.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

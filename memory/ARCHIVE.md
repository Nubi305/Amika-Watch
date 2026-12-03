---
title: Archive
type: archive
---
# Archive

Superseded decisions and retired entries, kept for reference.

## D-002 Look vision route waits for the user's approval
OpenAmika has no describe-one-photo call. Options: V1 mimic its browser camera client (/ws/camera + poll vision /api/latest), V2 a separate Ollama vision model called by the Bridge. Look stays mocked until the user picks. docs/DECISIONS.md D-06.
Why: spec section 9 M0 says a fallback for a missing OpenAmika endpoint needs the user's approval.

**Superseded 2026-12-02:** replaced by D-004

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["person","agent"]} -->

## D-006 Amika art: code-drawn vector Amika with all pet states for now
User's answer 2026-12-02: drawn vector Amika (idle, listening, thinking, talking, working, waiting for you, happy, sad, sleeping), replaceable by real PNGs later. No image generation (Higgsfield not authorized). If image generation is used later: make ONE image, show it, wait for the user's verdict.
Why: the user picked the recommended option.

**Superseded 2026-12-02:** replaced by D-008

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent","person"]} -->

## D-003 Swift: logic in AmikaCore tested here; app code pushed to branch, main waits for Mac xcodebuild
User's answer 2026-12-02. Swift 6.2.4 (signature verified) is installed in /opt/swift in the cloud container; AmikaCore (pure Foundation logic) is built and tested here with swift test before each push. App-target code (SwiftUI, WatchConnectivity, HealthKit, AVFoundation, WidgetKit) cannot compile on Linux: it is kept thin and pushed to the work branch marked 'not compiled yet'; main is not fast-forwarded past it until the user runs xcodebuild test on their Mac and says it passed.
Why: the user chose this over attaching their Mac or keeping code unpushed; it keeps R-003 for everything that can be tested here.

**Superseded 2026-12-02:** replaced by D-010

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent","person"]} -->

## D-021 ipa.yml gate: branch pushes build only when ipa.yml/check_ipa.py change
A push paths filter would also filter main, so a Linux gate job decides: main and workflow_dispatch always build; a claude/** push builds only when it changes .github/workflows/ipa.yml or .github/scripts/check_ipa.py (workflow_dispatch works only for workflows on the default branch).

**Superseded 2026-12-02:** replaced by D-022

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-mac-02 The user's iPhone and Watch are on 26.1
User, 2026-12-02: iPhone on iOS 26.1, Watch on watchOS 26.1. Xcode 26.3 (the newest the user's Mac runs, D-61) ships the 26.2 SDKs and the apps require 26.0, so the versions allow an install; not measured on the devices. A later OS update on either device (26.4+, 27) may break installing from Xcode 26.3: not measured; the user was advised to keep automatic updates off until the apps are installed.

**Superseded 2026-12-02:** The user said on 2026-12-02, later the same day, that the iPhone is an iPhone 17 Pro Max on iOS 27.2.1 (24B156); the ear; replaced by F-mac-03

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent","person"]} -->

## F-mac-03 The user's iPhone is an iPhone 17 Pro Max on iOS 27 (he wrote 27.2.1, 24B156)
The user's iPhone: iPhone 17 Pro Max, iOS 27 (his words: iOS 27.2.1 (24B156)). It has Apple's on-device model (Foundation Models), so Lite Amika can run and the iPhone can be her fast mind (docs/DECISIONS.md D-70). The Mac runs Xcode 26.3 at most (F-mac-01), and Apple does not support Xcode 26 against iOS 27 devices: web search on 2026-12-02 found reports that install and launch work and debugging does not; not measured. The Watch was said to be on watchOS 26.1 earlier the same day; not restated.

**Superseded 2026-12-02:** F-mac-03 said reports show install and launch work from Xcode 26 on iOS 27. The device-day session read the sources on 2; replaced by F-mac-04

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## D-008 Amika art: generated with free local open models, one image first; vector Amika stays for complications
User, 2026-12-02, sent a verified list of truly free local alternatives to Higgsfield (Wan2GP, ComfyUI, Freefield, FLUX/Wan/LTX open weights; avoid 'fake-free' wrappers that bill Muapi/Higgsfield). Art is generated with free open-weight models only (first: Animagine XL 4.0, OpenRAIL++, with IP-Adapter using OpenAmika's official portrait docs/images/amika-avatar.png as the identity reference), in a dedicated cloud session, reproducible (script, seed, model revisions, licenses committed). ONE image first, shown to the user, then wait for the verdict before any more (user's standing preference). The code-drawn vector Amika stays for complications, widgets and as fallback. Video loops (Wan 2.2 / FramePack) need a GPU: they run on the user's PC later. Hugging Face download hosts were added to the Amika Watch environment (user approved).
Why: the user's new direction replaces D-006's vector-only choice.

**Retired 2026-12-03:** superseded by D-009 (D-009): the art is made only in the lead's private scratch space, not a cloud session, and the iden

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent"]} -->

## D-024 setup-mac.sh on an Intel Mac: gemma3:4b on the processor, Xcode 26.3 check, device versions
On an Intel Mac setup-mac.sh picks gemma3:4b whatever the memory (Ollama is CPU only there; speed not measured; mac-brain may measure a better pick). Its health check now has an Xcode line (macOS below 15.6: update first; Xcode 26.3 from Apple's developer downloads on Sequoia, the App Store only on Tahoe 26.2+) and one line per iPhone/Watch that Xcode sees, by model and OS version, never by name. A device newer than Xcode is 'check ... not measured'. If her brain's speech packages do not install (Intel: PyTorch), the brain is installed for typed chat and the script says so. resideload.sh prints the Xcode and iOS versions and a PROBLEM block when Xcode refuses a build or install. CI job setup-mac-intel runs the real script on macos-15-intel. Rejected: failing the whole setup when Xcode is missing (the Mac side works without it).

**Retired 2026-12-03:** merged into D-023

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

## D-031 Watch connectivity.send errors are logged; the guard covers the Watch send wrapper
Decision: the five connectivity.send calls in AmikaWatch/ViewModels/WatchViewModel.swift pass onError: AmikaLog.sendFailed(...). check_guards.py wc_send_has_error_handler now also fails an empty onError passed to the Watch's connectivity.send (3 new tests in test_check_guards.py).
Why: the lead's request (ci-guards): the Watch's `{ _ in }` handlers made send errors silent; the guard found all five calls once it looked at the Watch wrapper.
Rejected: leaving the Watch sends silent.

**Retired 2026-12-03:** merged into D-028

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["b6347fd5:L1156 agent","b6347fd5:L1175 agent","b6347fd5:L1178 tool","b6347fd5:L1181 agent","b6347fd5:L1186 agent"],"by":["claude-code"]} -->

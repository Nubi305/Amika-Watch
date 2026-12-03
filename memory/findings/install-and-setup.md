---
title: Install and setup
type: findings
---
# Install and setup

## F-installer-01 Bridge needs Python 3.12+, not 3.11
numpy 2.5.5 (pinned) needs Python 3.12+, so spec 6.2's 3.11 minimum was already broken; pyproject requires-python >=3.12, .python-version 3.13, uv installs it.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent"]} -->

## F-setup-01 The user has a Mac laptop and no Windows PC; OpenAmika's host is not decided
User, 2026-12-02: 'I have a Mac laptop' and, asked which computer runs OpenAmika and the Bridge, 'Not sure, I don't have a PC windows'. Spec 17.4 and the docs assumed a Windows PC with NVIDIA. Consequences: D-52 (native macOS companion app, browser interface paused), the Mac builds/installs the apps with Xcode, OpenAmika-on-Mac feasibility under study, laptop sleep means Lite fallback. The user declined a self-hosted CI runner on the Mac.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent"]} -->

## F-setup-02 OpenAmika on a Mac: probable on Apple Silicon; full persona needs 32 GB+; B-hybrid for 16-24 GB
Study 2026-12-02 (docs/OPENAMIKA_ON_MAC.md): OpenAmika eaf2a641 has Apple Silicon paths, 205/209 pins have macOS 14 arm64 wheels, no CUDA-only code; macOS untested by its authors. Persona needs a 26B+ model (~30 GB total), so real OpenAmika needs 32 GB+. Default Mac route B-hybrid: OpenAmika's voice server (her exact voice) + amika-brain on Ollama (session mac-brain), installed by setup-mac.sh (session mac-setup). OpenAmika's default LLM route is OpenRouter (paid): never use it (R-001). Mac setup bug: setup_core.py leaves speech/embedder on cuda for device mac.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["claude-code","person"]} -->

## F-install-01 Install routes: AltStore/SideStore can't install Watch apps; CI-built app has no private art
docs/INSTALL.md's tested path needs a Mac; AltStore/SideStore can't install a Watch app (altstoreio/AltStore#229); WatchBridge on Windows is an untested candidate. A CI-built app can't contain the private art (D-009). The user does have a Mac laptop (F-setup-01, F-mac-01), so this is a fallback; CI counts as the Mac gate (D-010). Routed 2026-12-02: installer session builds an unsigned .ipa in .github/workflows/ipa.yml + Windows-first INSTALL.md; alive session serves the art pack from the Bridge (/art/manifest, /art/file) and the apps download it at runtime.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

## F-setup-mac-01 Intel run 47023882878 (7f1557a): launchctl setenv reaches a launchd-started Ollama; brain ready 109 s after setup; three
macos-15-intel, workflow_dispatch on claude/v15-mac-setup-c. launchctl getenv after setup-mac.sh: OLLAMA_KEEP_ALIVE -1, OLLAMA_CONTEXT_LENGTH 4096, OLLAMA_NUM_PARALLEL 1. Ollama started by brew services (launchd) logged server config OLLAMA_CONTEXT_LENGTH:4096 OLLAMA_KEEP_ALIVE:2562047h47m16.854775807s OLLAMA_NUM_PARALLEL:1; setup's 'Ollama setup' line read ok. /api/ps: gemma3:4b expires_at 2319, context_length 4096. setup-mac.sh's health line then said 'warming reading her persona, 93 s so far'; no restart was needed (no 'started again' line). Ready 109 s after setup finished; persona_read seconds 203.9 (load 104.2, read 99.3, 1748 tokens, 56.8 ms/token). Talks with TALK_TIMEOUT_S=20: 17.9 s, 15.6 s, 16.4 s, all HTTP 200, fallback False, sound 3.4/4.5/3.4 s. Not measured: the Ollama Mac app (only brew services), the user's Mac. The Talks sit 2 to 4 s under the 20 s limit on this 4-core runner.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["agent"]} -->
## F-mac-13 iPhone on iOS 27 from Xcode 26.3: the verdict from resideload.sh --check picks way 1 or way 1b; the Watch app route is n
The user's iPhone 17 Pro Max runs iOS 27.2.1; the Intel Mac's newest Xcode is 26.3. ipa.yml run 47024591756 on eb4ebec archived with Xcode 26.3 (17C529): ARCHIVE SUCCEEDED, unsigned Amika-unsigned.ipa, 37 files, check_ipa ok. Routes: ./resideload.sh --check (read-only verdict); way 1 (Xcode's own install) when Xcode has developer services for the iOS; way 1b (--way-1b) builds and signs on the Mac, makes build/Amika.ipa, installs with pymobiledevice3 or ideviceinstaller, or Apple Configurator; way 3 is TestFlight (paid $99/yr, inert without secrets). Sideloadly strips Watch apps on a free Apple ID; AltStore cannot install them. Not measured on the user's devices: whether a watchOS 27 Watch registers to a free team, and whether the Watch app installs by itself after way 1b.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["bc738fe8:L430 agent","bc738fe8:L431 tool","bc738fe8:L477 agent"],"by":["claude-code","person"]} -->

## F-install-and-setup-02 Installing on the user's iPhone (iOS 27) from Xcode 26.3: unknown; no free tool installs the Watch app
The user's iPhone: iPhone 17 Pro Max, iOS 27 (his words: iOS 27.2.1 (24B156)); it has Apple's on-device model (D-70 in docs/DECISIONS.md). His Mac runs Xcode 26.3 at most (F-mac-01). Whether Xcode 26.3 can install onto iOS 27: not known, not measured (Apple's requirements table gives no upper device version; one report seen only as a search summary says Xcode 26.2 had no developer services for an iOS 27.2 beta phone; devicectl install fails when the developer disk image cannot be mounted). If refused: Sideloadly strips Watch apps on a free Apple ID and AltStore does not sign them, so the Watch app has no free route found yet; being checked: sign on the Mac, install with Apple Configurator, ideviceinstaller or pymobiledevice3. A paid Apple Developer account with TestFlight does not depend on the Mac (the user's decision). The Watch's OS version was not restated (26.1 was said earlier that day). Sources: docs/INSTALL.md once the device-day branch merges.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[]} -->

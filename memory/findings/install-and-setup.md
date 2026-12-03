---
title: Install and setup
type: findings
---
# Install and setup

## F-install-01 No-Mac install: AltStore/SideStore can't install Watch apps; CI-built app has no private art
User has no Mac (CI counts as their Mac, D-019). docs/INSTALL.md's tested path needs a Mac; AltStore/SideStore can't install a Watch app (altstoreio/AltStore#229); WatchBridge on Windows is an untested candidate. A CI-built app can't contain the private art (D-009). Routed 2026-12-02: installer session builds an unsigned .ipa in .github/workflows/ipa.yml + Windows-first INSTALL.md; alive session serves the art pack from the Bridge (/art/manifest, /art/file) and the apps download it at runtime.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-installer-01 Bridge needs Python 3.12+, not 3.11
numpy 2.5.5 (pinned) needs Python 3.12+, so spec 6.2's 3.11 minimum was already broken; pyproject requires-python >=3.12, .python-version 3.13, uv installs it.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-setup-01 The user has a Mac laptop and no Windows PC; OpenAmika's host is not decided
User, 2026-12-02: 'I have a Mac laptop' and, asked which computer runs OpenAmika and the Bridge, 'Not sure, I don't have a PC windows'. Spec 17.4 and the docs assumed a Windows PC with NVIDIA. Consequences: D-52 (native macOS companion app, browser interface paused), the Mac builds/installs the apps with Xcode, OpenAmika-on-Mac feasibility under study, laptop sleep means Lite fallback. The user declined a self-hosted CI runner on the Mac.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-setup-02 OpenAmika on a Mac: probable on Apple Silicon; full persona needs 32 GB+; B-hybrid for 16-24 GB
Study 2026-12-02 (docs/OPENAMIKA_ON_MAC.md): OpenAmika eaf2a641 has Apple Silicon paths, 205/209 pins have macOS 14 arm64 wheels, no CUDA-only code; macOS untested by its authors. Persona needs a 26B+ model (~30 GB total), so real OpenAmika needs 32 GB+. Default Mac route B-hybrid: OpenAmika's voice server (her exact voice) + amika-brain on Ollama (session mac-brain), installed by setup-mac.sh (session mac-setup). OpenAmika's default LLM route is OpenRouter (paid): never use it (R-001). Mac setup bug: setup_core.py leaves speech/embedder on cuda for device mac.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

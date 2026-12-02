---
title: Install
type: findings
---
# Install

## F-install-01 No-Mac install: AltStore/SideStore can't install Watch apps; CI-built app has no private art
User has no Mac (CI counts as their Mac, D-019). docs/INSTALL.md's tested path needs a Mac; AltStore/SideStore can't install a Watch app (altstoreio/AltStore#229); WatchBridge on Windows is an untested candidate. A CI-built app can't contain the private art (D-009). Routed 2026-12-02: installer session builds an unsigned .ipa in .github/workflows/ipa.yml + Windows-first INSTALL.md; alive session serves the art pack from the Bridge (/art/manifest, /art/file) and the apps download it at runtime.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-installer-01 Bridge needs Python 3.12+, not 3.11
numpy 2.5.5 (pinned) needs Python 3.12+, so spec 6.2's 3.11 minimum was already broken; pyproject requires-python >=3.12, .python-version 3.13, uv installs it.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

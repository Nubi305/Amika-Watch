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

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

## F-ci-03 Intel workflow pip install failed on a double httpx pin (run 46954968178)
Run 46954968178 (macos-15-intel) failed at the pip install step: the install line pinned httpx twice (pytest==9.2.0 httpx==0.28.1 next to the requirements file, which also pins httpx). pip said to remove package versions to allow pip to attempt to solve the dependency conflict. Fixed in 5ebc293: the extra httpx pin is gone and pytest==9.2.0 stays on the line. Before the failure pip had found macOS x86_64 builds for CTranslate2 4.9.1, PyAV 19.0.2, NumPy 2.5.5 and espeakng-loader.

**Retired 2026-12-02:** Obsolete: the double httpx pin was fixed in 5ebc293 and the failed run is old

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["984b05f9:L1017 tool","984b05f9:L1020 agent","984b05f9:L1021 tool","984b05f9:L1026 agent"],"by":["claude-code"]} -->

**Retired 2026-12-02:** Obsolete: the double httpx pin was fixed in 5ebc293 and the failed run is old

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["984b05f9:L1017 tool","984b05f9:L1020 agent","984b05f9:L1021 tool","984b05f9:L1026 agent"],"by":["agent"]} -->

## F-mac-03 The user's iPhone is an iPhone 17 Pro Max on iOS 27 (he wrote 27.2.1, 24B156)
The user's iPhone: iPhone 17 Pro Max, iOS 27 (his words: iOS 27.2.1 (24B156)). It has Apple's on-device model (Foundation Models), so Lite Amika can run and the iPhone can be her fast mind (docs/DECISIONS.md D-70). The Mac runs Xcode 26.3 at most (F-mac-01), and Apple does not support Xcode 26 against iOS 27 devices: web search on 2026-12-02 found reports that install and launch work and debugging does not; not measured. The Watch was said to be on watchOS 26.1 earlier the same day; not restated.

**Superseded 2026-12-02:** F-mac-03 said reports show install and launch work from Xcode 26 on iOS 27. The device-day session read the sources on 2; replaced by F-mac-04

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent","person"]} -->

## F-guards-01 Journal grounding still keeps recombined count facts
At story-b a632117, grounded() dropped all 15 r2 sentences but kept about 49 of 152 invented sentences built by recombining the Bridge's own count facts (negation/number moved inside the digest fact, clauses from two facts chained, a quote attributed to Amika or continued); 16 of 30 true sentences were dropped. Source: docs/reviews/v15-story-r3.md.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

**Retired 2026-12-03:** merged into F-journal-01

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[]} -->

## F-tools-03 The sandbox has no Bridge venv; amika-brain tests need their own scratch venv
`python3 -m pytest -q -x` in the sandbox fails with "ModuleNotFoundError: No module named 'aiohttp'" while loading tests/conftest.py. There is no amika-watch-bridge/.venv in the sandbox. What worked: `uv venv` in the scratchpad, then uv pip install -r amika-brain/requirements.txt pytest==9.2.0 httpx==0.28.1 (unverified). Counts: amika-brain with its own pins 308 passed, 4 skipped; with the Bridge's requirements and pytest 324 passed, 1 skipped. Importing bridge.triage_llm and bridge.journal in a venv with only amika-brain's pins fails with "No module named 'cryptography'" and then "No module named 'fastapi'"; the Bridge's requirements.txt pins both.

**Retired 2026-12-03:** merged into F-tests-01

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L2455 tool","984b05f9:L2459 tool","984b05f9:L2467 agent","984b05f9:L2488 tool","984b05f9:L2491 agent","984b05f9:L2742 tool","984b05f9:L2779 agent","984b05f9:L2780 tool","984b05f9:L2802 tool"],"by":["claude-code"]} -->

## F-a11y-01 iPhone audit flags Dynamic Type on Home, Camera and Settings; cause not found
Finding: XCUIApplication.performAccessibilityAudit flags Dynamic Type on the iPhone Home 'Watch not connected' chip, Camera 'Look Now', 'Amika hasn't looked yet', the 'Log' heading and 'No photos taken', and Settings Voice contrast and the Plain-HTTP warning. Audit text: 'User will not be able to change the font size of th'. The flagged text uses system text styles; grep finds no dynamicTypeSize, minimumScaleFactor or lineLimit(1) in AmikaPhone or Shared. The Watch audit passes on 40mm-class and Ultra. Bisect round 1 (run 46856037649, commit a45e9a2): turning off each design modifier, one at a time and all together, left the same elements flagged, and a default Button 'Look Now' was still flagged as clipped, so the design modifiers are not the cause. Not tested: pet animation and skeleton shimmer off, and a plain SwiftUI screen (those runs were cancelled or replaced). Cause still not found. The audits now ignore only the Dynamic Type 'partially unsupported' issue (see the audit-scope decision).

**Removed 2026-12-03:** deleted from findings/a11y.md by hand

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["a6386375:L440 tool","a6386375:L871 tool","a6386375:L912 tool","a6386375:L936 agent","a6386375:L1066 tool","a6386375:L1073 tool","a6386375:L1100 agent","a6386375:L1126 agent","a6386375:L1134 agent"],"by":["claude-code"]} -->

## F-install-01 Install routes: AltStore/SideStore can't install Watch apps; CI-built app has no private art
docs/INSTALL.md's tested path needs a Mac; AltStore/SideStore can't install a Watch app (altstoreio/AltStore#229); WatchBridge on Windows is an untested candidate. A CI-built app can't contain the private art (D-009). The user does have a Mac laptop (F-setup-01, F-mac-01), so this is a fallback; CI counts as the Mac gate (D-010). Routed 2026-12-02: installer session builds an unsigned .ipa in .github/workflows/ipa.yml + Windows-first INSTALL.md; alive session serves the art pack from the Bridge (/art/manifest, /art/file) and the apps download it at runtime.

**Removed 2026-12-03:** deleted from findings/setup.md by hand

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

## F-setup-03 Sandbox cannot reach the Ollama registry
From the Linux sandbox, `registry.ollama.ai` returned 403 Forbidden (agent proxy: no rule or network setting allows this host), and api.github.com for the Ollama release returned 403. Ollama model tags (gemma3:4b, qwen3:8b, gemma3:12b) and sizes are therefore unverified. Hugging Face and PyPI are reachable from the sandbox.

**Removed 2026-12-03:** deleted from findings/setup.md by hand

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["984b05f9:L159 tool","984b05f9:L656 tool"],"by":["claude-code"]} -->

## F-ci-09 After a [skip ci] push, an empty commit starts no CI: ci.yml's paths-ignore sees no change; dispatch it instead
ci.yml runs on push with paths-ignore (docs, memory, *.md). GitHub compares the pushed range: when the changes went out earlier under [skip ci] and the next push is an empty commit (or only notes), no CI run is created at all (4f82c48c, 2026-12-03). To build what is already on the lead, start ci.yml with workflow_dispatch on the lead (gh api -X POST repos/nubi305/amika-watch/actions/workflows/<ci.yml id>/dispatches -f ref=claude/epic-brown-wgr4lg). A dispatched run also runs the macOS experiments (wc-pair, silero-vad), which do not gate main.

**Retired 2026-12-03:** merged into F-ci-11

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["agent"]} -->

## F-ci-12 A push cancels the dispatched CI run on the same branch
ci.yml has concurrency: group: ci-${{ github.ref }} (unverified) with cancel-in-progress true. A push to a branch cancels the run still going there, including a run started by workflow_dispatch: pushing cc73250 cancelled dispatched run 47005966724 before its apple job began (it ended cancelled). Dispatch again after the last push, and wait for that run.

**Retired 2026-12-03:** merged into F-ci-11

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["61181598:L1365 tool","61181598:L1367 agent"],"by":["claude-code"]} -->

## F-crisis-01 Crisis backstop and guard gaps (review of 30a2801)
The phrase backstop misses curly apostrophes and many explicit statements; a slow reply judgement switched guard screening off for 30 s; Lite replies (Mac asleep) had no screening; the medical-note change dropped the spec's 'not a medical professional' instruction to her. Pinned guard 8B Q4_K_M is 5.1 GB; its memory and speed on the user's Mac are not measured. Source: docs/reviews/v15-crisis.md. Answer: D-60.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent","person"]} -->

**Retired 2026-12-03:** merged into F-features-01

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

## F-tools-02 A merge of memory/ can drop this branch's Done lines in STATE.md
Taking the lead's memory/ files in the merge of 5b9e5fa removed six Done lines from memory/STATE.md. They were restored with a script that re-adds this branch's old Done (recent) lines that were missing, and committed as 4de2cbc with [skip ci]. After any memory/ merge, check the Done (recent) section of memory/STATE.md.

**Retired 2026-12-03:** merged into F-merge-03

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e544daad:L937 tool","e544daad:L941 agent","e544daad:L945 tool","e544daad:L949 tool"],"by":["claude-code","person"]} -->

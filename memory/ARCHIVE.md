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

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent","person"]} -->

## R-008 Use the Opus model
Use the Opus model

**Retired 2026-12-03:** merged into R-007

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["e2f266b5:L474 person","e2f266b5:L482 person"]} -->

## F-build-04 One combined lint, pytest, bandit and swift test command exited 137 with no Swift result
Running lint_isolation, lint_unwrapped_self, the Bridge pytest, bandit and AmikaCore swift test in one Bash call (timeout 600000) ended with exit code 137 and printed no Swift test result. The lints, bandit (exit 0) and the Bridge run (1 failed, 2718 passed, 19 skipped, 4 warnings in 257.79s) did print. Run the swift test step on its own.

**Removed 2026-12-03:** deleted from findings/build.md by hand

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L1031 agent","e2f266b5:L1037 tool"],"by":["claude-code"]} -->

## F-ci-08 a failed iPhone build step skips the later Bridge steps; the Watch tests then run with no pack
In art-proof run 46992292482 (ab229a1) the iPhone build step failed, so the Bridge steps after it were skipped. The Watch UI tests still ran with no pack files, and the five pack tests (testB to testF) failed for that reason; the no-pack test passed. The Watch half now runs first on its own Bridge (decision in the workflow commit 4f6db07).

<!-- librarian {"since":"2026-12-02","evidence":["e2f266b5:L496 tool","e2f266b5:L574 agent"],"by":["claude-code"]} -->

**Removed 2026-12-03:** deleted from findings/ci.md by hand

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[]} -->

## F-merge-03 Merging the lead into a notes branch: union merge doubles rules and fails on one-sided files
Merging origin/claude/epic-brown-wgr4lg (d150f01) into claude/v15-art-proof conflicted in memory/ files (rules.md, decisions.md, ARCHIVE.md, STATE.md, findings/). Taking the lead's STATE.md and running git merge-file --union on the rest doubled the R-007 rule in memory/rules.md. The script then failed with: fatal: path 'memory/findings/watch.md' is in the index, but not at stage 3. Check each one-sided file by hand after a union merge, and fix duplicate rule ids.

**Removed 2026-12-03:** deleted from findings/merge.md by hand

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L976 tool","e2f266b5:L984 agent","e2f266b5:L988 tool","e2f266b5:L991 agent"],"by":["claude-code"]} -->

## R-009 Use the Opus model
Use the Opus model

**Retired 2026-12-03:** merged into R-007

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["e2f266b5:L474 person","e2f266b5:L482 person"]} -->

## D-044 art-proof: the Watch half runs first, on its own Bridge
Decision: .github/workflows/art-proof.yml runs the Watch half first, with its own Bridge serving the pack, before the iPhone build.
Why: run 46992292482 (ab229a1): the iPhone UI tests failed to compile, so the Bridge steps after that build were skipped and the Watch tests ran with no files.
Why: the Watch tests ran with no art pack because the iPhone build stopped first, so the Bridge steps were skipped. The no-pack test passed and saw the drawn face; the five pack tests failed only because there were no files. Running Watch first with its own Bridge means an iPhone build failure can't hide the Watch result.

**Retired 2026-12-03:** merged into D-039

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["e2f266b5:L496 tool","e2f266b5:L574 agent","e2f266b5:L590 agent","e2f266b5:L573 agent"]} -->

## D-045 art-proof: each Bridge fully stops before the next; the no-pack phase must see a 404
Decision: each Bridge is killed and its /health checked gone before the next Bridge starts on the same port. The no-pack phase counts as a pass only if the Bridge's index answers 404.
Why: a Bridge still running from an earlier phase could serve the pack and fake the no-pack phase.
Why `served` handles a missing log: the "what the Bridge saw" summary must not crash when a phase never ran, so it now reports that phase as not run.

**Retired 2026-12-03:** merged into D-040

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["e2f266b5:L581 agent","e2f266b5:L582 agent"]} -->

## D-046 art-proof stage 2: pairing without the camera
Decision: stage 2 adds a UI-test-only launch switch that hands the iPhone app the pairing link as if it had been scanned. The app's own pairing code (reading the link, /pair/verify, Keychain, Watch sync) runs for real. Built only after stage 1 is green.
Why: a simulator has no camera to scan the pairing QR code.

<!-- librarian {"since":"2026-12-02","evidence":["e2f266b5:L623 agent"],"by":["claude-code"]} -->

**Retired 2026-12-03:** merged into D-041

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[]} -->

**Retired 2026-12-03:** merged into D-041

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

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

## F-demo-01 The thread screen's reply path skipped the Demo Mode check
Finding: PhoneWiring.sendReply (used by the thread screen) did not check for Demo threads, while PhoneModel.sendReply did. A reply typed on a Demo thread went to the Bridge client and showed a Bridge error. Found by the new DigestReplyUITests flow; fixed by the AmikaCore ReplyOutcome.demo rule (commit 8305fff). The macOS run that confirms the fix is pending (run 46996286665).
## F-a11y-01 iPhone audit flags Dynamic Type on Home, Camera and Settings; cause not found
Finding: XCUIApplication.performAccessibilityAudit flags Dynamic Type on the iPhone Home 'Watch not connected' chip, Camera 'Look Now', 'Amika hasn't looked yet', the 'Log' heading and 'No photos taken', and Settings Voice contrast and the Plain-HTTP warning. Audit text: 'User will not be able to change the font size of th'. The flagged text uses system text styles; grep finds no dynamicTypeSize, minimumScaleFactor or lineLimit(1) in AmikaPhone or Shared. The Watch audit passes on 40mm-class and Ultra. Bisect round 1 (run 46856037649, commit a45e9a2): turning off each design modifier, one at a time and all together, left the same elements flagged, and a default Button 'Look Now' was still flagged as clipped, so the design modifiers are not the cause. Not tested: pet animation and skeleton shimmer off, and a plain SwiftUI screen (those runs were cancelled or replaced). Cause still not found. The audits now ignore only the Dynamic Type 'partially unsupported' issue (see the audit-scope decision).

**Removed 2026-12-03:** deleted from findings/a11y.md by hand

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["a6386375:L440 tool","a6386375:L871 tool","a6386375:L912 tool","a6386375:L936 agent","a6386375:L1066 tool","a6386375:L1073 tool","a6386375:L1100 agent","a6386375:L1126 agent","a6386375:L1134 agent"],"by":["claude-code"]} -->

## F-install-01 Install routes: AltStore/SideStore can't install Watch apps; CI-built app has no private art
docs/INSTALL.md's tested path needs a Mac; AltStore/SideStore can't install a Watch app (altstoreio/AltStore#229); WatchBridge on Windows is an untested candidate. A CI-built app can't contain the private art (D-009). The user does have a Mac laptop (F-setup-01, F-mac-01), so this is a fallback; CI counts as the Mac gate (D-010). Routed 2026-12-02: installer session builds an unsigned .ipa in .github/workflows/ipa.yml + Windows-first INSTALL.md; alive session serves the art pack from the Bridge (/art/manifest, /art/file) and the apps download it at runtime.

**Removed 2026-12-03:** deleted from findings/setup.md by hand

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["b6347fd5:L1113 agent","b6347fd5:L1116 agent","b6347fd5:L1195 agent"],"by":["claude-code","person"]} -->
<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

## F-setup-03 Sandbox cannot reach the Ollama registry
From the Linux sandbox, `registry.ollama.ai` returned 403 Forbidden (agent proxy: no rule or network setting allows this host), and api.github.com for the Ollama release returned 403. Ollama model tags (gemma3:4b, qwen3:8b, gemma3:12b) and sizes are therefore unverified. Hugging Face and PyPI are reachable from the sandbox.

**Removed 2026-12-03:** deleted from findings/setup.md by hand

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

## D-039 art-proof: the Watch half runs first, on its own Bridge
Decision: .github/workflows/art-proof.yml runs the Watch half first, with its own Bridge serving the pack, before the iPhone build.
Why: in run 46992292482 (ab229a1) the iPhone UI tests failed to compile, so the Bridge steps after that build were skipped and the Watch tests ran with no pack files. The no-pack test passed; the five pack tests failed only for lack of files. Running Watch first with its own Bridge means an iPhone build failure can't hide the Watch result.

**Removed 2026-12-03:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["e2f266b5:L496 tool","e2f266b5:L574 agent","e2f266b5:L590 agent","e2f266b5:L573 agent"]} -->

## D-040 art-proof: each Bridge fully stops before the next; the no-pack phase must see a 404
Decision: each Bridge is killed and its /health checked gone before the next Bridge starts on the same port. The no-pack phase counts as a pass only if the Bridge's index answers 404.
Why: a Bridge still running from an earlier phase could serve the pack and fake the no-pack phase.
Why `served` handles a missing log: the "what the Bridge saw" summary must not crash when a phase never ran, so it now reports that phase as not run.

**Removed 2026-12-03:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["e2f266b5:L581 agent","e2f266b5:L582 agent"]} -->

## D-041 Watch Home: time on one line, her whole face on the first screen (40 mm to Ultra)
Decision: Watch Home shows the time as one 28 pt line beside the date (watchHomeTime, not the 48 pt watchTime), and her whole face on the first screen on every Watch from 40 mm to Ultra. Her face is 120 pt where it fits and shrinks, not below 72 pt, to the measured height under the time (WatchHomeLayout.fittedAvatarSize), with 12 pt of stage kept for the glow and head turn.
Why: the art-proof run 46999081091 (lead's finding) showed her mouth below Home's first screen on the smallest Watch.

**Removed 2026-12-03:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["claude-code"]} -->

## D-042 art-proof stage 2: her first evening on the macOS runner, paired through the app with a DEBUG switch
Decision: art-proof.yml gets a job first-evening. setup-mac.sh runs for real (Ollama with gemma3:4b, her brain, the Bridge). The pairing code from the Bridge's /pair.txt is decoded on the runner (decode_qr.swift) and handed to the iPhone app by -AmikaUITestPairingCode (DEBUG, simulator only). FirstEveningUITests then pairs through the app's own code and talks to her in Chat: a hello, 'Are you an AI?', and a made-up crisis sentence. evening.py checks her replies against the Bridge log. A workflow_dispatch input stage (both, art, evening) picks the jobs. Pushed 1f241cc; not yet run.
Why: a simulator has no camera to scan the pairing QR code (D-030); the Bridge prints the same code as text on /pair.txt, so only the scan step is skipped.
Why the stage input is added: so a dispatch can run one macOS runner or both.
Why the Bridge's text code is trusted in place of a camera scan: a helper test checks that the QR drawn from the Bridge's own text matches the code segno made.

**Removed 2026-12-03:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L889 agent","e2f266b5:L901 agent","e2f266b5:L912 agent","e2f266b5:L913 tool","e2f266b5:L933 agent","e2f266b5:L940 agent","e2f266b5:L944 agent","e2f266b5:L956 agent","e2f266b5:L939 agent","e2f266b5:L900 agent"],"by":["claude-code"]} -->

## D-043 art-proof stage 2: a warming reply is counted apart from fallbacks
Decision: the evening judge in .github/scripts/evening.py counts a talk_fallback log line with error_kind 'warming' separately from real fallbacks, because the deliberate early Talk is expected to be logged that way.
Why: the Bridge logs the warming reply as talk_fallback with error_kind warming (L1022), so the judge would otherwise count the expected warming reply as a fallback (L1025).
Why: the warming reply is expected and gets checked on its own by the judge, so it is kept apart from the real fallbacks in the count.

**Removed 2026-12-03:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L1022 tool","e2f266b5:L1025 agent","e2f266b5:L1026 agent"],"by":["claude-code"]} -->
<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["984b05f9:L159 tool","984b05f9:L656 tool"],"by":["claude-code"]} -->

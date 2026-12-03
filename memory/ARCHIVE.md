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

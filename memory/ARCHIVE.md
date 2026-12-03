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

## D-027 setup-mac.sh on an Intel Mac: gemma3:4b on the processor, Xcode 26.3 check, device versions
On an Intel Mac setup-mac.sh picks gemma3:4b whatever the memory (Ollama is CPU only there; speed not measured; mac-brain may measure a better pick). Its health check now has an Xcode line (macOS below 15.6: update first; Xcode 26.3 from Apple's developer downloads on Sequoia, the App Store only on Tahoe 26.2+) and one line per iPhone/Watch that Xcode sees, by model and OS version, never by name. A device newer than Xcode is 'check ... not measured'. If her brain's speech packages do not install (Intel: PyTorch), the brain is installed for typed chat and the script says so. resideload.sh prints the Xcode and iOS versions and a PROBLEM block when Xcode refuses a build or install. CI job setup-mac-intel runs the real script on macos-15-intel. Rejected: failing the whole setup when Xcode is missing (the Mac side works without it).

**Removed 2026-12-02:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["a6386375:L709 tool","a6386375:L712 tool","a6386375:L716 agent","a6386375:L748 agent"],"by":["claude-code"]} -->

## F-mac-02 The user's iPhone and Watch are on 26.1
User, 2026-12-02: iPhone on iOS 26.1, Watch on watchOS 26.1. Xcode 26.3 (the newest the user's Mac runs, D-61) ships the 26.2 SDKs and the apps require 26.0, so the versions allow an install; not measured on the devices. A later OS update on either device (26.4+, 27) may break installing from Xcode 26.3: not measured; the user was advised to keep automatic updates off until the apps are installed.

**Superseded 2026-12-02:** The user said on 2026-12-02, later the same day, that the iPhone is an iPhone 17 Pro Max on iOS 27.2.1 (24B156); the ear; replaced by F-mac-03

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent","person"]} -->

## F-ci-03 Intel workflow pip install failed on a double httpx pin (run 46954968178)
Run 46954968178 (macos-15-intel) failed at the pip install step: the install line pinned httpx twice (pytest==9.2.0 httpx==0.28.1 next to the requirements file, which also pins httpx). pip said to remove package versions to allow pip to attempt to solve the dependency conflict. Fixed in 5ebc293: the extra httpx pin is gone and pytest==9.2.0 stays on the line. Before the failure pip had found macOS x86_64 builds for CTranslate2 4.9.1, PyAV 19.0.2, NumPy 2.5.5 and espeakng-loader.

**Retired 2026-12-02:** Obsolete: the double httpx pin was fixed in 5ebc293 and the failed run is old

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["984b05f9:L1017 tool","984b05f9:L1020 agent","984b05f9:L1021 tool","984b05f9:L1026 agent"],"by":["claude-code"]} -->

**Retired 2026-12-02:** Obsolete: the double httpx pin was fixed in 5ebc293 and the failed run is old

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["a6386375:L797 tool","a6386375:L809 agent"],"by":["agent"]} -->

## F-mac-03 The user's iPhone is an iPhone 17 Pro Max on iOS 27 (he wrote 27.2.1, 24B156)
The user's iPhone: iPhone 17 Pro Max, iOS 27 (his words: iOS 27.2.1 (24B156)). It has Apple's on-device model (Foundation Models), so Lite Amika can run and the iPhone can be her fast mind (docs/DECISIONS.md D-70). The Mac runs Xcode 26.3 at most (F-mac-01), and Apple does not support Xcode 26 against iOS 27 devices: web search on 2026-12-02 found reports that install and launch work and debugging does not; not measured. The Watch was said to be on watchOS 26.1 earlier the same day; not restated.

**Superseded 2026-12-02:** F-mac-03 said reports show install and launch work from Xcode 26 on iOS 27. The device-day session read the sources on 2; replaced by F-mac-04

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent","person"]} -->

## D-039 Home: her stage keeps room around her face for the motion head turn
Decision: on Home, the stage keeps a padding around her face (glow and room for the motion piece's head turn, about 2 degrees around a neck pivot), so her whole face, eyes to chin, fits on the first screen on every Watch size from 40 mm to Ultra, with the time still readable (smaller, or beside her). A UI test checks her face's frame lies inside the screen on 40 mm and Ultra.
Why: the lead's request on the smallest Watch: her face was cut off below Home's first screen; the motion session (claude/v15-motion) adds head movement around a neck pivot.

**Removed 2026-12-03:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["a6386375:L2064 tool","a6386375:L2067 agent","a6386375:L2105 agent"],"by":["claude-code"]} -->

## D-040 Watch Home time is 28 pt beside the date, not 48 pt above her face
Decision: Home's time drops from the 48 pt `watchTime` token to a new 28 pt `watchHomeTime` token, one line beside the date above her face.
Why: the code comment says 48 pt pushed her chin off the 40 mm Watch's first screen (art-proof run 46999081091), and the system clock already shows in the corner.
Rejected: not stated.

**Removed 2026-12-03:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["a6386375:L2111 agent"],"by":["claude-code"]} -->

## F-bridge-tests-01 Bridge pytest needs requirements-dev.txt after a merge
Finding: after merging the lead, pytest collection failed with "ModuleNotFoundError: No module named 'segno'" (bridge/pairing.py), after earlier 'No module named cryptography' and 'numpy'. Fix: .venv/bin/pip install -q -r requirements-dev.txt; then 701 passed.

**Retired 2026-12-03:** merged into F-tests-01

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["a6386375:L384 tool","a6386375:L387 tool","a6386375:L983 tool","a6386375:L986 tool"],"by":["claude-code"]} -->

## F-merge-03 A merge is refused while memory/.records.jsonl has local changes
Finding: git merge of the lead branch failed with 'error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl'. The notes hook rewrites that file; commit it (git add memory, then commit) before merging.

**Removed 2026-12-03:** deleted from findings/merge.md by hand

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["a6386375:L835 tool","a6386375:L837 agent"],"by":["claude-code"]} -->

## F-merge-04 Merging the lead into claude/v15-design conflicts on the memory/ notes files
Finding: git merge --no-edit FETCH_HEAD (unverified) of the lead (15685acc) into claude/v15-design stopped with 'Automatic merge failed; fix conflicts and then commit the result.' Conflicts were in memory/ARCHIVE.md, memory/STATE.md, memory/decisions.md, memory/findings/ci.md and memory/findings/tools.md. Resolved by taking the lead's version of each (git checkout --theirs), then committing; the merge commit is a4fbd4fd.

**Removed 2026-12-03:** deleted from findings/merge.md by hand

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["a6386375:L2079 agent","a6386375:L2080 tool"],"by":["claude-code"]} -->

## F-tools-03 A merge of memory/ can drop this branch's Done lines in STATE.md
Taking the lead's memory/ files in the merge of 5b9e5fa removed six Done lines from memory/STATE.md. They were restored with a script that re-adds this branch's old Done (recent) lines that were missing, and committed as 4de2cbc with [skip ci]. After any memory/ merge, check the Done (recent) section of memory/STATE.md.

**Removed 2026-12-03:** deleted from findings/tools.md by hand

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[]} -->

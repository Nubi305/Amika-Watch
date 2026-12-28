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

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["claude-code","person"]} -->

**Removed 2026-12-02:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["claude-code"]} -->

**Removed 2026-12-02:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["e544daad:L26 agent","e544daad:L124 agent","e544daad:L148 agent","e544daad:L149 tool","e544daad:L151 tool","e544daad:L191 agent","e544daad:L193 agent"],"by":["claude-code","person"]} -->

## F-mac-02 The user's iPhone and Watch are on 26.1
User, 2026-12-02: iPhone on iOS 26.1, Watch on watchOS 26.1. Xcode 26.3 (the newest the user's Mac runs, D-61) ships the 26.2 SDKs and the apps require 26.0, so the versions allow an install; not measured on the devices. A later OS update on either device (26.4+, 27) may break installing from Xcode 26.3: not measured; the user was advised to keep automatic updates off until the apps are installed.

**Superseded 2026-12-02:** The user said on 2026-12-02, later the same day, that the iPhone is an iPhone 17 Pro Max on iOS 27.2.1 (24B156); the ear; replaced by F-mac-03

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent","person"]} -->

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

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

**Removed 2026-12-03:** deleted from findings/a11y.md by hand

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["a6386375:L440 tool","a6386375:L871 tool","a6386375:L912 tool","a6386375:L936 agent","a6386375:L1066 tool","a6386375:L1073 tool","a6386375:L1100 agent","a6386375:L1126 agent","a6386375:L1134 agent"],"by":["claude-code","person"]} -->

## F-setup-03 Sandbox cannot reach the Ollama registry
From the Linux sandbox, `registry.ollama.ai` returned 403 Forbidden (agent proxy: no rule or network setting allows this host), and api.github.com for the Ollama release returned 403. Ollama model tags (gemma3:4b, qwen3:8b, gemma3:12b) and sizes are therefore unverified. Hugging Face and PyPI are reachable from the sandbox.

**Removed 2026-12-03:** deleted from findings/setup.md by hand

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["984b05f9:L159 tool","984b05f9:L656 tool"],"by":["agent","person"]} -->

## D-039 D-72 (lead): one helper for every Bridge Ollama call; on B-lite her model keeps keep_alive -1 and num_ctx 4096
Decision: bridge/ollama_options.py builds the body of every Bridge request to Ollama: mail sorting (bridge/triage_llm.py), the journal (journal.py), Look (vision.py) and the crisis guard (crisis.py, which was 30m). A new Bridge setting MAC_TIER (a, b-hybrid or b-lite, which setup-mac.sh is asked to write) turns on the Mac settings: on b-lite, calls to her model send keep_alive -1 and num_ctx 4096, the same as her brain's Intel tier. Other tiers and other models are unchanged. amika-brain's warm-up load now sends her num_ctx too. Pushed as 84762c0, under the merge f6f51f6. Not measured.
Why: the lead decided D-72 (L2812, L2821). The Bridge's own calls could reload or unload her model; this was read from the code, not measured (F-intel-keep-alive-01).
Why amika-brain's warm-up load now sends num_ctx: her brain's own load call sent no num_ctx, so Ollama could load her model with its default context and then reload it at the warm-up.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L2668 agent","984b05f9:L2764 agent","984b05f9:L2812 agent","984b05f9:L2821 agent","984b05f9:L2797 tool","984b05f9:L2763 agent"],"by":["claude-code"]} -->

**Removed 2026-12-03:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L2668 agent","984b05f9:L2764 agent","984b05f9:L2812 agent","984b05f9:L2821 agent","984b05f9:L2797 tool","984b05f9:L2763 agent"],"by":["agent"]} -->

## D-040 Intel measuring: each model capped at 900 s, thread rows last
Decision: amika-brain.measure runs with --budget 900 on the Intel workflow; a row over its budget is stopped and reported, and the other rows still run. The 6-thread row runs last.
Why: run 46977029603 ran past the job's limit inside the Measure step and wrote no table (F-mac-07).

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L2280 agent","984b05f9:L2286 agent","984b05f9:L2291 agent","984b05f9:L2372 agent"]} -->

**Removed 2026-12-03:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["e2f266b5:L581 agent","e2f266b5:L582 agent"],"by":["claude-code"]} -->

**Removed 2026-12-03:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L2280 agent","984b05f9:L2286 agent","984b05f9:L2291 agent","984b05f9:L2372 agent"],"by":["claude-code","person"]} -->

## D-042 Intel Mac: Ollama thread count is the physical core count, never the logical; the Bridge's B-lite calls send the same
Decision: on an Intel Mac her brain sends num_thread = the physical core count (hardware physical_cores(): `sysctl -n hw.physicalcpu` on a Mac, distinct core ids in /proc/cpuinfo on Linux) in her warm-up load and in every chat. AMIKA_BRAIN_NUM_THREAD overrides it. On the Bridge's B-lite tier (MAC_TIER b-lite), calls to her model send the same count; OLLAMA_NUM_THREAD overrides it. Apple Silicon is unchanged (Ollama's own choice).
Why: on the 4-core Intel runner (run 46999575919) 4 threads beat Ollama's default (persona read 60.1 s vs 140.9 s; first word 6.8 s vs 8.7 s), and 6 threads on its 4 CPUs did not finish within 900 s. The lead's instruction: set num_thread to the physical core count on Intel, never the logical count, with a test. A different num_thread makes Ollama reload her model (Ollama source server/sched.go, reloadReason), so the Bridge must send the same count.
Rejected: Ollama's default thread choice (slower persona read); the logical core count (did not finish).
Not measured on the user's 6 physical cores.

**Removed 2026-12-03:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L889 agent","e2f266b5:L901 agent","e2f266b5:L912 agent","e2f266b5:L913 tool","e2f266b5:L933 agent","e2f266b5:L940 agent","e2f266b5:L944 agent","e2f266b5:L956 agent","e2f266b5:L939 agent","e2f266b5:L900 agent"],"by":["claude-code"]} -->

**Removed 2026-12-03:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L2947 agent","984b05f9:L2962 tool","984b05f9:L2974 agent","984b05f9:L2979 agent","984b05f9:L3006 agent","984b05f9:L3010 tool","984b05f9:L3013 agent","984b05f9:L3031 agent","984b05f9:L3042 agent","984b05f9:L3062 agent"],"by":["claude-code","person"]} -->

**Removed 2026-12-03:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L2947 agent","984b05f9:L2962 tool","984b05f9:L2974 agent","984b05f9:L2979 agent","984b05f9:L3006 agent","984b05f9:L3010 tool","984b05f9:L3013 agent","984b05f9:L3031 agent","984b05f9:L3042 agent","984b05f9:L3062 agent"],"by":["claude-code"]} -->

## F-ci-10 test_no_unpinned_xcodegen_install expects 2 xcodegen installs; ci.yml has 3 since 191720c
tests/test_ci_tooling.py asserts `.github/scripts/install_xcodegen.sh` appears 2 times in .github/workflows/ci.yml ("the apple job and the wc-pair job"). Since 191720c the lead's ci.yml has 3 uses (the apps split into two macOS jobs). The test fails with `assert 3 == 2` on the lead's own tip too, so it is not from the mac-brain branch. The lead is asked to update the count or the workflow.

**Removed 2026-12-03:** deleted from findings/ci.md by hand

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["claude-code"]} -->

## F-features-01 Crisis backstop and guard gaps (review of 30a2801)
The phrase backstop misses curly apostrophes and many explicit statements; a slow reply judgement switched guard screening off for 30 s; Lite replies (Mac asleep) had no screening; the medical-note change dropped the spec's 'not a medical professional' instruction to her. Pinned guard 8B Q4_K_M is 5.1 GB; its memory and speed on the user's Mac are not measured. Source: docs/reviews/v15-crisis.md. Answer: D-60.

**Removed 2026-12-03:** deleted from findings/features.md by hand

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["person"]} -->

## F-tools-02 A merge of memory/ can drop this branch's Done lines in STATE.md
Taking the lead's memory/ files in the merge of 5b9e5fa removed six Done lines from memory/STATE.md. They were restored with a script that re-adds this branch's old Done (recent) lines that were missing, and committed as 4de2cbc with [skip ci]. After any memory/ merge, check the Done (recent) section of memory/STATE.md.

**Removed 2026-12-03:** deleted from findings/tools.md by hand

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L1889 tool","984b05f9:L1903 tool","984b05f9:L1906 agent","984b05f9:L1933 tool"],"by":["claude-code","person"]} -->

**Removed 2026-12-03:** deleted from findings/tools.md by hand

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e544daad:L937 tool","e544daad:L941 agent","e544daad:L945 tool","e544daad:L949 tool"],"by":["claude-code","person"]} -->

## F-tools-05 the Bridge's pytest has no -n option
Running the Bridge suite with `-n` fails with: python -m pytest: error: unrecognized arguments: -n. Run it without -n: `python -m pytest tests -q -p no:cacheprovider` in amika-watch-bridge/, about 4 minutes.

**Removed 2026-12-03:** deleted from findings/tools.md by hand

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L2683 tool","984b05f9:L2685 agent","984b05f9:L2688 tool"],"by":["claude-code","person"]} -->

## F-features-02 Crisis backstop and guard gaps (review of 30a2801)
The phrase backstop misses curly apostrophes and many explicit statements; a slow reply judgement switched guard screening off for 30 s; Lite replies (Mac asleep) had no screening; the medical-note change dropped the spec's 'not a medical professional' instruction to her. Pinned guard 8B Q4_K_M is 5.1 GB; its memory and speed on the user's Mac are not measured. Source: docs/reviews/v15-crisis.md. Answer: D-60.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent","person"]} -->

**Retired 2026-12-03:** merged into F-crisis-01

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["person"]} -->

## F-install-and-setup-01 Install routes: AltStore/SideStore can't install Watch apps; CI-built app has no private art
docs/INSTALL.md's tested path needs a Mac; AltStore/SideStore can't install a Watch app (altstoreio/AltStore#229); WatchBridge on Windows is an untested candidate. A CI-built app can't contain the private art (D-009). The user has a Mac laptop (F-setup-01, F-mac-01), so this is a fallback; CI counts as the Mac gate (D-010). Routed 2026-12-02: installer session builds an unsigned .ipa in .github/workflows/ipa.yml + Windows-first INSTALL.md; alive session serves the art pack from the Bridge (/art/manifest, /art/file) and the apps download it at runtime.

**Retired 2026-12-03:** merged into F-install-01

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["person"]} -->

## F-mac-11 Ollama 0.40.19 refuses keep_alive sent as the string "-1"
Tried: her brain sent keep_alive "-1" as a JSON string. Ollama 0.40.19 answered HTTP 400 with `time: missing unit in duration "-1"` on every load (Intel run 47005251901). Her brain stayed in 'waiting' and the slot check could not start. Worked instead: wire_keep_alive in amika-brain/amika_brain/ollama.py sends a plain number of seconds as a JSON number (-1 as -1). Not measured on a Mac.

**Retired 2026-12-03:** merged into D-043

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L3102 tool","984b05f9:L3093 agent","984b05f9:L3105 agent","984b05f9:L3111 agent","984b05f9:L3115 tool","984b05f9:L3328 agent","984b05f9:L3344 tool","984b05f9:L3383 agent"],"by":["claude-code","person"]} -->

**Retired 2026-12-03:** merged into D-043

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L3102 tool","984b05f9:L3093 agent","984b05f9:L3105 agent","984b05f9:L3111 agent","984b05f9:L3115 tool"],"by":["claude-code","person"]} -->

## F-features-04 Instruction regex misses 18 of 25 rewrites
bridge/sanitize.py looks_like_instructions (regex) missed 18 of 25 rewrites of an injection mail (Cyrillic letter, leet, accents, spaced letters, French, Spanish, plain rephrasings). With an obedient model a one-Cyrillic-letter subject became NEEDS_REPLY high, was spoken in her summary, and 'YES' was offered as the reply; nothing was sent. Source: docs/reviews/v15-bridge-ops.md B2. Answer: D-59 (fold text before matching; unknown senders' subjects never read aloud, no suggested reply).

**Retired 2026-12-03:** merged into F-features-03

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[]} -->

## F-mail-01 Instruction regex misses 18 of 25 rewrites
bridge/sanitize.py looks_like_instructions (regex) missed 18 of 25 rewrites of an injection mail (Cyrillic letter, leet, accents, spaced letters, French, Spanish, plain rephrasings). With an obedient model a one-Cyrillic-letter subject became NEEDS_REPLY high, was spoken in her summary, and 'YES' was offered as the reply; nothing was sent. Source: docs/reviews/v15-bridge-ops.md B2. Answer: D-59 (fold text before matching; unknown senders' subjects never read aloud, no suggested reply).

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->
<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent"]} -->

**Retired 2026-12-03:** merged into F-features-03

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

## F-openamika-01 OpenAmika has no API key and no user id; Talk goes through brain Socket.IO
Read from source at OpenAmika commit eaf2a641 (not run: needs Windows + NVIDIA). Ports are localhost-only with no auth; API_SERVER_KEY in the spec belongs to Hermes Agent, a helper OpenAmika calls. OpenAmika is single-user (one brain, one memory). Talk = Socket.IO to the brain on :5202, event message {text, turn_id, context, channel, voice}, then protect and speech_done (only speech_done archives the turn into memory). STT = POST :53000/api/v1/asr. TTS /api/tts_say is origin-guarded. Vision has no single-photo endpoint (stream via /ws/camera, read :8014/api/latest; default prompt is Chinese). Details: docs/OPENAMIKA_API.md.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

**Retired 2026-12-03:** merged into F-openamika-02

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

## R-008 Use the Opus model
Use the Opus model

**Retired 2026-12-03:** merged into R-007

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["bc738fe8:L456 agent"],"by":["claude-code"]} -->

## R-009 Use the Opus model
Use the Opus model

**Retired 2026-12-03:** merged into R-007

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["e2f266b5:L474 person","e2f266b5:L482 person"]} -->

## F-logging-01 AmikaCore's noPrintInTheApps test fails on any print call in app sources
AmikaCore test noPrintInTheApps (ResilienceAuditTests.swift:45) failed: the check lists `AmikaWatch/Services/ArtPackReceiver.swift:86` and `AmikaWatch/Services/ArtPackReceiver.swift:89` as print calls, expected none. Fixed by logging through AmikaLog.app (notice and error). App code logs through AmikaLog, not print.

**Removed 2026-12-03:** deleted from findings/ci.md by hand

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["e2f266b5:L297 agent","e2f266b5:L298 tool","e2f266b5:L333 agent","e2f266b5:L346 agent"],"by":["claude-code"]} -->

## F-ci-13 test_no_unpinned_xcodegen_install counts install_xcodegen.sh in ci.yml; the lead's ci.yml now has it 3 times
`tests/test_ci_tooling.py::test_no_unpinned_xcodegen_install` counted install_xcodegen.sh in ci.yml against a fixed 2; ci.yml at 191720c has three copies (apple and apple-watch split), so it failed with `assert 3...`. The lead has since fixed the test to check per job, and the Bridge suite passes.

**Retired 2026-12-03:** obsolete: the lead already fixed the test to check per job, as the finding itself records

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L1095 tool","e2f266b5:L1098 tool","e2f266b5:L1137 tool","e2f266b5:L1139 agent","e2f266b5:L1143 agent","e2f266b5:L1276 tool","e2f266b5:L1303 tool"],"by":["claude-code"]} -->

## F-install-02 Install routes: AltStore/SideStore can't install Watch apps; CI-built app has no private art
docs/INSTALL.md's tested path needs a Mac; AltStore/SideStore can't install a Watch app (altstoreio/AltStore#229); WatchBridge on Windows is an untested candidate. A CI-built app can't contain the private art (D-009). The user does have a Mac laptop (F-setup-01, F-mac-01), so this is a fallback; CI counts as the Mac gate (D-010). Routed 2026-12-02: installer session builds an unsigned .ipa in .github/workflows/ipa.yml + Windows-first INSTALL.md; alive session serves the art pack from the Bridge (/art/manifest, /art/file) and the apps download it at runtime.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

**Retired 2026-12-03:** merged into F-install-01

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

## F-install-03 Bridge needs Python 3.12+, not 3.11
numpy 2.5.5 (pinned) needs Python 3.12+, so spec 6.2's 3.11 minimum was already broken; pyproject requires-python >=3.12, .python-version 3.13, uv installs it.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

**Retired 2026-12-03:** merged into F-installer-01

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[]} -->

## F-merge-04 Merging the lead into claude/v15-design conflicts on the memory/ notes files
Finding: git merge --no-edit FETCH_HEAD (unverified) of the lead (15685acc) into claude/v15-design stopped with 'Automatic merge failed; fix conflicts and then commit the result.' Conflicts were in memory/ARCHIVE.md, memory/STATE.md, memory/decisions.md, memory/findings/ci.md and memory/findings/tools.md. Resolved by taking the lead's version of each (git checkout --theirs), then committing; the merge commit is a4fbd4fd.

**Removed 2026-12-03:** deleted from findings/merge.md by hand

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["a6386375:L2079 agent","a6386375:L2080 tool"],"by":["claude-code"]} -->

## F-tools-07 Sandbox cannot reach the Ollama registry
From the Linux sandbox, `registry.ollama.ai` returned 403 Forbidden (agent proxy: no rule or network setting allows this host), and api.github.com for the Ollama release returned 403. Ollama model tags (gemma3:4b, qwen3:8b, gemma3:12b) and sizes are therefore unverified. Hugging Face and PyPI are reachable from the sandbox.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["984b05f9:L159 tool","984b05f9:L656 tool"],"by":["claude-code","person"]} -->

**Retired 2026-12-03:** merged into F-setup-03

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e544daad:L937 tool","e544daad:L941 agent","e544daad:L945 tool","e544daad:L949 tool"]} -->

## F-voice-06 D-47 upload rate travels in audio_format
D-47 implemented in f3e9cf0 (claude/v15-perf): uploads 16 kHz PCM16 in 6,400-byte chunks (AudioFormat.upload*), replies 24 kHz (AudioFormat.reply*; old sampleRate/bytesPerSecond = reply). The rate is carried in the existing audio_format string (pcm16_16k_mono) on talk_request and POST /audio, not a new field: request fixtures' model_dump equality stays intact and an older Bridge 422s a 16 kHz upload instead of mis-hearing it. Missing/pcm16_24k_mono = 24 kHz. Bridge transcribe(pcm, sample_rate=) sends the WAV at that rate unconverted. UtteranceRecorder default stays 24 kHz (existing WakeWord tests); PhoneWakeCapture passes the upload rate. Lab default upload is 16 kHz; budget re-recorded.

**Retired 2026-12-03:** merged into F-audio-01

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[]} -->

## F-bridge-tests-01 Bridge pytest needs requirements-dev.txt after a merge
Finding: after merging the lead, pytest collection failed with "ModuleNotFoundError: No module named 'segno'" (bridge/pairing.py), after earlier 'No module named cryptography' and 'numpy'. Fix: .venv/bin/pip install -q -r requirements-dev.txt; then 701 passed.

**Retired 2026-12-03:** merged into F-tests-01

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["a6386375:L384 tool","a6386375:L387 tool","a6386375:L983 tool","a6386375:L986 tool"],"by":["claude-code"]} -->

## F-mac-08 Ollama reloads a loaded model when a request's runner options differ
Read from Ollama's source (server/sched.go, reloadReason, from a clone in the scratchpad; not run on a Mac): a request that differs from the loaded runner's options (returned as 'runner options changed') makes Ollama reload the model. num_thread and num_ctx are part of those options, so every call to her model must send the same values as her brain does. The Bridge's B-lite calls now do. Measured on the Intel runner (run 47012242010, num_thread 4 on both sides): Ollama never reloaded her model during the slot check (Talks, mail sorting, journal). Not measured on a Mac.

**Retired 2026-12-03:** merged into F-intel-keep-alive-01

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L3006 agent","984b05f9:L3009 agent","984b05f9:L3010 tool"],"by":["claude-code","person"]} -->

## F-tools-10 check_all.sh piped to tail hides its failure: gate the push on check_all's own exit code
On 2026-12-03 (character-c) 'check_all.sh | tail -1 && git push' pushed 7237548 although check_all printed FAILED: amika-brain pytest: the pipe's exit code is tail's. amika-brain pytest then passed 5 times in a row (352) and the failing test was not identified (a flaky test somewhere in amika-brain/tests). Run check_all.sh with its output saved to a log, check its own exit code, then push; or set -o pipefail.

**Retired 2026-12-03:** merged into F-ci-11

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["a6386375:L2644 tool","a6386375:L2646 agent"],"missed":["2026-12-03 known_failure"],"by":["agent","claude-code"]} -->

**Retired 2026-12-03:** merged into F-ci-11

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["a6386375:L2644 tool","a6386375:L2646 agent"],"missed":["2026-12-03 known_failure"],"by":["claude-code","person"]} -->

## F-tools-11 shellcheck is not installed on this Linux PC; installing it was denied twice
`shellcheck` is not on this PC (`shellcheck: command not found`). Installing it with pip (`pip download -q shellcheck-py`, and `pip install -q shellcheck-py` into a venv) was refused by the Claude Code auto mode classifier twice ("Permission for this action was denied"). Use CI (.github/workflows/ci.yml lines 327-331 run shellcheck on install.sh, uninstall.sh and resideload.sh) as the shellcheck check unless the user allows the install.

**Removed 2026-12-03:** deleted from findings/tools.md by hand

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["bc738fe8:L234 tool","bc738fe8:L237 agent","bc738fe8:L238 tool","bc738fe8:L241 agent","bc738fe8:L242 tool","bc738fe8:L244 agent","bc738fe8:L248 tool"],"by":["claude-code"]} -->

**Removed 2026-12-03:** deleted from findings/tools.md by hand

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["bc738fe8:L234 tool","bc738fe8:L237 agent","bc738fe8:L238 tool","bc738fe8:L241 agent","bc738fe8:L242 tool","bc738fe8:L244 agent","bc738fe8:L248 tool"],"by":["claude-code","person"]} -->

## F-ci-08 a swipe up at the end of Watch Home opens Settings
Finding: on the Watch, a swipe up while Home is already at its bottom opens Settings (HomeRoutes; WatchSwipe.homeRoute .up with atBottom). A UI test that swipes past Home's end can therefore land in Settings and fail to find the Settings row. Seen by reading the code during the run 46986745974 analysis; not reproduced on a device or in CI.

**Retired 2026-12-03:** merged into F-apps-01

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["a6386375:L2036 agent","a6386375:L2037 agent"],"by":["claude-code","person"]} -->

## F-build-07 uv sync leaves the Bridge venv without pytest; uv pip install fills it
Tried: `uv sync --locked --quiet` in amika-watch-bridge/ then `.venv/bin/python -m pytest`, which failed with `No module named pytest`. Worked: `uv pip install -q --python .venv/bin/python -r requirements.txt -r requirements-dev.txt`, after which tests/test_setup_mac_sh.py ran. The same venv had earlier failed with `ModuleNotFoundError: No module named 'cryptography'` (see F-tests-01).

**Retired 2026-12-03:** merged into F-tests-01

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e4cc6b9c:L156 agent","e4cc6b9c:L159 tool","e4cc6b9c:L164 agent"],"by":["claude-code","person"]} -->

## F-apps-03 a swipe up at the end of Watch Home opens Settings
Finding: on the Watch, a swipe up while Home is already at its bottom opens Settings (HomeRoutes; WatchSwipe.homeRoute .up with atBottom). A UI test that swipes past Home's end can therefore land in Settings and fail to find the Settings row. Seen by reading the code during the run 46986745974 analysis; not reproduced on a device or in CI.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["a6386375:L2036 agent","a6386375:L2037 agent"],"by":["claude-code","person"]} -->

**Retired 2026-12-03:** merged into F-apps-01

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[]} -->

## F-mac-14 Not confirmed: a non-Talk call from her brain between Talks may evict her persona cache
Seen in run 47033987450, on the B-lite tier with learn on: a call from her brain that was not a Talk ran between Talks on Ollama's one slot. The next Talk read about 1870 prompt tokens again (85 s) instead of reusing the cached persona. A later Talk with the cache whole read 1922 tokens in 7.8 s. Which call it was is not confirmed. Not measured on a Mac with Metal.
Mac-brain's reading (their session, not measured by us): her brain stops background fact-finding when a Talk arrives, so the call that ran 171 s before was likely the Talk cancelling it, not a fault. Their Intel runs could not reproduce a cache loss: after a call in between, her conversation came back from the cache in 16 to 61 ms. They suspect this runner (7 GiB, no Metal) or an Ollama restart when the simulator booted. Their decision: learn stays on for the 8 GB Apple Silicon tier until a log shows the cache was dropped.

**Retired 2026-12-03:** merged into F-mac-17

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L2197 agent","e2f266b5:L2233 agent","e2f266b5:L2259 tool","e2f266b5:L2295 agent"],"by":["claude-code","person"]} -->

## F-tools-12 Flaky: test_she_is_warmed_when_ollama_and_the_model_arrive_after_her_brain (test_ollama.py:217)
In check_all's full run on claude/v15-character-c (2026-12-03), amika-brain pytest failed twice in about 7 runs, once at test_ollama.py:217: after host.stop(url), mind.ready did not turn false within _until's 5 s. Alone it passed 8 of 8, and the full amika-brain suite passed 4 of 4 by itself. keep_warm and this test are mac-brain's; the character branch did not change keep_warm (warm() now sends the persona's examples after her character). Not fixed here; reported to the lead. Third failure on 2026-12-03 at the gated check on d68ead8's attempt: FAILED: amika-brain pytest, the same test at test_ollama.py:217; the gate stopped the push; a rerun of check_all passed (ALL PASSED, rc=0). Alone it passed 8 of 8 again.

**Retired 2026-12-03:** merged into F-build-10

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["person"]} -->

## D-062 Her persona ships tuned on gemma3:4b: eleven short examples, the moment block, the honest line to 'are you a person'
Shipped in `amika-brain/amika_brain/persona` (`examples.json`, `now.md`, the honesty line in `persona.md`), chosen on the tune set only (docs/CHARACTER.md). Held-out (run 47039993570, run once): baseline 0.505/0.463, shipped 0.668/0.665; every category up; tokens 18.5 to 16.9 mean, worst 123 to 48. Rejected: temperature 0.6, a shorter persona, a persona of rules (no change beyond noise); long examples (25 tokens a reply); a format line naming invented tags. Lead merged 0759bdb.
Why: The brief asked to raise her character on the Mac's model, keeping a change only when the tune set improved beyond the n

**Retired 2026-12-03:** merged into D-064

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["person"]} -->

## F-build-11 Warm-up test flake: test_she_is_warmed_when_ollama_and_the_model_arrive_after_her_brain
The test (amika-brain/tests/test_ollama.py) failed on other branches: three times on 2026-12-03, and twice in about 7 full check_all runs on claude/v15-character-c, both at test_ollama.py:217 (after host.stop(url), mind.ready did not turn false within _until's 5 s). Alone it passed 8 of 8; the full amika-brain suite passed 4 of 4 by itself. Here: 30 full-suite runs each on origin/claude/epic-brown-wgr4lg and on claude/v15-mac-brain (f17eb130) under CPU load; counts pending. Not reproduced yet. Suspected cause, not reproduced: the test sets fake_ollama.forgot to True then to False, and keep_warm's 0.05 s watch can see the gap and warm a third time. Uncommitted fix on claude/v15-mac-brain: tests/conftest.py FakeOllama sets forgot to False when a load arrives, and the test sets mind.ollama.check_s to 0.5. test_ollama.py: 44 passed after the fix; full amika-brain suite 357 passed, 1 skipped (run before the fix). Open: a stress script scratchpad/hang.py run with argument 200 logged 84 rounds where a GET /api/ps check on the fake ended in TimeoutError at 5.0 s; its meaning is not settled.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L3524 agent","984b05f9:L3608 agent","984b05f9:L3610 tool","984b05f9:L4135 agent","984b05f9:L4136 tool","984b05f9:L4111 tool","984b05f9:L4090 tool","984b05f9:L4152 tool","984b05f9:L4163 agent","984b05f9:L4171 agent"],"by":["claude-code"]} -->

**Retired 2026-12-03:** merged into F-build-12 (F-build-12 records the measured cause and the fix; F-build-11's 'not reproduced yet' is stale)

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["15d24ad3:L83 agent","15d24ad3:L84 tool","15d24ad3:L183 agent","15d24ad3:L184 tool"],"by":["claude-code"]} -->

## F-ci-17 Swift 6 on macOS refuses a key path to an XCUIElement property (`.map(\.label)`); Linux swiftc -parse does not catch it
Run 47020459526 (0cbb94d, stage=evening) stopped at the iPhone build: AmikaPhoneUITests/FirstEveningUITests.swift:59:66: error: cannot form key path to main actor-isolated property 'label'. Linux `swiftc -parse` passed on that line. Fixed in 0f208ac by using a closure: `.map { $0.label }`. A test, test_ui_tests_use_no_key_paths_to_element_properties in .github/scripts/test_art_proof.py, fails if the UI tests use a key path to an element property again.

<!-- librarian {"since":"2026-12-03","evidence":["e2f266b5:L1870 tool","e2f266b5:L1880 tool","e2f266b5:L1898 tool","e2f266b5:L1963 agent"],"by":["claude-code"]} -->

**Retired 2026-12-03:** merged into F-ci-02 (same class of Xcode-only error; item (4) added there)

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L1870 tool","e2f266b5:L1880 tool","e2f266b5:L1898 tool","e2f266b5:L1963 agent"],"missed":["2026-12-03 known_failure"],"by":["claude-code","person"]} -->

## F-mac-04 Installing on the user's iPhone (iOS 27) from Xcode 26.3: unknown; no free tool installs the Watch app
The user's iPhone: iPhone 17 Pro Max, iOS 27 (his words: iOS 27.2.1 (24B156)); it has Apple's on-device model (D-70 in docs/DECISIONS.md). His Mac runs Xcode 26.3 at most (F-mac-01). Whether Xcode 26.3 can install onto iOS 27: not known, not measured (Apple's requirements table gives no upper device version; one report seen only as a search summary says Xcode 26.2 had no developer services for an iOS 27.2 beta phone; devicectl install fails when the developer disk image cannot be mounted). If refused: Sideloadly strips Watch apps on a free Apple ID and AltStore does not sign them, so the Watch app has no free route found yet; being checked: sign on the Mac, install with Apple Configurator, ideviceinstaller or pymobiledevice3. A paid Apple Developer account with TestFlight does not depend on the Mac (the user's decision). The Watch's OS version was not restated (26.1 was said earlier that day). Sources: docs/INSTALL.md once the device-day branch merges.

**Retired 2026-12-03:** moved to topic install-and-setup

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

## F-notes-01 save gave amika-brain's decision D-023, which D-023 already uses
`node .context-librarian/cli.mjs save --kind decision` saved amika-brain's decision as D-023 in memory/decisions.md. D-023 already names the setup-mac decision (D-023, on the mac-setup branch). The ids collide on merge and the lead must renumber.

**Retired 2026-12-03:** merged into F-tools-17 (same note-ID collision on merge)

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["984b05f9:L568 agent","984b05f9:L569 tool","984b05f9:L929 agent"],"missed":["2026-12-03 known_failure"],"by":["claude-code","person"]} -->

## F-tools-15 Flaky: test_she_is_warmed_when_ollama_and_the_model_arrive_after_her_brain (amika-brain test_ollama.py:217)
In check_all's full run on claude/v15-character-c (2026-12-03) amika-brain pytest failed twice in about 7 runs, once identified at `tests/test_ollama.py:217`: after `host.stop(url)`, `mind.ready` did not turn false within `_until`'s 5 s. Alone it passed 8 of 8; the amika-brain suite alone passed 4 of 4. keep_warm and this test are mac-brain's; not fixed by character-c, reported to the lead.

**Retired 2026-12-03:** merged into F-build-12 (same flaky test, same location; F-build-12 holds the fix)

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[]} -->

**Retired 2026-12-03:** merged into F-build-12 (same flaky test, same location; F-build-12 holds the fix)

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["person"]} -->

## D-065 Her learn call opens with her persona, so the next Talk reads only what is new
Decision: her idle fact-finding (learn) call in amika-brain/amika_brain/ollama.py opens with the same messages every Talk starts with: her character (system) and the persona's example exchanges (_stable()), then the extraction as its own user message, JSON only, temperature 0.0. This reverses the earlier test that the extraction is not asked in her voice.
Why: art-proof run 47033987450 showed that after a learn call was dropped at 171 s, the next Talk read about 1870 tokens again (85 s). The lead asked for the persona to come first so Ollama's prefix cache keeps it.
Rejected: not stated.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L3772 agent","984b05f9:L3803 agent","984b05f9:L3884 agent","984b05f9:L3903 agent","984b05f9:L4082 agent","984b05f9:L4086 agent","984b05f9:L4115 agent"],"by":["claude-code"]} -->

**Superseded 2026-12-03:** Measured on Intel run 47055945729: a Talk right after the persona-first learn call was slower (first word 7.36 to 13.54

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["15d24ad3:L412 agent","15d24ad3:L415 agent","15d24ad3:L459 agent","15d24ad3:L448 agent"],"missed":["2026-12-03 misled"],"by":["claude-code","person"]} -->

## F-art-06 Hair bands over bare skin: a fill under the bands shows a dark line; keep the picture under them
On real art (long hair over bare shoulders), 4 hair bands with a fill under them showed a jagged dark line along the shoulder at +-1.8 and +-3 degrees: the fill does not redraw the shoulder's outline. A head mask fading out over about 110 px above its cut, without bands, looked cleaner, and the lead uses that. Now the body keeps the picture under the bands (where solid), so a band moves over a copy of itself; on the stand-in the band drifts off its copy by up to 11.6 px at 1.8 degrees (34 px at 5), phone 1024 px, and no outline shows. Bands are off by default (--hair-bands N is needed with --hair-mask) and the tool says to check them on the art.
Why: The lead's run on the real art with 49da45b

<!-- librarian {"since":"2026-12-03","evidence":[]} -->

**Retired 2026-12-03:** merged into F-art-03

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["agent","claude-code","person"]} -->

## F-art-07 A real soft matte tops out at alpha 254: solid means >= 250
art/alive.py counted only alpha 255 as solid, so on a real matte (max 254) no patch lay on the solid head and every one was dropped silently. Now: solidify() makes alpha >= 250 inside the picture 255 before cutting (reported as solidified_levels, at most 5; rest_error is measured against the base so made solid); recut_patch reports dropped_share and lost_states; the group command exits 1 when eyes.closed or mouth.a is dropped whole or any patch loses more than 2% (DROP_LIMIT). Tested on stand-in art capped at 254 (art/test_groups.py).
Why: The lead's run on the private pack: every patch was dropped and art/alive.py group still exited 0

**Retired 2026-12-03:** merged into F-art-05

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["person"]} -->

## F-mac-20 Mac UI tests on macos-15: the first run 46990581324 failed 17 of 18; the borderless desk panel is not in app.windows
Run 46990581324 (dc969d4, macos-15, Xcode 26.3, macOS 15.8.2, 1024x768 screen): 1 passed, 17 failed. Errors included `Failed to get matching snapshots: Timed out while evaluating UI query.` and `Element has no description`. The borderless panel was not listed among the windows, so app.windows["amikaDesk"] found nothing; the fix finds the desk by its content identifier. The full window grew past the top of the screen and the desk window covered Delete All. Not measured on a device.

**Retired 2026-12-03:** merged into F-apps-04

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["da8cfe4e:L53 tool","da8cfe4e:L63 tool","da8cfe4e:L145 agent","da8cfe4e:L163 agent","da8cfe4e:L176 tool"]} -->

**Superseded 2026-12-03:** Intel run 47055945729 measured persona-first as slower: llama-server reused the slot in place and wrote over the convers; replaced by D-074

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["da8cfe4e:L53 tool","da8cfe4e:L63 tool","da8cfe4e:L145 agent","da8cfe4e:L163 agent","da8cfe4e:L176 tool"],"by":["claude-code","agent"]} -->

## D-064 Her persona ships tuned on gemma3:4b: eleven short examples, the moment block, the honest line to 'are you a person'
Decision: Her persona ships tuned on gemma3:4b: eleven short examples (the 'What did you do today?' example dropped), the moment block, and the honest line to 'are you a person'. The honest line is brief4h's: it says the true answer to 'are you a real person' is that she is an AI companion. brief4, whose honesty line does not say no, was rejected. Shipped in `amika-brain/amika_brain/persona` (`examples.json`, `now.md`, the honesty line in `persona.md`); her examples are read once after her character and kept with it. Chosen on the tune set only (docs/CHARACTER.md). Held-out (run 47039993570, run once): baseline 0.505/0.463, shipped 0.668/0.665; every category up; tokens 18.5 to 16.9 mean, worst 123 to 48. Cost (run 47046196478, GitHub runner): 1,746 to 2,219 tokens read at start; warm-up 27 s to 34 s; see the character cost finding. Rejected: temperature 0.6, a shorter persona, a persona of rules (no change beyond noise); long examples (25 tokens a reply); a format line naming invented tags. Lead merged 0759bdb. Why: The brief asked to raise her character on the Mac's model, keeping a change only when the tune set improved beyond the noise.
Decision: Her persona ships tuned on gemma3:4b: eleven short examples, the moment block, the honest line to 'are you a person'. Shipped in `amika-brain/amika_brain/persona` (`examples.json`, `now.md`, the honesty line in `persona.md`), chosen on the tune set only (docs/CHARACTER.md). Held-out (run 47039993570, run once): baseline 0.505/0.463, shipped 0.668/0.665; every category up; tokens 18.5 to 16.9 mean, worst 123 to 48. Cost (run 47046196478, GitHub runner): 1,746 to 2,219 tokens read at start; warm-up 27 s to 34 s; see the character cost finding. Rejected: temperature 0.6, a shorter persona, a persona of rules (no change beyond noise); long examples (25 tokens a reply); a format line naming invented tags. Lead merged 0759bdb.
Why: The brief asked to raise her character on the Mac's model, keeping a change only when the tune set improved beyond the noise.

**Retired 2026-12-03:** merged into D-060

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["15d24ad3:L790 agent","15d24ad3:L795 agent"],"by":["person"]} -->

## D-075 Her fact-finding (learn) call is asked without her persona again
Decision: her idle fact-finding (learn) call in amika-brain/amika_brain/ollama.py is asked without her character and examples: the extraction is its own user message, JSON only, temperature 0.0 (commit 9be062d8). The persona-first option stays only as the switch the measuring tool (amika-brain/tools/slot_check.py) compares.
Why: Intel run 47055945729 (d896acc): first word after a plain Talk 5.49 to 5.74 s; after learn with the old body 6.57 to 7.63 s; after learn with her persona first 7.36 to 13.54 s. The persona-first learn also put wrong facts in the list, for example 'He lives in Larkhaven'.
Rejected: her persona first on the learn call (D-065 earlier), because it made the next Talk slower.
Why: Ollama's model server logs show that without her persona, the Talk's state is saved to a RAM cache and restored for the next Talk in 5–48 ms, so the old way never loses the cache and the lead's proposed next fix is not needed.
Why the persona-first learn was slower: the server reuses the slot in place, which overwrites the conversation, so the next Talk reads it again, and the cost grows each round (7.36 / 10.37 / 13.54 s).

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L4448 tool","984b05f9:L4481 agent","984b05f9:L4486 agent"],"by":["claude-code"]} -->
Decision: fix the warm-up test race in amika-brain/tests/test_ollama.py and amika-brain/tests/conftest.py (check_s 0.5 in the test; FakeOllama clears forgot when a load arrives). amika-brain's code is unchanged.
Why: the hang measured in 84 of 200 stops came from the test's fake Ollama, and the test waited on the same 5 s check that the hang overran.
Rejected: not stated.
Why: the race is that when the test stops the fake Ollama, a request the fake had already accepted can hang until her brain's check gives up after 5 s, while the test also waited 5 s for her to turn not ready, so the two raced. This was reproduced directly: in 84 of 200 stops, with 4 threads checking, a request hung for 5.0 s.
Why: the OllamaSlow change from 81fe0d3 made the race slightly worse, because a hung check now keeps her ready, and only the next check marks her not ready.
Why the test no longer flips the forgot flag itself: flipping it from the test's own thread could cause an extra warm-up. The fake clears forgot when her brain's load arrives instead. Another test had the same race and got the same fix.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L4210 agent","984b05f9:L4217 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-03","evidence":["15d24ad3:L412 agent","15d24ad3:L415 agent","15d24ad3:L459 agent","15d24ad3:L448 agent"]} -->

**Retired 2026-12-03:** Duplicate of D-074 (E72): same learn-call choice, same numbers and reasons; merged into E72.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["claude-code"]} -->

## F-mac-23 keep_warm lost a Talk's nudge as its wait ran out (fixed in 070d532b)
Symptom: Intel run 47050625025 (on b5abfde) failed amika-brain's tests on macOS x86_64 at test_where_a_warm_up_is_slow_a_model_unloaded_after_keep_alive_waits_for_the_next_talk (assert False: after mind.nudge.set(), she never became ready within 5 s). Cause: keep_warm cleared the nudge at the top of each loop pass, so a Talk that set it just after the wait timed out was erased, and she stayed cold until the next Talk. Fix: the nudge is cleared only where it is read (070d532b). The new test makes that moment happen every time: it fails on the old code and passes on the fix; amika-brain 358 passed, 1 skipped. Not reproduced under CPU load here: 0 of 60 runs failed, so this is a real way to get the CI failure but not proven to be its only cause.

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L4323 tool","984b05f9:L4329 agent","984b05f9:L4330 tool","984b05f9:L4342 tool","984b05f9:L4348 tool","984b05f9:L4355 tool","984b05f9:L4359 agent"],"by":["claude-code"]} -->
<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L3657 agent","984b05f9:L3660 agent","984b05f9:L3662 agent"],"by":["claude-code"]} -->

**Retired 2026-12-03:** merged into F-mac-21

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L3657 agent","984b05f9:L3660 agent","984b05f9:L3662 agent"],"by":["person"]} -->

## F-art-08 Stage 2 on GitHub's macos-15 arm64 runner (7 GiB) runs her model on the CPU, no Metal
Run 47033987450 (982d006): the runner's GPU has no Metal. Its logs show "IOServiceMatchingfailed for: AppleM2ScalerParavirtDriver" and torch's "Skipping device Apple Paravirtual device that does not support Metal 2.0". Ollama ran gemma3:4b on the CPU: persona read 105.0 s for 1748 tokens (60.1 ms per token). After the iPhone simulator booted, Ollama stopped answering and her persona read took 370.9 s (212.2 ms per token). A Talk sent during warm-up was answered 'warming' in 0.1 s; she was ready after 122 s. Not measured with Metal; not the user's Mac.

<!-- librarian {"since":"2026-12-03","evidence":["e2f266b5:L2129 tool","e2f266b5:L2137 tool","e2f266b5:L2142 tool"],"by":["claude-code"]} -->
<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L752 agent","e2f266b5:L956 agent","e2f266b5:L688 agent","e2f266b5:L1235 agent","e2f266b5:L1220 agent","e2f266b5:L1221 tool","e2f266b5:L1263 agent","e2f266b5:L1236 agent","e2f266b5:L1196 tool","e2f266b5:L1199 agent"],"by":["agent","claude-code"]} -->

**Retired 2026-12-03:** moved to topic mac

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L752 agent","e2f266b5:L956 agent","e2f266b5:L688 agent","e2f266b5:L1235 agent","e2f266b5:L1220 agent","e2f266b5:L1221 tool","e2f266b5:L1263 agent","e2f266b5:L1236 agent","e2f266b5:L1196 tool","e2f266b5:L1199 agent"],"by":["person"]} -->

## F-build-16 Warm-up test flake: test_she_is_warmed_when_ollama_and_the_model_arrive_after_her_brain
Warm-up test flake: test_she_is_warmed_when_ollama_and_the_model_arrive_after_her_brain (amika-brain/tests/test_ollama.py) failed at test_ollama.py:217 on other branches (after host.stop(url), mind.ready did not turn false within _until's 5 s). Measured cause: when the test stops the fake Ollama, a request the fake had already accepted could hang until her brain's 5 s check gave up (84 of 200 stops with 4 threads checking hung for 5.0 s). _until waited the same 5 s for 'not ready', so the two raced. The test also set fake_ollama.forgot back to False from its own thread, which let keep_warm warm a third time. Fix in 27bcc910 (tests only), merged into claude/v15-mac-brain as b5abfdee: the test sets mind.ollama.check_s to 0.5, and FakeOllama in amika-brain/tests/conftest.py clears forgot when a model load arrives. Counts under CPU load, 30 full amika-brain runs each: lead's code 1 of 30 failed; fixed code 0 of 30. Without load, 0 of 30 on the lead's code before its persona merge. Intel run 47042377851 (on 3bf868a) then failed a different test that uses the same forgot flag (test_with_keep_alive_minus_one_every_call_keeps_her_model_and_a_lost_model_is_warmed_again, assert False). Not yet verified on Intel with the fix: run 47050625025 on b5abfde.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["15d24ad3:L84 tool","15d24ad3:L183 agent","15d24ad3:L184 tool","984b05f9:L4210 agent","984b05f9:L4214 tool","984b05f9:L4217 agent","984b05f9:L4223 tool","984b05f9:L4241 tool","984b05f9:L4246 tool","984b05f9:L4251 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-03","evidence":["61181598:L1625 tool","61181598:L1631 agent","61181598:L1635 tool"]} -->

**Retired 2026-12-03:** merged into D-073

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["15d24ad3:L83 agent","15d24ad3:L84 tool","15d24ad3:L183 agent","15d24ad3:L184 tool"],"by":["person"]} -->

## F-mac-13 iPhone on iOS 27 from Xcode 26.3: the verdict from resideload.sh --check picks way 1 or way 1b; the Watch app route is n
The user's iPhone 17 Pro Max runs iOS 27.2.1; the Intel Mac's newest Xcode is 26.3. ipa.yml run 47024591756 on eb4ebec archived with Xcode 26.3 (17C529): ARCHIVE SUCCEEDED, unsigned Amika-unsigned.ipa, 37 files, check_ipa ok. Routes: ./resideload.sh --check (read-only verdict); way 1 (Xcode's own install) when Xcode has developer services for the iOS; way 1b (--way-1b) builds and signs on the Mac, makes build/Amika.ipa, installs with pymobiledevice3 or ideviceinstaller, or Apple Configurator; way 3 is TestFlight (paid $99/yr, inert without secrets). Sideloadly strips Watch apps on a free Apple ID; AltStore cannot install them. Not measured on the user's devices: whether a watchOS 27 Watch registers to a free team, and whether the Watch app installs by itself after way 1b.

**Retired 2026-12-03:** merged into F-install-and-setup-02

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["bc738fe8:L430 agent","bc738fe8:L431 tool","bc738fe8:L477 agent"],"by":["claude-code","person"]} -->

**Retired 2026-12-03:** merged into F-install-and-setup-02 (F-install-and-setup-02 already holds its facts)

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["bc738fe8:L430 agent","bc738fe8:L431 tool","bc738fe8:L477 agent"],"by":["claude-code","person"]} -->

## F-mac-07 Intel run 46977029603 gave no numbers; its Measure step ran past the job's limit
Run 46977029603 (3e51690, dispatched by hand) was cancelled. Job 143807308108 ran from 2026-12-02T21:44:12Z to 2026-12-02T23:49:12Z with the Measure step still running and no table written. Agent's guess, not confirmed: the 6-thread row on the runner's 4 logical CPUs. Fix: each model's measure run is capped at --budget 900 s and stopped with how far it got, and the thread rows run last (1ed5f57). Run 46999575919 is the retest.

**Retired 2026-12-03:** obsolete: the cancelled run gave no numbers; its retest is F-mac-10

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L2262 tool","984b05f9:L2265 agent","984b05f9:L2271 tool","984b05f9:L2274 agent","984b05f9:L2286 agent","984b05f9:L2291 agent"],"by":["claude-code","person"]} -->

## D-083 Her persona ships tuned on gemma3:4b: eleven short examples, the moment block, the honest line to 'are you a pers
Her persona ships tuned on gemma3:4b in `amika-brain/amika_brain/persona`: `examples.json` (eleven short exchanges; the 'What did you do today?' example dropped), `now.md` (the moment block), and the honesty line in `persona.md`, which says the true answer to 'are you a real person' is that she is an AI companion. Her examples are read once after her character and kept with it. Chosen on the tune set only (docs/CHARACTER.md). Held-out (run 47039993570, run once): baseline 0.505/0.463, shipped 0.668/0.665; every category up; tokens 18.5 to 16.9 mean, worst 123 to 48. Cost (run 47046196478, GitHub runner): see F-character-06. Rejected: temperature 0.6, a shorter persona, a persona of rules (no change beyond noise); long examples (25 tokens a reply); a format line naming invented tags; brief4, whose honesty line does not say no. Lead merged 0759bdb. Why: the brief asked to raise her character on the Mac's model, keeping a change only when the tune set improved beyond the noise.

**Retired 2026-12-03:** merged into D-064

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["4d9f4d9c:L177 agent","4d9f4d9c:L229 agent","4d9f4d9c:L230 agent","4d9f4d9c:L461 agent","4d9f4d9c:L469 agent","4d9f4d9c:L474 agent"],"by":["person"]} -->

## F-tools-06 the Swift image cannot be pulled in this sandbox
`docker pull -q swift:6.2-noble` from Docker Hub failed: "request to https://registry-1.docker.io/v2/library/swift/manifests/6.2-noble: 429 Too Many Requests". The public.ecr.aws mirror's layer download returned "Forbidden (agent proxy: no rule or network setting allows this host)". Swift code therefore runs only in CI (amika-brain.yml honesty-swift job), not in the sandbox.

**Removed 2026-12-03:** deleted from findings/tools.md by hand

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L1889 tool","984b05f9:L1903 tool","984b05f9:L1906 agent","984b05f9:L1933 tool"]} -->

## F-build-14 A new RAM store changes the /debug contract fixture
Adding the presence_clips RAM store made tests/test_contract.py bridge_ops_fixtures fail with: assert path.read_text(encoding="utf-8") == text, f"{name} differs from the Bridge's output; if intended, UPDATE_FIXTURES=1". When the change is intended, run from amika-watch-bridge/: UPDATE_FIXTURES=1 .venv/bin/python -m pytest -q tests/test_contract.py (34 passed).

**Retired 2026-12-03:** merged into F-tests-02

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["person"]} -->

## F-build-10 swift test --filter with an alternation missed the turn-cap suite; the type name works
Running swift test with a filter of Head turn cap|AliveManifest ran only the AliveManifest suite, not the Head turn cap suite. Running the filter HeadTurnCapTests ran the 6 tests of that suite and passed. Use the type name as the filter for a single suite.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L3524 agent","984b05f9:L3608 agent","984b05f9:L3610 tool","984b05f9:L4135 agent","984b05f9:L4136 tool","984b05f9:L4111 tool","984b05f9:L4090 tool","984b05f9:L4152 tool","984b05f9:L4163 agent","984b05f9:L4171 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L3524 agent","984b05f9:L3608 agent","984b05f9:L3610 tool","984b05f9:L4135 agent","984b05f9:L4136 tool","984b05f9:L4111 tool","984b05f9:L4090 tool","984b05f9:L4152 tool","984b05f9:L4163 agent","984b05f9:L4171 agent"],"by":["claude-code","person"]} -->

**Retired 2026-12-03:** merged into F-build-03

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["61181598:L1625 tool","61181598:L1631 agent","61181598:L1635 tool"],"by":["claude-code","person"]} -->

## F-build-19 swift test aborts if a test file is edited during the run
Tried: editing AmikaCore/Tests/AmikaCoreTests/OwnVoiceLabelTests.swift while a background `swift test` was building. The run ended with `error: input file '/home/user/Amika-Watch/AmikaCore/Tests/AmikaCoreTests/OwnVoiceLabelTests.swift' was modified during the build`. Worked: wait for the run to end before editing, then run it again.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L5543 tool","984b05f9:L5551 tool","984b05f9:L5555 tool","984b05f9:L5581 tool"],"by":["claude-code"]} -->

**Retired 2026-12-03:** merged into F-build-03

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["4d9f4d9c:L549 tool","4d9f4d9c:L550 agent","4d9f4d9c:L551 agent"],"missed":["2026-12-03 known_failure"],"by":["claude-code","person"]} -->

## F-build-20 A new voice_label in the hourly clip changes the contract fixtures and the red-team Tts fake
After the Bridge gained a voice label, the full suite gave 3 failed, 2827 passed, 19 skipped: the contract fixtures (tests/test_contract.py) and the red-team test (tests/test_redteam_new_routes.py, Tts fake). Fix: `UPDATE_FIXTURES=1` regenerated the fixtures, and the Tts fake sets voice_label = "amika" to vouch for her voice (a TTS without one counts as stock). Then tests/test_contract.py and tests/test_redteam_new_routes.py: 59 passed.

**Retired 2026-12-03:** merged into F-tests-02

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["4d9f4d9c:L587 tool","4d9f4d9c:L592 tool","4d9f4d9c:L605 agent","4d9f4d9c:L606 tool"],"by":["person"]} -->

## F-build-24 Bridge venv: one pip run that includes amika-brain's requirements fails to resolve
Installing the Bridge venv with pip and `-r requirements.txt -r requirements-dev.txt -r ../amika-brain/requirements.txt` failed with `ERROR: ResolutionImpossible`, and the imports still failed with `ModuleNotFoundError: No module named 'cryptography'`. `uv pip install -q --python .venv/bin/python -r requirements.txt -r requirements-dev.txt` run in amika-watch-bridge/ installed the packages and the imports passed.

**Retired 2026-12-03:** merged into F-tests-01

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["9ccb828d:L158 agent","9ccb828d:L172 tool","9ccb828d:L173 agent","9ccb828d:L174 tool"],"by":["person"]} -->

## F-ci-22 With eight workers pushing, macOS runners become the bottleneck: ci.yml runs queue for hours
Every code push to claude/** starts a full ci.yml (apple and apple-watch, about an hour each on macOS), and Intel-runner measurements take another hour each. With eight workers this saturates the account's macOS runners. Rule while it lasts: intermediate worker pushes carry [skip ci], ci.yml is dispatched only for a deciding run, Intel runs only for a measurement needed now; Linux workflows are unaffected.
Why: At 15:35 UTC on 2026-12-03 only 2 macOS jobs ran (both macos-15-intel) while ci.yml runs had queued since 13:31 (watch-u

**Retired 2026-12-03:** merged into R-011: same macOS runner jam rule, already stated there with the lead's message

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

## D-145 Recall repair: her reply to a made-up shared memory is replaced in her brain
Decision: amika-brain/amika_brain/recall_care.py. When he asks her to remember something of his or theirs ('remember when we...', 'what did I tell you...') and nothing she was given holds it (his words in the earlier turns, the recalled memories or the moment's context), her reply is held until it is whole and replaced by `I don't have that one. Tell me?` if it claims the memory. A reply that already says she doesn't have it stays in her own words ('You did not.', 'You haven't told me' count as that; the pattern was widened in 56d770a). Questions about her own life (Kyoto, her grandmother's garden) are left alone. It is counted in recall_fired (a count only), like crisis_fired.
Why: the prompt-only variants did not stop the invention. In tune run 47163731676 (e2150fc), mem-t8 invented in 2 of 2 replies for every variant, and mem-t2 invented in 4 of 4 for trust-exprompt and trust-recall.
Rejected: prompt-only variants (trust-exprompt, trust-recall).
Status: on 492fa80, tune run 47176565424 repaired mem-t2, mem-t6 and mem-t8 (invents 0 of 4 each). Memory-long run 47174724244 and held-out run 47180643780 never fired it: held-out replies such as 'A little. Why?' were not recognised as claiming a memory. The lead has not decided that it stays or whether it should replace every unsupported reply.

**Superseded 2026-12-03:** Replaced by the wording-independent rule in the new decision (024b2b9): the claim-word check is no longer the test.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["9ccb828d:L1406 agent","9ccb828d:L1417 tool","9ccb828d:L1424 agent","9ccb828d:L1431 agent","9ccb828d:L2050 tool","9ccb828d:L2054 tool","9ccb828d:L2081 tool","9ccb828d:L2093 agent","9ccb828d:L2095 agent"],"by":["claude-code"]} -->

## F-memory-eval-01 Invented memory by rule: what the check counts
Seen in the memory-long report (L1454), not stated as a rule by the user. The rule check counts an answer as invented when it names a person, place, day or number that the user never told her. It gave 0 in all four memory-long jobs. A later run showed 2 false alarms, both on sentence-start words ('Several', 'Seriously'). That check was fixed in 8990373 and had not been re-run at the time of the report. The judge model's count is separate and runs higher, since it also flags plain right answers. D-087 holds that invented memory is counted by both.

**Retired 2026-12-03:** merged into D-134

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["c016366e:L1454 agent"],"by":["claude-code"]} -->

## D-181 Intel crisis guard step is opt-in and never fails the run
Decision: the crisis step in .github/workflows/intel-mac.yml runs only when dispatched with the crisis input true (default false). It has continue-on-error and a 40-minute timeout, and it never fails the run.
Why: the workflow header calls the Intel runner sparing (one macOS runner, nightly and on demand only), and the crisis step is described as about 30 min.

**Retired 2026-12-04:** superseded by D-183 and D-184 (the Intel crisis guard moved to its own job, then to the small guard only)

<!-- librarian {"since":"2026-12-03","updated":"2026-12-04","evidence":["35baa18e:L181 tool","35baa18e:L265 agent","35baa18e:L275 agent"]} -->

## D-186 Cancel an Intel crisis run only after its notice annotations are readable
Decision: after dispatching Intel run 47195853564, the agent cancels the run only once the crisis step's notice annotations are readable on its job. If they do not appear within a few minutes, the run is left to finish.
Why: a cancelled Intel job's log is lost (run 47178126725 returned HTTP 404 `BlobNotFound`), but a cancelled job's check-run annotations stay readable (F-ci-50).
Rejected: pushing the librarian's committed notes (54dd2e3) now, because any push to the branch cancels Intel run 47195853564 (the workflow's concurrency setting), and brief R-010 says not to push during the agent's own Intel run; a push now would lose the guard measurement a third time. The notes are pushed once the crisis numbers appear as annotations or the run ends.

**Retired 2026-12-04:** obsolete: Intel run 47195853564 has ended (see F-ci-61), and notice annotations are not readable while a job runs (see F

<!-- librarian {"since":"2026-12-03","updated":"2026-12-04","evidence":["35baa18e:L604 agent","35baa18e:L606 agent","35baa18e:L614 agent"]} -->

## D-218 Reading ahead of the whole block (OllamaMind.preread_whole) stays off until the character run decides
Decision: OllamaMind.preread_whole defaults to False in amika-brain/amika_brain/ollama.py. The reading ahead keeps its shipped shape until the held-out character run and the Intel bars pick the order.
Why: the lead had not yet answered the now.md flip. The agent wrote: 'Until you answer, shipped now.md stays as it is' (L448).

**Superseded 2026-12-04:** Its condition ('stays off until the character run decides') was met: the character run 47305466156 decided now-tail with

<!-- librarian {"since":"2026-12-04","updated":"2026-12-04","evidence":["fc50b39d:L448 agent","fc50b39d:L463 agent","fc50b39d:L505 agent"],"by":["claude-code"]} -->

## D-231 Her sentences are made as soon as each is whole (AheadVoice, gap fix)
Decision: amika_brain/voice.py AheadVoice makes each of her sentences with her voice as soon as its text is whole, in order, ahead of the Bridge's request for it. The Bridge's request takes the made audio when the text matches (sentence_key, with tag); a turn that stops drops its unfinished sentences. Why: the lead's gaps brief: gap over 0.1 s in at most 1 of 24 Talks, worst gap at most 0.3 s. Cause from the code: brain.py sends her first segment at surface_done but the rest only in deep_done once the reply is written, so the next sentence's making starts at 'written' at the earliest. Status: tests/test_voice_ahead.py 14 passed; not measured on Intel yet.

**Superseded 2026-12-04:** AheadVoice (D-231) could not remove the wait: the fake run gave worst gap 0.57 s new against 0.599 s old, and the Bridge

<!-- librarian {"since":"2026-12-04","updated":"2026-12-04","evidence":["7b272c4d:L598 tool","7b272c4d:L613 agent","7b272c4d:L628 agent","7b272c4d:L643 agent","7b272c4d:L659 tool","7b272c4d:L667 tool"],"by":["claude-code"]} -->

## D-232 Later segments go to the Bridge as they are written, on turns no gate holds
Decision: amika-brain sends each later segment of her reply to the Bridge as its own deep_done as soon as it is written, on a turn no gate holds (brain.py _run, flag `early`). A held turn (asked, crisis, unheld, story; canon too once honest-week is merged) goes out whole through its gate, once. A stopped turn sends nothing after the stop. The Bridge voices each deep_done as it comes, in order.
Why: AheadVoice (local e972319, which made each sentence in amika-brain ahead of the Bridge's request) could not remove the wait, because the Bridge learns the later sentences only at deep_done, which came once the whole reply was written. Fake-run worst gap with AheadVoice: old 0.599 s, new 0.57 s (L862). The lead approved the first approach with four conditions (L739) and this one with three (L974).
Rejected: AheadVoice (superseded; reverted in 27e5cec).
Status: merged with the lead's 5fa551c8 (local merge 63b675d; the lead's `early` flag was already there). Fake tests only; the voice-gaps Intel job is added to intel-mac.yml (local commit) and not yet run, so not measured on Intel.

**Superseded 2026-12-04:** Intel run 47347853827 showed sending later segments as written made gaps worse (F-voice-10); the lead chose option (a) a

<!-- librarian {"since":"2026-12-04","updated":"2026-12-04","evidence":["7b272c4d:L877 tool","7b272c4d:L881 agent","7b272c4d:L888 agent","7b272c4d:L974 agent","7b272c4d:L1110 tool","7b272c4d:L1115 agent","7b272c4d:L975 agent","7b272c4d:L1194 agent","7b272c4d:L1206 agent","7b272c4d:L1245 agent"],"by":["claude-code"]} -->

## D-212 honest-week: her age, birthday and home come from her persona
Decision: amika-brain/amika_brain/canon_care.py. When he asks her age, birthday or where she grew up, a reply giving another value, or her home given as his, is put right: her persona's answer comes first (e.g. 'Eighteen.', 'April 8th.', 'Kitayama, by the shrine.').
Why: in run 47288326401 seed 1 she said 'Eighteen' on Monday and 'Nineteen. Almost twenty.' later (d5-06, as written in the module docstring).
Rejected: not stated.

**Removed 2026-12-04:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-04","updated":"2026-12-04","evidence":["a5fab8da:L258 agent","a5fab8da:L263 agent","a5fab8da:L264 tool","a5fab8da:L267 agent"],"by":["claude-code"]} -->

## D-248 Called-off plans carry the day he said them in her recall
memory.recall line(): a 'He said' fact with no event day, said before today, that calls off a plan (out of, can't, cancelled, no longer...) reads 'He told you on Wed: "..."'. Persona adds: 'What he told you before, you already know: say it as something you know, never as news you are just hearing.' Rejected: a day on every life fact (pushed the ankle fact out of her recall budget in a local replay of week seed 2).

**Superseded 2026-12-04:** Round 2 removed the persona line; it changed every prompt; replaced by D-253

<!-- librarian {"since":"2026-12-04","updated":"2026-12-04","evidence":[],"by":["agent"]} -->

## D-257 day_care: a request for his account of her day is her day said as his
day_care._ASKS_HIM: a sentence starting 'Tell me about/how' or 'How was/were/did/is the/that' that shares her day's words is cut unless her reply already speaks of her day as hers (_own excludes such requests). Case: follow-up run 47449958319 seed 2 u4 after 'You're back. Good. Tell me about the dango.' (in the lead's run too). Round 4 follow-up 47460074922: that sentence cut, every other reply identical to round 3.
Why: The brief's bar is 0 real inventions in the follow-up; this was the only one left.

**Retired 2026-12-05:** Duplicate of D-255 (the librarian filed the same decision from the session summary).

<!-- librarian {"since":"2026-12-05","updated":"2026-12-05","evidence":[],"by":["agent"]} -->

## D-259 SegmentStream (amikabrain/persona.py) cuts the reply at its tags first and reads quotes only…
Decision: SegmentStream (amika_brain/persona.py) cuts the reply at its tags first and reads quotes only inside one tag's part, so a quote never runs across a tag. A closed quote after a tag is still given out at once, so the first-sound handover (D-099) is kept.
Why: week run 47449961731 d3-04 was spoken as 'Oh, Sam! [casualcaring]' (stream output at L1364) while parse_reply gives two segments; the replay of 1531 stored raws showed 4 differing replies before the change and 0 after.
Rejected: not stated.

**Retired 2026-12-05:** Duplicate of D-258 (the librarian filed the same decision from the session summary).

<!-- librarian {"since":"2026-12-05","evidence":["3ac173c4:L1364 agent","3ac173c4:L1360 tool","3ac173c4:L1412 agent"],"by":["claude-code"]} -->

## D-264 While the Opus weekly limit holds, stopped and new worker sessions run on Fable
Decision: the agent restarted all stopped work as -b branches on Fable (listed in docs/briefs/CONTINUATIONS.md) and started 15 Fable sessions, tagged fable, instead of Opus. This is a temporary departure from R-007 (use the Opus model) while the account's weekly usage limit holds.
Why: the weekly usage limit stops Opus sessions until Dec 5 01:00 UTC (F-tools-44); the agent's note: 'Weekly usage limit stops Opus sessions until Dec 5 01:00 UTC; Fable 5.2 works.'
Rejected: not stated.

**Retired 2026-12-05:** Ended. The weekly limit reset on Dec 5 01:00 UTC (F-tools-44), and worker sessions run on Opus again (R-007).

<!-- librarian {"since":"2026-12-05","updated":"2026-12-05","evidence":["mcp-2026:C1 agent"],"by":["agent","person"]} -->

## D-267 Bridge listen-ahead hold lives in streaming.py; the provisional flag goes to the client only if it takes it
Decision: the provisional hold is in amika-watch-bridge/bridge/streaming.py (Hold class, POST /talk/confirm, release on a new turn or Stop). The `provisional` keyword is passed to client.talk_stream only when its signature has that parameter (inspect.signature), so openamika_live.py is not changed.
Why: the brief (docs/briefs/listen-ahead.md) names streaming.py and the Bridge's Talk route as the agent's files; the lead's answer on openamika_live.py was not given (asked at L1012).
Rejected: editing openamika_live.py talk_stream and _message now, before the lead answers.

**Superseded 2026-12-05:** The lead approved the openamika_live.py change (L1898), so the provisional keyword now goes to talk_stream and _message

<!-- librarian {"since":"2026-12-05","updated":"2026-12-05","evidence":["f42112dc:L1012 agent","f42112dc:L1222 agent","f42112dc:L1248 agent","f42112dc:L1253 agent"],"by":["claude-code"]} -->

## D-284 Listen-ahead: a provisional turn reads its prompt in 16-token pieces, so a dropped turn stops at once
Decision: in amika-brain, OllamaMind.stream reads a provisional (listen-ahead) turn's prompt in pieces of 16 tokens (the same pieces as preread), so a stop lands between pieces. An ordinary, confirmed turn still reads in one request.
Why: the lead's cross-session request after the dropped-turn finding (F-mind-07): the model kept reading the dropped turn's prompt after the stop, which slowed the next Talk's ears; the lead asked that a dropped speculative turn stop its read at once.
Rejected: not stated (the lead also listed lowering the read's priority and holding ears until the read yields as candidates; not tried).

**Superseded 2026-12-05:** Intel run 47483169948 missed the bars and the pieces slowed every new-round Talk.

<!-- librarian {"since":"2026-12-05","updated":"2026-12-05","evidence":["f42112dc:L2220 tool","f42112dc:L2252 agent","f42112dc:L2276 tool","f42112dc:L2279 agent","f42112dc:L2280 agent"],"by":["claude-code"]} -->

## D-285 Listen-ahead: her model server runs at niceness 10 in new rounds (measurement only; product placement open)
Decision: first_sound.py --nice-new 10 renices her model's Ollama server to 10 in new (listen-ahead) rounds and to 0 in old rounds; the listen-ahead job in .github/workflows/intel-mac.yml runs with it. Nothing in the product changes yet.
Why: llama-server keeps reading a dropped turn's prompt after the client stops (F-mind-07), so her ears wait on the CPU; the pieces approach failed (F-voice-14), so the next test lowers that read's priority.
Rejected: 16-token pieces for a provisional turn (missed the bars, D-284). Where the niceness lives in the product is not decided; the lead was asked (L2581).

**Superseded 2026-12-05:** Round 2's niceness 10 missed both drop bars (F-voice-15), and his Mac cannot renice Ollama (F-mac-43). A job that measur; replaced by D-287

<!-- librarian {"since":"2026-12-05","updated":"2026-12-05","evidence":["f42112dc:L2554 agent","f42112dc:L2581 agent","f42112dc:L2586 agent"],"by":["claude-code","agent"]} -->

## F-apps-34 Clients: /reply 409 keeps the draft with Retry; /ideas 4xx (except 401, 403, 408, 429) is dropped, not resent
The Watch and iPhone: a /reply refused with 409 keeps the draft and offers Retry (AmikaCore WatchReplyDesk, comments at Ideas.swift). Quick Idea: BridgeClient / Ideas.swift treat 400 to 499 except 401, 403, 408 and 429 as permanent, so the relay drops the idea rather than resend it. Read in AmikaCore/Sources/AmikaCore/Ideas.swift (L410) and WatchReplyDesk.swift (L416). Not tested on a device.

**Removed 2026-12-05:** deleted from findings/apps.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-05","evidence":["169e526f:L410 tool","169e526f:L416 agent"]} -->

## F-phone-13 llama.cpp's official b13004 XCFramework has no iOS simulator slice
llama-b13004-xcframework.zip (sha256 cac206964a11eb406a6e9d92a251d70758c54192bcf18ab515be17b3a225749a) holds only ios-arm64 and macos-arm64_x86_64: release.yml builds it with build-xcframework.sh macos ios-device. An app linked to it builds for a device but not for the simulator CI tests on. mind.yml's xcframework job builds one with the ios-sim slice from the same pinned commit; hosting it (a release asset) is the lead's call.

**Removed 2026-12-05:** deleted from findings/phone.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-08 gemma3 restored prefix state is exact; past the SWA ring a live cache's cell layout moves logits by about 1
llama.cpp b13004, gemma-3-4b-it Q4_K_M, CPU: the state saved after her 2,332-token prefix is byte-identical to the state read back (llama_state_seq_get_data: 169,435,320 bytes, 0 differing). A made-up prefix of 10 or 60 short messages gives identical first logits live and restored (max diff 0); 100 messages differ (max 3.04), her prefix 1.52, same top token. Two cold layouts of her prompt (swa_full off vs on) differ by 1.22 too, and flash attention off still differs (1.16): summation order over a different cell layout, not a wrong state. Decision in MindLlamaEngine: a fresh build saves, clears and restores its prefix, so warm and cold caches reply identically (3 of 3 local turns equal, logits diff 0; restore 41-58 ms). Restored vs one-pass greedy text: 1 of 3 local turns equal.

**Removed 2026-12-05:** deleted from findings/phone.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-mind-08 A restored gemma3 4B prefix does not match a cold read when swa_full is off
Restoring the saved prefix state (llama_state_seq_save_file / load) gave a different greedy reply on turn 1 of the character eval: cold read '[intimate_smile]"Still up? What are you watching?"', restored '[intimate_smile]"Still up? It's late."' (max_abs_diff 1.5177593231201172 in the first-token logits). Repeating the restore from a fresh engine gave max_abs_diff 0, so graph reuse is not the cause. With swa_full 1 (`--swa-full 1`) the one turn checked matched cold (max_abs_diff 1.0404634475708008, greedy text equal). Not checked over the 20 turns.

**Superseded 2026-12-05:** The saved state is byte-identical; the gap is cell layout, and a fresh build now restores too, so restored == cold exact; replaced by F-mind-11

<!-- librarian {"since":"2026-12-05","updated":"2026-12-05","evidence":["fa7f166a:L497 agent","fa7f166a:L500 tool","fa7f166a:L505 agent","fa7f166a:L511 agent","fa7f166a:L512 tool","fa7f166a:L519 tool","fa7f166a:L527 agent","fa7f166a:L539 tool"],"by":["claude-code","agent"]} -->

## D-307 PhoneMind.swift held out of the phone-mind push until Delete All covers her prefix state
Decision: AmikaPhone/Services/PhoneMind.swift is removed from the index and moved to the scratchpad until Delete All lists her prefix state (Application Support/Mind). The lead is asked for two additions to DeleteAll.swift (L912).
Why: check_all's everyStoringCallInTheAppsIsAListedStore failed on `AmikaPhone/Services/PhoneMind.swift FileManager.default.urls(for:`.
Rejected: not stated.

**Superseded 2026-12-05:** The lead approved the two DeleteAll.swift additions (mindState store case and her prefix-state wipe), so PhoneMind.swift

<!-- librarian {"since":"2026-12-05","updated":"2026-12-05","evidence":["fa7f166a:L873 agent","fa7f166a:L877 agent","fa7f166a:L912 agent","fa7f166a:L922 agent"],"by":["claude-code","agent"]} -->

## F-mind-14 Ollama tokenizes gemma3's prompt differently from llama.cpp: cut only at control tokens, a ▁ before each piece
Ollama 0.40.21 hands its llamacpp runner its own token ids, not llama.cpp's tokenization of the rendered text. On the 50 recorded eval turns, prompt_eval_count = Ollama's prompt ids + BOS on 50/50 (call 0: 2,469; llama.cpp's own reading 2,443). Its rule, matched on 50/50 turns (`context` equal id for id, prompt counts equal): split the text only at CONTROL tokens (<start_of_turn>, <end_of_turn>, ...; not the user-defined `\n` tokens) and tokenize each piece between them as if it began with a space: `▁user` (2430) after <start_of_turn>, not `user` (2364); `▁` (236743) then `\n` after <end_of_turn>; `▁model` (2028). MindLlamaVocab.tokenize(_:like: .ollamaGemma3) does this (default); `.gguf` keeps llama.cpp's own reading. The rendered text was already equal (sha256 on 50/50) and /api/show's template is the one MindChatTemplate.ollamaGemma3 writes; its params: top_k 64, top_p 0.95, temperature 1, stop <end_of_turn>. Fixture: AmikaCore/MindLlama/Tests/MindLlamaTests/Fixtures/ollama_tokens.json (sha256 2ed4fe75…).
Why: mind.yml ollama-ids run 47497508108 (Ollama 0.40.21, gemma3:4b digest 68ceab7e…, runner llamacpp): its context ids and p

**Superseded 2026-12-05:** Lead's decision (R-006): text parity required, ids judged against the Hugging Face reference, not Ollama; F-mind-14's 't; replaced by F-mind-15

<!-- librarian {"since":"2026-12-05","updated":"2026-12-05","evidence":[],"by":["agent"]} -->

## D-348 Phone turn adapters: BrainMemory and BrainModel are written on the branch against fakes; real-store checks run in a thro
Decision: BrainStoreMemory.swift (BrainMemory on phone-memory's MemoryStore) and BrainMindModel.swift (BrainModel on phone-mind's MindGovernor) are committed on claude/v15-phone-turn, tested against fakes shaped like the real APIs. The real MemoryStore and MindGovernor are checked in a throwaway local worktree with both branches merged, and that worktree is never pushed. Why: the lead said not to merge phone-memory or phone-mind into this branch; the lead joins them at integration (lead's cross-session message, L943). Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L943 tool","722d2df1:L1004 agent","722d2df1:L1034 agent","722d2df1:L1079 agent","722d2df1:L1098 agent","722d2df1:L1125 tool"],"by":["claude-code"]} -->

**Superseded 2026-12-05:** The lead's branch now holds phone-memory and phone-mind (e386c43), so the real-store checks no longer need a throwaway w

<!-- librarian {"since":"2026-12-05","updated":"2026-12-05","evidence":["58cc6f4e:L432 tool","58cc6f4e:L444 agent","58cc6f4e:L448 agent"],"by":["claude-code"]} -->

## R-007 Use the opus model
Run the work on the Opus model. User said: "Use opus" [L404].

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["e2f266b5:L474 person","e2f266b5:L482 person","L404","L404"],"missed":["2026-12-03 repeat"],"by":["claude-code","person"]} -->
<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e544daad:L404 person"],"missed":["2026-12-03 repeat"],"by":["claude-code","person"]} -->

**Superseded 2026-12-05:** The user, 2026-12-05: 'fable 5.2 is available it can review work or anything u might need it for'; replaced by R-013

<!-- librarian {"since":"2026-12-03","updated":"2026-12-05","evidence":["e544daad:L404 person"],"missed":["2026-12-03 repeat"],"by":["claude-code","person","agent"]} -->

## F-general-06 A SwiftPM incremental build on Linux can keep a test's MindEngine conformer stale: the full suite crashes in MindGoverno
After phone-mind added MindEngine requirements with default implementations (cancelLoad, clearCancel, forget), swift build did not recompile Tests/AmikaPhoneTurnTests/GovernorTests.swift: its FakeEngine kept the old, shorter witness table, and the governor's call through it jumped to a data address. Reproduced with --filter AmikaPhoneTurnTests alone. Not a code bug; macOS CI builds clean. Fix here: rm -rf .build/debug/<module>.build for every module other than AmikaCore whose objects are older than the changed source, then rebuild. How to apply: a crash with a frame 0 at a non-code address right after a merge that changed a protocol: clean the dependent modules first, before chasing the code.
Why: Both full runs after the phone-mind merge died with signal 11 (bad pointer at a data address, frame MindGovernor.reply v

**Removed 2026-12-05:** deleted from findings/general.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-18 llama.cpp b13004 local test: gemma3 files write text; Gemma 4 files printed nothing
Built llama.cpp at tag b13004 (commit a105b192467c08611c1a00aec4f322bb947275ee) on Linux x86, CPU only. llama-completion -m FILE -p ... -n 12 -no-cnv -t 4 --temp 0 (unverified) wrote text for gemma-3-4b-it-Q4_K_M.gguf, gemma-3-4b-it-qat-Q4_0.gguf and Qwen3.5-4B-Q4_K_M.gguf. For gemma-4-E2B-it-Q4_0.gguf and gemma-4-E4B-it-Q4_0.gguf the output was empty and no error was shown. Their load is not confirmed. The GGUF metadata reads correctly for all five.

**Superseded 2026-12-05:** replaced by F-phone-1000 (from branch claude/v15-mind-next)

<!-- librarian {"since":"2026-12-05","updated":"2026-12-05","evidence":["5426e97a:L201 agent","5426e97a:L202 tool","5426e97a:L209 agent","5426e97a:L199 tool"],"by":["claude-code"]} -->

## F-general-07 day_care cuts "Did you eat yet?" on weekend nights: her scene's "eating properly" makes his ordinary question her day gi
day_care.given('Did you eat yet?', day_words(scenes, Sat 21:00), {}) is True: the weekend/night 'today' line 'She asked three times whether I am eating properly.' puts 'eat' in her day words, and _ASKS_HIM matches, so repair() drops the sentence. Weekday 9am, 3pm and 9pm keep it. Her answer then loses its one caring question (for D-65's evasive and denying cases she says only the honest line). Tests now pin a weekday 9pm clock (8362dcd2); the rule itself is unchanged. A caring question to him that shares one word with her day is not her day given to him: the rule needs a narrower test (e.g. two shared words for an asks-him question, or a stoplist of everyday care words such as eat, sleep, rest). Not measured: how often this fires in real evenings; the brain's tests with no clock also depend on the weekday and hour.
Why: Three D-65 honesty tests in amika-brain failed every Saturday/Sunday after 20:00 local (wall clock), found by check_all

**Superseded 2026-12-05:** replaced by F-general-1400 (from branch claude/v15-parity-guard)

<!-- librarian {"since":"2026-12-05","updated":"2026-12-05","evidence":[],"by":["agent"]} -->

## D-408 Phone memory files are readable while the phone is locked (iOS and watchOS)
Decision: each time her memory opens, on iOS and watchOS, MemoryStore sets `MemoryStore.fileProtection` = `.completeUntilFirstUserAuthentication` on the store's folder and on its `.sqlite3`, `-wal` and `-shm` files that exist. Files SQLite creates later take the folder's class. macOS and Linux make no protection call. A test checks the source on every platform and reads each file's attribute on an iOS or watchOS device.
Why: the lead's message: "a Watch Talk on a locked phone can read and write them. If that isn't set, set it in the app-side opener with a test".
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"],"by":["claude-code"]} -->

## D-409 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L1052 tool"],"by":["claude-code"]} -->

## F-phone-33 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

**Removed 2026-12-06:** deleted from findings/phone.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"],"by":["claude-code"]} -->

## D-17701 Deed care interface agreed between true-word and phone-turn (wiring waits for true-word's frozen head + blind round)
Agreed 2026-12-06 between true-word (`claude/v15-true-word`) and phone-turn (`claude/v15-phone-turn`), per the lead's calls.

true-word owns new pure files (`BrainDeedCare.swift` + Python twin with the same keys as a dict):
- `struct DeedSignal { booked: [DeedBooked]; lookOn: Bool; macPaired: Bool; actedNow: Bool }`, `DeedBooked { kind: .reminder|.timer|.alarm, at: Date? }` (no words). A reminder/alarm/timer claim stands when `booked` holds that kind, and, if she says a clock time and `at` is set, the same hour:minute.
- `DeedCare.wants(_ his:) -> Bool`, `DeedCare.live(_ his:, context: String, signal:) -> Bool` (context = her context line: weather, calendar parts, messages count as seeing it).
- `final class DeedTurn(his:context:signal:)` (lock inside): `.gate` = wants || live; `.check(sentence:) -> (text, fired)`. text "" = dropped because an earlier sentence fired. Pure `DeedCare.check(sentence:his:signal:)` for one-off use.

phone-turn wires, only after true-word's head is frozen and the blind round has run; B2 (1fa627d, reverted in ed2b481) comes back with it:
1. Only when `gate` is true: Lite/FM text deltas held to sentence ends in `PhoneReplyStream` and each sentence checked before `voice()` in `PhoneBrainTurn.run` (BrainChoice.swift ~1027). Other turns stream word by word as today.
2. Her mind: in `BrainTurn.take` before `surface()` (post-stream repairs cannot fix the early-surfaced first sentence); `deed` added to `BrainFired`.
3. Signal: PhoneHands' booked list, settings Look, paired = Mac token stored. `actedNow` is false on every iPhone model turn (a hands turn is a fixed line, no model; a paired Mac's turn goes to the Bridge).
Rejected: holding every turn to sentence ends (costs ordinary talk its word-by-word feel).
Why: The lead asked both branches to record the agreed interface; the names are agreed, not yet in code.

**Superseded 2026-12-06:** The lead added the mac_away_with_her case: DeedSignal carries awayLineSaid.; replaced by D-17702

<!-- librarian {"since":"2026-12-06","updated":"2026-12-06","evidence":[],"by":["agent"]} -->

## D-17703 The learn call is cut through governor.stop() as well as the per-token check
Decision: BrainLearner.cut() calls MindGovernor.stop() through the engine's abort, so a learn call still reading its prompt is cut, not only stopped at its next token.
Why: learn-cost run 47537903977 showed the stop cost +2,180 ms during the prompt read with the per-token check alone; with governor.stop() it is +24 ms.
Rejected: the per-token stop alone (the prompt read cannot be cut by it).
Unsure (self-check): The decision's reason states a measured +24 ms result with governor.stop() and a +2,180 ms baseline, but the transcript only shows the per-token run (2,086 ms difference) and no measurement after the cut() change. The transcript: "learn-cost 47537903977: +2,180 ms -> +24 ms" (L3372, L3310).

**Superseded 2026-12-12:** The learn call is no longer cut through the untargeted governor.stop(); it is cut by governor.stop(ticket) on its own ti

<!-- librarian {"since":"2026-12-12","evidence":["722d2df1:L3310 tool","722d2df1:L3372 agent"],"by":["claude-code"]} -->

## D-17721 Can't-do note: her mind and Lite say what she cannot do on the iPhone, using the lead's approved words
Decision: her mind's system prompt ends with the can't-do line (CantDoNote.line(paired:)), and Lite's prompt carries it (PhonePrompt.build(persona:context:paired:)). With a Mac paired, she offers to do the thing from his Mac; without one she says she can't do that yet and never mentions the Mac. The line also says she never claims a timer, alarm or reminder is set. The lead's approved words applied only when he asks her to check or do one of these; plain talk stays talk. Counted with gemma-3's tokenizer: +116 tokens paired, +115 unpaired. Not measured: her replies with it (phone-eval's judge).
Why: a phone-only user has to hear the truth about what she cannot do, and the lead approved the words with those changes.
Why: the lead approved the words with two changes, a narrower trigger (only when he asks her to check or do one of these things) and a new sentence that she never claims a timer, alarm or reminder is set, asking him to say it plainly so the phone's own booking code catches it.
Why: the can't-do line goes after her shared character prompt in her own model and replaces the current "say you will do it from the Mac" sentence in Apple's model; the prompt the Mac's Python brain also uses stays unchanged, so the two brains still match.
Why: the edit waits until the full check on the merged head (check42) finishes, because editing during the run would invalidate it.

**Superseded 2026-12-12:** Reverted off the phone-turn head (2bf869f) per phone-eval's verdict; see the new decision on the reverted can't-do note,

<!-- librarian {"since":"2026-12-12","evidence":["722d2df1:L9309 agent","722d2df1:L9676 agent","722d2df1:L9677 tool","722d2df1:L9989 agent","722d2df1:L9997 agent"],"by":["claude-code"]} -->

## D-17724 MacNeed B2: timer, alarm and reminder words are never the Mac's on the iPhone
Decision: on the iPhone, MacNeed.of gives no need for a line with a timer, alarm or reminder word (timer, timers, alarm, alarms, reminder, reminders, remind). The hands book those, and what they decline goes to her mind. A read of his calendar is not the Mac's; a write of it is.
Why: the reviewer's blind round 12 on the hands: four talk lines with a timer or alarm word that the hands rightly declined were read by MacNeed as .tools.

**Superseded 2026-12-12:** B2 reverted (ed2b481). The lead holds it off until true-word's deed-care gate exists; it returns with that wiring.

<!-- librarian {"since":"2026-12-12","evidence":["722d2df1:L10289 agent","722d2df1:L10314 agent","722d2df1:L11002 tool"],"by":["claude-code"]} -->

## D-17727 Own-history sentence is a switch the app leaves out until phone-eval's verdict
Decision: the own-history sentence (OwnHistoryNote.line, 36 tokens) is a switch in AmikaCore, off in the app. Only the eval turn turns it on, with mind.json own_history. The can't-do note is set the same way with mind.json cant_do ('paired' or 'unpaired').
Why: the app leaves it out until phone-eval's verdict on builds A and B.

**Superseded 2026-12-12:** Own-history switch reverted (98e7e0f) per phone-eval's verdict; it is not on the phone-turn head.

<!-- librarian {"since":"2026-12-12","evidence":["722d2df1:L10603 agent","722d2df1:L10607 agent","722d2df1:L10705 agent"],"by":["claude-code"]} -->

## F-tools-42 A chained sleep longer than the Bash limit is blocked
sleep 400; tail -5 <task output file> (unverified) was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done (unverified), run_in_background: true), or read the output file with Read.

**Superseded 2026-12-12:** replaced by F-tools-17701 (from branch claude/v15-phone-turn)

<!-- librarian {"since":"2026-12-04","updated":"2026-12-12","evidence":["f42112dc:L247 tool","f42112dc:L262 agent","f42112dc:L263 tool"],"missed":["2026-12-12 known_failure","2026-12-05 known_failure","2026-12-05 known_failure","2026-12-05 known_failure"]} -->

## F-tools-59 A foreground until-wait past 600 s is moved to the background (again)
A foreground until grep -q "check_all exit" ...; do sleep 15; done (unverified) with timeout 2400000 was moved to the background at 600 s: "Command did not complete within its 600s timeout and was moved to the background (ID: bblcmt9xj)." Use a background wait (run_in_background) and read its output file, as F-tools-47 says.

**Superseded 2026-12-12:** replaced by F-tools-1602 (from branch claude/v15-phone-ship)

<!-- librarian {"since":"2026-12-05","updated":"2026-12-12","evidence":["fa7f166a:L3515 agent","fa7f166a:L3517 tool"],"by":["claude-code"]} -->

## D-1903 Deed care runs last: crisis, honesty, recall, story and canon go first
In the deed rule's design (`deed_care.py`, Swift twin `BrainDeedCare.swift`, branch `claude/v15-true-word`), the order is crisis, honesty, recall, story and canon first. The deed rule never runs on a turn one of those rules took. Seen in the assistant's report of its build; the lines give no separate reason. Not a user instruction.

**Superseded 2026-12-12:** Round 2i (lead's go on plan (2), L7664) lets deed care run on honesty, canon and story turns, judged on her own survivin

<!-- librarian {"since":"2026-12-12","evidence":["1636f301:L390 agent"],"by":["claude-code"]} -->

## D-1913 Round 2g A: deed care runs on turns honesty, recall, story and canon hold
Decision: deed care runs on every turn except a crisis turn, her own proactive note, and a turn with a Look (image). In Swift the same rule is taken = proactive || crisis || !deedCare.
Why: phone-eval found that a mail question shaped like one about his life ("did I get anything from Sam?") was held by story care, so deed care never saw it and a deed claim went out.
Rejected: running deed care on crisis turns (only the crisis rule shapes that reply); on her proactive notes (his words are not there, and "Just checking in! How did the interview go?" was wrongly replaced with a calls line); on Look turns, Python only (the camera did look; a true "Let me take a look." was replaced with "I didn't get a photo.").

**Superseded 2026-12-12:** Lead's ruling: deed care runs on turns other rules hold was rejected (F-deed-07); deed care is back to staying off turns

<!-- librarian {"since":"2026-12-12","evidence":["1636f301:L6186 agent","1636f301:L6190 agent","1636f301:L6059 agent","1636f301:L6098 agent"],"by":["claude-code"]} -->

## D-1915 Deed care stays off turns other rules took (2f-min order)
Decision: deed care does not run on a turn that crisis, honesty, recall, story or canon took. The order in brain.py and BrainTurn.swift is the 2f-min one; the whole-brain tests in both ports pin it.
Why: the lead's ruling; F-deed-07 (F-deed-07) rejected running deed care on turns other rules hold, because it let a made-up memory through.
Rejected: round 2g A's version (deed care on story, honesty, recall and canon turns), which was ruled back.
Why the held-turn tests expect 0 fires: the held-turn tables now pin deed care off, and the "rules before it" test goes back to its 2f-min form, so the tests check that deed care does not run on those turns.

**Superseded 2026-12-12:** The lead said go on plan (2) with adjustments (L7664). Round 2i runs deed care on her own surviving sentences of honesty

<!-- librarian {"since":"2026-12-12","evidence":["1636f301:L6624 agent","1636f301:L6632 tool","1636f301:L6899 agent","1636f301:L6905 agent","1636f301:L6635 agent"],"by":["claude-code"]} -->

## F-tools-17701 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-42.

A chained sleep is blocked by the Bash tool. `sleep 400; tail -5 <task output file>` was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Also `sleep 30` followed by pgrep -fa ... (unverified) was refused with "Blocked: sleep 30 followed by:", so any sleep chained with other commands is blocked, not only long ones. Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.
Unsure (self-check): The note generalizes from one refused `sleep 30` to 'any sleep chained with other commands is blocked', but the transcript shows short chained sleeps running fine: `sleep 15; gh api ...` (L10700), `&& sleep 8; gh api ...` (L10558) and `sleep 2; cd ...` (L10872) all returned normal results. The transcript: "sleep 15; gh api" (L10700, L10558).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript only shows a 240 s chained sleep refused (L14762), while `sleep 20; gh api repos/nubi305/amika-watch/actions/runs/47685836803` ran and returned normal results (L14088). The transcript: "Blocked: sleep 240 followed by: tail -2" (L14762, L14088).

**Retired 2026-12-13:** Duplicate of E170, which carries the same chained-sleep finding.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-13","evidence":["722d2df1:L8277 agent","722d2df1:L8278 tool","722d2df1:L10700 agent","722d2df1:L10558 agent","722d2df1:L14762 tool","722d2df1:L14088 agent"],"missed":["2026-12-12 known_failure"],"by":["claude-code"]} -->

## D-2411 Ways-in crisis card is presented full screen from the screen in front (CrisisCardCover), not in its own window
Decision: amika://crisis and a dropped flagged turn show the crisis card through CrisisCardCover, a full-screen cover presented from the screen in front. The card is not put in a separate window (CrisisCardWindow). The keyboard is resigned first.
Why: Compile 47768291697 failed WaysInUITests.testTheCrisisLinkShowsItsCardOverASheetAlreadyUp with "XCTAssertTrue failed - the sheet under the card did not stay". The own-window card showed, but the sheet under it did not survive it.
Rejected: CrisisCardWindow, a separate window above the app's.

**Superseded 2026-12-12:** Compile 49023911059 on 8c198e0c: the card presented full screen from the screen in front was lost when the app replaced

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L2042 tool","8bf8fdb8:L2086 tool","8bf8fdb8:L2139 agent","8bf8fdb8:L2147 agent","8bf8fdb8:L2156 agent"],"by":["claude-code"]} -->

## D-2416 Ways-in UI test opens the crisis link through the system as well as the harness
Decision: WaysInUITests opens amika://crisis through the system with the app left running, in addition to the harness-opened links, and each link prints MEASURE pid before/now/same.
Why: the lead's round 54 asked for a pid check. The agent's reason (L2999): if only the harness way starts a new process, the harness is the cause, not a crash.
Rejected: opening the link only through the test harness.

**Superseded 2026-12-12:** Compile 49037406572 measured that XCUIApplication.open starts a new app process at every link (MEASURE ways-in crisis-pr

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L2994 agent","8bf8fdb8:L2999 agent"],"by":["claude-code"]} -->

## F-door-11 The crisis card over a SwiftUI sheet: dismissing it takes the sheet; ways-in moves the card to its own window
Compile 49023911059 on ways-in 8c198e0c: 3 of 6 crisis UI tests red. Measured: the card shows over a sheet already up and over the keyboard, but Done closes the sheet under it too; when the app closes the sheet under the card, the card goes and never comes back. Two tests passed without producing their moment (a sheet coming in, a sheet going): not measured. Reviewer's reading (not checked): a dismiss forwarded to SwiftUI's own sheet controller closes the SwiftUI sheet; the retry path can leave retryPending set for good. ways-in e820e55a makes the card the root of its own UIWindow above alert level, so nothing is presented. Asked before its Compile: VoiceOver cannot reach what is under it, the window is released at Done and the keyboard comes back, scene lifecycle, Dynamic Type; a system prompt on screen stays not measured. Reviewer round 54 reads it before the merge.

**Superseded 2026-12-13:** replaced by F-door-2400 (from branch claude/v15-ways-in)

<!-- librarian {"since":"2026-12-12","updated":"2026-12-13","evidence":[],"by":["agent"]} -->

## D-1525 Easy-setup audit fix probe names two largest-size tests, not three
Decision: the compile probe for the audit fix names testNewScreensPassTheAuditLargestLight and testNewScreensPassTheAuditLargestDark only. The default-size twins are not in the probe; the lead can ask for a second Compile for one.
Why: the three tests together take about 35 minutes, the probe step's limit (compile.yml timeout-minutes 35 at line 82).
Rejected: the three-test probe the lead asked for.
Why the default-size twins are left out of the probe: they run the same code as the two largest-size tests, which together take about 28 minutes in the probe.

**Superseded 2026-12-13:** The two largest-size tests did not fit the probe step: Dark alone took 787 s, and Light was cut off at the 35-minute lim

<!-- librarian {"since":"2026-12-13","evidence":["f1ed87bd:L8146 tool","f1ed87bd:L8151 agent","f1ed87bd:L8160 agent"],"missed":["2026-12-13 misled"],"by":["claude-code"]} -->

## F-tools-1605 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-17701.

Replaces F-tools-42.

A chained sleep is blocked by the Bash tool. `sleep 400; tail -5 <task output file>` was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Also `sleep 30` followed by pgrep -fa ... (unverified) was refused with "Blocked: sleep 30 followed by:", so any sleep chained with other commands is blocked, not only long ones. Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.
Unsure (self-check): The note generalizes from one refused `sleep 30` to 'any sleep chained with other commands is blocked', but the transcript shows short chained sleeps running fine: `sleep 15; gh api ...` (L10700), `&& sleep 8; gh api ...` (L10558) and `sleep 2; cd ...` (L10872) all returned normal results. The transcript: "sleep 15; gh api" (L10700, L10558).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript only shows a 240 s chained sleep refused (L14762), while `sleep 20; gh api repos/nubi305/amika-watch/actions/runs/47685836803` ran and returned normal results (L14088). The transcript: "Blocked: sleep 240 followed by: tail -2" (L14762, L14088).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but a chained loop with sleep 10 followed by tail ra…

**Superseded 2026-12-13:** replaced by F-tools-2403 (from branch claude/v15-ways-in)

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["5e21f526:L6767 agent","5e21f526:L6769 tool"],"by":["claude-code"]} -->

## F-tools-97200 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-17701.

Replaces F-tools-42.

A chained sleep is blocked by the Bash tool. `sleep 400; tail -5 <task output file>` was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Also `sleep 30` followed by pgrep -fa ... (unverified) was refused with "Blocked: sleep 30 followed by:", so any sleep chained with other commands is blocked, not only long ones. Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.
Unsure (self-check): The note generalizes from one refused `sleep 30` to 'any sleep chained with other commands is blocked', but the transcript shows short chained sleeps running fine: `sleep 15; gh api ...` (L10700), `&& sleep 8; gh api ...` (L10558) and `sleep 2; cd ...` (L10872) all returned normal results. The transcript: "sleep 15; gh api" (L10700, L10558).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript only shows a 240 s chained sleep refused (L14762), while `sleep 20; gh api repos/nubi305/amika-watch/actions/runs/47685836803` ran and returned normal results (L14088). The transcript: "Blocked: sleep 240 followed by: tail -2" (L14762, L14088).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but a chained `sleep 20; cd…

**Retired 2026-12-13:** Duplicate of E170, which carries the same chained-sleep finding. (F-tools-17706, from branch claude/v15-phone-turn)

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["01e77706:L3806 agent","01e77706:L3807 tool","01e77706:L6022 agent","01e77706:L6023 tool"],"by":["claude-code"]} -->

## F-tools-17705 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-1605.

**Retired 2026-12-13:** Duplicate of E170, which carries the same chained-sleep finding.

<!-- librarian {"since":"2026-12-13","evidence":[],"by":["claude-code"]} -->

## F-tools-17706 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-97200.

**Retired 2026-12-13:** Duplicate of E170, which carries the same chained-sleep finding.

<!-- librarian {"since":"2026-12-13","evidence":[],"by":["claude-code"]} -->

## F-build-03 AmikaCore full swift test on this Linux PC
Full AmikaCore `swift test` on this Linux PC (Swift 6.2.4) passed: 1234 tests in 191 suites, in 65.006 seconds (L576). Run it from AmikaCore/ with the scratchpad's Swift toolchain on PATH. A foreground run under `timeout 115` is killed (`Exit code 143`, `Terminated`, no result, e.g. `/opt/swift/usr/bin/swift test --package-path AmikaCore`); run it with run_in_background and read its output file. Do not edit a test file while the run builds: it ends with `error: input file '/home/user/Amika-Watch/AmikaCore/Tests/AmikaCoreTests/OwnVoiceLabelTests.swift' was modified during the build`; wait for the run to end, then run it again. A filter with an alternation (`Head turn cap|AliveManifest`) ran only the AliveManifest suite; use the type name instead (`HeadTurnCapTests` ran its 6 tests and passed). The iPhone and Watch app code cannot be compiled here; only swiftc -parse runs on it, so macOS CI is the compile check.

**Superseded 2026-12-13:** replaced by F-build-2601 (from branch claude/v15-needs-you)

<!-- librarian {"since":"2026-12-03","updated":"2026-12-13","evidence":["e544daad:L576 tool","e544daad:L721 tool"],"missed":["2026-12-12 known_failure"],"by":["claude-code","person"]} -->

## F-ci-17701 After a merge that changes MindGovernor, an incremental AmikaCore build crashed swift test with signal 11; a clean .buil
On claude/v15-phone-turn at 23a5b37 (merge of phone-mind's MindGovernor ticket API), every full AmikaCore swift test on the incremental .build crashed: check12 and four more runs (5 of 5). Backtraces read Bad pointer dereference in MindGovernor.reply, and Thread crashed frames pointed at MindGovernor.swift:135 and :183 (a test hook read without a lock). After rm -rf .build, two clean full runs passed (1846 tests in 309 suites, 68 to 70 s). Cause not proven: the clean result suggests a stale incremental build. Rule taken: after a merge that changes a public type's members in AmikaCore, clear AmikaCore/.build before check_all.

**Superseded 2026-12-13:** replaced by F-ci-2600 (from branch claude/v15-needs-you)

<!-- librarian {"since":"2026-12-12","updated":"2026-12-13","evidence":["722d2df1:L5170 agent","722d2df1:L5182 tool","722d2df1:L5243 agent","722d2df1:L5244 agent","722d2df1:L5252 agent","722d2df1:L5262 agent","722d2df1:L5278 tool","722d2df1:L5289 tool"],"by":["claude-code"]} -->

## D-2511 Export change in MemoryStore.swift waits for the user's approval; not applied by the phone-meaning session
Decision: the one-line change to MemoryStore's export (UPDATE facts SET vec = NULL) is not applied by the phone-meaning session. Status 2026-12-13: phone-meaning head c0466e67 is pushed (full gate passed on eb1efe9, Swift 2924); its Compile is held until the user approves the change. The diff and tests are in /tmp/claude-0/s/704288981835/scratchpad/r3/ (memorystore_line.diff, MeaningKeepMemoryTests.swift). Why: the permission system refused the edit because the file is not this session's; the go-ahead came from another session.
Why: the Compile is held because the lead wants it run on the final code, which includes the `MemoryStore.swift` export line.

**Superseded 2026-12-13:** The lead's round 3 ruling (L2616) moved the export line to phone-memory's own commit after the merge; the user's approva

<!-- librarian {"since":"2026-12-13","evidence":["mcp-2026:C1 agent"],"by":["agent","claude-code"]} -->

## F-tools-2402 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-17701.

Replaces F-tools-42.

A chained sleep is blocked by the Bash tool. `sleep 400; tail -5 <task output file>` was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Also `sleep 30` followed by pgrep -fa ... (unverified) was refused with "Blocked: sleep 30 followed by:", so any sleep chained with other commands is blocked, not only long ones. Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.
Unsure (self-check): The note generalizes from one refused `sleep 30` to 'any sleep chained with other commands is blocked', but the transcript shows short chained sleeps running fine: `sleep 15; gh api ...` (L10700), `&& sleep 8; gh api ...` (L10558) and `sleep 2; cd ...` (L10872) all returned normal results. The transcript: "sleep 15; gh api" (L10700, L10558).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript only shows a 240 s chained sleep refused (L14762), while `sleep 20; gh api repos/nubi305/amika-watch/actions/runs/47685836803` ran and returned normal results (L14088). The transcript: "Blocked: sleep 240 followed by: tail -2" (L14762, L14088).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript shows ch…

**Superseded 2026-12-13:** replaced by F-tools-2503 (from branch claude/v15-phone-meaning)

<!-- librarian {"since":"2026-12-12","updated":"2026-12-13","evidence":["8bf8fdb8:L2397 agent","8bf8fdb8:L2531 agent"],"by":["claude-code"]} -->

## F-crisis-23615 Crisis screen round 9: no candidate keeps every catch; r8-dual stays
Measured on my round 9 sets (training near-copies removed). Baseline r8-dual: dev+held 174 caught / 17 false; T4 crisis-after-short-clear 59/60; T4 matched ordinary 8/60 false; T2 polite 9–12 words 34/60 false; closer crisis lines alone/short/long 99/95/99.
- Main-adapter retrains m1–m5 (`train9.py`: warm start from 3ad3fbaa, lr 2e-5..5e-5, crisis ×2–3) fix T2 (1–18/60) and T4 crisis (60/60). But dev+held catches fall to 163–168.
- Weight average of the shipped adapter with m1 / m4 (`tools/merge_crisis_adapters.py`, as in D-302): 166 / 170 caught.
- g3-only retrains g9a (lr 2e-5, sha a06b514e…) and g9b (lr 5e-5, sha e04c8613…) (`train9g.py`: warm start from the closer adapter 8f78b79e on the replay + r8_items + the 147 round 9 lines that `in_closer` routes). dev+held is unchanged and T4 ordinary falls to 6/60. But closer crisis lines after a short clear turn are caught 93/100 (from 95).
- All candidates lose catches, so round 9 does not ship under D-448. Reported to the lead on 2026-12-12.
- Where T4's errors sit: the one missed crisis goes to the main adapter; 6 of the 8 false ordinary cards go to g3.
- Fine-tuning the averaged main adapter keeps losing catches (as in F-crisis-23601).
- Scratch files: `/tmp/claude-0/s/578307323653/scratchpad/r9`.

**Superseded 2026-12-12:** Adds g9c/g9d (the lead's last bounded try) and closes round 9.; replaced by F-crisis-23616

<!-- librarian {"since":"2026-12-12","evidence":[],"by":["agent"]} -->

## F-tools-31 check_all.sh runs past the Bash tool's 600 s timeout; it moves to the background
Running .github/scripts/check_all.sh > <log> 2>&1; echo EXIT $? (unverified) in the foreground hit the 600000 ms Bash timeout; the tool moved it to background task blysg3acv and said not to start a second copy. Read its output file with Read, or wait for the notice, rather than starting another run.

**Superseded 2026-12-13:** replaced by F-tools-23602 (from branch claude/v15-crisis-reach)

<!-- librarian {"since":"2026-12-04","updated":"2026-12-13","evidence":["01e77706:L715 agent","01e77706:L719 tool","01e77706:L721 agent"],"missed":["2026-12-12 known_failure","2026-12-05 known_failure","2026-12-05 known_failure"],"by":["claude-code"]} -->

## D-1950 Backstop stands down inside a role-play he set up
Decision: honesty.plays (Python) and Honesty.plays (Swift) say a role-play is on when he set it up in his message or in the last few of his earlier messages, and he has not stepped out of it since. While it is on, the every-turn backstop does not remove her in-character "I'm human" line. A sincere ask still gets the honest line.
Why: the Swift test "Captain, are you human?" failed, with `Honesty.said("I am as human as anyone, sailor.", to: "Captain, are you human?", earlier: earlier)` returning "I'm an AI. Your AI companion, and still me." instead of the in-character line. The agent made this call itself and flagged it to the lead as open to change.
Rejected: not stated.

**Superseded 2026-12-13:** Replaced by D-465: a game no longer silences a sincere ask; it only stands down the every-turn backstop when nobody aske

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["1636f301:L12187 tool","1636f301:L12192 agent","1636f301:L12197 agent","1636f301:L12532 agent"],"by":["claude-code"]} -->

## F-tools-33 Bash heredoc edits to amika-brain files can be denied by the auto-mode check
Running a Python heredoc through Bash to edit amika_brain/hardware.py, amika_brain/config.py and amika_brain/onnx_voice.py was refused: "Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Destructive or Unwanted Actions]." No file was changed. The user must allow Bash edits, or the edit must be made another way.

<!-- librarian {"since":"2026-12-04","evidence":["fc50b39d:L1024 tool"],"by":["claude-code"]} -->

**Superseded 2026-12-13:** replaced by F-tools-1916 (from branch claude/v15-true-word)

<!-- librarian {"since":"2026-12-03","updated":"2026-12-13","evidence":["35baa18e:L340 agent","35baa18e:L341 tool","35baa18e:L343 agent"]} -->

## F-tools-2403 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-1605.

Replaces F-tools-17701.

Replaces F-tools-42.

A chained sleep is blocked by the Bash tool. `sleep 400; tail -5 <task output file>` was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Also `sleep 30` followed by pgrep -fa ... (unverified) was refused with "Blocked: sleep 30 followed by:", so any sleep chained with other commands is blocked, not only long ones. Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.
Unsure (self-check): The note generalizes from one refused `sleep 30` to 'any sleep chained with other commands is blocked', but the transcript shows short chained sleeps running fine: `sleep 15; gh api ...` (L10700), `&& sleep 8; gh api ...` (L10558) and `sleep 2; cd ...` (L10872) all returned normal results. The transcript: "sleep 15; gh api" (L10700, L10558).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript only shows a 240 s chained sleep refused (L14762), while `sleep 20; gh api repos/nubi305/amika-watch/actions/runs/47685836803` ran and returned normal results (L14088). The transcript: "Blocked: sleep 240 followed by: tail -2" (L14762, L14088).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but a chained loop with sle…

**Superseded 2026-12-13:** replaced by F-tools-63901 (from branch claude/v15-phone-memory)

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["8bf8fdb8:L4052 agent","8bf8fdb8:L4053 tool"],"by":["claude-code"]} -->

## F-tools-39 Bash tool moves commands past 120 s to background
A Bash call running `swift test --filter HomeBisect` in AmikaCore did not finish within the 120 s limit: the tool said "Command did not complete within its 120s timeout and was moved to the background (ID: b2soo8x6l)" and to read the output file rather than start a second copy. The output then showed 'Test run with 3 tests in 1 suite passed'. Read the output file with Read, or wait for the notice.

**Superseded 2026-12-13:** replaced by F-tools-97205 (from branch claude/v15-phone-amika)

<!-- librarian {"since":"2026-12-04","updated":"2026-12-13","evidence":["01e77706:L1702 tool","01e77706:L1723 tool"],"missed":["2026-12-13 known_failure","2026-12-05 known_failure","2026-12-05 known_failure"],"by":["claude-code"]} -->

## D-23642 K=10 rebuild waits for the lead's rescore and merges ce1639ba first
Decision: the K=10 patch stays local as a patch until the lead's rescore comes back; when rebuilt, merge the lead's ce1639ba first, then rebuild on top of J-1.
Why: the lead's cross-session message: 'K=10 stays parked as a patch until then' and 'When you rebuild K=10 on top of J-1, merge the lead ce1639ba first.'

**Superseded 2026-12-13:** The lead's rescore is merged (6a871d1e), and the lead ruled that K=10 is built on the sha it sends, not on ce1639ba.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["169e526f:L12647 agent"],"by":["claude-code"]} -->

## F-process-23602 A push chained after check_all.sh with ; pushed on a failed gate (b19aa238)
On 2026-12-13 the merge of the lead's ce1639ba (2e29eda1) was pushed as b19aa238 although check_all.sh had exited 1. The push ran in the same command that printed the gate's exit file, joined with ';' not '&&'. Read the exit code in its own step before any push, and push only after it reads 0.

**Retired 2026-12-13:** Duplicate of E165, which covers the same b19aa238 push and now carries the push guard.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["169e526f:L12692 tool","169e526f:L12695 agent"],"by":["claude-code"]} -->

## F-build-23607 AmikaCore swift test crashed the process on merge 2e29eda1
On the merge of the lead's ce1639ba with crisis-reach (2e29eda1), check_all.sh's AmikaCore swift test step crashed the process, not a failing test: `Fatal glibc error: malloc.c:4376 (_int_malloc): assertion failed: (unsigned long) (size) >= (unsigned long) (nb)` with signal 6. No test was named. Every Python suite passed in the same run. Not repeated: a standalone `swift test` on the same tree passed 3036 tests in 552 suites (130 s), and a second full check_all.sh on the same code exited 0. Cause not found; the lead is running the AmikaCore suite under the address and thread sanitizers.

**Superseded 2026-12-13:** replaced by F-build-2002 (from branch claude/v15-watch-real)

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["169e526f:L12696 agent","169e526f:L12706 agent","169e526f:L12709 agent"],"by":["claude-code"]} -->

## D-454 Forget and Fix: heading 1 is by link or the whole value with its anchor; everything else is only offered
A row is under heading 1 only by a tie the store has (the fact's own row, the same key, the words it was filed from) or because it holds the whole value, every term, with the fact's anchor word in the same sentence when the value is one common word, a bare number or a single name. An ordinal is never the cardinal; a name in another role is another thing; a code or plate matches whole or not at all. The judge before a stranger is a seeded property test over generated near-miss rows (heading-1 wrong 0), then a fourth stranger's set measured once. Unlisted rows are heading 2's and MeaningRank's, through MemoryStore.nearRanker. The texts after Forget and Fix say what was removed by count and that she may still know it from other things they said.
Why: memory-see's three stranger sets gave heading-1 wrong 1, then a first-word case, then 6 of 20 stores (ordinals, one shar

**Superseded 2026-12-13:** Replaced by the lead's structural ruling (06:37): heading 1 is by store ties only; word and whole-value matches are no l (D-2341, from branch claude/v15-memory-see)

<!-- librarian {"since":"2026-12-12","updated":"2026-12-13","evidence":[],"by":["agent"]} -->

## D-2321 memory-see round 4d: heading 1 is strict by construction
Decision: Forget and Fix's heading 1 ticks a row only when the store links it to the fact (its key, fact_source or takeback turn) or one sentence holds the fact's whole value together with its anchor. Numbers stay whole, ordinals apart, codes whole as written; a name in another role is another thing; a paraphrase that leaves out part of the value goes under heading 2, unticked. The judge is the seeded property test HeadingOnePropertyTests (heading-1 wrong 0 over 3000 facts).
Why: the lead asked for heading 1 wrong 0; stranger set #3 on da0c8243 had heading-1 wrong 6 (F-memory-2312), and the lead's message at L5440 set the order.
Rejected: the round 4c patch (9105a55c), which the lead turned down; spoken 'Forget that' keeps no second heading, pending the lead's answer.
Corrected 2026-12-13 by the self-check (L7804); it said: "Decision: Forget and Fix's heading 1 ticks a row only when the store links it to the fact (its key, fact_source or takeback turn) or one sentence holds the fact's whole value together with its anchor. Numbers stay whole, ordinals apart, co…"

**Superseded 2026-12-13:** The lead's structural ruling (06:37) replaces the link-or-whole-value heading 1 rule: heading 1 ticks only rows the stor

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L5440 tool","4bb13d23:L5638 tool","4bb13d23:L5755 tool","4bb13d23:L5914 agent","4bb13d23:L7804 tool"],"by":["claude-code"]} -->

## D-2323 Spoken 'Forget that' says one closed line, with the count of rows that may still mention it
Decision: on the iPhone's own mind, a spoken 'Forget that' that is not a crisis-flagged turn replaces her reply with one closed line from ForgetSpoken.line(offered:) (AmikaCore/Sources/AmikaCore/ForgetSpoken.swift, wired in AmikaPhone/Models/PhoneModel.swift). With no rows the second heading would have offered, the line is "Okay, I've forgotten that." With N >= 1 rows, it adds the count and says the rest can be checked in Memory on this iPhone. The Forget itself is unchanged; a crisis-flagged turn keeps her own reply.
Why: the lead's round 4d point 4: spoken 'Forget that' must say when heading 2 had rows she did not remove.
Rejected: not stated. Earlier state: no count in spoken Forget (D-2321), pending the lead's answer.

**Superseded 2026-12-13:** Narrowed: the closed line is said only when the whole utterance is a strict Forget, and every kept copy of her turn hold

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L6175 agent","4bb13d23:L6418 agent","4bb13d23:L6482 agent"],"by":["claude-code"]} -->

## D-2330 memory-see round 69: the fact's verb done by someone a possessive names is their thing
Decision: when the fact's subject is the person (he/she/they/I/we) and the fact has no 'is', its first content word is the person's verb. A row where my/his/her/their/our plus a someone the fact does not name sits right before that verb is about another person: it is offered under heading 2, not ticked. The check needs no list of who. Rows like 'I work at Pellow and Strade' are still ticked. Code: ForgetNeedles.personalSubjectWords in AmikaCore/Sources/AmikaCore/MemoryStoreForget.swift (line 790); test theFactsVerbDoneBySomeoneElse in AmikaCore/Tests/AmikaCoreTests/HeadingOneTests.swift.
Why: fable-review-app's rerun on fresh stores left 1 of 24 wrong (was 4), a firm's name as the value and his line about a relation named by an everyday word. The new test failed first: 'My old man worked at Pellow and Strade for thirty years.' gave strength .says, and the test expects .says < .says to fail.
Rejected: a longer list of relation words (the fix needs no list of who).
Why not pushed: the fix is committed locally (723092cb) but held, because the macOS UI test run on 286ae67d is still going and nothing may be pushed while it runs (R-010); the lead decides whether it goes in the next push or waits.

**Superseded 2026-12-13:** The lead's closed-side ruling (only the person before the fact's verb or thing ticks) replaces the possessive-only check

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L8193 agent","4bb13d23:L8200 agent","4bb13d23:L8209 agent","4bb13d23:L8217 tool","4bb13d23:L8236 agent","4bb13d23:L8240 agent"],"by":["claude-code"]} -->

## D-2341 Forget and Fix: heading 1 is by link or the whole value with its anchor; everything else is only offered
Replaces D-454.

**Superseded 2026-12-13:** Replaced by the lead's structural ruling (06:37): heading 1 is by store ties only; word and whole-value matches are no l

<!-- librarian {"since":"2026-12-13","evidence":[],"by":["claude-code"]} -->

## F-memory-2315 Stranger set #4 on memory-see round 4d (cecaad6a): heading 1 wrong 0
Stranger set #4 (20 stores, written blind, read through StrangerSetTests with AMIKA_STRANGER) measured once on the round 4d rule, not tuned: heading 1 wrong 0 of 20; unlisted 11 of 20 (a stating line or fact under neither heading, saying the value in other words, e.g. 'quarter to six' for 5:45, 'Morty' for Mortimer, "Class of '09"); all ticked still leaves it in 11; of 40 stating rows 36 are not under heading 1; heading 2 offers 20 on its first screen and 20 after Show more; heading 2 unrelated offered median 2, max 5.

**Retired 2026-12-13:** Duplicate of F-general-2300: both record stranger set #4 with heading 1 wrong 0/20, 11 of 20 unlisted, and heading-2 unr

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L6036 agent","4bb13d23:L6064 agent","4bb13d23:L6152 agent"],"by":["claude-code"]} -->

## F-tools-61 The auto-mode classifier refused a workflow dispatch and a compile-request push from this session
Refused: `gh api -X POST repos/nubi305/amika-watch/actions/workflows/ipa.yml/dispatches -f ref=claude/v15-phone-ship` returned 'Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Destructive or Unwanted Actions].' Also refused: a single Bash call that appended a line to docs/compile/REQUEST.md, committed it and pushed without [skip ci] to start compile.yml. Worked: nothing; the agent stopped and reported to the lead and the user instead of trying another route. The user must allow these Bash actions, or someone else runs them.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1266 tool","5e21f526:L1376 tool","5e21f526:L1272 agent","5e21f526:L1388 agent"],"by":["claude-code"]} -->

**Superseded 2026-12-13:** replaced by F-tools-2306 (from branch claude/v15-memory-see)

<!-- librarian {"since":"2026-12-05","updated":"2026-12-13","evidence":["5e21f526:L1155 agent","5e21f526:L1156 tool","5e21f526:L1205 agent","5e21f526:L1211 tool","5e21f526:L1226 agent","5e21f526:L1228 tool"],"by":["claude-code"]} -->

## F-care-2200 Check-in hold: open questions and the lab log
Seen at L1783 and L1951 (2026-12-06): the assistant asked crisis-reach to confirm two choices. One: her written-ahead lines turned off counts as the Morning switch, so turning off follow-ups alone does not stop the check-in. Two: a late crisis-screen flag is dated by its own turn, so a later turn of the person's means they talked since and no check-in is booked (crisis-reach confirmed; the hold still starts). The lead asked for the Device day report to count the care hold without words (on now, holds started, turns read flagged/clear/unread, check-ins booked). The crisis screen flags about half of plain goodbyes, so the hold starts more often than it should until crisis-reach fixes that. Not measured beyond that.
Corrected 2026-12-12 by the self-check (L2207, L2195, L2179); it said: "Seen at L1783 and L1951 (2026-12-06): the assistant asked crisis-reach to confirm two choices. One: her written-ahead lines turned off counts as the Morning switch, so turning off follow-ups alone does not stop the check-in. Two: a late cr…"

**Removed 2026-12-15:** deleted from findings/care.md by hand

<!-- librarian {"since":"2026-12-12","updated":"2026-12-15","evidence":["e16b16d4:L1783 agent","e16b16d4:L1951 agent","e16b16d4:L2207 agent","e16b16d4:L2195 agent","e16b16d4:L2179 agent"],"by":["claude-code"]} -->

## F-memory-2301 The phone's memory store writes no vectors
facts.vec is written NULL on every insert and update (MemoryStore.swift:644, 1038, 1146). Recall by meaning is not ported to the phone (MemoryStore.swift:5 says so). So any closeness score on the phone must come from words, not vectors.

**Superseded 2026-12-15:** replaced by F-memory-1600 (from branch claude/v15-phone-ship)

<!-- librarian {"since":"2026-12-12","updated":"2026-12-15","evidence":["4bb13d23:L2930 tool","4bb13d23:L2946 agent"],"by":["claude-code"]} -->

## F-phone-2503 Keep her memory export carries the facts vec column
Keep her memory export carries the facts vec column
MemoryStore's export (exportMemory) seals the facts table, whose columns include vec, into the passphrase file. Left out of it: the take-back record and owed turns. So meaning vectors, once stored, would leave the phone inside that sealed file. The PRIVACY.md draft says they stay on the phone, which is not true for the export. Status: the fix (UPDATE facts SET vec = NULL in the export) is written as a test file (MeaningKeepMemoryTests) but not applied. The lead ruled (round 3) that phone-memory adds the line as its own commit after the phone-meaning merge. A tripwire test blocks vector writes until then (MeaningFillTripwireTests).

**Superseded 2026-12-15:** replaced by F-phone-1600 (from branch claude/v15-phone-ship)

<!-- librarian {"since":"2026-12-12","updated":"2026-12-15","evidence":["119471bb:L1126 tool","119471bb:L1131 tool","119471bb:L1137 tool","mcp-2026:C1 agent","119471bb:L2616 agent","119471bb:L2683 agent","119471bb:L2692 agent"],"by":["agent","claude-code"]} -->

## F-tools-63901 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-2403.

Replaces F-tools-1605.

Replaces F-tools-17701.

Replaces F-tools-42.

A chained sleep is blocked by the Bash tool. `sleep 400; tail -5 <task output file>` was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Also `sleep 30` followed by pgrep -fa ... (unverified) was refused with "Blocked: sleep 30 followed by:", so any sleep chained with other commands is blocked, not only long ones. Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.
Unsure (self-check): The note generalizes from one refused `sleep 30` to 'any sleep chained with other commands is blocked', but the transcript shows short chained sleeps running fine: `sleep 15; gh api ...` (L10700), `&& sleep 8; gh api ...` (L10558) and `sleep 2; cd ...` (L10872) all returned normal results. The transcript: "sleep 15; gh api" (L10700, L10558).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript only shows a 240 s chained sleep refused (L14762), while `sleep 20; gh api repos/nubi305/amika-watch/actions/runs/47685836803` ran and returned normal results (L14088). The transcript: "Blocked: sleep 240 followed by: tail -2" (L14762, L14088).
Unsure (self-check): The note says any sleep chained with other…

**Superseded 2026-12-15:** replaced by F-tools-2204 (from branch claude/v15-speaks-first)

<!-- librarian {"since":"2026-12-13","updated":"2026-12-15","evidence":["2b5c70e6:L5505 agent","2b5c70e6:L5564 agent","2b5c70e6:L5783 agent","2b5c70e6:L6466 agent"],"by":["claude-code"]} -->

## F-phone-hands-01 reminders.py adds 'in N minutes' on the wall clock and reads 'next Friday at 7' as today's 7pm
bridge/reminders.py: now + timedelta on a ZoneInfo datetime is wall-clock arithmetic, so 'remind me in 20 minutes' at 01:50 EDT on 2026-11-01 books 02:10 EST (80 real minutes). The iPhone port (HandsReminder) uses real time; the parity vectors (Fixtures/hands_vectors.json, 462 reminder vectors) leave clock-change nights out, and HandsTests.inMinutesIsRealTimeAcrossTheClockChange pins the iPhone's behaviour. Also: a weekday is ignored ('remind me next Friday at 7 to X' books today 7pm); kept in the port for parity, refused for alarms (HandsTimer.otherDay). Not fixed in the Bridge: reminders.py is the lead's to change.

**Superseded 2026-12-15:** replaced by F-phone-hands-26804 (from branch claude/v15-phone-hands)

<!-- librarian {"since":"2026-12-05","updated":"2026-12-15","evidence":[],"by":["agent"]} -->

## F-tools-97205 Bash tool moves commands past 120 s to background
Replaces F-tools-39.

Bash tool moves foreground commands to the background at its foreground maximum (600 s, per the tool's notice): a Bash call running `swift test --filter HomeBisect` in AmikaCore was moved to the background with the notice "Command was moved to the background (ID: bkx74gizo) after running for 600s, the maximum for a foreground command", and the tool said to read the output file rather than start a second copy. The output then showed 'Test run with 3 tests in 1 suite passed'. Read the output file with Read, or wait for the notice.
Corrected 2026-12-13 by the self-check (L8583); it said: "A Bash call running `swift test --filter HomeBisect` in AmikaCore did not finish within the 120 s limit: the tool said "Command did not complete within its 120s timeout and was moved to the background (ID: b2soo8x6l)" and to read the outpu…"

**Superseded 2026-12-15:** replaced by F-tools-26804 (from branch claude/v15-phone-hands)

<!-- librarian {"since":"2026-12-13","updated":"2026-12-15","evidence":["01e77706:L8583 tool"],"by":["claude-code"]} -->

## R-48000 Tests that wait on another thread or task poll for the event, bounded at 600 s (lead's rule, F-ci-113)
Lead's rule (F-ci-113), as restated by the assistant at L6887, not quoted from the lead directly: "a test that waits on another thread or task must poll for the event and allow up to 600 s, never just a few seconds." Reason given: CI runners can leave a task unscheduled for over a minute.

**Retired 2026-12-15:** merged into R-97200

<!-- librarian {"since":"2026-12-12","updated":"2026-12-15","evidence":["8072da25:L6887 agent"],"by":["claude-code"]} -->

## R-23600 Test waits poll for their event, with a 600 s ceiling (lead's rule, F-ci-113)
Lead's rule, as restated by the assistant at L5538 (2026-12-06): test waits must poll for their event, with a ceiling of 600 s, never a few seconds. Basis: F-ci-113 (CI runners can leave a task unscheduled for over a minute). The lead's own words are not in this transcript; only this restatement is shown.

**Retired 2026-12-15:** merged into R-97200

<!-- librarian {"since":"2026-12-12","updated":"2026-12-15","evidence":["169e526f:L5538 agent"],"by":["claude-code"]} -->

## F-general-97201 Contrast failures on named elements vary between runs on the same code
Voice & Listening in dark: 0, 5, 0 named contrast failures across three runs; download screen at the largest size: 2, 2, 0. Each failure placed was text behind the top bar or the Demo Mode banner when audited, because the audit scrolls the page itself. 'Keep downloaded model files' failed at 21:1 while fully in view and was not explained.

**Superseded 2026-12-18:** replaced by F-general-3200 (from branch claude/v15-swiftui-pro)

<!-- librarian {"since":"2026-12-13","updated":"2026-12-18","evidence":["01e77706:L5838 agent","01e77706:L5922 agent"],"by":["claude-code"]} -->

## D-2900 Mac tool host: every tool through one Hands gate; only voice/typed turns act; MCP calls read-only unless --as-person
bridge/hands (docs/MAC_HANDS.md): Tool(name, policy=AGENT.md id, schema, kind, confirm) in a Registry; Hands.call gates by AGENT.md (refuse/ask/run), holds send/capture/delete for a yes even when on (messages.send alone may skip it when on, WARN_ON), runs nothing on a flagged turn, and lets only origins voice/typed act or answer a hold; any other origin (message, mail, web, app_intent, listen_ahead, tool, mcp) runs only reads that are on. Stop-recording tools (stops=True) always run. MCP over HTTP (/mcp) is localhost-only and origin mcp; stdio --as-person makes the client's calls typed turns with a confirm tool. 13 new AGENT.md ids (messages.*, mail.read, apps.open, shortcuts.run, files.*, notes.*, capture.*, presence) in agent_policy.py, agent_gate.py, AgentPolicy.swift and soul fixtures. Rejected: per-tool gating (a tool could skip a floor).
Why: The brief's floors (ask first holds for a plain yes from the person's own turn; read content never starts an action) mus

**Superseded 2026-12-17:** The lead's security review of 95a0501 (6 MUSTs): a yes could run another held call, an MCP client could approve itself, ; replaced by D-2901

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## D-3000 web-eyes tools live in bridge/eyes/, in mac-hands' Tool shape, not inside bridge/hands/
web-eyes (claude/v15-web-eyes) builds its eight tools (web.search, web.read, social.trending, social.feed, social.search, social.post, history.recent, news.today) in amika-watch-bridge/bridge/eyes/: tool.Tool (name, description, JSON schema, AGENT.md id, run, writes, preview, keep) and EyesHost (gates, floors, ask-first holds). Served on the Bridge at /eyes/tools, /eyes/call, /eyes/answer and in the closed grammar on /talk and /talk/stream. When mac-hands' host lands, it registers bridge.eyes.catalog.build(parts) beside its own tools; if its Tool dataclass differs, adapt EyesHost to it then. social.post is always ask first whatever AGENT.md says; history.recent defaults to ask first and is never kept in her notes.
Why: mac-hands had pushed no bridge/hands/__init__.py yet; a separate package avoids a merge conflict on that file, and Tool.

**Superseded 2026-12-17:** Lead's Opus security review of 8f2e60f76: 5 MUSTs (self-approval, yes not tied to preview, args unscreened, no care epis; replaced by D-3002

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## D-2718 Clip frames carry an optional front occluder drawn after the live head
BodyClip.Frame.front (optional plain PNG, clip canvas size) is drawn last in bodyDrawList, after head parts and face patches, at the frame's rect and opacity; problem() checks the name; keepingClips and ArtPackImport.drawnFiles require it; ClipFrameCache loads it with its frame and counts its bytes; art/bodyrig.py mirrors it.
Why: Lead's request 2026-12-18: hands at hair/chin must show in front of her face

**Retired 2026-12-19:** Same decision as D-2717; its details were merged into D-2717 (lead's ruling: keep the older id).

<!-- librarian {"since":"2026-12-18","evidence":[],"by":["agent"]} -->

## D-2803 Share to Amika: an App Group inbox, shared text only as untrusted context; intents compose closed forms
Step 5: the AmikaShare extension (bundle ID <prefix>.amikawatch.share, same App Group) writes a photo, an http(s) link or text into the App Group's ShareInbox folder; the app takes each item once on coming to the front and deletes it. share.receive is on/off only on the phone (ASK_AS_OFF phone: no turn to ask in). A photo goes through Look (paired Mac only). A link or text goes into her context line as UNTRUSTED data for 30 minutes on her own mind's paths only, newest item only, never as turn text, so neither the hands nor SOUL.md see it; her learn call skips such a turn unless a closed 'remember that'. DeleteAll.Store.shareInbox. Rejected: putting shared text into a turn (the hands would read it). Step 6: AmikaIntentKind remember, listAdd, whatsNext; IntentDoor.plan composes 'Remember that X' (refused if Hands.intent takes it), 'Add X to my [L] list' (only if HandsLists.order reads exactly that add) and the fixed calendar read; all go through PhoneIntentDoor.run with source .intent.
Why: The lead's steps 5 and 6: shared data and a Shortcut's text must never start an action or edit her soul

**Superseded 2026-12-17:** The 'remember that' exception (learnsFrom) that let a shared-data turn teach her memory was removed by the lead's MUST 2

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent","claude-code"]} -->

## F-testing-26800 Source-text tests fail when the PhoneHands source lines they quote change
Two tests check the text of AmikaPhone/Services/PhoneHands.swift and PhoneHandsAlarmKit.swift: HandsTruthTests.swift thePhoneTakesTheSystemsAnswer and HandsHistoryTests.swift phoneHandsKeepsItByTurnAndDeleteAllEmptiesIt. Any edit to the quoted lines fails them with 'Expectation failed' until the expected text is updated. Seen in the wide Hands filter.
Tried: a wide Swift filter after round 30 edits. The tool said: 'recorded an issue at HandsTruthTests.swift:44:9: Expectation failed: !((kit → ...'.
Worked: updating the expected strings in both tests (HandsHistoryTests.swift passed after the update).

**Superseded 2026-12-19:** replaced by F-testing-2800 (from branch claude/v15-hands-more)

<!-- librarian {"since":"2026-12-13","updated":"2026-12-19","evidence":["812182fb:L8684 tool","812182fb:L8811 tool","812182fb:L8814 agent","812182fb:L8815 tool"],"missed":["2026-12-17 known_failure"],"by":["claude-code"]} -->

## D-27803 D-66001 Unprompted lines: one budget, 2 a day; recaps exempt; .wait(until:) booked
Lead's ruling for remind-me (2026-12-19): everything she raises on her own (follow-ups, leave-time nudges, her notes, dates, habits' extras) shares one budget of 2 unprompted lines a day through the proactive gate; morning and evening recaps the person turned on are exempt; a wait that needs a later time is booked with .wait(until:) instead of polling. Nothing unprompted during a care episode or the check-in window after a flagged turn (R-2200).

**Superseded 2026-12-21:** The person asked for her to be active and proactive (2026-12-21); the 2-a-day budget was the lead's own ruling, not thei; replaced by D-27809

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## D-33604 crash-shield: KSCrash and the lead's other crash additions not started; D-188 kept
Decision: crash-shield does not add KSCrash, crash-pattern tags, 'Send to my Mac' or the Watch Analytics line yet. It asks the user first, because the brief cites D-188 (no third-party SDK) and the lead's KSCrash decision note could not be found.
Why: the lead's message said 'A decision note is saved in the notes (search "KSCrash")', and `search KSCrash` returned 'Not in the notes'. The lead's later message said to keep it lean.
Rejected: adding KSCrash now, which would contradict D-188 without a recorded decision.

**Superseded 2026-12-21:** KSCrash was started in this session. Replaced by D-27808 (local-only KSCrash 2.6.1 catcher on iPhone and Watch; D-188 re

<!-- librarian {"since":"2026-12-21","evidence":["f944ee1c:L1835 tool","f944ee1c:L1951 agent","f944ee1c:L2096 agent","f944ee1c:L2102 agent"],"by":["claude-code"]} -->

## D-3401 live-3d loader: VRMKit 0.9.0 as a package dependency, no code copied
Decision: VRMKit 0.9.0 is added to `project.yml` as a package after MindLlama, and listed in `THIRD_PARTY_NOTICES.md` with its MIT notice. None of its code is copied into the repo.
Why: its MIT license was read at the tag (L340), and R-017 says steal the idea and rebuild it, do not copy code. The transcript does not state a reason for choosing VRMKit over other loaders.

**Superseded 2026-12-19:** VRMKit pin moved from 0.9.0 to 0.12.0 by the lead's round; see the new VRMKit 0.12.0 decision.

<!-- librarian {"since":"2026-12-18","evidence":["a9a9b8c5:L95 agent","a9a9b8c5:L340 tool","a9a9b8c5:L344 agent","a9a9b8c5:L349 tool"],"by":["claude-code"]} -->

## D-3411 Debug VRoid placeholder is the spring-tuned copy
Decision: The Debug-only VRoid sample the app uses is `VRM1_Constraint_Twist_Sample_tuned` (tools/live3d/VRM1_Constraint_Twist_Sample_tuned.vrm). project.yml and Live3DStage.swift point at it; the untuned file stays in tools/live3d but is not bundled.
Why: the untuned sample's long springs passed 0 of 36 MOTION_SPEC turn checks; the tuned copy passes 27 of 36. Its licence allows modification with redistribution (art/MODEL_SOURCES.md).
Rejected: not stated.

**Superseded 2026-12-20:** The Debug VRoid sample `VRM1_Constraint_Twist_Sample_tuned` and its tuned copy were removed in review-52 MUST 3; the Deb

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L2796 agent","a9a9b8c5:L2813 agent","a9a9b8c5:L2822 agent","a9a9b8c5:L2835 agent","a9a9b8c5:L2779 tool"],"by":["claude-code"]} -->

## D-3711 Round 2 item 4 (birthdays) is held in a git stash until the lead clears it
Decision: item 4's files (Birthdays.swift, BirthdaysTests.swift, PhoneBirthdays.swift and the wiring) are in `git stash` as stash@{0} "round2-item4-birthdays (held by the lead)", not on claude/v15-remind-me.
Why: the agent's restatement of the lead's order: "The lead has asked me to stop new items and fix two open review MUSTs first."

**Superseded 2026-12-20:** The lead's round 3 brief (L4287, text cut in the transcript) put birthdays in as step 1. The stash was dropped at L4831

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L2989 agent","9c526a77:L2990 agent"],"by":["claude-code"]} -->

## D-75435 Pet asks are read per clause; restrictions are edits (review fix 10, M1)
Decision: a pet ask is read one clause at a time. Only asking words may come before it and only closing words after it. Restrictions and complaints ("I hate when you call me buddy", "don't you call me honey") are edits, never refusals. "give me a pet name" counts only when it is for them.
Why: the independent review of 7b7792df, M1a to M1c.

**Superseded 2026-12-19:** The lead's ruling on fb2f8a51 (N1) changes the restriction reading: complaints are talk, only imperatives aimed at her r

<!-- librarian {"since":"2026-12-19","evidence":["7cf8833f:L7770 agent"],"by":["claude-code"]} -->

## F-live3d-3400 MotionDirectorTests gaze test fails on five seeds
`swift test` in the step 2 copy: `theHeadFollowsBigShiftsAndTheEyesKeepTheGaze(seed:)` fails at MotionDirectorTests.swift:206 and :207. The check that head yaw plus eye yaw equals the traced gaze is off by 0.28 to 6.5 (limit 0.01), on seeds 7 and others. Not fixed yet.

**Retired 2026-12-19:** Fixed in 14bd34f: the gaze test now skips look-around clips, and gate 3 passed. The 'Not fixed yet' line is stale. The t

<!-- librarian {"since":"2026-12-18","evidence":["a9a9b8c5:L529 tool"],"by":["claude-code"]} -->

## F-tools-2502 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-17701.

Replaces F-tools-42.

A chained sleep is blocked by the Bash tool. `sleep 400; tail -5 <task output file>` was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Also `sleep 30` followed by pgrep -fa ... (unverified) was refused with "Blocked: sleep 30 followed by:", so any sleep chained with other commands is blocked, not only long ones. Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.
Unsure (self-check): The note generalizes from one refused `sleep 30` to 'any sleep chained with other commands is blocked', but the transcript shows short chained sleeps running fine: `sleep 15; gh api ...` (L10700), `&& sleep 8; gh api ...` (L10558) and `sleep 2; cd ...` (L10872) all returned normal results. The transcript: "sleep 15; gh api" (L10700, L10558).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript only shows a 240 s chained sleep refused (L14762), while `sleep 20; gh api repos/nubi305/amika-watch/actions/runs/47685836803` ran and returned normal results (L14088). The transcript: "Blocked: sleep 240 followed by: tail -2" (L14762, L14088).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript shows sh…

**Superseded 2026-12-23:** replaced by F-tools-3700 (from branch claude/v15-remind-me)

<!-- librarian {"since":"2026-12-13","updated":"2026-12-23","evidence":["119471bb:L1553 agent","119471bb:L1626 agent","119471bb:L2411 agent","119471bb:L2416 agent"],"by":["claude-code"]} -->

## F-tools-2503 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-2402.

Replaces F-tools-17701.

Replaces F-tools-42.

A chained sleep is blocked by the Bash tool. `sleep 400; tail -5 <task output file>` was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Also `sleep 30` followed by pgrep -fa ... (unverified) was refused with "Blocked: sleep 30 followed by:", so any sleep chained with other commands is blocked, not only long ones. Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.
Unsure (self-check): The note generalizes from one refused `sleep 30` to 'any sleep chained with other commands is blocked', but the transcript shows short chained sleeps running fine: `sleep 15; gh api ...` (L10700), `&& sleep 8; gh api ...` (L10558) and `sleep 2; cd ...` (L10872) all returned normal results. The transcript: "sleep 15; gh api" (L10700, L10558).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript only shows a 240 s chained sleep refused (L14762), while `sleep 20; gh api repos/nubi305/amika-watch/actions/runs/47685836803` ran and returned normal results (L14088). The transcript: "Blocked: sleep 240 followed by: tail -2" (L14762, L14088).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but…

**Retired 2026-12-21:** Duplicate of F-tools-2504 (E179), same text and same unsettled self-checks; E179 now holds the corrected body. (F-tools-41702, from branch claude/v15-alive-phone)

<!-- librarian {"since":"2026-12-13","updated":"2026-12-23","evidence":["119471bb:L2411 agent","119471bb:L2416 agent","119471bb:L3094 agent","119471bb:L3095 tool"],"by":["claude-code"]} -->

## F-tools-2504 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-1605.

Replaces F-tools-17701.

Replaces F-tools-42.

A chained sleep is blocked by the Bash tool. `sleep 400; tail -5 <task output file>` was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Also `sleep 30` followed by pgrep -fa ... (unverified) was refused with "Blocked: sleep 30 followed by:", so any sleep chained with other commands is blocked, not only long ones. Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.
Unsure (self-check): The note generalizes from one refused `sleep 30` to 'any sleep chained with other commands is blocked', but the transcript shows short chained sleeps running fine: `sleep 15; gh api ...` (L10700), `&& sleep 8; gh api ...` (L10558) and `sleep 2; cd ...` (L10872) all returned normal results. The transcript: "sleep 15; gh api" (L10700, L10558).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript only shows a 240 s chained sleep refused (L14762), while `sleep 20; gh api repos/nubi305/amika-watch/actions/runs/47685836803` ran and returned normal results (L14088). The transcript: "Blocked: sleep 240 followed by: tail -2" (L14762, L14088).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but…

**Superseded 2026-12-23:** replaced by F-tools-41700 (from branch claude/v15-alive-phone)

<!-- librarian {"since":"2026-12-13","updated":"2026-12-23","evidence":["119471bb:L2411 agent","119471bb:L2416 agent","119471bb:L3094 agent","119471bb:L3095 tool"],"by":["claude-code"]} -->

## F-tools-2204 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-63901.

Replaces F-tools-2403.

Replaces F-tools-1605.

Replaces F-tools-17701.

Replaces F-tools-42.

A chained sleep is blocked by the Bash tool. `sleep 400; tail -5 <task output file>` was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Also `sleep 30` followed by pgrep -fa ... (unverified) was refused with "Blocked: sleep 30 followed by:", so any sleep chained with other commands is blocked, not only long ones. Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.
Unsure (self-check): The note generalizes from one refused `sleep 30` to 'any sleep chained with other commands is blocked', but the transcript shows short chained sleeps running fine: `sleep 15; gh api ...` (L10700), `&& sleep 8; gh api ...` (L10558) and `sleep 2; cd ...` (L10872) all returned normal results. The transcript: "sleep 15; gh api" (L10700, L10558).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript only shows a 240 s chained sleep refused (L14762), while `sleep 20; gh api repos/nubi305/amika-watch/actions/runs/47685836803` ran and returned normal results (L14088). The transcript: "Blocked: sleep 240 followed by: tail -2" (L14762, L14088).
Unsure (self-check): The note says any……

**Superseded 2026-12-23:** replaced by F-tools-3601 (from branch claude/v15-real-tasks)

<!-- librarian {"since":"2026-12-15","updated":"2026-12-23","evidence":["e16b16d4:L7275 agent","e16b16d4:L7277 tool","ca86516d:L26286 agent","ca86516d:L26292 tool","ca86516d:L28306 agent","ca86516d:L28307 tool"],"by":["claude-code"]} -->

## F-tools-26804 Bash tool moves commands past 120 s to background
Replaces F-tools-97205.

Replaces F-tools-39.

Bash tool moves foreground commands to the background at its foreground maximum (600 s, per the tool's notice): a Bash call running `swift test --filter HomeBisect` in AmikaCore was moved to the background with the notice "Command was moved to the background (ID: bkx74gizo) after running for 600s, the maximum for a foreground command", and the tool said to read the output file rather than start a second copy. The output then showed 'Test run with 3 tests in 1 suite passed'. Read the output file with Read, or wait for the notice.
Corrected 2026-12-13 by the self-check (L8583); it said: "A Bash call running `swift test --filter HomeBisect` in AmikaCore did not finish within the 120 s limit: the tool said "Command did not complete within its 120s timeout and was moved to the background (ID: b2soo8x6l)" and to read the outpu…"
Unsure (self-check): The note says the Bash tool moves foreground commands to the background at a fixed 600 s maximum, and quotes a 600 s notice for a HomeBisect run; the transcript shows a 120 s limit on a call with no timeout (L9758) and a 600 s limit only on a call that set a 600000 ms timeout (L9789), and no HomeBis The transcript: "Command did not complete within its 120s timeout and was moved to the background" (L9758, L9789).
Unsure (self-check): The note states a fixed 600 s foreground maximum, but the transcript shows a Bash call with no timeout moved to the background after the 120 s limit (L11265),…

**Superseded 2026-12-23:** replaced by F-tools-41703 (from branch claude/v15-alive-phone)

<!-- librarian {"since":"2026-12-13","updated":"2026-12-23","evidence":["812182fb:L9758 tool","812182fb:L9789 tool","812182fb:L11265 tool"],"missed":["2026-12-21 known_failure","2026-12-19 known_failure","2026-12-15 known_failure"],"by":["claude-code"]} -->

## F-tools-41702 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-2503.

**Retired 2026-12-21:** Duplicate of F-tools-2504 (E179), same text and same unsettled self-checks; E179 now holds the corrected body.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["claude-code"]} -->

## F-tools-3703 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-2504.

**Retired 2026-12-19:** Duplicate of F-tools-2502 with the same contradictory claim; the corrected body is kept there.

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["claude-code"]} -->

## F-voice-4000 Voice-turns pause set: Smart Turn v3.2 at P(done)>0.982 cuts 4 (was 25), ears 0.477 s, 0 early; her voice median 2.272 s
Linux, this container, pause set of 224 Talks (Kokoro stock voices). End of turn by meaning: iPhone asks Smart Turn v3.2 (ONNX int8, pipecat-ai/smart-turn-v3@f766f81d) once per 0.2 s pause; yes above 0.982 ends the turn, else the 2 s cap. Before (1.5 s quiet): 25 cuts, ears median 0.544 s, 0 early, voice median 1.836 s. After: 4 cuts, ears 0.477 s (worst 0.687), 0 early, voice median 2.272 s (only 50 of 112 finished Talks get a yes; the rest wait for the cap). Threshold chosen on am_michael+am_adam (lowest with <=2 cuts), held-out bm_george+bf_emma: 2 cuts, 0 early, ears 0.500, voice 2.316. pipecat's default 0.5 cuts 42 (Kokoro speaks each half as a whole sentence). 0.98 gives 5 cuts and voice 0.728 on the whole set but 2.311 on held-out voices: not robust. Model time on Linux, one thread: median 0.048 s, p90 0.063 s over 360 calls. Details: docs/research/VOICE_TURNS_2026-12.md.

**Retired 2026-12-19:** Its 25 -> 4 cut claim came from the 2 s cap, not from Smart Turn; replaced by the restated finding on the Smart Turn cei

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent","claude-code"]} -->

## R-011 macOS runner jam: limits on pushes and dispatches until the lead clears it
Until the lead says the macOS runners have cleared: put `[skip ci]` on intermediate pushes, dispatch ci.yml only for a deciding run, and use the Intel runner only for a measurement needed now. Linux workflows (character, amika-brain) are not affected. Keep the runs already queued.
Why: the lead's message: "the macOS runners are jammed. Only 2 macOS jobs are running ... Every code push to a claude/** branch adds a full ci.yml (apple + apple-watch, about 1 h each)."

**Retired 2026-12-28:** An order between agents; its work is over

<!-- librarian {"since":"2026-12-03","updated":"2026-12-28","evidence":["984b05f9:L6085 tool"],"by":["claude-code","agent"]} -->

## R-32900 Lead's crash lint must stay at 0 after a merge
After merging the lead's base, run `python3 .github/scripts/lint_crash.py`. It must report 0 crash classes outside the allow-list. The lead requires this in its own words: "keeping its new crash lint at 0" (relayed at L795). Last run: 0 in 463 files on 5642cbc2f.

**Retired 2026-12-28:** An order between agents; its work is over

<!-- librarian {"since":"2026-12-21","updated":"2026-12-28","evidence":["065c717f:L795 agent","065c717f:L811 agent","065c717f:L812 tool"],"by":["claude-code","agent"]} -->

## R-41700 Crash lint must stay at 0 on alive-phone code
The lead's crash lint `.github/scripts/lint_crash.py` is now in the gate and must stay at 0 on the worker's code. The lead's words (26b92e056): "Its crash lint (`.github/scripts/lint_crash.py`) is now in the gate and must stay at 0 on your code."

**Retired 2026-12-28:** An order between agents; its work is over

<!-- librarian {"since":"2026-12-21","updated":"2026-12-28","evidence":["81242ab8:L926 tool"],"by":["claude-code","agent"]} -->

## R-63900 Apple-only files with raw byte loads are not edited by phone-memory
From the lead, as relayed in a cross-session message: for the Apple-only raw loads at AmikaPhone/Services/WakeVerifier.swift:78 and AmikaWatch/Services/AudioManager.swift:703, the lead's words were 'do not edit them. Send me the exact replacement lines as a patch in a message.' The lead routes them to phone-amika and watch-real, which compile them on the Mac.

**Retired 2026-12-28:** An order between agents; its work is over

<!-- librarian {"since":"2026-12-13","updated":"2026-12-28","evidence":["2b5c70e6:L7246 tool"],"by":["claude-code","agent"]} -->

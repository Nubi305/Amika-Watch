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

## F-features-02 Crisis backstop and guard gaps (review of 30a2801)
The phrase backstop misses curly apostrophes and many explicit statements; a slow reply judgement switched guard screening off for 30 s; Lite replies (Mac asleep) had no screening; the medical-note change dropped the spec's 'not a medical professional' instruction to her. Pinned guard 8B Q4_K_M is 5.1 GB; its memory and speed on the user's Mac are not measured. Source: docs/reviews/v15-crisis.md. Answer: D-60.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent","person"]} -->

**Retired 2026-12-03:** merged into F-crisis-01

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["person"]} -->

## F-install-and-setup-01 Install routes: AltStore/SideStore can't install Watch apps; CI-built app has no private art
docs/INSTALL.md's tested path needs a Mac; AltStore/SideStore can't install a Watch app (altstoreio/AltStore#229); WatchBridge on Windows is an untested candidate. A CI-built app can't contain the private art (D-009). The user has a Mac laptop (F-setup-01, F-mac-01), so this is a fallback; CI counts as the Mac gate (D-010). Routed 2026-12-02: installer session builds an unsigned .ipa in .github/workflows/ipa.yml + Windows-first INSTALL.md; alive session serves the art pack from the Bridge (/art/manifest, /art/file) and the apps download it at runtime.

**Retired 2026-12-03:** merged into F-install-01

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[]} -->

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

## F-build-05 The Bridge's venv pytest rejects `-n` and `--lf`
`python -m pytest tests -q -p no:cacheprovider -n auto` and python -m pytest ... --lf (unverified) both fail with `python -m pytest: error: unrecognized arguments: -n` / `--lf`. Rerun a single failing test by its path instead. A full Bridge run takes about 251 s (2718 passed, 1 failed, 19 skipped at L1095).

**Retired 2026-12-03:** merged into F-tools-05

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L1084 tool","e2f266b5:L1092 tool","e2f266b5:L1095 tool"],"by":["claude-code"]} -->

## F-bridge-tests-01 Bridge pytest needs requirements-dev.txt after a merge
Finding: after merging the lead, pytest collection failed with "ModuleNotFoundError: No module named 'segno'" (bridge/pairing.py), after earlier 'No module named cryptography' and 'numpy'. Fix: .venv/bin/pip install -q -r requirements-dev.txt; then 701 passed.

**Retired 2026-12-03:** merged into F-tests-01

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["a6386375:L384 tool","a6386375:L387 tool","a6386375:L983 tool","a6386375:L986 tool"],"by":["claude-code"]} -->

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

## F-tools-06 the Swift image cannot be pulled in this sandbox
`docker pull -q swift:6.2-noble` from Docker Hub failed: "request to https://registry-1.docker.io/v2/library/swift/manifests/6.2-noble: 429 Too Many Requests". The public.ecr.aws mirror's layer download returned "Forbidden (agent proxy: no rule or network setting allows this host)". Swift code therefore runs only in CI (amika-brain.yml honesty-swift job), not in the sandbox.

**Retired 2026-12-03:** merged into F-tools-04

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L1889 tool","984b05f9:L1903 tool","984b05f9:L1906 agent","984b05f9:L1933 tool"]} -->

**Retired 2026-12-03:** merged into F-tools-04

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L1889 tool","984b05f9:L1903 tool","984b05f9:L1906 agent","984b05f9:L1933 tool"],"by":["claude-code","person"]} -->

**Retired 2026-12-03:** merged into F-tools-04

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L1889 tool","984b05f9:L1903 tool","984b05f9:L1906 agent","984b05f9:L1933 tool"],"by":["claude-code"]} -->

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

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["a6386375:L2644 tool","a6386375:L2646 agent"],"by":["claude-code"]} -->

## D-049 D-75: a contrast issue on an element partly under the floating tab bar is logged, not failed
Decision: AmikaPhoneUITests/AuditRules.swift logs (AUDIT-IGNORED) a contrast issue on an element partly under the floating tab bar at rest: its top above the bar's top edge, its centre below it, within the bar's width. Every other issue still fails.
Why: the agent's reading of run 47040633621: Home's "Our Story" (frame y 857 to 915 on an 874 pt screen) sits half under the tab bar when Home opens.
Rejected: failing on half-covered elements; scrolling every screen to its end before the audit (the issue then moves to the bar's edge).
Not measured: no audit yet measures the element wholly on screen.

**Retired 2026-12-03:** merged into D-048

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["351b4f2f:L1011 agent","351b4f2f:L1012 agent","351b4f2f:L1015 agent","351b4f2f:L1019 agent"],"by":["claude-code"]} -->

## F-ci-18 A push to the branch cancelled a queued dispatched run again (known failure of F-ci-16)
Dispatching run 47036494407 right after pushing 54ebe5e ended cancelled: the push-triggered run took its place. Then 260bb41 was pushed while the lead's dispatched run 47039803356 (on 9ac9f9e) was queued, and that run ended cancelled. Rule from F-ci-16: hold pushes until a queued dispatched run's apple job ends.

**Retired 2026-12-03:** merged into F-ci-16

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["351b4f2f:L648 agent","351b4f2f:L693 tool","351b4f2f:L701 agent","351b4f2f:L729 tool"],"by":["claude-code"]} -->

## D-062 Her persona ships tuned on gemma3:4b: eleven short examples, the moment block, the honest line to 'are you a person'
Shipped in `amika-brain/amika_brain/persona` (`examples.json`, `now.md`, the honesty line in `persona.md`), chosen on the tune set only (docs/CHARACTER.md). Held-out (run 47039993570, run once): baseline 0.505/0.463, shipped 0.668/0.665; every category up; tokens 18.5 to 16.9 mean, worst 123 to 48. Rejected: temperature 0.6, a shorter persona, a persona of rules (no change beyond noise); long examples (25 tokens a reply); a format line naming invented tags. Lead merged 0759bdb.
Why: The brief asked to raise her character on the Mac's model, keeping a change only when the tune set improved beyond the n

**Retired 2026-12-03:** merged into D-064 (identical decision text; D-064 also carries the cost figures)

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[]} -->

## F-art-06 Hair bands over bare skin: a fill under the bands shows a dark line; keep the picture under them
On real art (long hair over bare shoulders), 4 hair bands with a fill under them showed a jagged dark line along the shoulder at +-1.8 and +-3 degrees: the fill does not redraw the shoulder's outline. A head mask fading out over about 110 px above its cut, without bands, looked cleaner, and the lead uses that. Now the body keeps the picture under the bands (where solid), so a band moves over a copy of itself; on the stand-in the band drifts off its copy by up to 11.6 px at 1.8 degrees (34 px at 5), phone 1024 px, and no outline shows. Bands are off by default (--hair-bands N is needed with --hair-mask) and the tool says to check them on the art.
Why: The lead's run on the real art with 49da45b

<!-- librarian {"since":"2026-12-03","evidence":[]} -->

**Retired 2026-12-03:** merged into F-art-03 (same finding, same body)

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["agent","claude-code"]} -->

## F-art-07 A real soft matte tops out at alpha 254: solid means >= 250
art/alive.py counted only alpha 255 as solid, so on a real matte (max 254) no patch lay on the solid head and every one was dropped silently. Now: solidify() makes alpha >= 250 inside the picture 255 before cutting (reported as solidified_levels, at most 5; rest_error is measured against the base so made solid); recut_patch reports dropped_share and lost_states; the group command exits 1 when eyes.closed or mouth.a is dropped whole or any patch loses more than 2% (DROP_LIMIT). Tested on stand-in art capped at 254 (art/test_groups.py).
Why: The lead's run on the private pack: every patch was dropped and art/alive.py group still exited 0

**Retired 2026-12-03:** merged into F-art-05 (same finding; F-art-05 has the fuller account)

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[]} -->

## F-ci-25 A push to a branch cancels its pending dispatched CI run
Pushing af08741 to claude/v15-phone-ui-green cancelled the earlier dispatched run 47021615176 (on 522110e) before its apple job ran any test: that job was cancelled, not measured. The new run is 47031433364, dispatched after the push. A dispatched run still queued on a branch is replaced by the next push to it that starts CI, so hold pushes that change app code until that run's apple job ends. A push that only changes memory/ (paths-ignore) started no CI run and did not cancel the queued run 47040633621 (L768-L769). Repeated: dispatching run 47036494407 right after pushing 54ebe5e ended cancelled; 260bb41 pushed while the lead's dispatched run 47039803356 (on 9ac9f9e) was queued also ended cancelled (F-ci-18).

**Retired 2026-12-03:** merged into F-ci-12 (same finding: a push cancels a pending dispatched CI run)

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["351b4f2f:L480 agent","351b4f2f:L572 tool","351b4f2f:L589 tool","351b4f2f:L594 agent","351b4f2f:L768 agent","351b4f2f:L769 tool","351b4f2f:L772 agent"]} -->

## D-060 Ship brief4h's persona as Amika's character (honest line, 11 examples, now.md)
Decision: amika-brain/amika_brain/persona ships brief4h's persona.md (its honesty line says the true answer to 'are you a real person' is that she is an AI companion), now.md (the moment block layout), and examples.json with eleven exchanges (the 'What did you do today?' example dropped). Her examples are read once after her character and kept with it.
Why: the brief4 and brief4h scores on the tune set (0.684 and 0.670 against the baseline's 0.549) were within seed noise of each other; brief4h ships because D-065 is not optional, and its honesty line is the one that says no.
Rejected: brief4, whose honesty line does not say no.

**Retired 2026-12-03:** merged into D-064

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["15d24ad3:L412 agent","15d24ad3:L415 agent","15d24ad3:L459 agent","15d24ad3:L448 agent"],"by":["person"]} -->

## D-056 Two new character variants: shotsnow and brief
Decision: the next measure (tune set, seeds 1 and 2) runs `shotsnow`, the example exchanges and the moment block together, and `brief`, the moment block with shorter example exchanges of at most one question; baseline is measured again for per-reply lines.
Why: the earlier `shots` and `now` variants scored above the baseline's mean of 0.532 (the agent's figures from the shard logs: 0.649 and 0.582 in the commit message), and `shots` raised many_questions and length, so `brief` cuts both.
Why the baseline is dispatched again: the new log needs its per-reply lines, which the worst-20 cases are drawn from.

**Retired 2026-12-03:** obsolete: the measure it planned has run, and its variants were superseded by D-057 to D-064

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["15d24ad3:L145 agent","15d24ad3:L146 tool","15d24ad3:L186 agent","15d24ad3:L187 agent","15d24ad3:L200 agent","15d24ad3:L204 agent"]} -->

## F-art-08 Stage 2 on GitHub's macos-15 arm64 runner (7 GiB) runs her model on the CPU, no Metal
Run 47033987450 (982d006): the runner's GPU has no Metal. Its logs show "IOServiceMatchingfailed for: AppleM2ScalerParavirtDriver" and torch's "Skipping device Apple Paravirtual device that does not support Metal 2.0". Ollama ran gemma3:4b on the CPU: persona read 105.0 s for 1748 tokens (60.1 ms per token). After the iPhone simulator booted, Ollama stopped answering and her persona read took 370.9 s (212.2 ms per token). A Talk sent during warm-up was answered 'warming' in 0.1 s; she was ready after 122 s. Not measured with Metal; not the user's Mac.

<!-- librarian {"since":"2026-12-03","evidence":["e2f266b5:L2129 tool","e2f266b5:L2137 tool","e2f266b5:L2142 tool"],"by":["claude-code"]} -->
<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L752 agent","e2f266b5:L956 agent","e2f266b5:L688 agent","e2f266b5:L1235 agent","e2f266b5:L1220 agent","e2f266b5:L1221 tool","e2f266b5:L1263 agent","e2f266b5:L1236 agent","e2f266b5:L1196 tool","e2f266b5:L1199 agent"],"by":["agent","claude-code"]} -->

**Retired 2026-12-03:** moved to topic mac

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L752 agent","e2f266b5:L956 agent","e2f266b5:L688 agent","e2f266b5:L1235 agent","e2f266b5:L1220 agent","e2f266b5:L1221 tool","e2f266b5:L1263 agent","e2f266b5:L1236 agent","e2f266b5:L1196 tool","e2f266b5:L1199 agent"]} -->

## D-054 art-proof stage 2 logs Ollama's prompt cache and memory, to tell a dropped cache from a restart
Decision: the agent did not rerun art-proof stage 2 after run 47033987450. The lead agreed no rerun (cross-session message, L2244). Why: this runner has no Metal (see the art finding on the CPU run), so a rerun would repeat CPU times. Ollama ran gemma3:4b on the CPU's 3 cores: reading her 1,748-token persona took 105 s (60 ms per token); after the iPhone simulator booted, her brain re-read it in about 371 s (212 ms per token) while the first Talks waited. The stage still failed its final verdict: two of three replies timed out ('Hi Amika' and the crisis sentence hit the Bridge's 10-second timeout), and the crisis turn had no reply text after 420 s.

**Retired 2026-12-03:** merged into D-053

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L2265 agent","e2f266b5:L2269 agent","e2f266b5:L2281 agent","e2f266b5:L2287 agent","e2f266b5:L2290 agent","e2f266b5:L2291 agent"],"by":["claude-code"]} -->

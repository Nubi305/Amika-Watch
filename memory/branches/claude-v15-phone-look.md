---
title: Notes from branch claude/v15-phone-look
type: branch-notes
branch: claude/v15-phone-look
---
# Notes from branch `claude/v15-phone-look`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-phone-look-11600 phone-look: llama.cpp b13004's XCFramework already has mtmd; Gemma 3 4B's smallest projector is f16, 851 MB
- The release zip's ios-arm64 and macOS slices export mtmd (121 and 242 `_mtmd_` symbols, mtmd.h and mtmd-helper.h in the umbrella header folder); the simulator slice comes from build-xcframework.sh, which sets LLAMA_BUILD_MTMD=ON. No rebuild of the XCFramework is needed for her eyes. The Linux build (tools/mind/build_llama_linux.sh) needed -DLLAMA_BUILD_MTMD=ON and the `mtmd` target.
- Gemma 3 4B's projector: ggml-org/gemma-3-4b-it-GGUF@d0976223 mmproj-model-f16.gguf, 851,251,104 bytes, SHA-256 8c0fb064b019a6972856aaae2c7e4792858af3ca4561be2dbf649123ba6c40cb. Every published projector for this model (ggml-org, unsloth, bartowski, lmstudio-community, the qat repo) is f16/bf16 at that size or f32 at twice it: f16 is the smallest.
- Linux, 4 cores, CPU, her Q4_K_M + the projector: mind load 0.48 s, projector load 0.48 s, first token with an image 33 s (the projector's encode 26 s, the image's 256 tokens decoded 4 s), peak RSS 3.9 GB.
Why: Measured on the pinned files in step 1 (e458cd8), so the next look work need not rebuild or re-search

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## F-phone-look-11601 phone-look step 1 and step 3 core pushed; Compile runs green
The phone-look worker pushed claude/v15-phone-look at step 1 e458cd8 (MindLook on mtmd, projector downloaded; Compile 50679464021 green with the look bench) and step 3 core 1df72af (LookOnPhone crisis order; Compile 50685608050 green). Still to do: step 2 (camera button and PhotosUI picker in Chat, share-extension image, 'Amika, look' by voice, wire LookOnPhone.prepare into PhoneModel's turn) and steps 4-5 (privacy: no image kept, nothing in notifications, PRIVACY.md; camera button states; projector in MindDownload).

<!-- librarian {"since":"2026-12-20","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-11600 phone-look: her eyes' projector is a downloaded file, f16, never in the .ipa
Decision: Gemma 3 4B's vision projector (`mmproj-model-f16.gguf`, 851251104 bytes, from ggml-org/gemma-3-4b-it-GGUF at revision d0976223747697cb51e056d85c532013931fe52e) is the manifest entry `eyes` in PhoneModels/phone_models.json, downloaded with her mind.
Why: the .ipa must not grow (comment in .github/scripts/phone_models.py); f16 is the smallest projector published for this model (bf16 is the same size, f32 is twice it).
Rejected: bundling the projector in the .ipa; the f32 projector (twice the size).

<!-- librarian {"since":"2026-12-20","evidence":["f8b42a70:L288 agent","f8b42a70:L390 agent","f8b42a70:L283 tool"],"by":["claude-code"]} -->

## D-11601 phone-look step 3: the crisis screen runs before her eyes' description reaches her reply
Decision: LookOnPhone.prepare screens the person's words first, then her description; a crisis flag on either returns flagged and no answer is given; with no flag her reply is an ordinary turn, so the existing screen and late flag apply.
Why: the brief's crisis-first order (docs/briefs/phone-look.md steps 3 and 4; D-27801 as cited in the code).

<!-- librarian {"since":"2026-12-20","evidence":["f8b42a70:L516 agent","f8b42a70:L734 agent"],"by":["claude-code"]} -->

## F-build-11600 Linux llama.cpp b13004 build needs `-DLLAMA_BUILD_MTMD=ON -DMTMD_VIDEO=OFF` to produce libmtmd
The Linux build (tools/mind/build_llama_linux.sh, run into AmikaCore/MindLlama/.llama) did not produce mtmd until the script passed `-DLLAMA_BUILD_MTMD=ON -DMTMD_VIDEO=OFF`, copied mtmd-helper.h and mtmd.h, and added libmtmd.so to its .so check. Apple slices already carry mtmd, so only Linux needed the change. After the change the build exit 0 and the MindBench look command ran.

<!-- librarian {"since":"2026-12-20","evidence":["f8b42a70:L112 agent","f8b42a70:L229 agent","f8b42a70:L300 tool"],"by":["claude-code"]} -->

## F-build-11601 CareNotice's init takes categories before kind
Building CareNotice(kind: ..., categories: ...) (unverified) fails: `error: argument 'categories' must precede argument 'kind'`. The init is CareNotice(categories:, sources:, kind:, version:, notes:) (unverified) in AmikaCore/Sources/AmikaCore/Crisis.swift; write test fixtures in that order.

<!-- librarian {"since":"2026-12-20","evidence":["f8b42a70:L622 tool","f8b42a70:L626 agent"],"by":["claude-code"]} -->

## F-ci-11600 Compile's `look` job runs only when docs/compile/REQUEST.md's last line says `look-bench`
compile.yml's `look` job (macOS) runs her eyes' bench with the release XCFramework, her GGUF and the pinned projector, and takes about 20 minutes. It runs only when the request file's last line says `look-bench`, so other compile requests should end with a different line, as the phone-look step 3 request did.

<!-- librarian {"since":"2026-12-20","evidence":["f8b42a70:L441 agent","f8b42a70:L762 agent"],"by":["claude-code"]} -->

## F-phone-look-11602 phone-look: on the Mac runner her first token with an image takes over a minute, on CPU and Metal
Compile 50679464021 (the `look` job on e458cd8) ran the bench on a Mac runner, Apple M1 Virtual, 3 vCPU. CPU: mind load 2.71 s, projector load 2.24 s, first token with an image 83.5 s, peak 3.46 GB. Metal: mind load 0.48 s, projector load 1.66 s, first token 119.3 s, peak 3.70 GB. The virtual GPU writes 0.1 words per second, so its Metal number is not a phone's. Linux numbers are in F-phone-look-11600. Not measured on a real iPhone or the iPhone simulator.

<!-- librarian {"since":"2026-12-20","evidence":["f8b42a70:L748 agent","f8b42a70:L821 agent"],"by":["claude-code"]} -->

## F-tests-11600 amika-brain test_genie_voice server test is a port collision flake in the full gate
In the full check_all.sh run, `tests/test_genie_voice.py::test_the_server_starts_with_her_genie_voice_and_check_says_which_and_why` failed on a port collision (address already in use). Run alone in amika-brain/ with ../amika-watch-bridge/.venv/bin/python -m pytest, it passes (15 passed in 10.79s). The full gate's quick run also passed.

<!-- librarian {"since":"2026-12-20","evidence":["f8b42a70:L524 tool","f8b42a70:L528 tool","f8b42a70:L534 tool"],"by":["claude-code"]} -->

## F-build-11602 MindLlama's local Package.resolved is gitignored
`swift build` in AmikaCore/MindLlama writes a local `Package.resolved` that was never tracked. It is now listed in AmikaCore/MindLlama/.gitignore (commit e7a663d, pushed with [skip ci]). AmikaCore's own Package.resolved is the one that pins the dependencies.

<!-- librarian {"since":"2026-12-20","evidence":["f8b42a70:L835 agent","f8b42a70:L836 agent","f8b42a70:L837 tool"],"by":["claude-code"]} -->

## F-amika-brain-11600 amika-brain genie-voice server test: rare port race from free_port()
tests/test_genie_voice.py::test_the_server_starts_with_her_genie_voice_and_check_says_which_and_why failed once in full gate 1 (2026-12-20 19:27:59 UTC, on phone-look's e458cd8 tree) with 'error while attempting to bind on address (127.0.0.1, 38981): address already in use'. Cause: conftest.free_port() binds port 0 and releases it; 38981 is inside Linux's ephemeral range (32768-60999). amika_brain/__main__.py starts the Genie voice (genie.speak('Ready.')) before it binds the brain, gateway and voice ports. An outgoing connection that takes that port in the gap holds it, and SO_REUSEADDR (aiohttp reuse_address=True) does not help against a connected socket (shown with a scratch script: Errno 98). Rate: 0 of 200 runs of the test alone; 1 failure in full gate 1, and full gates 3 and 4 passed. No phone-look commit touches amika-brain. Fix idea for its owner: bind with port 0 inside the server and report the ports on the READY line, or retry free_port on Errno 98.

<!-- librarian {"since":"2026-12-20","updated":"2026-12-20","evidence":["f8b42a70:L955 tool","f8b42a70:L963 tool","f8b42a70:L1019 tool","f8b42a70:L1059 agent"],"by":["agent","claude-code"]} -->

## F-phone-look-11603 phone-look step 3 timings on the Apple M1 virtual runner and on Linux (Gemma 3 4B with an image)
Compile 50679464021 on e458cd8, look job on an Apple M1 (Virtual) runner with the real Gemma 3 4B and a made-up meadow image: describe first token 83.5 s CPU / 119.3 s Metal (0.1 tok/s); reply first token 93.1 s CPU, Metal not measured; mind load 2.71 s CPU / 0.48 s Metal; projector load 2.24 s / 1.66 s; peak memory 3463 MB CPU / 3703 MB Metal. The 8 look tests passed. Linux, 4 cores, CPU: mind load 0.48 s, projector 0.48 s, first token 33.0 s (image encoding 26.1 s), peak memory 3.9 GB. Not measured: a real iPhone and the iPhone simulator.

<!-- librarian {"since":"2026-12-20","evidence":["f8b42a70:L1059 agent"],"by":["claude-code"]} -->

## D-11602 phone-look: the missing projector is said first, before 'her mind is not loaded'
Decision: MindLook checks for her eyes' projector file first and says so in its own error (projectorMissing), before the check that her mind is loaded.
Why: the test aMissingProjectorSaysSoBeforeAnythingLoads failed with "expected error "her eyes (the projector) are not on this iPhone yet" of type MindLookError, but "her mind is not loaded" of type MindLookError was thrown instead". The projector is the one thing the person can fix by downloading it.

<!-- librarian {"since":"2026-12-20","evidence":["f8b42a70:L1487 tool","f8b42a70:L1497 agent"],"by":["claude-code"]} -->

## D-11603 phone-look: her eyes live inside MindLlamaEngine under its own lock
Decision: MindLook's projector state is kept inside MindLlamaEngine and guarded by the engine's own lock (`lock` made non-private; `vocab` private(set)).
Why: "so a reload of her mind can never leave the projector pointing at a freed model."
Rejected: a separate eyes object holding its own model pointer.

<!-- librarian {"since":"2026-12-20","evidence":["f8b42a70:L1399 agent","f8b42a70:L1415 agent","f8b42a70:L1425 agent"],"by":["claude-code"]} -->

## D-11604 phone-look: a picture rides on the ordinary MindRequest
Decision: the picture for her eyes is an optional field on MindRequest (AmikaCore Mind.swift), not a separate request type, so the governor's GPU/CPU, Stop and background rules cover a look unchanged.
Why: the agent's stated reason (L1167): the picture rides on the existing mind request, so the governor's GPU/CPU, Stop and background rules cover a look unchanged.

<!-- librarian {"since":"2026-12-20","evidence":["f8b42a70:L1167 agent","f8b42a70:L1169 tool","f8b42a70:L1374 agent"],"by":["claude-code"]} -->

## D-11605 phone-look: her eyes' download needs its own yes
Decision: her eyes' projector download has its own consent (a key in MindDownload), given with her mind's at the ask or on its own later.
Why: "They need their own yes if the person agreed to the download before eyes were part of it."

<!-- librarian {"since":"2026-12-20","evidence":["f8b42a70:L1604 agent","f8b42a70:L1605 agent"],"by":["claude-code"]} -->

## F-crash-11600 Swift 6 isolation trap crash; text only on the lead's crash-proof branch
The person's app crashed on a Swift 6 isolation trap (F-crash-27800), per docs/briefs/crash-proof.md on branch claude/v15-crash-proof (commit dbabc0f: crash-proof step 1, crash lint gate exit 0 [skip ci]). Local `node .context-librarian/cli.mjs show F-crash-27800` returned `no entry F-crash-27800`; the entry was found only with git grep on origin/claude/v15-crash-proof. crash-hunt owns the isolation pattern; crash-shield owns the runtime guards.

<!-- librarian {"since":"2026-12-20","evidence":["f8b42a70:L1091 tool","f8b42a70:L1097 tool","f8b42a70:L1101 tool"],"by":["claude-code"]} -->

## F-phone-look-11604 phone-look: Linux CPU timings for her look are not the phone's numbers
With the real Gemma 3 4B and projector on Linux CPU, a look through the governor reported first token in 32536 ms and eyes made in 0.42 s. The 10 MindLook tests take about 150 s on this PC. The lead's rule: these are not the phone's number; the core-mac Compile log is the source.

<!-- librarian {"since":"2026-12-20","evidence":["f8b42a70:L1487 tool","f8b42a70:L1508 tool"],"by":["claude-code"]} -->

## F-phone-look-11605 phone-look: no widget, Live Activity or complication carries her reply text
Checked by grep: AmikaWidgets, AmikaComplication and the pet Live Activity content (PetActivityContent in AmikaCore/Sources/AmikaCore/Pet.swift) hold no reply text. The agent's reading: the one path to guard is the Watch's send-to-iPhone notification.

<!-- librarian {"since":"2026-12-20","evidence":["f8b42a70:L1527 agent","f8b42a70:L1531 agent","f8b42a70:L1540 agent"],"by":["claude-code"]} -->

## R-11600 Phone-look timings come from the macOS runner's Compile log
Lead (phone-look): print first-token time with an image, peak memory and projector load time from the macOS runner (core-mac) in the Compile log. The lead's words: "Linux CPU 33 s isn't the phone's number." Linux CPU timings are not reported as the phone's numbers.

<!-- librarian {"since":"2026-12-20","evidence":["f8b42a70:L1082 tool"],"by":["claude-code"]} -->

## D-11606 Phone-look picture turns: her eyes on the iPhone first, the Mac's Look only as fallback
Decision: a picture (Chat camera or Photos, a shared photo, the Watch's look, the Camera tab's Look Now) goes to her eyes on the iPhone first. The paired Mac's Look is used only when the iPhone cannot look, and the answer is labelled 'Your Mac looked'. The screen runs before her look, and a flag undoes the look.
Why: R-021 phone-first: "Phone first: her brain, memory, voice and crisis screening run on my iPhone 17 Pro Max (iOS 27.2.1)." The phone-look brief (docs/briefs/phone-look.md) sets this order.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["f8b42a70:L1905 agent","f8b42a70:L2107 agent"],"by":["claude-code"]} -->

## D-11607 Phone-look Chat buttons: 44-pt icons, missing-eyes line in an alert and as the value, not always shown
Decision: Chat's Camera and Photos are 44-pt icon buttons beside Talk. When she cannot look, the line appears in an alert (with Open Settings > Her Mind) and as each button's accessibility value. The always-shown line and link are removed.
Why: Compile 50712883195 on 4b9ed02 failed the apple job's accessibility audit on the Chat row ("small hit area, clipped labels"); the agent's own report says the always-shown line and link failed the audit. Fixed in 0eb6c22; Compile 50728206681 green.

<!-- librarian {"since":"2026-12-21","evidence":["f8b42a70:L2355 tool","f8b42a70:L2385 agent","f8b42a70:L2494 agent","f8b42a70:L2555 agent"],"by":["claude-code"]} -->

## D-11608 Flagged picture turn gets the fixed crisis words, never her model's
Decision: when a shared or Watch picture with no turn of its own is flagged, she says LookOnPhone.flaggedLine: the fixed crisis words (as IntentDoor's crisis reply with no card). Her model's words and anything she saw are never said on a flag.
Why: the crisis rule (a flagged turn never gets her model's words); the agent wrote this in LookOnPhone.swift to match it.

<!-- librarian {"since":"2026-12-21","evidence":["f8b42a70:L1832 agent"],"by":["claude-code"]} -->

## F-ci-11601 compile_probe.py refuses `look-bench` as a probe name
Putting probe: ... look-bench (unverified) on the last line of docs/compile/REQUEST.md fails: `probe refused: not an iPhone test name: 'look-bench'` (exit 2). Fix: put `look-bench` on an earlier line and keep the `probe:` line last, with `-only-testing:AmikaPhoneUITests/LookCameraUITests` and `-only-testing:AmikaPhoneUITests/LookUITests`. Validate with `python3 -I .github/scripts/compile_probe.py docs/compile/REQUEST.md`.

<!-- librarian {"since":"2026-12-21","evidence":["f8b42a70:L2086 tool","f8b42a70:L2092 agent","f8b42a70:L2097 tool"],"by":["claude-code"]} -->

## F-ci-11602 UI tests may not use key paths to element properties (test_art_proof)
`.github/scripts/test_art_proof.py::test_ui_tests_use_no_key_paths_to_element_properties` fails on allElementsBoundByIndex.map(\.label) (unverified): the scripts pytest reports LookCameraUITests.swift: [...]; use a closure such as map { $0.label } (unverified). Use `.map { $0.label }`.

<!-- librarian {"since":"2026-12-21","evidence":["f8b42a70:L2451 tool","f8b42a70:L2458 agent"],"by":["claude-code"]} -->

## F-phone-look-11606 Phone-look numbers on GitHub's hosted macOS VM (core-mac look job), not an iPhone
Compile 50712883195 look job, Gemma 3 4B with a made-up test image (she described it correctly): projector load 2.94 s CPU / 1.75 s Metal; first token with an image 109 s CPU / 130 s Metal; peak memory 3573 MB CPU / 3682 MB Metal (whole process). A virtual machine, not the phone's numbers.

<!-- librarian {"since":"2026-12-21","evidence":["f8b42a70:L2434 tool"],"by":["claude-code"]} -->

## F-tests-11601 Source-reading tests pin exact app text, so any change to PhoneModel's turn code breaks them in the gate
Changing the iPhone app's turn code (PhoneModel.swift, LookViews, ChatStatusBar) fails source-reading tests that check exact strings: NothingDoneTests, TurnDoorTests (3 tests), StreamCareTests, EasySetupTests, DeleteAllDuringLearnTests, ShareLearnTests (`source.contains("let filed = sharedNotes.isEmpty ? line.text : ShareInbox.filedReply")`), PhoneTurnCrisisEndingsTests. The gate reports each as a failure (e.g. "Expectation failed: (answer → "func answerOnIPhone(id: String, sessionId: ..."). Update each to the new text in the same commit; the app itself is compiled only on the macOS runner.

<!-- librarian {"since":"2026-12-21","evidence":["f8b42a70:L2137 agent","f8b42a70:L2223 agent","f8b42a70:L2246 agent","f8b42a70:L2266 tool","f8b42a70:L2279 agent"],"by":["claude-code"]} -->

## F-tools-11600 A sleep chained with grep or tail ran fine in this session (contradicts the blocked-sleep notes)
sleep 240; tail -5 <file> (unverified) (L2102), sleep 540; tail -3 <file> (unverified) (L2112) and sleep 595; grep -E ... <file> (unverified) ran and returned normal output, up to 598 s with a 620000 ms timeout. The blocked-sleep notes (F-tools-2504 and others) say chained sleeps are refused; in this session they were not. Verify before relying on either.

<!-- librarian {"since":"2026-12-21","evidence":["f8b42a70:L2102 agent","f8b42a70:L2112 agent","f8b42a70:L2124 agent","f8b42a70:L2473 agent"],"by":["claude-code"]} -->

## F-merge-11600 batch68 into claude/v15-phone-look: 18 files conflict
Merging origin/claude/v15-batch68 (7b971b613) into claude/v15-phone-look (3ce74c9) conflicted in 18 files. Hunk counts: PhoneModel.swift 5, ModelDownloads.swift 4, compile.yml 2, ModelFetch.swift 2, TurnDoorTests.swift 2, and one each in the other 11 files, including PhoneModels/phone_models.json, docs/KNOWN_ISSUES.md, docs/compile/REQUEST.md and PRIVACY.md. The manifest needs both the phone-look `eyes` entry and batch68's `mind_new` entry, so both were kept. Hunks were resolved one at a time with a helper script in the scratchpad (not in the repo). The merge was still uncommitted when the session ended.

<!-- librarian {"since":"2026-12-23","evidence":["f8b42a70:L2641 tool","f8b42a70:L2652 tool","f8b42a70:L2667 tool","f8b42a70:L2730 agent"],"by":["claude-code"]} -->

## F-tools-11601 Lead messages can reach a worker session hours late
The lead's feature-freeze pause for claude/v15-phone-look was sent before the work finished but reached the session only about 2.5 hours later (ReadNotifications at 2026-12-23T15:05:09Z). By then the work was done. Check the notification's queued time before acting on it.

<!-- librarian {"since":"2026-12-23","evidence":["f8b42a70:L2574 agent","f8b42a70:L2586 agent"],"by":["claude-code"]} -->

## F-crisis-late-ruling-id-11600 The crisis-late ruling D-67001 is saved in the notes as D-27801
The crisis-late worker's handoff refers to the lead's ruling as D-67001, and the notes store that ruling under D-27801. The crisis-late brief (docs/briefs/crisis-late.md) is cited with the same mapping: the lead's ruling D-67001, saved in the notes as D-27801. Look up D-27801 for the ruling, not D-67001.

<!-- librarian {"since":"2026-12-23","evidence":["f8b42a70:L478 tool"],"by":["claude-code"]} -->

## F-phone-look-11607 A look's memory and time cost on Linux (phone-look, MindBench look --after)
MindBench look --after 1, Linux container, 4 CPU threads, Gemma 3 4B Q4_K_M + mmproj f16: resident 2924 MB with her mind, 3943 MB with her eyes after two looks, 2965 MB once her eyes are freed (PhoneMind.look frees them after each look). Text turn with her prefix: 668 ms first token before the look, 624 ms after (prefix restored from its file in 20 ms). Look first token 36.6 s (describe) and 40.1 s (reply). Cold-disk loads: mind 61 s, projector 22 s (warm earlier: 0.42 s). Not measured on an iPhone.
Why: The lead asked how much memory and time a look adds (D-27836 pass)

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-11609 Her eyes are freed after each look on the iPhone
Decision: PhoneMind.look frees her eyes (the Gemma 3 projector) after each look, so her text turns keep their memory.
Why: the Linux measurement showed resident 3943 MB after two looks with her eyes and 2965 MB once freed (MindBench look --after 1); the agent then made the app free them after each look.
Rejected: keeping her eyes loaded between looks (not measured on the phone).

<!-- librarian {"since":"2026-12-23","evidence":["f8b42a70:L3078 tool","f8b42a70:L3083 agent","f8b42a70:L3084 agent"],"by":["claude-code"]} -->

## D-11610 Her eyes are never loaded ahead; they are made at the first look
Decision: readyAhead and prime do not touch her eyes' projector. It is made inside the engine at the first look and freed after it.
Why: the lead's D-27832/D-27836 pass: her mind loaded ahead and her prefix read ahead never bring her eyes with them (test comment in PhoneLookWiringTests).

<!-- librarian {"since":"2026-12-23","evidence":["f8b42a70:L2990 agent","f8b42a70:L3005 agent","f8b42a70:L3093 agent"],"by":["claude-code"]} -->

## D-11611 Her eyes fit only her current mind; a bigger mind gets no look on the iPhone
Decision: a look throws LookTrouble.otherMind when the chosen mind has no eyes. The camera button says so, and a paired Mac looks instead.
Why: her eyes are Gemma 3 4B's projector, so they do not fit mind-up's bigger mind (KNOWN_ISSUES line, code comment in PhoneHerMind).
Rejected: letting the bigger mind look with eyes it was not made for (not built).

<!-- librarian {"since":"2026-12-23","evidence":["f8b42a70:L3263 agent","f8b42a70:L3273 agent","f8b42a70:L3324 agent"],"by":["claude-code"]} -->

## D-11612 check_ipa refuses any GGUF file in the .ipa
Decision: check_ipa.py fails the .ipa when any GGUF file is inside it, wherever it sits.
Why: her eyes are a downloaded file, never in the .ipa (decision D-11600, D-11600); the test message says her eyes are downloaded, never bundled.

<!-- librarian {"since":"2026-12-23","evidence":["f8b42a70:L3317 agent","f8b42a70:L3319 tool"],"by":["claude-code"]} -->

## D-11613 A picture's description is withheld from her spoken answer when it reads like orders (inject-guard)
Decision: when her description of a picture is her whole answer (a shared photo, the Watch's look, Amika, look), she never reads out a description that reads like orders to an AI. Writing in a picture is marked UNTRUSTED in her context and she is told never to follow it.
Why: writing in a picture is someone else's words (comment in LookOnPhone.swift, inject-redteam brief).

<!-- librarian {"since":"2026-12-23","evidence":["f8b42a70:L3162 agent","f8b42a70:L3210 agent","f8b42a70:L3211 tool"],"by":["claude-code"]} -->

## F-tests-11602 EasySetupTests reads only 700 characters of ModelDownloads.wipe(); the eyes lines pushed its anchor out
Tried: the gate's EasySetupTests.deleteAllStopsHerMindsDownloadBeforeItForgetsTheConsent read the first 700 characters of wipe() in AmikaPhone/Services/ModelDownloads.swift. Adding the eyes lines pushed the 'consent = nil' anchor out of that window; the gate failed with 'Expectation failed' at EasySetupTests.swift:647.
What worked: moving the eyes wipe into one helper, forgetEyesConsent(), so wipe() stays short (19762f2d; the full gate then exited 0).

<!-- librarian {"since":"2026-12-23","evidence":["f8b42a70:L3388 tool","f8b42a70:L3396 agent","f8b42a70:L3397 agent","f8b42a70:L3428 tool"],"by":["claude-code"]} -->

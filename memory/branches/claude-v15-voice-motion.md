---
title: Notes from branch claude/v15-voice-motion
type: branch-notes
branch: claude/v15-voice-motion
---
# Notes from branch `claude/v15-voice-motion`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-11200 Motion trial: OpenANI-1 is the candidate; LAM timed without loading its weights
Decision: step 1 measures OpenANI-1 with its real weights and times LAM_Audio2Expression with untrained weights only. Rejected: loading LAM's real pickle weights. Why: the brief says weights come only as safetensors or ONNX and never unpickle a downloaded file, and LAM's weights ship only as a pickle. Step 2 (motion quality on an idle clip) waits on the user's answer about LAM.

**Superseded 2026-12-22:** The lead ruled OpenANI-1 out on rights; its clone, weights and outputs were deleted, so it is no longer the motion candi

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["1063e2fc:L31 agent","1063e2fc:L119 tool","1063e2fc:L197 agent"],"by":["claude-code"]} -->

## F-art-11200 OpenANI-1 motion model timed on CPU: fast enough for step 2, phone and concurrent load not measured
Setup: 4-core Xeon 2.30 GHz, PyTorch 2.16, 32-bit weights, 36.6M parameters. Plain (the author's benchmark mode): 4 threads 4.3 to 6.6 ms a frame, typical 0.4 s window 47 to 51 ms; 1 thread 8.4 to 8.6 ms a frame, window about 101 ms. Guided (the author's app, guidance 1.5/1.5, three body calls per step): 4 threads 8.4 to 13.7 ms a frame, window 94 to 145 ms; 1 thread 16.3 to 17.1 ms a frame, window 194 to 202 ms (real-time factor 0.51, the worst case). The author's 5.29 ms claim was not reproduced in plain mode; their own speed loop gave 3.5 ms but with blank input and no guidance. Memory about 350 MB above PyTorch; loading 0.4 to 0.5 s; the first window needs 0.76 s of look-ahead audio. Not measured: iPhone speed, speed alongside the language model and voice, ONNX Runtime or Core ML. Motion quality not judged yet (step 2).

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L160 tool","1063e2fc:L173 tool","1063e2fc:L197 agent"],"by":["claude-code"]} -->

## F-art-11201 LAM_Audio2Expression weights are a PyTorch pickle; face timed with untrained weights only
Real weights `lam_audio2exp_streaming.tar` (in 3DAIGC/LAM_audio2exp) are a zip of `lam_audio2exp_flow/data.pkl` plus tensor data, i.e. a pickle, which the brief forbids loading (never unpickle a downloaded file). No safetensors or ONNX copy was found on Hugging Face. So its face quality is not measured. Speed and memory with untrained weights (102.1M parameters): 408 MB in 32-bit, about 204 MB in 16-bit, about 510 MB RAM above PyTorch. One call covers 2.13 s of sound; a call takes 75 ms on 4 threads, 130 ms on 2 threads, 234 to 241 ms on 1 thread. OpenANI-1's face is 5.6M parameters and costs about 1.2 ms a frame on 4 threads. Recommendation: drop LAM (the agent's, awaiting the user).

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L119 tool","1063e2fc:L179 tool","1063e2fc:L184 agent","1063e2fc:L197 agent"],"by":["claude-code"]} -->

## F-build-11200 Stubbing torchaudio with types.ModuleType breaks transformers import
Creating a fake `torchaudio` as `types.ModuleType("torchaudio")` made transformers fail on import with `ValueError: torchaudio.__spec__ is None` (from `_is_package_available` in transformers' import_utils). Fix: set ta.__spec__ = importlib.machinery.ModuleSpec("torchaudio", None) (unverified) on the stub. After the fix, the LAM bench ran.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L172 tool","1063e2fc:L178 agent","1063e2fc:L179 tool"],"by":["claude-code"]} -->

## F-build-11201 transformers sdpa attention cannot return attentions for LAM
Loading LAM with the sdpa attention path failed: `ValueError: The `output_attentions` attribute is not supported when using the `attn_implementation` set to sdpa. Please set it to 'eager' instead.` Use eager attention for the LAM network.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L188 tool"],"by":["claude-code"]} -->

## F-voice-11200 Stock Kokoro voice makes test speech for motion trials
Test lines are made by speak.py with the stock Kokoro model from onnx-community/Kokoro-82M-v1.0-ONNX at revision 1939ad2a8e416c0acfeecc08a694d14ef25f2231 (voices af_heart, af_sarah, af_nicole, af_bella; tokenizer.json present). Run in the uv Python 3.12 venv `kv` (misaki==0.9.4, spacy==3.8.18, en-core-web-sm). Eight lines, 1.82 s to 66.12 s, PCM16 at 24 kHz with phoneme timings json. Made-up speech, not a real voice test.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L129 agent","1063e2fc:L132 tool"],"by":["claude-code"]} -->

## R-11200 Model weights only as safetensors or ONNX; never unpickle a downloaded file
From the voice-motion brief (docs/briefs/voice-motion.md): "Weights only as safetensors or ONNX; never unpickle a downloaded file." Applies to any downloaded model in the motion and voice trials.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L31 agent"],"by":["claude-code"]} -->

## D-11201 Motion trial: no OpenANI-1; no-model body first, LAM for the face only, then a plan for a small own model
Decision: OpenANI-1 is dropped. Ship the no-model body (MotionDirector's procedural layers) regardless. LAM_Audio2Expression is a private face-only trial, weights loaded safely and timed on this CPU; its rights answer comes from motion-audit. Then write a plan (not a training run) for a small own model (a few million parameters: audio features to arm, head and spine curves) on data whose licence allows a shipped app, with sizes and time on 4 CPU cores.
Why: the lead's message that OpenANI-1 is out on rights (restated at L211).
Rejected: OpenANI-1 as the motion model.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L204 tool","1063e2fc:L211 agent"],"by":["claude-code"]} -->

## F-art-11202 bpy (Blender Python) is not importable on this box
`python3 -c "import bpy"` fails with `ModuleNotFoundError: No module named 'bpy'`, and `which blender` found nothing. Her 3D model's Blender script (F-art-27) cannot run here.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L243 agent"],"by":["claude-code"]} -->

## D-11202 Voice motion without a model: hands, head, brows and breath follow her voice
Decision: her hands, head, brows, cheeks and breath follow her words and her voice with no model. VoiceProsody measures her voice every 10 ms, VoicePerformance turns the line's stresses and phrases into tracks, and MotionDirector plays them.
Why: the brief's step 4 is no-model (docs/briefs/voice-motion.md step 4, quoted in the VoicePerformance header). The first version scored right-hand jerk p95 340.81 m/s3 and 93 strokes a minute on talk60 (L431), which the brief's speech style does not allow.
Rejected: none stated.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L378 agent","1063e2fc:L379 agent","1063e2fc:L389 agent","1063e2fc:L431 tool","1063e2fc:L440 tool"],"by":["claude-code"]} -->

## D-11203 MotionBone.mirror uses a table computed once
Decision: `MotionBone.mirror` is a table computed once, not a lookup by name on each call.
Why: the first version cost 187 us a frame against 3.3 us today, which the agent judged too much for the phone (L705). The table brought it to 3.7 us a frame (L714). Mirrored idles get cheaper too.
Rejected: none stated.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L705 agent","1063e2fc:L706 agent","1063e2fc:L712 agent","1063e2fc:L713 agent","1063e2fc:L714 tool"],"by":["claude-code"]} -->

## F-build-11202 Fast iteration on AmikaCore motion code: a mini SwiftPM package
A full AmikaCore release build takes minutes (`swift build --build-tests` took 319 s and 5m19 in session 1063e2fc). A small SwiftPM package at `/tmp/claude-0/s/514959811495/scratchpad/w/mini/` that symlinks the Motion sources and tests, with a shim file for the types they need (PetState, AliveRandom, Viseme, PhonemeTiming and similar copied from their sources), builds and runs in about 17 s. Types missing from the shim show as cannot find type ... in scope (unverified); add them from the source files, or drop the file that needs them (MotionStageFeed.swift needed ListenCues, so it was left out). Scratch only; the repo is not changed by it.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L464 agent","1063e2fc:L480 agent","1063e2fc:L485 agent","1063e2fc:L489 agent","1063e2fc:L499 agent","1063e2fc:L587 tool","1063e2fc:L603 agent"],"by":["claude-code"]} -->

## F-tools-11200 Bash tool: a call with no timeout moves to the background after 120 s
Replaces F-tools-26804.

A Bash call with no timeout parameter was moved to the background after 120 s: the tool said 'Command did not complete within its 120s timeout and was moved to the background (ID: bc87lj7iu)' and to read the output file with Read rather than start a second copy (L452). Read the output file with Read, or wait for the notice. The 600 s maximum in the older text has not been seen in later sessions; do not count on it. Use a `timeout` under 120 s for runs expected to be short, or run_in_background for longer ones (the session used `timeout 110` to `timeout 118` and background tasks, L583 to L660).

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L452 tool","1063e2fc:L456 agent","1063e2fc:L583 agent","1063e2fc:L660 agent"],"by":["claude-code"]} -->

## F-tools-11201 Safety check refuses an rm with a wildcard after cd; use new folders instead
A Bash command that ran `rm` on a scratchpad folder after `cd` was refused by the built-in safety check: 'Dangerous rm operation detected: 's/*'. Claude Code can't follow the directory changes in this command'. Only a person may approve it. What worked: give each render its own new folder and do not delete. Do not split the removal to get past the check.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L541 tool","1063e2fc:L553 agent","1063e2fc:L555 tool"],"by":["claude-code"]} -->

## F-voice-11201 Voice-driven motion scores on the Linux talk rig (not the phone)
On `tools/live3d/TestRig.vrm` with the 60 s talk line (talk60), from `score.py` in the scratchpad: right-hand jerk p95 337.51 m/s3 today vs 65.30 (no audio) and 63.42 (with audio); strokes per minute 91.27 vs 30.12 and 32.48; stroke within 50 ms of a stress 100% vs 88.83% and 89.10%; blinks per minute 24.13 vs 27.40 and 25.77. Linux only; phone frame cost and battery not measured. The final run on five lines (talk60, long, question1, question2, happy) is pending in final_scores.txt.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L431 tool","1063e2fc:L440 tool","1063e2fc:L565 tool","1063e2fc:L587 tool","1063e2fc:L720 agent"],"by":["claude-code"]} -->

## F-art-11203 Flow-matching motion model step time on this Linux CPU (not phone)
Benchmark of a small flow-matching transformer (audio features 82 + noisy pose 78 + time) on 4 CPU cores: d192 n4 (1.86M params) 192 ms per step; d256 n4 (3.26M) 251 ms; d256 n6 (4.85M) 373 ms; d384 n5 (9.03M) 604 ms. 8-step sample of 4.3 s: 26 to 80 ms. Linux only; phone not measured.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L822 agent","1063e2fc:L828 tool"],"by":["claude-code"]} -->

## F-build-11203 springcheck Swift tests run about 100 s here; build first, then test
`tools/live3d/springcheck` has 19 tests in 6 suites. Run with PATH=/opt/swift/usr/bin:$PATH swift build --build-tests (unverified), then `swift test --skip-build`, in the background: the test run took about 102 s on this 4-core Linux box. Its 'tuned rig fails: ...' lines are the test's own printout, not failures.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L784 agent","1063e2fc:L828 tool","1063e2fc:L782 agent"],"by":["claude-code"]} -->

## D-11204 Her face: no LAM model; her own small model is planned, nothing trained
Decision: Do not use LAM_Audio2Expression for her face. Her face and hands follow her voice with the no-model version (b77bb7a). The own small model is planned (start at 3.3M parameters, 6.5 MB) and waits on licensed data from motion-audit; nothing is trained yet.
Why: The LAM ONNX copy moves only the mouth and a little of the cheeks: brows, blinks and eye squints are 0.00 on all six test lines. Its smallest 8-bit file is about 101 to 146 MB, and the faster 8-bit version takes 133 ms per second of speech on one thread with about 300 MB extra memory. Mouth quality was not compared against ours. One training step of the own model takes 251 ms on 4 cores (measured on Linux, not the phone).
Rejected: LAM face model (revisit only if her model gets the 52 ARKit face shapes and people prefer LAM's mouth in a blind test).

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L946 tool","1063e2fc:L951 agent","1063e2fc:L936 tool","1063e2fc:L1021 agent"],"by":["claude-code"]} -->

## F-ci-11200 Full check_all.sh ran past 30 minutes, so the worker split it into parts
The full gate (`check_all.sh`) ran past the 30-minute background limit and was killed before its own exit line. The worker ran it in parts: `check_all.sh quick` exit 0 (ALL PASSED); AmikaCore `swift test` exit 0 (4760 tests in 817 suites, 1 known issue at SpeaksFirstCheckInSpaceTests.swift:45); Bridge pytest 4411 passed, 24 skipped, but its exit code was not seen. The app-files step printed `fatal: bad revision 'origin/claude/epic-brown-wgr4lg'` in a clone without that remote branch, so it is not a check.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L963 tool","1063e2fc:L1003 agent","1063e2fc:L1006 tool","1063e2fc:L1021 agent"],"by":["claude-code"]} -->

## F-tools-11202 librosa is not in the worker's venv; scipy resample works in its place
Running a Python script that imports librosa in the worker venv failed with `ModuleNotFoundError: No module named 'librosa'`. What worked: `from scipy.signal import resample_poly` with `resample_poly(a,2,3)` for 24 kHz to 16 kHz. onnxruntime and onnx were installed in the same venv with `pip install -q onnxruntime onnx`.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L904 tool","1063e2fc:L909 agent","1063e2fc:L882 agent"],"by":["claude-code"]} -->

## F-voice-11202 LAM-A2E ONNX copy: where it is and what it takes
The ONNX copy is `chibifire/lam-a2e-onnx` at revision `77a4645` (Apache-2.0; upstream training data not disclosed). Its file `lam_a2e_streaming_fp16w.onnx` is 201,628,094 bytes; sha256 `c0f736292a4b145e53d71213219a276487a4616acf111089b63bcbb94e72921e` (matches the hash motion-audit cleared). Inputs: `audio` [batch, 34133] float; `identity` [batch, 12]; output `expression` [batch, ?, 52]. Local dynamic 8-bit copies: MatMul and Gemm only = 145.7 MB; fp32 = 402.3 MB. Kept outside the repo in the worker's scratchpad.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L882 agent","1063e2fc:L888 tool","1063e2fc:L894 agent","1063e2fc:L895 tool"],"by":["claude-code"]} -->

## F-voice-11203 LAM-A2E ONNX speed on this Linux CPU
Measured on Linux CPU, not the phone, per second of speech: int8 (`int8.onnx`) 133 ms on 1 thread, peak +285 MB, 99 ms on 2 threads, peak +300 MB; fp16 (`lam_a2e_streaming_fp16w.onnx`) 240 ms on 1 thread, peak +647 MB, 160 ms on 2 threads, peak +720 MB; int8 with convolutions (`int8c.onnx`) 227 ms on 1 thread, peak +244 MB; its mean error against fp16 was 0.0056. The 2-thread runs shared cores with the gate, so they are rough.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L946 tool"],"by":["claude-code"]} -->

## D-11205 Her gestures are whole-figure clips, not arm-only gestures
Decision: Her gestures are whole-figure clips: a run of whole-figure key poses, in-betweens and the frames between, played at 24 fps, taking the place of her body layers while they play. Arm-only gestures are not used. Alive-body step 5 was re-aimed by the lead on 2026-12-17.
Why: the person turned down every arm-only gesture ("they don't look real") and approved her whole figure redrawn per pose (BodyClip.swift header comment).
Rejected: arm-only gestures.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L1051 tool"],"by":["claude-code"]} -->

## D-11206 Voice-to-body wiring waits for one-look to land on the lead
Decision: The `voiced(by:)` API (with the 0.5 s head start) is built now. Its wiring into PhoneModel and LiteVoice waits until the lead says one-look has landed on the lead. Stay out of AmikaPhone/ and Shared/ until then.
Why: the lead's message: "the wiring waits until one-look is on the lead, and I'll tell you when." The motion-clips brief says the same about AmikaPhone/ and Shared/.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L1028 tool","1063e2fc:L1063 tool"],"by":["claude-code"]} -->

## F-art-11204 Where the drawn figure, its clips and the voice feed live in code
Drawn figure code in AmikaCore/Sources/AmikaCore: BodyClip.swift (344 lines), AliveDirector.swift (993), AliveBody.swift (571), BodyRig.swift (507), BodyFigure.swift (583), AliveManifest.swift (475), AliveLab.swift (80). Shared/: AliveAvatar.swift (480), AliveBodyView.swift (374), AmikaFace.swift (536), MouthSpeech.swift (178). The voice feed is VoiceMouth in Shared/AliveAvatar.swift, fed from AmikaPhone/Services/StreamingRelay.swift:134 with `VoiceMouth.shared.follow(pcm: pcm, player: next, nod: !noddedThisTurn)`. LiteVoice.shared.speak is called at AmikaPhone/Models/PhoneModel.swift:994 and :2467. Read by code only; not measured on a device.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L1051 tool","1063e2fc:L1085 tool","1063e2fc:L1117 tool"],"by":["claude-code"]} -->

## D-11207 New drawn-figure tests run in a small package for quick rounds; the full gate runs at the end
Decision: quick test rounds use the mini SwiftPM package; the full `check_all.sh` gate is run once at the end, rebuilding from clean.
Why: "The big build tripped over leftovers from the merge, and the full gate will rebuild from clean. For quick rounds I'm running the new tests in a small package of their own."
Rejected: the full AmikaCore `swift build --build-tests` for quick rounds (it failed at link, see the build finding).

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L1348 agent","1063e2fc:L1349 agent"],"by":["claude-code"]} -->

## D-11208 Blink pull window cut to 1.2 s for the drawn figure
Decision: AliveDirector's blink pull (a planned blink moved to a pause in her line) uses `within soon: TimeInterval = 1.2`, not 2.5.
Why: "She blinks a little too often, so I'm bringing that back into the 20–30 a minute range before the full gate." At 2.5 s the blink rate measured 32.5 a minute; at 1.2 s it measured 30.0.
Rejected: 2.5 s (32.5 blinks a minute, above the 20–30 range).

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L1379 agent","1063e2fc:L1380 tool","1063e2fc:L1385 agent","1063e2fc:L1386 agent","1063e2fc:L1392 tool"],"by":["claude-code"]} -->

## F-build-11204 Full AmikaCore build-tests fails at link on this Linux PC after a merge; a mini package works
Tried: `swift build --build-tests` in AmikaCore/ for the new drawn-figure tests. It failed with `error: input file '/home/user/Amika-Watch/AmikaCore/Tests/AmikaCoreTests/DrawnSpeechTests.swift' was modified during the build` and then a link error undefined reference to '$s9AmikaCore12MindGovernorC6engine6policy...' (unverified) at AmikaPhoneTurnTests/GovernorTests.swift:32. Worked: a mini SwiftPM package in the scratchpad (.../scratchpad/w/drawn (unverified)) symlinking AmikaCore/Sources/AmikaCore and the needed test files; `swift build --build-tests` then `swift test --skip-build --filter` ran 110 tests in 10 suites, passed.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L1336 tool","1063e2fc:L1348 agent","1063e2fc:L1349 agent","1063e2fc:L1366 agent","1063e2fc:L1372 tool"],"by":["claude-code"]} -->

## F-voice-11204 Drawn figure timing on Linux for the 22.6 s stock-voice reply (phone not measured)
Made-up figure, stock Kokoro voice, reply20 line (22.55 s audio). On Linux: 75 clips, 9.6 a minute; each clip's stroke lands within 16.7 ms of its stressed word (median 8.3 ms); clip starts 4.2 to 11.3 s apart, none the same twice running. Dips on stresses 509 of 541 low points within 50 ms (7 of 137 before). Blinks 30.0 a minute. Measuring the audio took 37 ms and setting the plan 0.9 ms (one run each). Phone: not measured.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L1380 tool","1063e2fc:L1392 tool","1063e2fc:L1421 tool","1063e2fc:L1411 agent"],"by":["claude-code"]} -->

## D-11209 Small voice-to-motion model is closed: nothing is trained
Decision: No small motion model is trained for voice-to-motion; the plan is written up as no-model in docs/research/VOICE_MOTION.md section 2.
Why: motion-audit found no speech-with-motion data that is both free to use and clean; BEAT2 has open questions on its body model and on its performers' consent (the lead's words, passed on; not checked again here).
Rejected: training a 3.3M-parameter flow-matching model on BEAT2 (the earlier plan).

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L1528 tool","1063e2fc:L1725 tool"],"by":["claude-code"]} -->

## D-11210 Drawn figure: brows are drawn on or off, never half-shown
Decision: raised brows come on or off, not as a partial value, because the drawing has them up or not.
Why: the contact sheets showed frames 7 to 9 with two pairs of brows at once; 178 of 336 frames were half-shown before the fix and 39 after.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L1696 agent","1063e2fc:L1698 tool","1063e2fc:L1703 agent","1063e2fc:L1704 tool"],"by":["claude-code"]} -->

## D-11211 Drawn figure: head dip on about a quarter of stresses, not every stress
Decision: the head dips on a thinned subset of stresses (about 24 a minute), not on every stress (67.5 a minute) as in the first version.
Why: not stated in the transcript; the two versions were compared on dips per minute (67.5 vs 24.2) and share of stresses (69 of 720 vs 25 of 720).

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L1624 tool","1063e2fc:L1633 agent","1063e2fc:L1659 tool"],"by":["claude-code"]} -->

## F-voice-11205 Drawn figure motion numbers after the tune (Linux, made-up line, not phone)
Tuned build on 8 made-up lines in the stock voice: talking clips 9.6 a minute; gap from one clip's start to the next 4.2 to 11.3 s, middle 6.0 s; clip stroke lands within 16.7 ms of the stressed word; blinks 25.2 to 25.9 a minute over 40 seeds (the first push said 30.0). Not measured on a phone or with her own art.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L1713 tool","1063e2fc:L1726 tool"],"by":["claude-code"]} -->

## F-voice-11206 Old packs with no talk clips still move: head, brows and breath alone
Rendered as version D from a copy of the pack with only the shrug clip left (no talk_ clips). Head, brows and breath still move, and the look holds up on the contact sheet. This is the lead's old-pack test; not measured on a phone.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L1665 agent","1063e2fc:L1742 agent"],"by":["claude-code"]} -->

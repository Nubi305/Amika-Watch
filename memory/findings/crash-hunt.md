---
title: Crash hunt
type: findings
---
# Crash hunt

## F-crash-hunt-56400 Build 28's crash when texting her: makeRequest closure made in @MainActor code, called on her turn's thread (SIGTRAP)
Release probe (Compile 50696386674, head 6c85d099f, Release, iOS simulator, real stories260K GGUF): both mind cases died on the first text with EXC_BREAKPOINT _dispatch_assert_queue_fail <- swift_task_isCurrentExecutorWithFlags <- closure in PhoneHerMind.prepareIfReady() <- BrainMindModel.stream <- BrainFittingModel.stream. The makeRequest literal was inferred @MainActor and Swift 6 checks the executor on entry; Linux does not trap on this shape even with -enable-actor-data-race-checks (2-module repro), so only macOS/iOS shows it. Fix 1abfb148d: makeRequest @Sendable. Hardened after: BrainOnIPhone.turn's clock @Sendable; lint_isolation.py now lists BrainMindModel and BrainOnIPhone.turn (flags the old code). crash_reports.py looked for 'AmikaPhone' but the iPhone executable is 'Amika' (6c85d099f) — before that, no phone crash report was ever printed by CI. The mind crash guard (9b011f6e6) did not catch it: makeRequest runs before backend.reply, outside the guard.
Why: Release probe 50696386674 printed the stack; fixed in 1abfb148d

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-crash-hunt-56401 crash_reports.py looked for the wrong app name: the iPhone executable is Amika
`crash_reports.py` defaulted to `AmikaPhone`, but the iPhone app's PRODUCT_NAME is `Amika` (project.yml), so its crash reports are `Amika-<time>.ips`. Before the fix, CI printed `CRASH-NONE no AmikaPhone report` for probe 50685594947, where the app died twice. Fixed: default --app Amika (unverified); test test_the_phone_apps_own_executable_name.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L1086 tool","b6165ddf:L1130 tool","b6165ddf:L1148 agent","b6165ddf:L1154 agent"],"by":["claude-code"]} -->

## F-crash-hunt-56402 Release probe results on the mind cases, by commit
50685594947 on 23e500c: the app died on the first text in both mind cases. 50696386674 on 6c85d099f: died the same way (EXC_BREAKPOINT). 50703768283 on 1abfb148d: no crash report, but in the `mind` case every reply was the fixed line "I can't answer just now" (stories260K model). 50718324397 on a7ae8e7ce: CRASH-NONE; mind-fullbody with Qwen2.5-0.5B q4_0 gave no answer in 613 s. Cause not established.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L1086 tool","b6165ddf:L1713 agent","b6165ddf:L1817 subagent","b6165ddf:L2108 tool","b6165ddf:L2172 subagent"],"by":["claude-code"]} -->

## F-crash-hunt-56403 Crash hunt: Release probe open items after the build-28 fix
Fable re-review of claude/v15-crash-hunt at 1142ffdee: VERDICT MERGE.
Open, not established (Compile 50718324397 on a7ae8e7ce, apple and core-mac green, release-probe failure with CRASH-NONE):
- Her mind has never been seen to finish a reply in a Release build. Case mind: XCTest "Failed to get background assertion" before any text. Case mind-fullbody: first message had no line from her after 613 s, with Stop shown (also ran 601 s per message in 50703768283). Slow CPU reply or stalled turn: not established. The on-device reply path has no time bound.
- no-mind-fullbody, emoji-only: the turn ended with no line from her (Stop not shown, nothing queued); no-mind answered the same message in 1 s. Seen once.
- Both appear only with the full-body pack on; that is the next thing to chase.
- testCrashesAndHangsOpenFromSettingsAbout is compiled, never run on a simulator; Try Her Mind Again has no UI test.
- After MindCrashGuard.reset() from the CPU rung, the GPU comes back at the next launch, not the next message (PhoneHerMind keeps its PhoneMind and MindPolicy). The footer "From your next message" is exact only from off.
- To run the probe: make the last line of docs/compile/REQUEST.md exactly `release-probe` (ReleaseProbeUITests skips unless AMIKA_PROBE=1).

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-crash-hunt-56404 Crash-shield's SubsystemGuard steps her mind down on background deaths and turns it off after one CPU crash
On the lead at 26b92e056, crash-shield replaced crash-hunt's MindCrashGuard internals with SubsystemGuard (merged into claude/v15-crash-hunt at 3f0b60c76, taking the lead's side).
Read in SubsystemGuard.init (AmikaCore/Sources/AmikaCore/SubsystemGuard.swift:103): a marker left by a run that ended in the background still steps down a subsystem that has a reduced level, which is her mind. stepDown(from: .reduced) is .off, and a CPU reply begins at .reduced. So:
- two swipe-aways or iOS reclaims during her reply turn her mind off on that build;
- one crash during a CPU reply (on device, when the policy chose CPU for thermal or memory) turns it off with no CPU step.
crash-hunt's version, which Fable review #1 asked for, counted only work in front and switched off only after two CPU crashes or one on each. Not changed on crash-hunt (crash-shield's lane); for the lead to decide. Settings > About > Crashes and Hangs has Try again for the mind, so it is not a dead end.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-crash-hunt-56405 VRMKit setUpdateHandler is per-frame and was read as main-actor typed
VRMKit 0.12.0 (tag, cloned to scratchpad): `setUpdateHandler(_ handler: ((TimeInterval) -> Void)?, at stage: VRMUpdateStage)` at Sources/VRMKitRuntime/VRMInstance.swift:197 stores the handler; VRMInstance calls updateHandlers[.afterAnimation] and [.beforeSkinning] per frame (lines 174-176). The agent read the handler as typed @MainActor and not called off the main thread, so AmikaPhone/Live3D/Live3DStage.swift got a reviewed comment, not @Sendable.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L2458 agent","b6165ddf:L2460 tool","b6165ddf:L2465 tool"],"by":["claude-code"]} -->

## F-crash-hunt-56406 Crash hunt stall steps: where they stand (07770e411)
Stall step 1 pushed as 07770e411 (gate exit 0, AmikaCore 4413 tests, springcheck 19): TurnStages marks on the phone turn, the no-mind/Lite path and her mind (engine wait/load/first token/every 10th/done), a main-thread beat (lag over 0.25 s) and "STAGE launch case=<case>" from ReleaseProbe (simulator only); compile.yml prints them as STAGE-LOG lines. REQUEST.md has a "release-probe" line above the last line (the step-4 UI tests testCrashesAndHangsOpenFromSettingsAbout and testTryAgainBringsHerMindBack), so one Compile runs both. No Compile has run on it yet: the queue held 4-6 Compiles for hours; the dispatcher only dispatches with at most one running.
Earlier probe 50718324397 (PROBE lines): mind-fullbody right-after-launch unanswered after 613 s with Stop shown; no-mind-fullbody emoji-only unanswered after 600 s with no Stop and nothing queued (no-mind answered it in 1 s). F-mind-32: on the simulator prefill is about 4x and decode about 25x slower than the macOS proxy, so slow-not-stalled is still possible for the mind case.
Step 2 is written but NOT committed (local tree; copy in the session scratchpad step2/): AmikaCore MindBound.swift (MindBound, MindStalled, BoundedBrainModel, MindCut) with MindBoundTests (hang and mid-reply stall cut, slow-but-moving not cut, her real session ends and names the cut, source wiring); PhoneHerMind wraps her model as BrainFittingModel(BoundedBrainModel(model, MindBound.onDevice)); PhoneModel: a cut with nothing sent goes to the Mac, else liteText with MindCut.leadLine, else MindCut.aloneLine; a cut partway adds MindCut.partLine to Chat. MindBound.onDevice is a placeholder (120 s first token, 30 s quiet) until the stage log's numbers set it.
check_all.sh's springcheck now drops its cached description.json first: a new AmikaCore file had failed it with "cannot find ... in scope" twice.
A mark between an await and its gone(id) guard fails TurnDoorTests.everyAwaitOfATurnIsFollowedByTheWipeCheck: marks go after the guard.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-crash-hunt-56407 Release probe 50778812266: her mind was slow, not stalled, and her 4 threads froze the app's main thread
Compile 50778812266 (5fb514f0a, step-1 stage log; iOS 26.2 simulator on a macos-15 runner, 3 cores, Qwen2.5-0.5B q4_0, CPU, threads=4). The job hit its 75-min limit inside no-mind; mind and mind-fullbody ran their first message.
- Slow, not stalled: tokens never stopped. mind (cold): request→engine load 25.0 s, first token 122.2 s after the request (97 s reading 26 messages); mind-fullbody (warm load 1.1 s): first token 12.7 s. Ten tokens took 35-59 s (3.5-5.9 s/token); 130-140 tokens by 600 s and still going, so the probe's 600 s wait ran out with Stop shown.
- The app's main thread did not run for 15-38 s at a time from the engine load on: about 619 s blocked in mind's 700 s, 583 s in mind-fullbody's; no-mind: none over 1 s. No main-thread reader of the engine's lock was found (the engine holds it for a whole reply; the governor releases its own), so the cause taken is CPU: 4 llama.cpp threads on 3 cores. Not measured on a real iPhone (6 cores; usually GPU).
- Fix: MindPolicy.cores caps her threads at cores-1 (app passes activeProcessorCount). MindBound.onDevice set to firstToken 180 s (1.5x 122 s), quiet 30 s (5x 5.9 s).
- Step 4: DiagnosticsUITests testCrashesAndHangsOpenFromSettingsAbout passed (103 s) and testTryAgainBringsHerMindBack passed (70 s) in the same run's apple job.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-crash-hunt-56408 Probe 50778812266 timings for her mind on the simulator
Her mind on the simulator (probe 50778812266): model load 25 s; first token 122 s after the request cold (97 s of that reading 26 messages), 13 s to first token when the model is loaded; 3.5 to 5.9 s per token after that, never stopped. The app's main thread stopped for 15 to 38 s at a time (about 619 of 700 s in the mind case, 583 s in the mind-fullbody case). With no mind installed there were no pauses over 1 s. The probe runner has 3 cores; the iPhone 17 Pro Max has 6 and normally runs her mind on the GPU, not measured on a real iPhone.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L4372 agent"],"by":["claude-code"]} -->

## F-crash-hunt-56409 Release probe 50806131934: the thread cap made her 50x faster; her second reply was relayed but not on screen
Compile 50806131934 (06fb82ece: threads cores-1 = 2 on the 3-core runner; no-mind cases first). Release probe hit its 75-min limit inside mind's "long".
- Speed with 2 threads: decode about 0.08 s/token (12 tok/s; was about 4 s/token with 4 threads). mind cold: load 30.2 s, first token 76 s after the request; warm: 14 s. First reply 220 tokens (stop=length) done 98 s after the request; probe: answered=true after 112 s (was not answered in 600 s).
- Main thread (2 s off-main beat, logs lag over 0.25 s): during mind's turns the worst lag was 3.8 s (engine load) and up to 3.4 s while decoding; no-mind cases also lagged up to 10.8 s (not her mind). The lead's bar (under 1 s) is not met on this measure; the 100 ms heartbeat (9f515567f) measures it next.
- Step 3: in no-mind and no-mind-fullbody, the second message ("long") turn ran in 3.4 s with relay-shown shown=true, yet no line of hers was on screen for 600 s and no Stop. mind's "long": turn done in 28 s, likewise never seen. Chat only had defaultScrollAnchor(.bottom) on a LazyVStack; fix: ChatView follows each new line (ScrollViewReader to a bottom marker); ChatFollowsUITests checks it.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

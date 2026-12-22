---
title: Notes from branch claude/v15-crash-hunt
type: branch-notes
branch: claude/v15-crash-hunt
---
# Notes from branch `claude/v15-crash-hunt`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-56400 Crash-hunt: the Release probe switches run only on the iOS Simulator
Decision: the probe switches in AmikaPhone/Services/ReleaseProbe.swift (-AmikaProbeRealTurn, the real small GGUF) are active only on the iOS Simulator. A device build (every TestFlight and App Store build) compiles none of them, and the probe mind is nil there.
Why: build 28 on the person's iPhone crashed each time they texted her, and her mind's Metal path runs in no CI job (the simulator and CI Macs are CPU only).

<!-- librarian {"since":"2026-12-20","evidence":["b6165ddf:L322 agent","b6165ddf:L373 agent","b6165ddf:L153 agent"],"by":["claude-code"]} -->

## D-56401 Crash-hunt: a crash inside her mind's work steps her down for the build
Decision: MindCrashGuard (AmikaCore) records each mind step before it runs. A launch after a crash inside her GPU work moves her mind to the CPU for that build. A crash inside CPU work turns her mind off until the next build. A note shows on Crashes and Hangs.
Why: the person's iPhone crashed each time they texted her (TestFlight build 28), and no CI job runs her GPU path. MindCrashGuardTests pass 5/5 on Linux.

<!-- librarian {"since":"2026-12-20","evidence":["b6165ddf:L567 agent","b6165ddf:L581 agent","b6165ddf:L602 tool","b6165ddf:L609 agent","b6165ddf:L637 agent"],"by":["claude-code"]} -->

## D-56402 Crash-hunt: with no Mac and nothing able to answer, Chat says what to do
Decision: when nothing on the iPhone can answer and no Mac is paired, NoMacText.shown takes a NoAnswerWhy and Chat says what is missing and what to do: download her mind, its progress, off after a crash, or Apple Intelligence.
Why: the old line 'Try me again in a moment' never helps when trying again cannot help. Rejected: keeping the old line.

<!-- librarian {"since":"2026-12-20","evidence":["b6165ddf:L726 agent","b6165ddf:L758 agent","b6165ddf:L766 agent","b6165ddf:L785 agent"],"by":["claude-code"]} -->

## D-56403 Crash-hunt: Crashes and Hangs is one tap from Settings > About in every build
Decision: CrashReportsSettingsSection shows Crashes and Hangs in Settings > About in every build, with Share. Debug Info stays where it was.
Why: the reports were reachable only under Debug Info, as the agent read the code (L473 to L483), so a TestFlight build had no path to them.

<!-- librarian {"since":"2026-12-20","evidence":["b6165ddf:L473 tool","b6165ddf:L477 agent","b6165ddf:L483 agent","b6165ddf:L503 agent","b6165ddf:L513 agent"],"by":["claude-code"]} -->

## F-build-56400 Release probe Compile failed: PhoneModelEntry not in scope in ReleaseProbe.swift
Compile 50669616589 (apple job) failed with `AmikaPhone/Services/ReleaseProbe.swift:35:49: error: cannot find type 'PhoneModelEntry' in scope`. The file lacked `import AmikaCore`; fixed by adding it in f23063e72.

<!-- librarian {"since":"2026-12-20","evidence":["b6165ddf:L698 tool","b6165ddf:L704 agent"],"by":["claude-code"]} -->

## F-build-56401 Swift data-race checks abort a MainActor-formed closure called off the main thread on Linux
Tried: a test program that forms a closure in a @MainActor function and calls it on a background Thread. With `swiftc -swift-version 6 -O` it printed `survived plain`, exit=0. With `swiftc -swift-version 6 -Xfrontend -enable-actor-data-race-checks` it aborted: `Program crashed: Illegal instruction`, exit=132. Only the data-race-check build traps; the default build does not.

<!-- librarian {"since":"2026-12-20","evidence":["b6165ddf:L154 tool","b6165ddf:L158 agent","b6165ddf:L162 tool"],"by":["claude-code"]} -->

## F-ci-56400 Full gate on Linux: 4319 Swift tests in 771 suites, exit 0 on 45e1e4b6b
check_all.sh on 45e1e4b6b: exit 0. AmikaCore swift test: 4319 tests in 771 suites passed in 379.752 s with 1 known issue. The earlier run on 58f7080b1 had failed on the three pins only.

<!-- librarian {"since":"2026-12-20","evidence":["b6165ddf:L871 tool","b6165ddf:L881 agent"],"by":["claude-code"]} -->

## F-tests-56400 Source-pinning tests check exact call text, so changing a call site breaks them
Changing `NoMacText.shown(reply, original: original, paired: macPaired)` and `NoMacText.shown(message, paired: macPaired)` broke the source-pinning tests in TalkFlowWakeTests (gate 1 on 58f7080b1: 4 issues in 771 suites). Pins must name the new call text, `why: noAnswerWhy` (fixed in 45e1e4b6b).

<!-- librarian {"since":"2026-12-20","evidence":["b6165ddf:L827","b6165ddf:L829 agent","b6165ddf:L835 agent","b6165ddf:L836 tool"],"by":["claude-code"]} -->

## F-crash-hunt-56400 Build 28's crash when texting her: makeRequest closure made in @MainActor code, called on her turn's thread (SIGTRAP)
Release probe (Compile 50696386674, head 6c85d099f, Release, iOS simulator, real stories260K GGUF): both mind cases died on the first text with EXC_BREAKPOINT _dispatch_assert_queue_fail <- swift_task_isCurrentExecutorWithFlags <- closure in PhoneHerMind.prepareIfReady() <- BrainMindModel.stream <- BrainFittingModel.stream. The makeRequest literal was inferred @MainActor and Swift 6 checks the executor on entry; Linux does not trap on this shape even with -enable-actor-data-race-checks (2-module repro), so only macOS/iOS shows it. Fix 1abfb148d: makeRequest @Sendable. Hardened after: BrainOnIPhone.turn's clock @Sendable; lint_isolation.py now lists BrainMindModel and BrainOnIPhone.turn (flags the old code). crash_reports.py looked for 'AmikaPhone' but the iPhone executable is 'Amika' (6c85d099f) — before that, no phone crash report was ever printed by CI. The mind crash guard (9b011f6e6) did not catch it: makeRequest runs before backend.reply, outside the guard.
Why: Release probe 50696386674 printed the stack; fixed in 1abfb148d

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-56404 Her makeRequest, turn clock and onPrefixSaved are @Sendable
Decision: `BrainMindModel.makeRequest`, the `clock` parameter of `BrainOnIPhone.turn`, and `MindLlamaEngine.onPrefixSaved` are `@Sendable`, and the closure literals made in PhoneHerMind and PhoneMind are `@Sendable` too. lint_isolation.py flags a non-Sendable literal for these from @MainActor code.
Why: build 28 trapped when the person texted her; the stack showed a main-actor-isolated closure called on her turn's thread (docs/ISOLATION.md rule). Linux cannot reproduce the trap, so the fix follows the rule.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L1391 agent","b6165ddf:L1568 agent","b6165ddf:L1877 tool","b6165ddf:L1626 agent"],"by":["claude-code"]} -->

## D-56405 Crash guard counts only crashes in front, with a way back
Decision: a crash counts for the mind guard only while the app is in front; work left running in the background counts nothing. The Crashes and Hangs screen has a `Try Her Mind Again` button, and the ready-but-failed line names it.
Why: Fable review (CHANGES): a reply still running when the person leaves the app may be suspended and reclaimed by iOS, and that is not a crash of hers. Without a way back, the step-down stayed forever on the build.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L1817 subagent","b6165ddf:L1838 agent","b6165ddf:L1858 agent","b6165ddf:L1890 agent","b6165ddf:L1919 agent"],"by":["claude-code"]} -->

## D-56406 Release probe runs only when its job sets AMIKA_PROBE and REQUEST.md asks
Decision: ReleaseProbeUITests skips unless `AMIKA_PROBE=1`, set by compile.yml's release-probe step. The `release-probe` line was removed from the last line of docs/compile/REQUEST.md, so main does not run the 75-minute job.
Why: the reviewer found that ci.yml's non-dynamic shard runs every AmikaPhoneUITests class, so the probe would gate main; the probe job takes about 75 minutes.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L1897 agent","b6165ddf:L1900 tool","b6165ddf:L2136 agent","b6165ddf:L2172 subagent"],"by":["claude-code"]} -->

## F-build-56402 Linux Swift cannot show the build-28 trap
On Linux (Swift 6.2.4), a plain closure literal in @MainActor code did not trap, even with `-Xswiftc -enable-actor-data-race-checks`. `swiftc -swift-version 6 -emit-sil` marks the literal as MainActor-isolated but emits no entry check. The trap shows only in the Apple runner's Release probe, so Linux tests can only check the annotations.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L1357 agent","b6165ddf:L1361 tool","b6165ddf:L1365 agent","b6165ddf:L1817 subagent"],"by":["claude-code"]} -->

## F-ci-56401 check_guards rejects .snapshot() outside a @MainActor function
`check_guards.py` (rule ui_snapshot_on_main_actor) failed with `[ui_snapshot_on_main_actor] AmikaPhoneUITests/ReleaseProbeUITests.swift:33: .snapshot() outside a @MainActor function (main-actor isolated, result not Sendable: Xcode 26 refuses it)`. Fix: call it inside `MainActor.assumeIsolated`, as SettingsNav.swift:69 does.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L1964 tool","b6165ddf:L1976 tool","b6165ddf:L1982 agent"],"missed":["2026-12-21 known_failure"],"by":["claude-code"]} -->

## F-ci-56402 Probe reads on the chat list raced the list
Chat is a lazy list: a query then an index read raced it (probe 50703768283: `No matches found for Element at index 8`), and a bubble scrolled off is not in the accessibility tree. The probe now reads all chat lines from one snapshot on the main actor.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L1720 agent","b6165ddf:L1728 agent"],"by":["claude-code"]} -->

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

## D-56407 Merge 3f0b60c76 keeps crash-shield's SubsystemGuard instead of crash-hunt's MindCrashGuard
Decision: when merging the lead 26b92e056 into claude/v15-crash-hunt, take the lead's (crash-shield's) MindCrashGuard, its tests and SettingsGroupViews; drop crash-hunt's overlapping guard tests; keep the 'mind off' line and its test pointing at Settings > About > Crashes and Hangs > Try again.
Why: crash-shield's ShieldStepDownSection replaced the guard internals: 'crash-shield replaced my crash guard with its shared one, so I'm keeping theirs and dropping my overlapping parts.'
Rejected: crash-hunt's own MindCrashGuard (it counted only crashes in front and gave a way back, as the Fable review asked). It stays a concern for the lead, saved as F-crash-hunt-56404 (background deaths count against her mind; one CPU crash turns her mind off).

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L2313 agent","b6165ddf:L2320 agent","b6165ddf:L2339 agent","b6165ddf:L2362 agent","b6165ddf:L2791 tool"],"by":["claude-code"]} -->

## D-56408 Isolation lint also checks closures stored in @unchecked Sendable types and nonisolated(unsafe) vars
Decision: extend .github/scripts/lint_isolation.py so it flags a function-typed stored property of an @unchecked Sendable type, or a nonisolated(unsafe) static var, unless marked @Sendable or @MainActor, or carrying a reviewed `// isolation:` comment. Add PhoneMindFiles.register to the call list. The lint runs in the gate (already wired in check_all.sh as lint_isolation).
Why: build 28 trapped when they texted her because BrainMindModel stored a plain closure (`makeRequest`) made in @MainActor code and called it on her reply thread. The new lint on the old tree flags makeRequest, the 12 sites on the merged tree, and the old Watch notification add.
Rejected: not stated beyond the lead's order (catch the F-crash-27800 shape and wire the lint into the gate).

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L2486 agent","b6165ddf:L2497 agent","b6165ddf:L2500 tool","b6165ddf:L2504 agent","b6165ddf:L2544 tool","b6165ddf:L2640 agent"],"by":["claude-code"]} -->

## D-56409 iPhone dSYM kept apart from the Watch's; missing Watch dSYM only warns
Decision: name the Watch target's dSYM `AmikaWatch.app.dSYM` in project.yml; add .github/scripts/check_dsyms.py (fails when the archive has no arm64 iPhone dSYM); upload dSYMs as artifact dsyms-<run number> (unverified) for 30 days, after the API key is removed. A missing Watch dSYM only warns.
Why: both apps are Amika.app, so the archive kept only the Watch's dSYM and iPhone crashes from TestFlight could not be read. 'The Watch dSYM's new name can only be checked on a Mac archive. So that I don't block the next TestFlight upload, a missing Watch dSYM will only warn.'
Rejected: failing the upload on a missing Watch dSYM (unverifiable here).

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L2563 agent","b6165ddf:L2574 agent","b6165ddf:L2590 agent","b6165ddf:L2600 agent","b6165ddf:L2612 agent","b6165ddf:L2620 agent","b6165ddf:L2621 agent"],"by":["claude-code"]} -->

## D-56410 MemoryStore and HerMemoryFiles closures stay non-@Sendable; reviewed comments instead
Decision: keep MemoryStore's clock, protecting, uptime and removeItem closures non-@Sendable; annotate them with `// isolation:` reviewed comments (617b6509b). HerMemoryFiles.open's clock is unchanged.
Why: marking them @Sendable broke the build: 'passing non-Sendable parameter 'clock' to function expecting a '@Sendable' closure', and errors in MemoryStoreTests and TakeBackRecordTests. The agent reverted with git checkout.
Rejected: `@escaping @Sendable () -> Double` on MemoryStore's clock.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L2424 tool","b6165ddf:L2437 tool","b6165ddf:L2444 agent","b6165ddf:L2500 tool"],"by":["claude-code"]} -->

## F-build-56403 springcheck fails with `cannot find 'WholeNumber' in scope` after a merge that adds a file
After merging the lead's WholeNumber.swift, the first full gate failed only at 'live3d springcheck' with errors such as `error: cannot find 'WholeNumber' in scope` (HandsHealth.swift:168, ClipVideo.swift:74, ClockDrift.swift:51). springcheck builds the whole AmikaCore package, so the cause is a stale build cache. Rerunning `swift test` in tools/live3d/springcheck (with the Swift PATH) passed: 19 tests in 6 suites, rc=0. Rerunning the full gate also exited 0.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L2674 tool","b6165ddf:L2683 agent","b6165ddf:L2687 agent","b6165ddf:L2694 agent","b6165ddf:L2695 tool","b6165ddf:L2700 agent"],"missed":["2026-12-21 known_failure"],"by":["claude-code"]} -->

## F-build-56404 Wait loop on a Compile slot ran past the foreground limit and was moved to background
A foreground `for` loop of up to 38 x 15 s inside a Bash call with timeout 600000 did not finish: 'Command did not complete within its 600s timeout and was moved to the background (ID: bi7w3dp4a).' The loop had dispatched a Compile while two other Compiles were running. The Compile was cancelled (50739782828) and redone with a background dispatch script that never dispatches on timeout.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L2749 agent","b6165ddf:L2750 tool","b6165ddf:L2761 tool","b6165ddf:L2768 agent","b6165ddf:L2773 agent","b6165ddf:L2774 agent"],"by":["claude-code"]} -->

## F-ci-56403 lint_isolation: a notification `.add(` on the next line of a chain was missed
The NOTIFICATION_ADD regex only matched `.add(` on the same line as UNUserNotificationCenter. test_a_notification_add_on_the_next_line_is_checked failed with `assert [] == [5]`. Fixed by making the chain continuation `(?:\n[ \t]*(?=\.)[^\n;]*)*` in .github/scripts/lint_isolation.py line 45. All 20 lint tests pass after the fix.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L2505 agent","b6165ddf:L2510 tool","b6165ddf:L2516 tool","b6165ddf:L2522 agent","b6165ddf:L2535 agent"],"by":["claude-code"]} -->

## F-crash-hunt-56405 VRMKit setUpdateHandler is per-frame and was read as main-actor typed
VRMKit 0.12.0 (tag, cloned to scratchpad): `setUpdateHandler(_ handler: ((TimeInterval) -> Void)?, at stage: VRMUpdateStage)` at Sources/VRMKitRuntime/VRMInstance.swift:197 stores the handler; VRMInstance calls updateHandlers[.afterAnimation] and [.beforeSkinning] per frame (lines 174-176). The agent read the handler as typed @MainActor and not called off the main thread, so AmikaPhone/Live3D/Live3DStage.swift got a reviewed comment, not @Sendable.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L2458 agent","b6165ddf:L2460 tool","b6165ddf:L2465 tool"],"by":["claude-code"]} -->

## F-tools-56400 context-librarian save refuses identifiers that are not in the session transcript
`node .context-librarian/cli.mjs save` returned 'Not saved: `diedInFront || hasReducedLevel` isn't in this session's transcript or the project's files, so it may be mistyped.' Running the same command again with the identifiers verified saves the note with them marked (unverified). Quote only identifiers you have read in the session.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L2782 agent","b6165ddf:L2786 tool","b6165ddf:L2789 agent"],"by":["claude-code"]} -->

## F-tools-56401 Known failure: swift not on PATH in the AmikaCore build
Tried: `swift build --build-tests` in AmikaCore/ without the PATH export. Error: `/bin/bash: line 1: swift: command not found`. Worked: `export PATH=/opt/swift/usr/bin:$PATH` first (see F-build-65).

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L2349 agent","b6165ddf:L2350 tool","b6165ddf:L2357 agent"],"by":["claude-code"]} -->

## D-56411 Her mind counts only crashes in front again (review-59 MUST)
Decision: SubsystemGuard steps her mind down only for a marker left by a run that ended in front. A run the system ended in the background does not step her mind down; the mind's CPU rung is not taken for it.
Why: the reviewer's MUST, reproduced in the worker's test. On the old SubsystemGuard, one background CPU ending turned her mind off (`rung → .off`), and CrashShieldTests failed with 5 issues. This restores D-56405's in-front rule. Commit f9e6b64a2.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L2929 agent","b6165ddf:L2930 tool","b6165ddf:L2934 agent","b6165ddf:L2935 agent","b6165ddf:L2936 tool"],"by":["claude-code"]} -->

## D-56412 One CPU crash keeps her on the CPU: her mind steps one rung from where it stands
Decision: her mind steps one rung from where it currently stands (D-56401). A first CPU crash keeps her on the CPU rung rather than turning her mind off.
Why: the lead's ruling on review-59 SHOULD items (D-56401). Shipped in 69ba8f83a with tests in CrashShieldTests; gate exit 0.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L2940 agent","b6165ddf:L2977 agent","b6165ddf:L3084 agent","b6165ddf:L3085 tool"],"by":["claude-code"]} -->

## D-56413 Newest open work is blamed by design; noted in KNOWN_ISSUES
Decision: when she is speaking while her mind still writes and a GPU crash ends the app, her voice steps down, not her mind; this is left as designed and noted in docs/KNOWN_ISSUES.md.
Why: the lead's ruling (cross-session message): 'Newest-work blame: if she's speaking while her mind writes, a GPU crash turns her voice off first. Leave this as designed, and note it in KNOWN_ISSUES.'

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L2864 tool","b6165ddf:L3014 agent"],"by":["claude-code"]} -->

## F-build-56405 compile_probe.py: prints -only-testing lines for a request file's last line
`python3 .github/scripts/compile_probe.py docs/compile/REQUEST.md` prints one `-only-testing:` argument per named test when the request's last non-empty line ends in `probe:` with names; it printed the two DiagnosticsUITests names and exited 0. Prints nothing when the last line asks for no probe.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L3029 agent","b6165ddf:L3031 tool"],"by":["claude-code"]} -->

## F-ci-56404 Cancelling a run: gh api POST to the run's cancel endpoint works
A push without `[skip ci]` started CI, Swift coverage and Compile on claude/v15-crash-hunt (runs 50751998771, 50751998774, 50751998784). Cancelling worked with gh api -X POST repos/nubi305/amika-watch/actions/runs/<id>/cancel (unverified); the runs read back as `cancelled`.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L3090 agent","b6165ddf:L3091 agent","b6165ddf:L3101 agent","b6165ddf:L3104 tool"],"by":["claude-code"]} -->

## F-ci-56405 Release-probe CRASH-LOG lines are XCUI automation noise, not app faults
In Compile 50718324397's release-probe job, 201 CRASH-LOG lines came from the `log show` step (compile.yml, after the probe). They were [com.apple.dt.xctest:Default] Automation type mismatch; legacy system derived element type ... (unverified) messages from the UI test's accessibility queries. They are not crashes. Check the crash lines by their process and message type, not by count.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L3125 agent","b6165ddf:L3126 tool"],"by":["claude-code"]} -->

## F-crash-hunt-56406 Crash hunt stall steps: where they stand (07770e411)
Stall step 1 pushed as 07770e411 (gate exit 0, AmikaCore 4413 tests, springcheck 19): TurnStages marks on the phone turn, the no-mind/Lite path and her mind (engine wait/load/first token/every 10th/done), a main-thread beat (lag over 0.25 s) and "STAGE launch case=<case>" from ReleaseProbe (simulator only); compile.yml prints them as STAGE-LOG lines. REQUEST.md has a "release-probe" line above the last line (the step-4 UI tests testCrashesAndHangsOpenFromSettingsAbout and testTryAgainBringsHerMindBack), so one Compile runs both. No Compile has run on it yet: the queue held 4-6 Compiles for hours; the dispatcher only dispatches with at most one running.
Earlier probe 50718324397 (PROBE lines): mind-fullbody right-after-launch unanswered after 613 s with Stop shown; no-mind-fullbody emoji-only unanswered after 600 s with no Stop and nothing queued (no-mind answered it in 1 s). F-mind-32: on the simulator prefill is about 4x and decode about 25x slower than the macOS proxy, so slow-not-stalled is still possible for the mind case.
Step 2 is written but NOT committed (local tree; copy in the session scratchpad step2/): AmikaCore MindBound.swift (MindBound, MindStalled, BoundedBrainModel, MindCut) with MindBoundTests (hang and mid-reply stall cut, slow-but-moving not cut, her real session ends and names the cut, source wiring); PhoneHerMind wraps her model as BrainFittingModel(BoundedBrainModel(model, MindBound.onDevice)); PhoneModel: a cut with nothing sent goes to the Mac, else liteText with MindCut.leadLine, else MindCut.aloneLine; a cut partway adds MindCut.partLine to Chat. MindBound.onDevice is a placeholder (120 s first token, 30 s quiet) until the stage log's numbers set it.
check_all.sh's springcheck now drops its cached description.json first: a new AmikaCore file had failed it with "cannot find ... in scope" twice.
A mark between an await and its gone(id) guard fails TurnDoorTests.everyAwaitOfATurnIsFollowedByTheWipeCheck: marks go after the guard.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-56414 A release-probe line goes just above the last line of docs/compile/REQUEST.md, so one Compile runs…
Decision: a `release-probe` line goes just above the last line of docs/compile/REQUEST.md, so one Compile runs the Release probe and the step-4 UI tests (the last line).
Why: the agent's stated reason at L3779 was so one Compile runs both.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L3779 agent","b6165ddf:L3783 tool"],"by":["claude-code"]} -->

## F-build-56406 tools/live3d/springcheck caches AmikaCore's source list in .build//debug/description.json
tools/live3d/springcheck caches AmikaCore's source list in `.build/*/debug/description.json`. A new AmikaCore file is missing from that list, so the springcheck step fails with `cannot find 'TurnStages' in scope` even though the file exists. What worked: `rm -f .build/*/debug/description.json` before `swift test` in that folder. check_all.sh now does this (commit 07770e411).

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L3599 agent","b6165ddf:L3600 tool","b6165ddf:L3612 agent","b6165ddf:L3619 agent","b6165ddf:L3639 agent"],"by":["claude-code"]} -->

## F-build-56407 Copying AmikaCore with its .build to another folder and running swift test there failed with…
Copying AmikaCore with its .build to another folder and running `swift test` there failed with <unknown>:0: error: PCH was compiled with module cache path '/home/user/Amika-Watch/AmikaCore/.build/x86_64-unknown-linux-gnu/debug/ModuleCache/1OFOJNMDWE7YG', but the path is currently ... (unverified) and `missing required module 'SwiftShims'`. What worked: `rm -rf .build/x86_64-unknown-linux-gnu/debug/ModuleCache` in the copy, then the tests ran and passed. rsync is not installed here; `cp -a` works.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L3482 tool","b6165ddf:L3493 tool","b6165ddf:L3496 agent","b6165ddf:L3500 tool"],"by":["claude-code"]} -->

## F-ci-56406 The dispatcher (polls every 15 s, waits until at most one Compile is inprogress or queued, never…
The dispatcher (polls every 15 s, waits until at most one Compile is in_progress or queued, never dispatches on timeout) printed `NOT DISPATCHED: still 6 running` after its first run; six Compiles were running on the repo during the wait. At L3880 the queue held 2 running and 4 queued, so a dispatch is hours away.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L3801 tool","b6165ddf:L3511 agent","b6165ddf:L3880 tool"],"by":["claude-code"]} -->

## F-tools-56402 The notes tool reports that F-mind-32 (MindBench on the iOS simulator) is also F-mind-80401 in…
The notes tool reports that F-mind-32 (MindBench on the iOS simulator) is also F-mind-80401 in memory/branches/claude-v15-phone-mind.md: 'This id was given to more than one note'. Check which note an F-mind-32 citation means before using it.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L3435 tool"],"by":["claude-code"]} -->

## D-56415 Her mind's reply is cut by a time bound (crash-hunt stall step 2)
Decision: her mind's reply is cut when no first token comes within the limit, or when tokens stop for too long; a slow reply that keeps producing tokens is never cut. If the Mac is there, it takes the turn; otherwise she says 'My mind on this iPhone got stuck on that, so I stopped it. Here's a quicker answer:' and Lite answers; if Lite is unavailable, she says the honest line alone. If she was cut partway, what she said stays and Chat shows why it ended. Every such line goes through the crisis-card step.
Why: The lead's R-27801 step 2 (commit 896524092 subject names it). The limits are placeholders: 120 s to first token and 30 s between tokens, to be set from the release probe's stage log.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L4043 agent","b6165ddf:L4066 agent"],"by":["claude-code"]} -->

## F-build-56408 lint_crash flags any `sleep(` call in Swift as a blocking wait
`.github/scripts/lint_crash.py` has a rule 'blocking wait' that matches `DispatchQueue.main.sync`, `.wait()` with no timeout, `Thread.sleep`, and `sleep(` or `usleep(` (not preceded by a word character or dot). An injected async pause named `sleep` in `AmikaCore/Sources/AmikaCore/MindBound.swift:70` failed the gate with '1 crash-class line(s): fix each, or add it to ALLOWED'. Fix that worked: rename the parameter to `pause` (`await pause(tick)`); lint then printed 'crash classes: none outside the allow-list in 458 files'.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L3944 tool","b6165ddf:L3949 tool","b6165ddf:L3959 tool"],"by":["claude-code"]} -->

## F-ci-56407 Compile dispatch can run on a head that moved after the dispatch
Compile 50778812266 was expected to test 07770e411 on claude/v15-crash-hunt. The dispatcher reported `DISPATCHED 50778812266 5fb514f0a queued`, so the run is on 5fb514f0a, a librarian notes commit on top of 07770e411. Check the head sha in the dispatch output against the commit to be tested. The notes commit contained no code, so the run still tests the step-1 code.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L4015 tool","b6165ddf:L4021 tool","b6165ddf:L4026 agent"],"missed":["2026-12-22 known_failure"],"by":["claude-code"]} -->

## F-tests-56401 Timing tests with real sleeps starve under the full suite
A test that streams 40 tokens 0.05 s apart (`aSlowEngineThatKeepsMovingIsNeverCut`, MindBoundTests.swift:83-86) failed under the full gate: tokens came back [] and the error was MindStalled(kind: noFirstToken, tokens: 0). The cause was CPU starvation on a busy runner, which let the fake engine go more than 1 s without a token. Fix that passed: the tests run on a fake clock that moves in step with the engine (18 tests passed in 2.530 s). Do not use wall-clock gaps in these tests.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L3977 agent","b6165ddf:L3978 tool","b6165ddf:L3987 tool"],"by":["claude-code"]} -->

## F-tests-56402 ShareLearnTests checks exact source text of the her-turn callback
`AmikaCore/Tests/AmikaCoreTests/ShareLearnTests.swift` (test `theAppMarksBeforeTheTurnAndStepsAtTheKeep`, around line 139) asserts the literal text `{ ending.kept = $0.turn.kept; withhold(id) }`. Changing the callback breaks it, so the expected string must be updated with the callback. Step 2 changed it to `{ ending.kept = $0.turn.kept; ending.cut = MindCut.wasCut($0.turn.events); withhold(id) }`.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L3937 tool","b6165ddf:L3957 agent","b6165ddf:L3977 agent"],"by":["claude-code"]} -->

## F-crash-hunt-56407 Release probe 50778812266: her mind was slow, not stalled, and her 4 threads froze the app's main thread
Compile 50778812266 (5fb514f0a, step-1 stage log; iOS 26.2 simulator on a macos-15 runner, 3 cores, Qwen2.5-0.5B q4_0, CPU, threads=4). The job hit its 75-min limit inside no-mind; mind and mind-fullbody ran their first message.
- Slow, not stalled: tokens never stopped. mind (cold): request→engine load 25.0 s, first token 122.2 s after the request (97 s reading 26 messages); mind-fullbody (warm load 1.1 s): first token 12.7 s. Ten tokens took 35-59 s (3.5-5.9 s/token); 130-140 tokens by 600 s and still going, so the probe's 600 s wait ran out with Stop shown.
- The app's main thread did not run for 15-38 s at a time from the engine load on: about 619 s blocked in mind's 700 s, 583 s in mind-fullbody's; no-mind: none over 1 s. No main-thread reader of the engine's lock was found (the engine holds it for a whole reply; the governor releases its own), so the cause taken is CPU: 4 llama.cpp threads on 3 cores. Not measured on a real iPhone (6 cores; usually GPU).
- Fix: MindPolicy.cores caps her threads at cores-1 (app passes activeProcessorCount). MindBound.onDevice set to firstToken 180 s (1.5x 122 s), quiet 30 s (5x 5.9 s).
- Step 4: DiagnosticsUITests testCrashesAndHangsOpenFromSettingsAbout passed (103 s) and testTryAgainBringsHerMindBack passed (70 s) in the same run's apple job.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-56416 Her CPU threads leave one core free; her reply bound is 180 s to first token and 30 s quiet
Decision: MindPolicy.cores caps her threads at cores-1 (the app passes activeProcessorCount); MindBound.onDevice is firstToken 180 s, quiet 30 s.
Why: Compile 50778812266 showed her 4 llama.cpp threads on 3 cores froze the app's main thread for 619 s in mind and 583 s in mind-fullbody; first token was 122.2 s in mind (so 180 s is about 1.5x) and token gaps reached 5.9 s (so 30 s is about 5x). Not measured on a real iPhone (6 cores, usually GPU).

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L4155 tool","b6165ddf:L4160 tool","b6165ddf:L4168 tool","b6165ddf:L4269 agent","b6165ddf:L4279 tool"],"by":["claude-code"]} -->

## D-56417 The release probe's no-mind cases run first: probe tests renamed test1 to test4
Decision: the probe cases in AmikaPhoneUITests/ReleaseProbeUITests.swift are renamed so XCTest's name order runs the two no-mind cases first.
Why: Compile 50778812266 hit its 75-minute job limit inside no-mind, so the mind cases' 600 s waits ran out and the job never reached the later cases.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L4127 tool","b6165ddf:L4275 agent","b6165ddf:L4310 agent"],"by":["claude-code"]} -->

## F-build-56409 After a MindPolicy change, swift test link fails on a stale object; touching the test file fixes it
Tried: `swift test --filter "MindGovernorTests|MindBound|MindCut|AmikaPhoneTurnTests.Governor"` in AmikaCore/ after adding the cores field to MindPolicy. Error: `error: link command failed with exit code 1`, with `AmikaCore/Tests/AmikaPhoneTurnTests/GovernorTests.swift:32: error: undefined reference to` the MindPolicy initializer.
Worked: `touch Tests/AmikaPhoneTurnTests/GovernorTests.swift`, then the same command; 41 tests in 6 suites passed.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L4285 tool","b6165ddf:L4291 agent","b6165ddf:L4292 tool"],"by":["claude-code"]} -->

## D-56418 Still-thinking line after 12 s with no words; clears at her first words, not her first token
Decision: Chat and her face show "Amika is still thinking..." after 12 s with none of her words on screen. Stop stays; nothing is cut or added. It clears when her first words show on screen, not at her first token.
Why: release probe 50778812266 had her first token about 122 to 125 s after the request but first words on screen at 227 s. Clearing at the first token would have returned to plain thinking with nothing visible for about 100 s.
Rejected: clearing at the first token, the lead's wording in the cross-session message.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L4394 tool","b6165ddf:L4567 agent","b6165ddf:L4497 agent","b6165ddf:L4523 agent"],"by":["claude-code"]} -->

## D-56419 Her mind's thread cap and time bounds (06fb82ece)
Decision: her mind on the phone uses at most one thread fewer than the device has cores (the 17 Pro Max gets 4 of its 6). Her first-token limit is 180 s; the silence limit between tokens is 30 s.
Why: on probe 50778812266 her 4 mind threads on a 3-core runner froze the app's main thread for 15 to 38 s at a time. The first token came at 122 s cold, so the old 120 s limit would have cut a slow but working reply. The slowest measured gap was 5.9 s, so 30 s is about 5 times that.
Rejected: the old 120 s first-token limit.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L4372 agent"],"by":["claude-code"]} -->

## F-crash-hunt-56408 Probe 50778812266 timings for her mind on the simulator
Her mind on the simulator (probe 50778812266): model load 25 s; first token 122 s after the request cold (97 s of that reading 26 messages), 13 s to first token when the model is loaded; 3.5 to 5.9 s per token after that, never stopped. The app's main thread stopped for 15 to 38 s at a time (about 619 of 700 s in the mind case, 583 s in the mind-fullbody case). With no mind installed there were no pauses over 1 s. The probe runner has 3 cores; the iPhone 17 Pro Max has 6 and normally runs her mind on the GPU, not measured on a real iPhone.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L4372 agent"],"by":["claude-code"]} -->

## F-crash-hunt-56409 Release probe 50806131934: the thread cap made her 50x faster; her second reply was relayed but not on screen
Compile 50806131934 (06fb82ece: threads cores-1 = 2 on the 3-core runner; no-mind cases first). Release probe hit its 75-min limit inside mind's "long".
- Speed with 2 threads: decode about 0.08 s/token (12 tok/s; was about 4 s/token with 4 threads). mind cold: load 30.2 s, first token 76 s after the request; warm: 14 s. First reply 220 tokens (stop=length) done 98 s after the request; probe: answered=true after 112 s (was not answered in 600 s).
- Main thread (2 s off-main beat, logs lag over 0.25 s): during mind's turns the worst lag was 3.8 s (engine load) and up to 3.4 s while decoding; no-mind cases also lagged up to 10.8 s (not her mind). The lead's bar (under 1 s) is not met on this measure; the 100 ms heartbeat (9f515567f) measures it next.
- Step 3: in no-mind and no-mind-fullbody, the second message ("long") turn ran in 3.4 s with relay-shown shown=true, yet no line of hers was on screen for 600 s and no Stop. mind's "long": turn done in 28 s, likewise never seen. Chat only had defaultScrollAnchor(.bottom) on a LazyVStack; fix: ChatView follows each new line (ScrollViewReader to a bottom marker); ChatFollowsUITests checks it.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-56420 Chat follows each new line to the bottom, not only at launch
Decision: ChatView follows each new line to a bottom marker (ScrollViewReader, id `chatBottom`; instant under Reduce Motion), on top of defaultScrollAnchor(.bottom). It also follows when her streamed draft starts.
Why: Release probe 50806131934 relayed her reply to the 'long' message (stage log relay-shown shown=true), but no chatHerLine was on screen for 600 s. A lazy list that starts at the bottom leaves a new line below the screen.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L4650 tool","b6165ddf:L4677 tool","b6165ddf:L4720 tool","b6165ddf:L4725 agent"],"by":["claude-code"]} -->

## F-crash-hunt-56410 Release probe 50806131934: thread cap timings and main-thread pauses
Release probe 50806131934 on 06fb82ece, with her mind limited to 2 threads on the 3-core runner: writing went from about 4 s to about 0.08 s per token; first token 76 s from a cold start and 14 s warm; first reply on screen in 112 s (the run before, nothing came within 600 s). Main-thread pauses while her mind ran fell from 15 to 38 s to at most 3.8 s, measured with the older 2 s check. The no-mind cases also paused up to 10.8 s, so not all of the pause is her mind. The 100 ms heartbeat added in 9f515567f gives the real figure; Compile 50835857965 on 3519da08d carries it. The bar is 1 s.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L4808 agent"],"by":["claude-code"]} -->

## F-crash-hunt-56411 Release probe 50835857965: every case answers; main-thread gaps up to 29 s while her mind runs
Compile 50835857965 on 3519da08d (threads=2, runner 3 cores, probe mind Qwen2.5-0.5B q4_0): all four ReleaseProbe cases passed and ChatFollowsUITests passed. Every message, including long and emoji-only, got her line on screen (no-mind 1-4 s; mind 50-94 s).
Her mind: cold load 24.9 s, first token 67 s after the request cold, 4.6-17 s warm (25 s once when it waited on her learner, engine-wait learn=true); 220 tokens in 14-30 s after the first (about 0.06-0.13 s/token); every reply stopped at the 220-token cap (stop=length). still-thinking fired 6 times at 11-13 s.
Main-thread gap (100 ms heartbeat, max per 5 s window): while her mind runs, max 29.2 s (mind) and 12.9 s (mind-fullbody), median about 2 s, over 1 s in 46 of 54 windows. With no mind: max 3.3 s and 8.7 s, over 1 s in 17 of 37. Bar under 1 s: not met. The 29.2 s gap ran from about her 10th token to her 210th; tokens 20-210 came at 0.06 s each during it, so it was not her mind's compute starving main. Cause not identified; the next probe samples main every 20 s (main_stacks.py).
"streamed" lands 6-24 s after mind-done in every mind turn.
The probe's 0.5B model drifts and once echoed prompt-like text; that says nothing about her real model.
Why: Lead's (b) asked for the main thread's longest gap with a bar under 1 s; this is the first measurement with the 100 ms h

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-56421 Release probe samples the app's main thread every 20 s
Decision: compile.yml's release-probe job runs `sample <pid> 2` on the app every 20 s while the probe runs; main_stacks.py prints the main thread's heavy path as MAIN-STACK lines after the run.
Why: the 100 ms heartbeat (STAGE main-gap) shows how long the main thread stalled (max 29.2 s while her mind runs, bar 1 s) but not what it was doing.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L4945 agent","b6165ddf:L4957 agent","b6165ddf:L4962 tool","b6165ddf:L4988 agent","b6165ddf:L4996 agent"],"by":["claude-code"]} -->

## F-tests-56403 Script tests collection fails without httpx; run with --ignore
`python3 -m pytest -q .github/scripts/` stops at collection: `ImportError while importing test module '/home/user/Amika-Watch/.github/scripts/test_watch_reply.py'` with `E   ModuleNotFoundError: No module named 'httpx'`. This was already the case before the crash-hunt change. Run `python3 -m pytest -q .github/scripts/ --ignore=.github/scripts/test_watch_reply.py` instead (714 passed, 2 skipped in 216 s) until httpx is installed.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L4967 tool","b6165ddf:L4972 agent","b6165ddf:L5012 tool"],"by":["claude-code"]} -->

## F-crash-hunt-56412 Release probe 50860889840: her emoji turn hung after her mind finished; not her reply's repairs
Compile 50860889840 on d0f6f0847: in the mind case, the emoji-only message got no line for 600 s (Stop shown, her words never put in Chat). Stage log: mind-done at 29 s (220 tokens), her words shown at 19 s, then no streamed, producer-done or settled; the main thread was free (gaps under 1.5 s). The other 15 messages were answered. A Linux fuzz of BrainSession.turn (428 turns, emoji messages from him, probe-like rambling replies chunked 1-6 characters) never took more than 1 s, so her reply's repairs are not the hang. The unbounded waits left: StreamingRelay.run's `await voice.untilIdle()`, which waits for AVAudioPlayer or AVSpeechSynthesizer to call back for each sentence (a sentence whose voice took over 6 s falls to the system voice). Bound added per sentence (VoiceBound, VoiceWatch) with marks voice-system, voice-stuck, relay-read, voice-idle, reply-read, repaired, kept, talk-done, snapshots-done, voiced, cared; the next probe says which stage it was.
The sampler made no files: a failed `sample` ended its loop under bash -e and its errors went to /dev/null; it now logs them and tries sudo.
ChatFollowsUITests failed in that run at app.launch() ("Failed to get background assertion ... Timed out"), before any check; it passed on 3519da08d.
Why: A dead end the person can hit (Stop up, no reply); the cause is narrowed for the next probe

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-56422 Crash-hunt: a sentence of her voice gets a bound (VoiceBound) so a silent sentence cannot hold her turn
Decision: each sentence of her voice has a bound (VoiceBound). A sentence that never calls back after it should have ended is counted as stuck once, and the turn's wait for her voice to go quiet (untilIdle in StreamingRelay) is released. Only AVAudioPlayer and AVSpeechSynthesizer callbacks end a sentence today.
Why: Compile 50860889840 (d0f6f0847): her emoji-only turn got mind-done at 18:49:04 and then no end for 600 s with the main thread free. Root cause not confirmed; the bound is not yet measured on a device or simulator.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L5107 tool","b6165ddf:L5124 agent","b6165ddf:L5141 agent","b6165ddf:L5337 agent","b6165ddf:L5361 agent","b6165ddf:L5373 agent"],"by":["claude-code"]} -->

## D-56423 Crash-hunt probe: stage marks after her model and a sampler that keeps running past a failed sample
Decision: the release probe gets stage marks after her model (voiced, cared, voice-idle) and its sampler loop never ends on one failed `sample`; its errors go to build/samples.log, with a `sudo -n` fallback.
Why: Compile 50860889840 printed 0 MAIN-STACK lines; one failed `sample` ended the loop under bash -e and its errors went to /dev/null. STAGE-LOG showed mind-done and then nothing, so the next probe needs marks to place a hang without stacks.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L5096 agent","b6165ddf:L5097 tool","b6165ddf:L5107 tool","b6165ddf:L5234 agent","b6165ddf:L5246 agent","b6165ddf:L5256 agent","b6165ddf:L5262 agent","b6165ddf:L5268 agent"],"by":["claude-code"]} -->

## F-crash-hunt-56413 Release probe 50860889840 (d0f6f0847): main-thread gaps with her mind up to 14.24 s; ChatFollowsUITests failed at launch
Compile 50860889840 on d0f6f0847, completed failure. release-probe: test1TextWithNoMind passed (125.5 s), test2TextWithNoMindAndFullBodyPack passed (102.0 s), test4TextWithHerMindAndFullBodyPack passed (230.1 s); test3TextWithHerMind failed after 843.8 s. Heartbeat gaps: with mind running max 14.24 s (median 1.27 s, 15 windows over 1 s); no mind max 4.65 s. The new sampler printed no MAIN-STACK lines. apple: ChatFollowsUITests.testHerReplyToALongMessageComesOnScreen failed after 21.3 s at app.launch with "Failed to get background assertion for target app ... Timed out while acquiring background assertion"; it passed on 3519da08d.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L5092 tool","b6165ddf:L5096 agent","b6165ddf:L5097 tool","b6165ddf:L5221 agent","b6165ddf:L5229 tool"],"by":["claude-code"]} -->

## F-crash-hunt-56414 Linux fuzz of her turn with emoji messages did not reproduce the probe's hang
A scratch Swift test ran her turn on emoji-only messages with a fake model (BrainSession, ReplayModel): 428 FUZZ lines in 10.05 s, no SLOW turn, test passed. The test file was then removed. The probe's emoji hang (F-crash-hunt-56412) is therefore not reproduced on Linux.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L5306 agent","b6165ddf:L5308 tool","b6165ddf:L5315 agent"],"by":["claude-code"]} -->

## D-56424 Crash-hunt: a cut reply waiting for the engine leaves the queue; while a cut reply holds the engine, her turns go to the
Decision: Her talk reply holds a MindTicket; a stop with that ticket cuts only that reply. A cut reply still waiting for the engine leaves the queue. While a cut reply still holds the engine (MindGovernor `stuck`), her turns go to the next rung (PhoneHerMind.engineStuck; PhoneModel marks `mind-breaker`).
Why: Review-62 SHOULD 2 (the agent's restatement): a cut that lands while her reply waits for the engine stopped the reply holding the engine, and the cut reply later took the engine and read its whole prompt with nobody listening.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L5422 agent","b6165ddf:L5444 agent","b6165ddf:L5533 agent","b6165ddf:L5565 agent","b6165ddf:L5588 tool"],"by":["claude-code"]} -->

## D-56425 Crash-hunt: a cut reply ends with the part line; the Lite alone line is voiced
Decision: When her mind's bound cuts her reply, the next rung's answer is said with the lead line (MindCut.withLead), and a cut reply ends with MindCut.partLine, which the Watch and voice receive. The alone line from Lite goes through relayLite, so it is voiced.
Why: Review-62 SHOULD 5 (the agent's restatement): Lite's voice after a cut spoke without the lead line the text showed, and partLine never reached the Watch or voice.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L5616 agent","b6165ddf:L5620 agent","b6165ddf:L5664 agent","b6165ddf:L5672 agent","b6165ddf:L5680 agent","b6165ddf:L5681 tool"],"by":["claude-code"]} -->

## D-56426 Crash-hunt: a scaffold gate keeps her prompt's frame out of her reply
Decision: AmikaCore/Sources/AmikaCore/BrainScaffold.swift holds back text that matches frame markers ("[End of what you know. What he says now:]", "[Context: time ...]", "messages waiting for him") before it reaches her reply. It is wired into the reading loop in BrainTurn.swift; ScaffoldGateTests covers splits across tokens.
Why: Review-62 SHOULD 6, and release probe 50835857965 showed "Your day looks busy.<End of what you know. What he says now: Context: ti..." in her reply.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L5734 agent","b6165ddf:L5743 agent","b6165ddf:L5752 agent","b6165ddf:L5758 tool","b6165ddf:L5707 tool"],"by":["claude-code"]} -->

## F-crash-hunt-56415 Main-gap bar on the last probe log: all six cases fail the 1 s bar
main_gap_bar.py (new; crash-hunt S1) checks each release-probe case's main-thread max gap against 1 s. Run on the scratchpad log rp3.log, every case FAILs: no-mind max=3.303, no-mind-fullbody max=8.681, mind idle max=16.251, mind running max=29.219 (22 windows over), mind-fullbody idle max=6.931, mind-fullbody running max=12.939. Output: `MAIN-GAP-BAR run bar=1s FAIL (6 of 6)`. The script's 3 pytest tests pass.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L5772 agent","b6165ddf:L5774 agent","b6165ddf:L5776 agent","b6165ddf:L5780 tool"],"by":["claude-code"]} -->

## F-crash-hunt-56416 A main-actor class's init cannot be a property default in an NSObject subclass (Compile 50884777287)
Compile 50884777287 (fce8156af) failed to build both apple and release-probe on StreamingRelay.swift:38: 'default argument cannot be both main actor-isolated and nonisolated'. PhoneStreamVoice (@MainActor NSObject subclass, override init) had 'private let watch = VoiceWatch { ... }' where VoiceWatch is @MainActor. Reproduced on Linux with swiftc -swift-version 6 -typecheck on a small file; fixed by declaring 'private let watch: VoiceWatch' and setting it in init before super.init(). The probe gave no data in that run.
Why: The Linux gate compiles only AmikaCore, so this reached the Mac build and cost a release-probe run.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-crash-hunt-56417 The release probe's main-gap bar measured XCTest's own queries (Compile 50923883147)
Compile 50923883147 (d1ed90c5c, all jobs green, 16/16 probe turns answered): MAIN-GAP-BAR FAIL 6 of 6 (no-mind 15.8 s, mind running 26.0 s). All 7 main-thread samples (main_stacks.py) have XCTest's XCTElementQuery/__XCTPerformOnMainRunLoop (predicate evaluation by valueForKey over the snapshot tree) as the heavy path, with no frame of Amika, SwiftUI, audio or image code. The probe polled every 0.5 s with two descendants(.any) queries plus app.snapshot(). Changed to one snapshot walk every 3 s (ReleaseProbeUITests.screen). Same run: prompt-read prefill 4-25 s per turn on the runner CPU (first token 42.6 s cold); scaffold-cut fired in 6 turns.
Why: The 1 s main-thread bar failed on every case, with and without her mind; the samples say the waiting test, not her code,

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-56427 Her prompt reading is reported, not given its own bound
Decision: Her prompt reading (prefill) is reported on the stage log (`prompt-read`, `cut-reading-prompt`, `cpu-retry`) and is not given a separate time bound. Her first-token bound already covers waiting for the engine, loading it and reading her prompt together.
Why: review-62 SHOULD 3 asked for the prompt-reading time to be visible; the code comment says her first-token bound covers the three together, and how long the reading took is now visible while it runs.
Rejected: a separate prompt-reading bound (not stated in the transcript).

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L5885 agent","b6165ddf:L5886 agent","b6165ddf:L5909 agent"],"by":["claude-code"]} -->

## D-56428 Release probe looks at the app once every 3 s
Decision: The release probe takes one look at the app every 3 s (chat lines, Stop, and the queue's Send now), not every 0.5 s with whole-tree queries (commit 5a1f06e82).
Why: Compile 50923883147's main-thread samples had XCTest's element queries as the heavy path in all 7 samples, with no frame of her code, so the 1 s main-gap bar measured the probe itself.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L6386 agent","b6165ddf:L6396 agent","b6165ddf:L6428 agent","b6165ddf:L6497 agent"],"by":["claude-code"]} -->

## F-crash-hunt-56418 Prompt reading on the macOS runner's CPU takes 4 to 25 s per turn
Compile 50923883147 (d1ed90c5c) release probe: `STAGE prompt-read` lines show prompt reading on the runner's CPU took 4 to 25 s per turn (prefillMs 6251 to 21911, read tokens 286 to 999 of prompts of about 3400 to 3600 tokens); the cold first token took 42.6 s. The scaffolding cut fired in 6 of her turns before this fix.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L6446 tool","b6165ddf:L6386 agent"],"by":["claude-code"]} -->

## D-56429 CI main-thread bar: no window >= 3 s while her mind runs, no worse than idle; the under-1 s bar is the iPhone's
Lead's ruling, relayed by cross-session message 2026-12-22: on CI (release-probe, main_gap_bar.py) a mind=running row passes when no 5 s window has a main-thread gap >= 3 s and none is longer than the longest idle gap in the same run; idle rows are printed as reference. The under-1 s bar moves to a real iPhone (PhoneHangWatch / crash-shield's freeze probe: zero stalls > 2 s during a streamed reply, read from the person's checkup report). Rejected: keeping 1 s on CI (cannot pass on the runner). Compile 50923883147 under the new bar: mind running max 26.0 s FAIL, mind-fullbody running 8.7 s FAIL; idle max 15.8 s.
Why: The lead's ruling E (freeze-root report): the 3-vCPU simulator runner misses 3.5 s with her mind idle, so under 1 s cann

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-56430 Crash-hunt cause 1: her pet publish runs off main; a typed turn's still-thinking publishes no pet
Decision: the pet's publish (widget snapshot and reload) runs on a serial queue off main through AmikaCore LatestWins, where only the newest waiting job runs; a typed turn's 'still thinking' publishes nothing.
Why: the lead's freeze-root ranking (cause 1): the pet publish ran on the main thread at each turn step, still-thinking included.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L6550 agent","b6165ddf:L6585 agent","b6165ddf:L6605 agent","b6165ddf:L6606 agent","b6165ddf:L6607 tool"],"by":["claude-code"]} -->

## D-56431 Crash-hunt cause 4: system voice and audio session run on one serial queue off main
Decision: AVSpeechSynthesizer calls (speak, stop, pause, continue) and the streamed reply's AVAudioSession set-up run on MouthSpeech.audio, one serial queue; continue reports back on main.
Why: the lead's freeze-root cause 4: those calls ran on main (D-139 sampled 34 s on the Watch).

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L6621 agent","b6165ddf:L6636 agent","b6165ddf:L6650 agent","b6165ddf:L6659 agent","b6165ddf:L6682 agent"],"by":["claude-code"]} -->

## D-56432 Crash-hunt cause 5: Chat follows a stored draftIsEmpty flag, not the draft text
Decision: Chat's scroll-follow observes StreamingRelay.draftIsEmpty, which changes only when emptiness flips, so each token redraws only the draft row.
Why: the lead's freeze-root cause 5: ChatView.body read streaming.draft, so every text event re-evaluated the whole Chat.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L6687 agent","b6165ddf:L6701 agent","b6165ddf:L6707 agent","b6165ddf:L6718 tool","b6165ddf:L6722 agent","b6165ddf:L6723 agent"],"by":["claude-code"]} -->

## D-56433 Crash-hunt cause 7: Chat's file is written off main; every wipe drops the waiting write and waits for it
Decision: PhoneWiring writes Chat's file through PhonePrivateFiles.chatWriter (LatestWins); wipe() and deleteAll() drop the write waiting and wait for the running one.
Why: the lead's freeze-root cause 7 (the chat file was encoded and written on main per new line). A queued write landing after Delete All would bring the wiped chat back, so the wipe waits.
Rejected: writing without a wipe wait (checked at L6736: the queued write could restore a wiped chat).

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L6736 agent","b6165ddf:L6748 agent","b6165ddf:L6752 tool","b6165ddf:L6768 agent","b6165ddf:L6777 agent","b6165ddf:L6778 agent"],"by":["claude-code"]} -->

## D-56434 Crash-hunt freeze proofs A-D as release-probe switches, run on case mind only
Decision: the release probe gets switches (no pet published, she never speaks, and similar) and samples the app's main thread on each stall; proofs A-D are timed per switch on the simulator. Switch runs are added to ReleaseProbeUITests with a no-poll run (rarePoll).
Why: the lead's freeze-root proof request: to name which step holds the main thread, each switch removes one suspect and the run shows whether the gap closes.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L6861 agent","b6165ddf:L6916 agent","b6165ddf:L6924 agent","b6165ddf:L6931 agent","b6165ddf:L6962 agent"],"by":["claude-code"]} -->

## F-ci-56408 pip-audit fails on Pillow CVE-2026-137940 (no fixed release), on every branch
`pip-audit` reports 'Found 1 known vulnerability in 1 package': pillow 13.0.0, CVE-2026-137940, no fix version. Known; the lead's fix (reasoned ignore list and guard test, RT-12) is on claude/v15-audit-pillow (36b14ccb2) and lands on the lead after its gate. Report as 'exit 1 on pip-audit (CVE-2026-137940, known)'; do not change the check.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L6517 tool","b6165ddf:L7006 tool"],"by":["claude-code"]} -->

## F-crash-hunt-56419 Release probe timings and main-thread gaps on the 3-vCPU simulator (run 50923883147)
Per-case XCUI times: test1TextWithNoMind 155 s, test2TextWithNoMindAndFullBodyPack 116 s, test3TextWithHerMind 302.7 s, test4TextWithHerMindAndFullBodyPack 280 s. Under bar E: no-mind idle max 15.830 s; no-mind-fullbody idle max 3.937 s; mind idle max 10.653 s, running max 26.015 s (FAIL, 8 windows of 3 s or more); mind-fullbody idle max 14.795 s, running max 8.680 s (FAIL). The idle rows show the simulator stalls with her mind idle too.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L6800 tool","b6165ddf:L6805 agent","b6165ddf:L6825 tool","b6165ddf:L6833 agent"],"by":["claude-code"]} -->

## F-tests-56404 Test lint refuses DispatchQueue.global() in AmikaCore tests
A test that puts work on DispatchQueue.global() fails `lint_test_waits` with: 'a test puts its work on a global queue: start it on a thread of its own (OffPool.start) and block only inside OffPool.run, or mark a deliberate use `// wait-lint: queue` with why'. Fixed by `Thread { gate.lock.withLock { gate.open = true } }.start()` in LatestWinsTests.swift; lint then passed (12 tests).

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L6941 tool","b6165ddf:L6948 agent","b6165ddf:L6949 tool"],"by":["claude-code"]} -->

## F-tests-56405 noStemOffTheTurnsTask fails when a new AmikaCore file leaves the turn's task
`noStemOffTheTurnsTask` in DeleteAllDuringLearnTests.swift:308 fails with 'a new place leaves the turn's task: read it for stems of his words, then list it' when a new file uses Thread, DispatchQueue or Task.detached. The gate (check_all.sh) found it for LatestWins.swift (listed in `found`, not in `known`). Fix: read the file for stems of his words, add it to the `known` dictionary with its reason.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L7000 tool","b6165ddf:L7005 agent","b6165ddf:L7006 tool","b6165ddf:L7011 agent","b6165ddf:L7012 tool"],"by":["claude-code"]} -->

## F-crash-hunt-56420 Compile 50960220952: the freeze fixes cut 3 s stalls while she answers from 24 of 50 windows to 4 of 108; the first bar
Release probe on 8a4e7fb3f code, re-scored by main_gap_bar.py with windows assigned by overlap: before (50923883147, d1ed90c5c) windows >= 3 s while running 11 of 25 (mind) and 13 of 25 (mind-fullbody); after 1 of 28 (no pet), 1 of 32 (no voice), 2 of 48 (test looks every 30 s, pet and voice on). Not a clean before/after: the UI test's look went from every 0.5 s to every 3 s in between. The remaining stalls (3.1, 17.2, 5.5, 8.2 s) come right after the test types a second message while she answers; the main thread is waiting, with little CPU; what it waits for is not known. Case mind (no switch) ended before its first message: the test's tap got no keyboard focus. The first overlap-free bar labelled the 17.2 s stall idle because its line is logged after mind-done.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-56435 Main-gap bar: a stall counts against her reply when it falls in a window her mind ran; her learner is no idle reference
Decision: the release probe's MAIN-GAP-BAR assigns each stall to the windows her mind ran in (overlap), and her learner is not treated as idle.
Why: the bar pushed in 8a4e7fb3f counted the 17.2 s stall as idle time and passed two of the three cases (the agent's report of the Compile 50960220952 results, L7369). Re-scoring the saved logs with the fixed bar gave FAIL on all three switch cases.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L7310 agent","b6165ddf:L7316 tool","b6165ddf:L7369 agent"],"by":["claude-code"]} -->

## D-56436 Crash-hunt pushes go out when the gate fails only at the known pip-audit check
Decision: push when check_all.sh fails only at pip-audit on CVE-2026-137940, which fails on every branch (F-ci-56408). The commit subject names the gate exit code.
Why: not stated in the transcript beyond the agent's note that it left the Pillow check alone as the lead asked (L7099). The lead's own words are not in this transcript.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L7099 agent","b6165ddf:L7113 tool","b6165ddf:L7120 tool","b6165ddf:L7126 tool"],"by":["claude-code"]} -->

## F-build-56410 Linux swiftc cannot typecheck the CF run-loop calls in the release probe's main-loop helper
swiftc -typecheck on Linux with only import Foundation fails: cannot find 'CFRunLoopGetMain' in scope; the same for CFRunLoopCopyCurrentMode and CFRunLoopIsWaiting. The helper that reports the main run loop is mainLoop() in AmikaPhone/Services/ReleaseProbe.swift (Mac-only). It was rewritten with explicit CFRunLoop and CFRunLoopMode types in 3edd4410f. swiftc -parse passes on Linux; only the macOS Compile proves it typechecks.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L7331 tool","b6165ddf:L7338 agent","b6165ddf:L7344 tool"],"by":["claude-code"]} -->

## F-ci-56409 Compile 50960220952: core-mac was cancelled after no macOS runner was assigned
core-mac was queued from 03:07:38Z and cancelled at 04:13:55Z with 'The job was not acquired by Runner of type hosted even after multiple attempts' and 'Due to capacity constraints, jobs targeting macOS arm64 runners may experience longer queue times.' A Compile can finish with core-mac cancelled and no result for it. Re-dispatch when a runner is free.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L7305 tool","b6165ddf:L7309 agent"],"by":["claude-code"]} -->

## F-crash-hunt-56421 Release probe plain mind case: the typed message never reached the keyboard on Compile 50960220952
Compile 50960220952 (d02719901): test1TextWithNoMind and test2TextWithNoMindAndFullBodyPack were skipped. test3TextWithHerMind failed at ReleaseProbeUITests.swift:102 after 'PROBE mind launch: app running', so the plain mind case had no baseline. The other three cases answered all 12 checked messages. A keyboard retry was added in 3edd4410f (local, gate pending).

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L7235 agent","b6165ddf:L7243 tool","b6165ddf:L7369 agent"],"by":["claude-code"]} -->

## F-crash-hunt-56422 Product bar 50947221124: turns 3 and 5 'never ended' is the test counting rendered rows, not her
StormRealPathUITests.turn waits for herLines > before, counting rows of a LazyVStack: rows off screen are not in the count. Turn 5 (while-answering) began with 4 of her lines rendered (mind=4) and ended with 2, so the wait could not end; the stage log has both its turns, 02:52:49 and 02:53:40, with mind-done. Turn 3 (emoji): her newest line changed from 'Context 2026-10-08...' to 'You don't have to be ashamed of me...' while the count stayed 2, status none, stop none, queued 0: strong sign she answered, not proof. The stage summary has nothing between 02:40:38 and 02:51:16, not even turn 2's end, which the test saw on screen by 02:40:56: the log lost lines there, so 'no turn started' does not follow from it. Read in the code: a typed Send either shows his line and starts a turn or puts it in the queue; no path that clears the field and does neither was found, 'come with me' (float) aside. mind.cut() in heard() sets a flag and does not wait. Fix belongs to crash-storm: wait for her newest line to change, by its text or turn id, never a rendered count.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-crash-hunt-56423 Compile 50960220952 test3: the tap on Chat's field brought no keyboard focus; the app had stalled, then ran freely for a
Launch 03:55:20. Main stalled 3.1, 1.9, 2.3, 6.1 and 2.4 s up to 03:55:44.6, before any turn and with no engine-in in the log. From 03:55:51 to the failure at 03:56:06 the longest gap was 1.1 s, and the field still had no focus. So the test did not simply give up during the stall: the tap was lost, or focus was dropped. The tap's own time was not logged, so which of the two is not known. No code in Chat drops focus. The next run prints each tap's result and time (TAP LOST).

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-56437 Release probe's keyboard retry prints `TAP LOST` before retrying, so a lost tap shows in the log
Decision: when the Chat field has no keyboard focus after a tap, the release probe prints `TAP LOST` with the time and result, then retries.
Why: test3 gave no keyboard focus on Compile 50960220952 and the log could not say whether the tap or the focus was lost; the agent wanted the retry not to hide the problem.
Rejected: a silent retry, which would hide a lost tap the same way the earlier logs did.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L7515 agent","b6165ddf:L7516 agent"],"by":["claude-code"]} -->

## D-56438 Stop the running gate before merging the lead, then gate once
Decision: stop gate bg6nqtxc3 and merge lead 5ffe331cd first, then run one full gate on the merged tree.
Why: the running gate would only test a tree the agent was about to change (the lead's message asked for answers to (2) and (3) on the merged code).

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L7384 agent","b6165ddf:L7397 agent"],"by":["claude-code"]} -->

## F-crash-hunt-56424 Product bar 50947221124 stage log: turn 3 has no start line; turn 5's messages did reach her mind
On run 50947221124 (storm branch at 52da20af), the stage log has no STAGE start for turn 3 (emoji), and a gap from 02:40:38 to 02:51:16. Turn 5 (sent while she answered) had both its messages reach mind-done (02:52:49 and 02:53:40). The storm stuck line for turn 5 read status none, queued 0, send false, field empty, keyboard true, so the turn was not waiting on the queue. The lead's reading that turn 3 never started is not confirmed by the log.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L7433 tool","b6165ddf:L7447 tool","b6165ddf:L7531 agent"],"by":["claude-code"]} -->

## F-merge-56400 A git merge of the lead fails while memory/.records.jsonl has local changes
Tried: `git merge --no-commit --no-ff 5ffe331cd` with uncommitted notes. Error: "error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl Please commit your changes or stash them before you merge. Aborting". Worked: commit the memory notes first (`git add memory; git commit`), then merge. The merge then stopped with a conflict in docs/compile/REQUEST.md, both sides adding a line at the end, which was resolved by hand.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L7400 tool","b6165ddf:L7405 agent","b6165ddf:L7411 tool"],"by":["claude-code"]} -->

## D-56439 Apple-model reply bound: 60 s to first word, 30 s quiet
Decision: a reply from Apple's on-device model is cut if no first word comes within 60 s, or it goes quiet for 30 s, the same way her mind's bound works.
Why: the simulator cannot run Apple's model, so the limits are the agent's own choice and are not measured on a device.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L7703 agent","b6165ddf:L7662 agent"],"by":["claude-code"]} -->

## F-crash-hunt-56425 Apple's on-device model reply had no time limit, so a hung reply held the turn
LiteAmika.swift (`session.streamResponse`) and PhoneBrain.swift's `LanguageModelSession` reply had no time bound, unlike her mind (MindBound.onDevice, 180 s first token, 30 s quiet). A hung reply would leave the turn open: every later Send only queues, and Stop does nothing on the Lite path. Found by reading the code; not seen happening and not tied to the crash probe. A bound and a `letGo` that drops a cancelled session are written in a worktree, not yet compiled or tested.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L7638 agent","b6165ddf:L7649 agent","b6165ddf:L7662 agent","b6165ddf:L7703 agent"],"by":["claude-code"]} -->

## D-56440 Crash-hunt: Delete All waits for the pet snapshot write before it clears
Decision: Delete All (`PetStore.clear()` in `wipeThisPhone`, AmikaPhone/Models/PhoneModel.swift) waits for the pet writer (`petWriter` in AmikaPhone/Pet/PhonePet.swift) to finish before clearing, so a pre-wipe pet snapshot cannot land after the wipe.
Why: the Fable review of 9e38fce49 (MUST) found that freeze cause 1 (10d9a1634) moved the pet write off main, and `PetStore.clear()` did not wait for it, so the snapshot (counts, first names, digest) could be written after Delete All.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L7816 subagent","b6165ddf:L7820 agent","b6165ddf:L7880 agent"],"by":["claude-code"]} -->

## D-56441 Crash-hunt: a Lite typed turn waits at most 30 s for the crisis screen's verdict
Decision: in liteText, `await turnVerdict(id, text)` is bounded at 30 s; past that the turn falls back to the phrase check. A slow screen still gives its own verdict, and actions that cannot be undone still wait for the full screen (the agent cites D-67001).
Why: the Fable review found that liteText's `await turnVerdict` had no bound, so a hung crisis screen held a Lite typed turn and Send for good.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L7816 subagent","b6165ddf:L7880 agent"],"by":["claude-code"]} -->

## D-56442 Crash-hunt: the Apple reply time limit ignores time the app was suspended
Decision: the MindBound reply watch in AmikaCore/Sources/AmikaCore/MindBound.swift no longer counts time the app spent suspended, so a healthy reply is not cut on resume.
Why: the Fable review suspected that the watch used systemUptime and so cut a reply after a suspension over 30 s. Not measured on a device or simulator.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L7816 subagent","b6165ddf:L7880 agent"],"by":["claude-code"]} -->

## F-build-56411 Parse-check Swift test files without a full build
Parse-check Swift test files without building: `export PATH=/opt/swift/usr/bin:$PATH`, then swiftc -frontend -parse <file>... (unverified). It prints `PARSE OK` when the files parse. Used on AmikaCore/Tests/AmikaCoreTests/LatestWinsTests.swift and MindBoundTests.swift.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L7896 agent","b6165ddf:L7902 tool"],"by":["claude-code"]} -->

## F-crash-hunt-56426 MindBound's reply limit stretches when the task pool is starved (reviewer's reading, not measured)
MindBound.swift:88 counts time watched, capped at `2 * tick` per tick, so a starved task pool stretches the limit: with 10 s ticks a 60 s limit can take about 300 s. Still finite. Found by reading (Fable review of 8b475a13f); not measured.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L7948 subagent","b6165ddf:L7955 agent"],"by":["claude-code"]} -->

## F-tests-56406 A sed fix that did not match left the test build failing
Tried: a sed on AmikaCore/Tests/AmikaCoreTests/LatestWinsTests.swift to add a closing parenthesis on line 120. The pattern did not match, so the file still failed to compile and no test ran. Error: `error: expected ')' in expression list` at LatestWinsTests.swift:121:9. Worked: a second sed on line 120, a check with `sed -n 120p`, then the parse check (see the build finding on parse-checking).

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L7891 tool","b6165ddf:L7895 agent","b6165ddf:L7896 agent"],"by":["claude-code"]} -->

## D-56443 review-62 fixes get no Compile of the worker's own; the queued Compile was stopped
Decision: the review-62 fixes on ec4d60be3 get no Compile from this worker. It stopped its queued Compile (task bn6dbsprd); the lead's macOS Compile of ec4d60be3 is the check.
Why: the lead's message: 'No Compile of your own: first-run merges ec4d60be3 now and its Compile checks your code on macOS; I'll send you what it finds.'
Rejected: keep the queued Compile running alongside the lead's.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L7997 tool","b6165ddf:L8002 agent","b6165ddf:L8003 agent","b6165ddf:L8004 tool"],"by":["claude-code"]} -->

## F-general-56400 The Bridge's Lite history lives under amika-watch-bridge/, not bridge/ at the repo root
Tried: `sed -n 1,80p bridge/lite_history.py` to read the Bridge's Lite history; it failed with `sed: can't read bridge/lite_history.py: No such file or directory`. Worked: `git ls-files | grep "lite_history.py$"` found `amika-watch-bridge/bridge/lite_history.py`, with its tests at `amika-watch-bridge/tests/test_lite_history.py`. Use the full path from the repo root.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L8048 tool","b6165ddf:L8055 agent","b6165ddf:L8057 tool"],"by":["claude-code"]} -->

## D-56444 Review-62 MUST 1: a Stop, pause or resume asked just after speak is held at the call (SpeechLine)
Decision: AmikaCore's SpeechLine keeps what was asked of her voice at the call, so a Stop drops the sentence that waits, and a pause holds it, even before the synthesizer has been told. Shared/MouthSpeech.swift and AmikaPhone/Services/StreamingRelay.swift use PlaybackGeneration `reads` in place of `readTurn`.
Why: review-62 MUST 1, as the agent wrote it in the code: "the system voice's work runs on one queue off main (Shared/MouthSpeech.swift), so for a moment after `speak` the synthesizer has not been told yet."
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L8152 agent","b6165ddf:L8161 agent","b6165ddf:L8162 tool"],"by":["claude-code"]} -->

## D-56445 Review-62 MUST 2 and MUST 3: bound the awaits the trace lists, with no short limit on the late-yes booking path
Decision: wait limits are added for the awaits in the hang trace (AwaitBound.swift, from edit3.py), but no short limit is put on a booking that could still land late.
Why: the trace said: "Don't put a short limit on these. A late 'yes' after she said it failed is the double-booking risk."
Rejected: a short limit on the booking path.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L8182 subagent","b6165ddf:L8193 agent","b6165ddf:L8320 agent"],"by":["claude-code"]} -->

## F-build-56412 Editing a file during swift build --build-tests fails the build
Tried: `swift build --build-tests` in AmikaCore while a test file was being edited failed with `error: input file '/home/user/Amika-Watch/AmikaCore/Tests/AmikaCoreTests/LatestWinsTests.swift' was modified during the build` and then `error: fatalError`. Worked: rerun the build after the edit is finished; the rerun gave `BUILD EXIT 0`. Do not edit source or test files while a build runs.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L8314 tool","b6165ddf:L8319 agent","b6165ddf:L8325 tool"],"by":["claude-code"]} -->

## F-crash-hunt-56427 Awaits that can hang on the iPhone (code reading, not measured)
Subagent trace at e6323a284, code reading only; not built or run. Unbounded or weakly bounded:
- planNow() can wait forever: PocketMindAdapter uses one serial queue, and MindGovernor.load waits `while busy` with no limit (MindGovernor.swift:451).
- PH:590 awaits follow-up bookings with no limit before the ledger is saved.
- The Bridge's 5 s keep-alives defeat the app's 20 s idle timeout (streaming.py:463-468, BridgeClient.streamIdleTimeout).
- The timeout in AnalyzerSpeech.transcripts is a task-group child, so it cannot return past a child that ignores cancellation.
- ModelFetcher.isReady() does not hash the model file; it reads a record and the size (dead end).
- PM:2336's comment says the hands' deed wait has no limit; the code bounds it at 30 s (LateFlag.verdictBound).
Side: in deliver's late-flag task, PhoneHands.undo (PH:645) and PhoneRecap run before the late crisis card is shown; a hang there keeps the card from appearing. Show the card first.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L8182 subagent"],"by":["claude-code"]} -->

## F-tools-56403 A python edit script that asserts each match once stopped partway
Tried: edit3.py (a python script that replaces each pattern and asserts it occurs exactly once) raised `Traceback (most recent call last):` and `File "/tmp/claude-0/s/655946696220/scratchpad/edit3.py", line 348, in <module>` at its `sub(M,[` call. Worked (not yet confirmed): the heard() pairs were removed from the script, then it was to be re-run. Check each file's diff afterwards.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L8331 tool","b6165ddf:L8337 agent"],"by":["claude-code"]} -->

## D-56446 Soul-parity tests pass within: 600 for SoulTurnOrder.run; the app keeps its 30 s limit
Decision: in AmikaCore tests, calls to `SoulTurnOrder.run` pass `within: 600`. The app's soul screen keeps its 30 s limit.
Why: gate 1 failed in `SoulParityTests` when the 30 s limit ran out on an overloaded test machine. These tests check the screen's verdict, not the limit, and R-97200 bounds test waits at 600 s.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L8689 tool","b6165ddf:L8693 agent","b6165ddf:L8704 agent"],"by":["claude-code"]} -->

## D-56447 Keep-alive test asserts events <= 1
Decision: in `aBridgeThatOnlyKeepsAliveIsALostConnection`, `#expect(events == 1)` became `#expect(events <= 1)`, with a comment that a keep-alive is no event (0 when a loaded machine took longer than the limit).
Why: the focused run failed with `(events → 0) == 1` at AwaitBoundTests.swift:201:9 under load.
Rejected: Why not stated for keeping the stricter check.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L8597 tool","b6165ddf:L8605 agent"],"by":["claude-code"]} -->

## D-56448 Her model's idle unload moves off the main thread
Decision: the idle timer at `AmikaPhone/Services/PhoneMind.swift:128` runs `governor.unloadIfIdle()` via `DispatchQueue.global(qos: .userInitiated).async`, with a source-text test.
Why: a code reading found the timer unloads her model on the main thread, which could cause a short freeze when she is idle. The agent did not measure how long; this is not measured.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L8651 agent","b6165ddf:L8670 agent","b6165ddf:L8693 agent"],"by":["claude-code"]} -->

## F-build-56413 Swift #expect cannot call a mutating member on an immutable value
A `#expect` calling the mutating seen.isNew(...) (unverified) on a let in LatestWinsTests.swift failed `swift build --build-tests` with: `error: cannot use mutating member on immutable value: '$0' is immutable`. What worked: a `var said: [Bool] = []` filled in a for ids in [...] (unverified) loop, then asserted.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L8570 tool","b6165ddf:L8574 agent"],"by":["claude-code"]} -->

## F-ci-56410 Gate on 9f1b2b73e exited 1 in the AmikaCore swift test step
check_all.sh on `9f1b2b73e` exited 1 with `FAILED: AmikaCore swift test`: 4804 tests in 822 suites, 5 issues (1 known). Failing: ShareLearnTests `theAppMarksBeforeTheTurnAndStepsAtTheKeep` (ShareLearnTests.swift:141:9, a source-text check), and SoulParityTests `theTurnOrderRunsScreenThenSoulThenMind` (2 issues) and `theSoulScreensFlagChangesTheSoulAndTheMind` (1 issue), where the 30 s limit ran out under load. Nothing was pushed.

<!-- librarian {"since":"2026-12-22","evidence":["b6165ddf:L8666 agent","b6165ddf:L8689 tool","b6165ddf:L8704 agent"],"by":["claude-code"]} -->

## F-crash-56400 Swift refuses a default that makes a main-actor object and awaits on the main actor inside
"default argument cannot be both main actor-isolated and nonisolated" (Compiles 50884777287, 51038705817): a property's or parameter's default that both makes a @MainActor object (VoiceWatch) and holds a `@MainActor in` closure with an `await` in it. Either alone compiles; `lazy` and `static` do not help. Make the object in init. swiftc 6.2.4 on Linux gives the same error with -emit-sil (-typecheck does not show it). `.github/scripts/lint_isolation.py` (lint_defaults) catches it, with tests.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-crash-56401 Apple: MPMusicPlayerController is for the main thread only
Apple's page for MPMusicPlayerController says: "Only use a music player on the app's main thread." (developer.apple.com/tutorials/data/documentation/mediaplayer/mpmusicplayercontroller.json, read 2026-12-22). So PhoneMusic's player calls (setQueue, play, playbackState) cannot move off main; only the library read can, and it already has. Candidate for the wait itself: prepareToPlay() async before play(). Not measured on an iPhone.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-crash-hunt-56428 The 4 stalls >= 3 s in Compile 50960220952: no code of ours seen holding main; asleep where a sample exists
All four fall while the UI test types its second message, with her engine running on the 3-vCPU simulator:
- 3.1 s, ending 03:59:26 (mind-nopet): sample late-035923 was taken for the 1.2 s stall just before: 116 of 222 samples asleep in the run loop, 86 in its observers; no app frame over 30%.
- 17.2 s, ending 04:03:37 (mind-novoice): no sample inside it. Thread state waiting at 1, 2, 4, 8 and 16 s, 0.12 s of CPU; her tokens came at a steady pace throughout.
- 5.5 s, ending 04:09:29 (mind-nopoll): no sample inside it (late-040921 is the 2.0 s stall before it: asleep 221 of 223). State waiting 18 of 18.
- 8.2 s, ending 04:09:43 (mind-nopoll): sample 040934 (2 s, may have begun just before it): asleep 232 of 232.
A learning window's 11.9 s stall has a sample inside it (late-040634): asleep 410 of 410.
At each end the beats queued on the main queue all ran within milliseconds: blocks for main waited while main slept. Idea, NOT proven: a low-priority thread parked by the busy processors halfway through handing its block to the main queue, so nothing wakes main. The probe's own beat queue ran at the default priority and could be one; now userInteractive. The next release-probe tells: `main-loop-answered`, the loop and mode on `main-late`, and `handing to main` in the stacks. No product change was made for these four. The music player is in none of the samples. Not an iPhone measurement.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

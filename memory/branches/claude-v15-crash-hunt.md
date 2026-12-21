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

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L1964 tool","b6165ddf:L1976 tool","b6165ddf:L1982 agent"],"by":["claude-code"]} -->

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

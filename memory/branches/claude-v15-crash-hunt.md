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

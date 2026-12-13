---
title: Notes from branch claude/v15-watch-real
type: branch-notes
branch: claude/v15-watch-real
---
# Notes from branch `claude/v15-watch-real`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-2000 The Watch's audio session has one owner
Decision: AudioSessionOwner (AmikaCore) counts holds per holder kind; only AudioSessionDriver in AmikaWatch/Services/AudioManager.swift sets the category or activates or deactivates the session. Why: the Watch's 0.5 s idle tick finished Talk and deactivated the session twice a second, and moved the turn's end time each time (docs/COMPANION_NEXT.md problem 1, confirmed in the code). Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["3258b9fc:L117 agent","3258b9fc:L161 agent","3258b9fc:L787 agent"],"by":["claude-code"]} -->

## D-2001 Her reply to the Watch is numbered parts, kept on the iPhone until the Watch confirms
Decision: every talk_reply of a turn is a numbered part (text and voice); the iPhone keeps the turn's parts in ReplyLedger until the Watch confirms its last one; a whole text goes by transferUserInfo once her text is complete. Why: a lowered wrist dropped parts in the reviewed cases (docs/COMPANION_NEXT.md problem 2; 30 of 30 scripted drops end with the whole text). Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["3258b9fc:L191 agent","3258b9fc:L234 agent","3258b9fc:L290 tool"],"by":["claude-code"]} -->

## F-general-2000 test_latency_lab.py pins exact strings of WatchViewModel.swift
amika-watch-bridge/tests/test_latency_lab.py asserts exact Swift source strings, for example 'case .talkStart(' in AmikaWatch/ViewModels/WatchViewModel.swift. Any edit that changes those strings fails check_all's Bridge pytest (run at L740: 2 failed, 3689 passed). Update the pins with the edit, and read the Bridge result line before counting the run as passed.

<!-- librarian {"since":"2026-12-12","evidence":["3258b9fc:L749 tool","3258b9fc:L755 agent","3258b9fc:L760 agent"],"by":["claude-code"]} -->

## F-general-2001 WatchReplyFenceTests gate test lists every connectivity.send line in PhoneServices
Tests/AmikaCoreTests/WatchReplyFenceTests.swift, test everyReplyToTheWatchPassesTheOneGate, fails when a new connectivity.send line appears in AmikaPhone/Services/PhoneServices.swift: 'Expectation failed: (code.contains("connectivity.send(.") → false)'. The fix was to name each allowed line in the test's allowance list, with its reason (round 2 added the resend and whole-text lines, L523).

<!-- librarian {"since":"2026-12-12","evidence":["3258b9fc:L516 tool","3258b9fc:L523 agent"],"by":["claude-code"]} -->

## D-2002 The Watch mic watchdog's clock starts at the engine's start until the mic is live
Decision: before the mic has proved live, the watchdog's clock runs from the engine's start. One zero buffer, or a few, then nothing faults within 1.5 s: all_zero if buffers still come, no_buffers if they stop.
Why: the reviewer's round 34 case (one zero buffer, then nothing) faulted at 2.53 s on the old rule; the test that pins it now gives a worst case of 1.55 s.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["3258b9fc:L2239 agent","3258b9fc:L2244 tool","3258b9fc:L2247 agent","3258b9fc:L2250 agent"],"by":["claude-code"]} -->

## D-2003 The freeze branch stays at the lead's b5d31518; the unpushed merge is parked locally
Decision: origin's claude/v15-watch-real stays at b5d31518 (the lead's freeze). The lead's 0dd4a522 merge stays on the local branch watch-real-merge-0dd4a52 and is not pushed. The device script (da022722) is added to claude/v15-watch-real locally and not pushed.
Why: the lead froze the branch at b5d31518 and said no second merge is needed.
Rejected: a hard reset of the local branch to origin, which the auto-mode check refused (Permission for this action was denied by the Claude Code auto mode classifier).

<!-- librarian {"since":"2026-12-12","evidence":["3258b9fc:L1900 agent","3258b9fc:L1902 tool","3258b9fc:L2047 agent","3258b9fc:L2048 agent","3258b9fc:L2064 agent"],"by":["claude-code"]} -->

## F-build-2000 A trailing closure after acquire(holder) binds to then:, not done:
Compile 47711530579 on da53bf8 failed in the apple job's AmikaPhone/Watch build: a trailing closure after AudioSessionDriver.acquire(holder) was taken as then: because both parameters are optional closures, so the done: closure was never set. Fixed by labelling done: at all four call sites; WatchRealSourceTests now refuses the trailing-closure shape. Fixed in 2a525a7.

<!-- librarian {"since":"2026-12-12","evidence":["3258b9fc:L1665 tool","3258b9fc:L1669 agent","3258b9fc:L1674 agent","3258b9fc:L1712 agent"],"by":["claude-code"]} -->

## F-ci-2000 The KeepMemoryUITests probe is red on the lead's 0dd4a522 and on watch-real's freeze b5d31518
Compile 47713549396 (2a525a7), 47717517358 (lead, 0dd4a522) and 47717584130 (b5d31518) all fail the probe step on AmikaPhoneUITests KeepMemoryUITests testBothSheetsPassTheAuditAtTheLargestSize (phone-memory's test). The error says 'Audit failed to complete in time' and no element matches the identifier keepMemoryChoose. The watch-real code does not touch that screen. Every other step passed in those runs.

<!-- librarian {"since":"2026-12-12","evidence":["3258b9fc:L1753 tool","3258b9fc:L1988 tool","3258b9fc:L1998 tool","3258b9fc:L2001 tool"],"by":["claude-code"]} -->

## D-2004 The crisis card is set on every part of a reply, not only the last
Decision: StreamRelay sends care on every stream part; the Watch's applyReply sets lastCare as soon as the reply's care and any of her text show (40-1). The 'error' field is not copied onto every part; it stays with the whole text and the kept copy.
Why: the lead's 37-1 MUST: a reply cut before its last part showed no card. The lead accepted keeping error off earlier parts because copying it would make each part look like the turn's last.
Rejected: copying error onto every part (offered by the agent as a two-line change if the lead insists).
Why: the Watch reads `error` only on the chunk that stops a turn, and that chunk keeps its own error when resent, so copying `error` onto earlier parts adds no safety.
Why: the stream view already shows the card whenever `lastCare` is set, so the fix goes in the view model rather than the view.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["3258b9fc:L2362 agent","3258b9fc:L2457 agent","3258b9fc:L2484 agent","3258b9fc:L2990 agent","3258b9fc:L3002 agent","3258b9fc:L3023 agent"],"by":["claude-code"]} -->

## D-2005 Second mic watchdog check at the silent limit
Decision: MicWatchdog.checkAfter has firstBufferDeadline + 0.05 and silentLimit + 0.05; the app asks for a verdict at each point. Worst zero-buffer fault is 1.55 s.
Why: with only the first timer the worst case was 1.99 s (the reviewer's 1.5 to 2.0 s); see 'worst 1.99' in the failing test. The side effect is written in KNOWN_ISSUES: a mic whose first sound is after 1.45 s of zeros now faults. Whether a real Watch mic reads exact zero that long: not measured.

<!-- librarian {"since":"2026-12-12","evidence":["3258b9fc:L2519 tool","3258b9fc:L2521 agent","3258b9fc:L2523 tool","3258b9fc:L2535 agent"],"by":["claude-code"]} -->

## D-2006 Siri is started by holding the Digital Crown in the device script
docs/WATCH_CHECK_16.md step 9 starts Siri by pressing and holding the Digital Crown, linking Apple's 'Use Siri on Apple Watch' page; it says holding the side button shows the power sliders instead.
Why: the agent's reading of Apple's search-result summary (page not opened from this container). Not tried on a Watch: not measured.
Why: the lead's item 40-2 asked for Apple's wording on using Siri on a Watch, which is what prompted the step.
Corrected 2026-12-12 by the self-check (L3152, L3146); it said: "Decision: docs/WATCH_CHECK_16.md step 8 starts Siri by pressing and holding the Digital Crown, linking Apple's 'Use Siri on Apple Watch' page; it says holding the side button shows the power sliders instead. Why: the agent's reading of App…"

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["3258b9fc:L3007 agent","3258b9fc:L3010 tool","3258b9fc:L3030 agent","3258b9fc:L3038 agent","3258b9fc:L3152 agent","3258b9fc:L3146 agent"],"by":["claude-code"]} -->

## D-2007 Two empty listens end Voice Chat on the Watch
Decision: WatchViewModel.afterTalkEvent sends talkInput(.heardNothing) on .failed(.didNotHear); the second empty listen in a row ends Voice Chat with one line on screen.
Why: talk-flow asked for it (its TalkModeController.emptyListensToEnd = 2), so one empty listen gets a second chance before Voice Chat ends.

<!-- librarian {"since":"2026-12-12","evidence":["3258b9fc:L2396 agent","3258b9fc:L2402 agent","3258b9fc:L2868 agent","3258b9fc:L2949 agent"],"by":["claude-code"]} -->

## F-ci-2001 A push to a branch cancels its queued Compile run on the earlier sha
Compile 47736480851 on 793cd494 was queued, and its result was 'completed cancelled' after the push of 1e9001d9 landed on the same branch. The lead then dispatched the Compile for 1e9001d9 itself. Do not push to a branch while its Compile is queued unless its result no longer matters.
Unsure (self-check): The note says the cancellation came after the push of 1e9001d9 and that the lead then dispatched that Compile; the transcript shows the cancelled result was read at L3093, before the push at L3109, and that the lead was only asked to dispatch (L3312) with no sign it happened, while the agent itself  The transcript: "run 47736480851 on claude/v15-watch-real @ 793cd49: completed cancelled" (L3093, L3109, L3343).

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["3258b9fc:L2812 tool","3258b9fc:L2943 agent","3258b9fc:L3093 tool","3258b9fc:L3110 tool","3258b9fc:L3109 agent","3258b9fc:L3343 agent"],"by":["claude-code"]} -->

## F-tools-2000 Apple support pages cannot be fetched from this container; WebSearch with an allowed domain works
A web-fetch agent asked to read support.apple.com/en-us/105093 and support.apple.com/en-us/guide/watch/apda1bf1a95b/watchos could not read either page: the container's allowed network domains do not include them. WebSearch with allowed_domains set to support.apple.com returned results with quoted Apple wording, which is what the device script used. Say in any doc that the page was not opened.

<!-- librarian {"since":"2026-12-12","evidence":["3258b9fc:L2554 subagent","3258b9fc:L2542 tool","3258b9fc:L2598 tool","3258b9fc:L3010 tool"],"by":["claude-code"]} -->

## F-tools-2001 git merge refuses while memory/.records.jsonl has local changes
Running git merge with a modified memory/.records.jsonl stopped with: error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl. Please commit your changes or stash them before you merge. Fix that worked: commit memory/ first (git add memory && git commit), then merge.

<!-- librarian {"since":"2026-12-12","evidence":["3258b9fc:L2671 tool","3258b9fc:L2673 agent"],"by":["claude-code"]} -->

## D-2008 Watch voice player reads PCM16 unaligned through PCM16.copyFloats
Decision: AudioManager.swift floatBuffer converts 16-bit PCM with PCM16.copyFloats (AmikaCore/Sources/AmikaCore/PCM16.swift), which reads each sample unaligned.
Why: a Data slice can start at an odd address, and binding its bytes as Int16 assumes an alignment it does not promise (comment in PCM16.swift); the lead asked for a unit test using a made-up Data slice starting at index 1 with an odd length.
Rejected: a new top-level enum PCM16 in PCM16.swift, which redeclares the existing WakeWord.swift type.

<!-- librarian {"since":"2026-12-13","evidence":["3258b9fc:L3462 tool","3258b9fc:L3496 agent","3258b9fc:L3498 agent","3258b9fc:L3511 tool","3258b9fc:L3530 tool"],"by":["claude-code"]} -->

## F-build-2001 PCM16 is already an enum in AmikaCore: extend it, do not redeclare
A new `public enum PCM16` in AmikaCore/Sources/AmikaCore/PCM16.swift failed with `error: invalid redeclaration of 'PCM16'` because AmikaCore/Sources/AmikaCore/WakeWord.swift:424 already declares `public enum PCM16` (data and samples helpers). Fix: write the new helpers as an extension of PCM16 (`extension PCM16` in PCM16.swift); then swift build --build-tests and swift test --filter PCM16 passed (4 tests in 2 suites).

<!-- librarian {"since":"2026-12-13","evidence":["3258b9fc:L3511 tool","3258b9fc:L3515 agent","3258b9fc:L3524 tool","3258b9fc:L3530 tool"],"by":["claude-code"]} -->

## F-voice-2000 VoiceCapture.swift peak reads PCM with bindMemory(to: Int16.self) on possibly sliced Data
AmikaCore/Sources/AmikaCore/VoiceCapture.swift:87 (VoiceActivity.peak(ofPCM16:)) reads Data with raw.bindMemory(to: Int16.self), the same unaligned-read pattern the Watch player had. The watch-real session did not change it (it is not that session's file) and reported it to the lead, who decides.

<!-- librarian {"since":"2026-12-13","evidence":["3258b9fc:L3544 tool","3258b9fc:L3549 agent"],"by":["claude-code"]} -->

## F-build-2002 AmikaCore swift test crashed the process on merge 2e29eda1
Replaces F-build-23607.

F-build-23607: AmikaCore swift test crashed the process on merge 2e29eda1
On the merge of the lead's ce1639ba with crisis-reach (2e29eda1), check_all.sh's AmikaCore swift test step crashed the process, not a failing test: `Fatal glibc error: malloc.c:4376 (_int_malloc): assertion failed: (unsigned long) (size) >= (unsigned long) (nb)` with signal 6. No test was named. Every Python suite passed in the same run. Not yet known whether it repeats; a rerun of swift test alone was started (background task b3ui9hh3z).
Second occurrence (branch claude/v15-watch-real, commit 88f7bc69 gate): the AmikaCore swift test step again ended with 'Exited with unexpected signal code 6' after a Backtrace, with no failing test named. Cause not yet found.

<!-- librarian {"since":"2026-12-13","evidence":["3258b9fc:L3579 tool"],"by":["claude-code"]} -->

## D-2009 Watch audio reads 16-bit PCM unaligned
Decision: AudioManager.floatBuffer reads 16-bit PCM through the new PCM16.copyFloats in AmikaCore, using loadUnaligned, not by binding the Data bytes as Int16.
Why: a Data slice can start at an odd address, so binding its bytes as Int16 assumed an alignment it does not promise (undefined behaviour). No crash from the old read was seen; the fix rests on that rule.
Why: `PCM16.copyFloats` lives in `AmikaCore` so that it can be unit-tested on Linux.
Why: the gate's signal 6 crash was not blamed on the fix. It moved between `HandsNames`, `BrainCare` and `CrisisBackstop` on each run, and it also happened once with the PCM16 tests skipped. Notes F-ci-2600 and F-build-48001 say an incremental build after a merge can crash `swift test` and that a clean build fixes it, so a clean rebuild was done before the gate was restarted.
Why: the push will use `[skip ci]` once the gate passes, because nothing is running on the branch, so pushing will not cancel a macOS job.
Why: `AmikaCore/Sources/AmikaCore/VoiceCapture.swift:87` is left alone because it is not the agent's file. It reads audio the same unsafe way, probably also on slices, and the lead is to be told.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["3258b9fc:L3636 tool","3258b9fc:L3686 agent"],"by":["claude-code"]} -->

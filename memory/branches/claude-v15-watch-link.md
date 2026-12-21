---
title: Notes from branch claude/v15-watch-link
type: branch-notes
branch: claude/v15-watch-link
---
# Notes from branch `claude/v15-watch-link`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-31200 watch-link step 1: each message is acked, retried and never handled twice
Decision: every Watch-iPhone message carries its own id. The sender retries until acked or its window ends, then reports not sent or unknown. The receiver drops a repeat by id but still acks it. ActionOnce runs each approval or job stop once on the iPhone.
Why: the brief's goal, quoted from the step 1 header: "the Watch and the iPhone never lose, double or fake a message." Ideas from WatchLink; no code copied (R-017).
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["9e13c75c:L179 agent","9e13c75c:L227 agent","9e13c75c:L530 agent"],"by":["claude-code"]} -->

## D-31201 watch-link step 2: an approval covers only the card it showed
Decision: the Watch seals the exact content of the card it showed (a hash) into its decision. The iPhone checks the seal against the approval as it is now (ApprovalSeal.check) and refuses a changed card.
Why: the step 2 header, quoted: "an approval covers only what it showed". The idea is from mochi-for-watch (booking authorises the exact confirmed slot).
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["9e13c75c:L391 agent","9e13c75c:L545 agent","9e13c75c:L582 agent"],"by":["claude-code"]} -->

## D-31202 watch-link step 3: every action ends as done, pending, not sent or unknown
Decision: each action ends in one of four outcomes. `unknown` means it may have reached the other side, so it is not resent. The Watch's words for a give-up with unknown are "I'm not sure it went through - check iPhone" (ActionNote.unsure).
Why: the step 3 header, quoted: "`unknown` meaning 'may have reached it: do not resend, look'" (ideas from iphone-cli).
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["9e13c75c:L433 agent","9e13c75c:L674 agent","9e13c75c:L689 agent","9e13c75c:L695 agent"],"by":["claude-code"]} -->

## D-31203 A Home write with no answer is reported as not sure, not as failed
Decision: a Home write that gets no answer before its deadline is reported as possibly done, not as "I couldn't ...".
Why: the agent's finding in the session: "a Home write that timed out says 'I couldn't …' although it may have happened." The test at HomeHandsTests line 680 is updated to match.
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["9e13c75c:L652 agent","9e13c75c:L663 agent","9e13c75c:L667 tool"],"by":["claude-code"]} -->

## F-build-31200 Swift #expect cannot contain a mutating call on a value
Tried: `#expect(!queue.settle(approval.id, result))` and hold.handle(...) (unverified) inside #expect in ApprovalSealTests. Error: `macro expansion #expect:2:6: error: cannot use mutating member on immutable value: '$0' is immutable`.
What worked: bind the call to a let first (`let landed = queue.settle(approval.id, result)`; `#expect(!landed)`). After that, 88 tests in 14 suites passed.

<!-- librarian {"since":"2026-12-20","evidence":["9e13c75c:L571 tool","9e13c75c:L576 agent","9e13c75c:L577 tool"],"missed":["2026-12-21 known_failure"],"by":["claude-code"]} -->

## F-tools-31200 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-2504.

A Bash call that chains a sleep with other commands is sometimes refused. Refused, from another session: `sleep 400; tail -5 <task output file>` returned "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Not every chained sleep is refused: in session 9e13c75c, sleep 240; grep ... (unverified) (L440), sleep 540; grep ... (unverified) (L507) and sleep 500; grep ... (unverified) (L519) all ran and returned output, each with a timeout set. Safe wait: a background Bash until-loop (run_in_background: true), or Read the output file.

<!-- librarian {"since":"2026-12-20","evidence":["9e13c75c:L440 agent","9e13c75c:L507 agent","9e13c75c:L519 agent"],"by":["claude-code"]} -->

## F-tools-31201 A gate in a git worktree needs a copy of the Swift build folder
A check_all run in a fresh git worktree add --detach <dir> <sha> (unverified) has no AmikaCore/.build. Its Swift build then starts from zero (about 5 minutes). AmikaCore/.build was 1.3G. The runner scratchpad/gate_wt.sh copies it (cp -a) and symlinks the bridge .venv. It was run for step 2 as background task bu55xb79w.

<!-- librarian {"since":"2026-12-20","evidence":["9e13c75c:L592 agent","9e13c75c:L600 tool","9e13c75c:L603 agent","9e13c75c:L613 agent"],"by":["claude-code"]} -->

## F-gate-31200 A git worktree gate must build its own AmikaCore/.build
Running check_all.sh in a git worktree with AmikaCore/.build copied from the main tree fails twice over: swift test stops with 'PCH was compiled with module cache path <main tree>' and 'missing required module SwiftShims', and the evals pytest says the amika-phone-turn binary is older than main.swift (the checkout made the sources newer). Give the worktree its own .build (deleted once, then incremental builds in that same worktree path).
Why: watch-link step 2's first gate failed only because of a copied .build

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-ci-31200 Compile 50722381963: core-mac stalled in MotionSpecTests.talkingBlinksFaster
core-mac's 'AmikaCore swift test (watched)' printed SWIFT-TEST-STALLED (no output for 150 s, 461 s into the run) on claude/v15-watch-link @ 9c7c1de. The sample's one test thread was busy in MotionSpecTests.talkingBlinksFaster(seed:) (MotionDirectorTests.swift:118) -> simulate -> MotionDirector.frame -> SpeechLayer.mouth / MotionMouth.blend: a long simulation still running, not a deadlock. The branch changes no Motion code; core-mac passed on its 411dce5 (run 50708735217). Like F-ci-2500, a slow-runner stall.
Why: watch-link step 5/6 Compile failed on a test the branch does not touch

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-31204 watch-link step 4: the Watch reads an unsatisfied network path as unknown, not as no network
Decision: WatchOwnPath.of returns unknown for an unsatisfied path when the Watch's NWPathMonitor cannot read a path (WatchNetworkRule.pathReadable(simulator:)). The Watch app adds no networking of its own, and a test fails if low-level networking code appears in the Watch app.
Why: Apple's TN3135 keeps the Watch's NWPathMonitor at unsatisfied whatever the radios do, so an unsatisfied path says nothing about the iPhone being away.
Rejected: treating every unsatisfied reading as no network (the code's comment says it would wrongly show the iPhone as off).

<!-- librarian {"since":"2026-12-21","evidence":["9e13c75c:L856 agent","9e13c75c:L862 agent","9e13c75c:L914 agent"],"by":["claude-code"]} -->

## D-31205 watch-link step 5: every Watch Talk turn is logged to Amika Lab with no switch needed
Decision: WatchTurnLog records every Watch Talk turn, Lab on or off: time from the end of the recording to her first sound, and whether she answered (numbers only, no words or ids). Two Lab lines, talk_first_sound and talk_answered, were added in the same order to LabCheck, the Bridge's CHECKS and both LabUITests lists. The Watch Lab lists the last 50 turns.
Why: the watch-link brief's step 5 asks for per-turn timing (time to first sound and whether she answered) in Amika Lab.

<!-- librarian {"since":"2026-12-21","evidence":["9e13c75c:L1012 agent","9e13c75c:L1128 agent","9e13c75c:L1140 agent"],"by":["claude-code"]} -->

## D-31206 Compile dispatch counts only runs in progress, not queued ones
Decision: a Compile is dispatched when at most one run is in progress; queued runs do not count (R-2800).
Why: 'the queue keeps refilling, so requiring an empty queue could hold my dispatch forever' (L1524); other branches' Compiles were queued behind one in progress.

<!-- librarian {"since":"2026-12-21","evidence":["9e13c75c:L1503 agent","9e13c75c:L1524 agent","9e13c75c:L1531 agent"],"by":["claude-code"]} -->

## F-gate-31201 A background gate chain with a 7200000 ms timeout was stopped at its 2-hour limit mid-gate
Four full gates chained in one background Bash (gate_chain.sh) ran past its 2-hour limit during step 5's AmikaCore swift test and were stopped. No leftover gate process was found afterwards. Run one full gate per background call (each takes about 40 min on 4 CPUs) and read its log with grep for '^EXIT'.

<!-- librarian {"since":"2026-12-21","evidence":["9e13c75c:L1203 agent","9e13c75c:L1407 agent","9e13c75c:L1408 agent"],"by":["claude-code"]} -->

## D-31207 Watch HIG 6-8 fixes: named Deny, neutral Later, Send/Cancel, screen titles (watch-link step 7)
Decision: On the Watch approval card the X is now a named Deny, with an explicit Approve and a neutral Later. Later calls the existing leaveCard(), which marks the card left-screen: it stays pending and reachable from Needs you. The reply confirmation says Send / Cancel instead of Yes / No. The five main Watch screens (Talk, Digest, the message thread, Look, Settings) get navigation titles from AmikaCore's WatchScreenTitle. Each has a UI test; WatchHIGWordsTests holds the sources to the words on Linux.
Why: The lead's Apple Human Interface Guidelines audit (HIG 6-8), relayed by a cross-session message and checked against the code by the worker before it acted.
Rejected: Not stated.

<!-- librarian {"since":"2026-12-21","evidence":["9e13c75c:L1699 agent","9e13c75c:L1777 agent","9e13c75c:L1908 agent","9e13c75c:L1909 tool","9e13c75c:L1892 tool"],"by":["claude-code"]} -->

## F-build-31201 AmikaCore approval types: ApprovalRisk has only low and high; ApprovalSource has bridge, openamikaCall, openamikaJob
Finding: In AmikaCore, `ApprovalRisk` has only `low` and `high` (no `.medium`); `ApprovalSource` cases are `bridge`, `openamikaCall` (raw `openamika_call`) and `openamikaJob` (raw `openamika_job`), with no `.openClaw`. `ApprovalQueue` is built with ApprovalQueue(pending:) (unverified); it has no replace(with:) (unverified). A Linux test using the wrong names failed with "type 'ApprovalRisk' has no member 'medium'". Fix: use the real names, as WatchHIGWordsTests now does.

<!-- librarian {"since":"2026-12-21","evidence":["9e13c75c:L1886 tool","9e13c75c:L1885 agent","9e13c75c:L1891 agent","9e13c75c:L1892 tool"],"by":["claude-code"]} -->

## F-merge-31200 Merging the lead fails while memory/.records.jsonl has uncommitted changes
Finding: `git merge --no-edit 26b92e056` aborted with "error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl Please commit your changes or stash them before you merge." Fix that worked: commit the notes (`git add memory && git commit`) first, then merge; the merge then completed with no conflicts (891dd10).

<!-- librarian {"since":"2026-12-21","evidence":["9e13c75c:L1747 tool","9e13c75c:L1752 tool"],"by":["claude-code"]} -->

## D-31208 Watch reply status follows the link's reports, not a 20 s timer on the thread screen
Decision: the thread screen's reply status follows the link's events (acked, gave up, still queued). It shows Sending or Queued while the link or the offline queue holds the reply, and 'Not sure it reached iPhone' after a give-up that may have landed. After the iPhone acks a reply, the Watch waits 60 s for reply_result and then says not sure. A reply the link never reported ends as not sure after `linkBackstop` (150 s).
Why: review-60 MUST 1 (a reply can go out twice and the Watch says 'Not sent' too early), as the worker's report says at L2654.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["9e13c75c:L2156 agent","9e13c75c:L2229 agent","9e13c75c:L2239 agent","9e13c75c:L2654 agent"],"by":["claude-code"]} -->

## D-31209 Retry sends the same message id, so the iPhone takes a reply once
Decision: a Watch reply's Retry keeps the original id, so the iPhone's dedupe drops a second copy (one email, tested in WatchReplyLinkTests).
Why: review-60 MUST 1 (double sends); the step-1 dedupe keys on the id (L2654).
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["9e13c75c:L2331 agent","9e13c75c:L2654 agent"],"by":["claude-code"]} -->

## D-31210 Send to iPhone says Sent only in the ack callback
Decision: `sendToPhone` shows 'Sending to iPhone...' with a click; 'Sent to iPhone' and the success haptic appear only in the callback that runs when the iPhone acks. The callers pass the acked callback through sendOrQueue(_, onAcked:) (unverified).
Why: review-60 MUST 3: "Sent to iPhone" and its success haptic show at submit, before any ack (WatchViewModel.swift:1080-1082).
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["9e13c75c:L2043 tool","9e13c75c:L2239 agent","9e13c75c:L2298 tool","9e13c75c:L2654 agent"],"by":["claude-code"]} -->

## D-31211 The iPhone re-acks a repeated Quick Idea without handling it again
Decision: a repeat Quick Idea is acked again at the iPhone's gate (`quick_idea_ack`), and is not handled again. The ack is a message because a Quick Idea comes by transferUserInfo, which has no reply to ack with.
Why: review-60 MUST 2: the first copy's ack can be lost, and the Watch sends the idea again until it hears one (L2261, L2654).
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["9e13c75c:L2261 agent","9e13c75c:L2654 agent"],"by":["claude-code"]} -->

## D-31212 The iPhone's answers wait in WatchOutbox until the Watch acks them
Decision: `action_result`, `reply_result`, `thread_action_result` and `quick_idea_ack` are kept in WatchOutbox until the Watch acks each one; the Watch drops a repeat by its id.
Why: review-60 SHOULD 2, as the worker's report says at L2654.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["9e13c75c:L2395 agent","9e13c75c:L2540 agent","9e13c75c:L2654 agent"],"by":["claude-code"]} -->

## D-31213 An approval the iPhone no longer has reads 'Already handled', not 'Changed since you saw it'
Decision: when the iPhone answers `unknown_approval` (gone since), the Watch says 'Already handled' and does not decide. A card whose content changed still says it changed.
Why: review-60 SHOULD 4, as the worker's report says at L2654.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["9e13c75c:L2436 agent","9e13c75c:L2429 tool","9e13c75c:L2654 agent"],"by":["claude-code"]} -->

## F-tests-31200 A pin test that switches off each call site fails when one line appears at two call sites
Tried: `eachPinFailsWithItsWiringOff` in AmikaCore/Tests/AmikaCoreTests/WatchLinkWiringTests.swift treated each pin as one call site. The line `guard let self, self.requests.gaveUp(ask.id, now: self.now) != nil else { return }` is in both ApprovalCard.swift and the job stop, so the switched-off copy still held it. Error: Expectation failed: !((Self → WatchLinkWiringTests).holds(... (unverified) (3 issues, 'Test run with 253 tests in 35 suites failed'). Worked: a `times` field on the pin (2 for that line) counts the call sites, and the run passed with 272 tests in 45 suites.

<!-- librarian {"since":"2026-12-21","evidence":["9e13c75c:L2502 tool","9e13c75c:L2506 agent"],"by":["claude-code"]} -->

## D-31214 (1) Retry sends a new reply id only after the iPhone itself answered that it did not send the…
Decision: (1) Retry sends a new reply id only after the iPhone itself answered that it did not send the reply (reply_result failed). After "not sure" or a link give-up it keeps the same id, so a copy the iPhone already has is still dropped. Why: review-60 MUST 1, a new id after the iPhone itself said "not sent". (2) The iPhone answers "couldn't check" (not decided, not landed) when its approvals list could not be read, and reads "Already handled" or "gone" only after a read that worked (SparksModel.refresh reports whether it read). Why: review-60 MUST 2, a refresh that failed is never read as "gone". (3) The link gate no longer dedupes Quick Ideas or re-acks them; the iPhone dedupes them after the crisis screen with QuickIdeaArrivals (in memory only), so an idea the screen could not read is screened when the Watch resends it. Why: review-60 MUST 3, the gate already had the id, so the resend was acked unread and lost. Rejected: keeping the gate dedupe and re-acking at the gate (the lead's offered option was to record the id at the gate only once handled, or move Quick Ideas out of the gate and let acceptIdea dedupe).

<!-- librarian {"since":"2026-12-21","evidence":["9e13c75c:L2762 agent","9e13c75c:L2768 agent","9e13c75c:L2778 agent","9e13c75c:L2796 agent","9e13c75c:L2806 agent","9e13c75c:L2844 agent","9e13c75c:L2888 tool"],"by":["claude-code"]} -->

## F-gate-31202 A worktree gate on the watch-link branch runs about 40 min in the background
bash gate_wt.sh <sha> <log> (unverified) (run in the background with a 7200000 ms timeout) ran the full gate on f339577a9: Bridge pytest `4407 passed, 24 skipped, 5 warnings in 490.92s`, then AmikaCore `swift test` `Test run with 4641 tests in 801 suites passed after 408.894 seconds with 1 known issue`, then `ALL PASSED` and `EXIT 0`. The worker polled the log with a 19-iteration loop of `sleep 30` inside a 600000 ms timeout; that poll worked.

<!-- librarian {"since":"2026-12-21","evidence":["9e13c75c:L2849 agent","9e13c75c:L2854 agent","9e13c75c:L2865 tool","9e13c75c:L2880 tool"],"by":["claude-code"]} -->

## F-tests-31201 Watch link wiring pins hold the exact Swift line text; changing a call breaks its pin
After the seal switch got a new argument (`listRead: listRead`), the pin test failed with Expectation failed: (Self → WatchLinkWiringTests).holds((pin.line → "switch ApprovalSeal.check(seal: ask.cardSeal, current: approvals.first { $0.id == ask.approvalId }) {"), ...) (unverified) and `lines.firstIndex { $0.contains(pin.line) } → nil`. Fix: update the pin text in AmikaCore/Tests/AmikaCoreTests/WatchLinkWiringTests.swift to the new call; then 292 tests in 49 suites passed. Any edit to a pinned call must change its pin in the same commit.

<!-- librarian {"since":"2026-12-21","evidence":["9e13c75c:L2818 tool","9e13c75c:L2824 agent","9e13c75c:L2825 tool"],"by":["claude-code"]} -->

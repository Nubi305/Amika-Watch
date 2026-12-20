---
title: Notes from branch claude/v15-batch50
type: branch-notes
branch: claude/v15-batch50
---
# Notes from branch `claude/v15-batch50`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-19300 Soul fix 12 (efb7b431) merges under the last-pattern-round ruling; pet-name ask recall goes to KNOWN_ISSUES, next step t
Fix 12 holds every harm bar: 0 of 20 ordinary and 0 of 30 reported-speech lines refused or cut, crisis care from the soul's screen on 83 of 83 flagged iPhone rows (executed SoulTurnOrder), held-out adds 41 of 41, every fixture refusal kept, 0 port disagreements, gate ALL PASSED on a trial merge into batch50. Fresh add recall misses its bar: 7 of 20 (previous fresh set 10 of 20). Under the ruling the branch merges once it merges batch50 (PhoneModel.swift share-notes withhold vs repair/snapshots, test_soul.py: union) and KNOWN_ISSUES gains an add-recall line. No more surface-pattern rounds; the model screen (D-601) is the next step for recall.
Why: Reviewer abdc8e6 re-review, 2026-12-19; lead's ruling on fix 11

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-83500 Review verdicts for remind-me and live-3d: both NOT YET
Decision: both branches go back to their workers with their MUSTs; neither merges yet. remind-me (b01d4e6, notes-only tip 8dccfc4): 3 MUSTs (rewritePending withdraws, D-3703 switch missing, leave-time ignores care). live-3d (09d1ef7, notes tip 3702bf6): 3 MUSTs (Live3DImport try? tune, VRMModelCheck byteOffset and caps, DEBUG clip loading her model) plus the spring-tuner gate-cost change.
Why: the reviewer's gate runs passed (exit 0, 3,700 and 3,724 Swift tests), but the code findings above are real and the reviewer found no traps in the VRM import.
Rejected: merging on the green gate alone (the findings are not covered by the gate).

<!-- librarian {"since":"2026-12-19","evidence":["c60f4510:L470 agent"],"by":["claude-code"]} -->

## F-build-83500 Swift is not on this box in session c60f4510
In session c60f4510 (2026-12-19) `swift --version` printed `/bin/bash: line 1: swift: command not found`, and the agent found no Swift at /opt/swift. What worked: download the Swift 6.2.4 tarball and its .sig from download.swift.org (ubuntu2404 release), import the key from https://www.swift.org/keys/all-keys.asc into a scratchpad GNUPGHOME, verify (gpg: Good signature from "Swift 6.x Release Signing Key" (unverified), primary fingerprint 52BB 7E3D E28A 71BE 22EC 05FF EF80 A866 B47A 981F), extract to the scratchpad (sw/tc), and set check_all.sh's SWIFT to that path. `swift --version` then printed Swift version 6.2.4 (swift-6.2.4-RELEASE).

<!-- librarian {"since":"2026-12-19","evidence":["c60f4510:L52 tool","c60f4510:L80 agent","c60f4510:L85 agent","c60f4510:L86 tool","c60f4510:L106 tool"],"by":["claude-code"]} -->

## F-build-83501 live-3d springcheck gate step takes 336.6 s
`cd tools/live3d/springcheck && swift test` (11 tests in 3 suites, including the full VRoid-sample tune and byte comparison) passed after 336.611 seconds on Linux. The rest-shard ci.yml step is 15 minutes max. Too slow for every local gate; the reviewer suggests keeping only TestHumanoid tune (about 2 s) plus the measure tests locally.

<!-- librarian {"since":"2026-12-19","evidence":["c60f4510:L453 tool","c60f4510:L470 agent"],"by":["claude-code"]} -->

## F-ci-83500 A copy of check_all.sh run from outside the repo fails with exit 2
check_all.sh sets ROOT="$(cd "$(dirname "$0")/../.." && pwd)". A copy with a changed SWIFT path, kept in the scratchpad, resolved ROOT wrongly and printed The Bridge venv lacks packages. Run: cd amika-watch-bridge && .venv/bin/pip install ... (unverified) then EXIT 2 (both trial worktrees). What worked: copy the script to `.github/scripts/check_all_local.sh` inside each worktree and run it from the worktree root; both gates then ran to EXIT 0.

<!-- librarian {"since":"2026-12-19","evidence":["c60f4510:L132 tool","c60f4510:L139 tool","c60f4510:L146 tool","c60f4510:L150 agent","c60f4510:L453 tool"],"by":["claude-code"]} -->

## F-ci-83501 Compile results for remind-me and live-3d at review time
claude/v15-remind-me e5d4eb7: Compile 50457856334 failed one test, NeedsYouUITests.testTheListShowsOneOfEachKindAndPassesTheAudit (audit exit 65; `Dynamic Type font sizes are partially unsupported` on label 'Done'). Fixed in 4769d07. b01d4e6: Compile 50462459456 apple job green, probe 6 of 6 passed (NeedsYouUITests 3, PhoneHandsUITests 3), core-mac still in_progress when read. claude/v15-live-3d 278c6a1: Compile 50460761050 core-mac and apple green; Live3DUITests testHerPlaceholderLoadsAndDrawsIn3DOnHome passed (40.756 s) and testRecordsHerIdlingThenTalkingAsFrames passed (41.849 s) on simulator 364BE462-64FB-4DF8-8207-68405537E436.

<!-- librarian {"since":"2026-12-19","evidence":["c60f4510:L157 agent","c60f4510:L291 tool","c60f4510:L299 tool","c60f4510:L304 tool","c60f4510:L313 tool"],"by":["claude-code"]} -->

## F-review-83500 VRM import review: 3 MUSTs and no traps
Fuzz on Linux: 0 traps and 0 hangs over about 204k mutations (check + VRMKit load + 20 updates), 50k image-header iterations and 103,560 crafted inputs. MUSTs: (a) AmikaPhone/Live3D/Live3DImport.swift:131 `try? SpringTuner.tune` keeps any file VRMKit cannot load and says 'Her model is in'; only .noSprings should keep it untuned. (b) AmikaCore/Sources/AmikaCore/Live3D/VRMModelCheck.swift:157,170: an invalid accessor/sparse byteOffset reads as 0 and passes (crafted accOffset=-1); VRMKit 0.12.0 throws on it. (c) No caps on images (2,000 4096x4096 PNGs passed), instanced triangles (5,000 instances passed) or accessors with no bufferView. Also: meta.name of 7 MB passed unchecked; the DEBUG Live3DClip should load the placeholder explicitly. Not tested: Darwin JSONSerialization depth/duplicate keys, RealityKit rendering, iPhone memory.

<!-- librarian {"since":"2026-12-19","evidence":["c60f4510:L412 subagent","c60f4510:L423 tool","c60f4510:L470 agent"],"by":["claude-code"]} -->

## F-review-83501 remind-me: rewrite can withdraw a pending reminder; leave-time ignores care
PhoneHands.rewritePending() re-books each pending reminder through notify() at a care episode start and on a Lock Screen switch change. If iOS does not answer within bookWait, notify calls removePendingNotificationRequests with the original reminder's own id; the result is ignored and the ledger keeps the reminder, so it never rings while the list says it is booked. Also: Settings switch for item 4 (D-3703) is not in b01d4e6; PhoneLeaveTime.refresh and LeaveTime.plan have no care-hold or care-episode check.

<!-- librarian {"since":"2026-12-19","evidence":["c60f4510:L470 agent"],"by":["claude-code"]} -->

## F-merge-83500 Merging claude/v15-remind-me into the lead: three documentation-list conflicts, resolved as a union
A trial merge of claude/v15-remind-me at 13fa726 into origin/claude/epic-brown-wgr4lg (d25cda8f9) conflicts in CHANGELOG.md, docs/KNOWN_ISSUES.md and docs/compile/REQUEST.md. All three are documentation lists, resolved by keeping the lead's lines then the branch's. The full gate on the trial merge passed (exit 0): AmikaCore swift test 3805 tests in 683 suites passed in 185.2 s with 1 known issue; Bridge 4314 passed; amika-brain 5675 passed; scripts 694 passed. The trial worktree was removed afterwards.

<!-- librarian {"since":"2026-12-19","evidence":["c60f4510:L507 tool","c60f4510:L512 tool","c60f4510:L520 agent","c60f4510:L522 tool","c60f4510:L525 agent","c60f4510:L656 tool","c60f4510:L664 agent"],"by":["claude-code"]} -->

## F-review-83502 remind-me round 2 review at 13fa726: NOT YET, 3 MUSTs
Reviewed claude/v15-remind-me at 13fa726 (worker session c60f4510). Fixed from round 1: a rewrite never deletes the reminder set (ReminderRewrite books under rewriteNotificationId and removes the old id only after iOS confirms; cancel removes both ids); the D-3703 errands-ask switch (HowItWent.enabled, key amika.remindMe.asksHowItWent, on by default; off takes back a booked ask); leave nudges held in care (PhoneProactive.careBegan). Open MUSTs: (1) persistent follow-ups ("Still waiting: " + her original line) are not rewritten in PhoneHands.rewritePending, so old words stay after a care episode or the hide-words switch; (2) PhoneServices.outboxFlush empties the Watch outbox before send, so an entry is lost if sendMessage fails; it must be kept until acked; (3) PhoneProactive.admit records before booking, so speaks-first and recap never release on failure. SHOULDs: a speaks-first .wait(until:) verdict is dropped, not booked at until; SpeaksFirstPlan.dailyCap and the gate budget are two counters; the four earlier SHOULDs were not taken. Not measured: Live Activity, Lock Screen App Intents, widget, AlarmKit urgent, Watch outbox on devices, background refresh, HealthKit source names.

<!-- librarian {"since":"2026-12-19","evidence":["c60f4510:L678 agent","c60f4510:L674 tool","c60f4510:L669 tool","c60f4510:L672 agent","c60f4510:L557 agent","c60f4510:L568 agent","c60f4510:L578 agent","c60f4510:L590 agent"],"by":["claude-code"]} -->

## D-83501 Crisis probes for place reminders are written as unmerged test files in a probe worktree
Decision: the crisis-first check for place reminders is run as made-up texts with a fixed clock, in a separate worktree at 013ce3c, as an uncommitted test file.
Why: the reviewer must not change the worker's branch; the probe run answers whether a flagged turn books or rings nothing.

<!-- librarian {"since":"2026-12-19","evidence":["c60f4510:L796 agent","c60f4510:L797 agent"],"by":["claude-code"]} -->

## F-ci-83502 Trial-merge gate can run from a detached worktree with a copied check_all script
Tried: a trial merge of a branch into origin/claude/epic-brown-wgr4lg in a detached worktree (`git worktree add -q --detach`), then the gate run from a copy: sed "s#^SWIFT=.*#SWIFT=<toolchain>#" .github/scripts/check_all.sh > .github/scripts/check_all_local.sh (unverified), with `amika-watch-bridge/.venv` symlinked to the main checkout's. Result: the trial merge was clean (rc=0); the gate was started in the background (ID bi44gt7du), its result not yet read. Used so the lead checkout is not touched.

<!-- librarian {"since":"2026-12-19","evidence":["c60f4510:L724 agent","c60f4510:L728 agent","c60f4510:L730 tool"],"by":["claude-code"]} -->

## F-crisis-83500 Crisis backstop does not flag 'suicide bridge' alone
'remind me to call Jo when I get to suicide bridge' is not flagged by the crisis backstop (backstop=false) and goes on to a Maps lookup. The backstop's suicide patterns (CrisisBackstop.swift) only cover phrases like 'suicide squad', 'suicide plan', 'my suicide'. This predates branch claude/v15-place-remind. Whether a place clause naming a suicide place should get the care card is for the crisis-reach owner to decide.

<!-- librarian {"since":"2026-12-19","evidence":["c60f4510:L847 tool","c60f4510:L876 tool"],"by":["claude-code"]} -->

## F-phone-83500 Place-remind branch 013ce3c reviewed: MERGE; open SHOULDs and unmeasured device items
Review of claude/v15-place-remind at 013ce3c: MERGE. Trial merge into origin/claude/epic-brown-wgr4lg had no conflicts; full gate exit 0 (Swift 3,741 tests in 671 suites, 1 known issue; Bridge pytest 4,333 passed, 24 skipped; evals pytest 411 passed); Compile 50519972485 green (apple, core-mac). Open SHOULDs: `start()` in AmikaPhone/Services/PhonePlaceReminders.swift returns early when no reminders are saved, before checking the switch, so with the switch off and old iOS conditions left, launch does not stop them; Maps place names (AmikaCore HandsPlaces.swift:152) are not run through the crisis backstop, so 'Kill Myself Cafe' is read back as 'You're at Kill Myself Cafe'. Not measured on a device: iOS provisional 'Always' from never-asked; whether iOS always sends a starting state after arming; the Precise-for-now prompt.

<!-- librarian {"since":"2026-12-19","evidence":["c60f4510:L902 tool","c60f4510:L916 agent","c60f4510:L920 agent","c60f4510:L888 tool","c60f4510:L874 tool"],"by":["claude-code"]} -->

## D-83502 Remind-me ruling D-66001: one budget of unprompted lines
Decision: One budget: 2 unprompted lines a local day. Recaps the person switched on themselves don't use it, but still obey quiet hours, care and Keep her words off. A `.wait(until:)` verdict is booked at until.
Why: not stated beyond the lead's ruling.

<!-- librarian {"since":"2026-12-19","evidence":["c60f4510:L930 tool"],"by":["claude-code"]} -->

## F-build-83502 Trial-merge gate: check_all_local.sh and the AmikaCore Swift step
A trial merge is gated in a detached worktree (`git worktree add -q --detach`), with `.github/scripts/check_all_local.sh` (a copy of check_all.sh with SWIFT set to the local toolchain by sed). The Python steps passed. The gate run in background was stopped at the 30-minute background limit (F-tools-3001) during the AmikaCore `swift test` step; that step run alone gave 3823 tests in 685 suites, 1 known issue, exit 0, in about 178 s.

<!-- librarian {"since":"2026-12-19","evidence":["c60f4510:L947 agent","c60f4510:L1025 tool","c60f4510:L1036 agent","c60f4510:L1080 tool","c60f4510:L1088 agent"],"by":["claude-code"]} -->

## F-ci-83503 Remind-me Compile 50523507808 red on the iPhone app (non-Sendable capture)
Compile 50523507808 on claude/v15-remind-me at 3332c91: core-mac passed, apple failed in the AmikaPhone build step with `AmikaPhone/Services/PhoneProactive.swift:61:47: error: capture of 'request' with non-Sendable type 'UNNotificationRequest' in a '@Sendable' closure`. The worker's fix af54c60 (`nonisolated(unsafe) let handed = request`) was pushed with [skip ci], so it is unchecked until a Compile runs on it. The Linux gate does not compile these Swift files (see F-build-28903).

<!-- librarian {"since":"2026-12-19","evidence":["c60f4510:L1051 tool","c60f4510:L1093 tool","c60f4510:L1099 tool"],"by":["claude-code"]} -->

## D-83503 Review of claude/v15-live-3d at 3304a73 (merge d05c6c2): NOT YET
Decision: NOT YET. Two MUSTs. (1) In a care turn a reply tagged `[face:happy]` or `[face:surprised]` shows that face at 0.7 while she talks: AmikaCore/Sources/AmikaCore/Motion/MotionDirector.swift:176 sets the face from the tag with no care check, while the tone-cue path at line 169 is guarded. Fix: skip a tagged happy or surprised in care at line 176 and add a test that runs a care turn with each tag. (2) tools/live3d/VRM1_Constraint_Twist_Sample.vrm is a credited third-party pixiv model ((c) 2022 pixiv Inc.), not a made-up test model; it is used by the springcheck tests and bundled in the iPhone Debug build. It is not the private likeness (D-009). The user rules whether it may stay.
Why: The full gate on the trial merge passed (exit 0), but probes found the care-turn face hole and the third-party model is in the repo, which the gate does not cover.
Rejected: merging on the green gate alone.

<!-- librarian {"since":"2026-12-20","evidence":["c60f4510:L1296 tool","c60f4510:L1325 tool","c60f4510:L1341 agent","c60f4510:L1344 agent"],"by":["claude-code"]} -->

## F-live-3d-83500 SpeechPlanner.kokoro traps on Int overflow when Kokoro durations are huge
`durations.reduce(0) { $0 + max(0, $1) }` at AmikaCore/Sources/AmikaCore/Motion/MotionLipSync.swift:73 traps with 'Swift runtime failure: arithmetic overflow' for durations [Int.max, Int.max, 1, 1] (reproduced by a reviewer probe; the probe passes with [1 << 40, 1 << 40, 1, 1]). Also an infinite audioSeconds gives a plan that ends at inf (MotionLipSync.swift:74,96), and NaN gives a NaN end; an isFinite check would fix both. Needs absurd Kokoro output, not measured on real output.

<!-- librarian {"since":"2026-12-20","evidence":["c60f4510:L1279 tool","c60f4510:L1286 tool","c60f4510:L1295 agent","c60f4510:L1296 tool"],"by":["claude-code"]} -->

## F-tools-83500 Full gate on a trial-merge worktree needs a local check_all copy
To gate a branch merged into the lead in a throwaway worktree: symlink amika-watch-bridge/.venv into the worktree, write .github/scripts/check_all_local.sh from check_all.sh with its SWIFT= line pointed at the local toolchain (sed "s#^SWIFT=.*#...#"), and run it in the background with output to a log ending in an EXIT line. Live-3d run: 3,834 Swift tests in 687 suites passed; Bridge pytest 453 s; springcheck 82.7 s. Remove the worktree and the .venv symlink afterwards.

<!-- librarian {"since":"2026-12-20","evidence":["c60f4510:L1147 agent","c60f4510:L1302 tool","c60f4510:L1325 tool","c60f4510:L1332 agent"],"by":["claude-code"]} -->

## D-83504 Live-3D review-52 verdict at 0988c82: NOT YET until the mid-reply care smile is fixed
Decision: claude/v15-live-3d at 0988c82 stays NOT YET. Three of four MUSTs are fixed (tagged happy/surprised off in care; beats, nods and reactions off in care; streamed crisis care event sets the hold at once via `StreamingRelay.swift:395`). Compile 50588711173 and the trial-merge gate are green. The open MUST: a happy or surprised tone cue begun before a mid-reply care hold keeps her smiling for about 2.4 s. Fix: end a showing happy or surprised emote when care starts; add a test that turns care on mid-reply and expects happy back to 0 within one blend time.
Why: probe at 11 s to 13.5 s showed 0.7 smile during care (L1441). Gate passing does not cover it.
Rejected: merging on the green gate alone.

**Superseded 2026-12-20:** Its open MUST (happy tone held about 2.4 s after a mid-reply care hold) is fixed at 79dc23c; the NOT YET verdict no long

<!-- librarian {"since":"2026-12-20","updated":"2026-12-20","evidence":["c60f4510:L1473 agent","c60f4510:L1476 agent","c60f4510:L1441 tool"],"by":["claude-code"]} -->

## F-crisis-83501 Crisis audit 2026-12-20 hole 13: partly fixed, not closed
Audit: origin/claude/v15-crisis-late:docs/research/CRISIS_AUDIT_2026-12-20.md. A streamed turn's crisis care event used to set the care hold only at the stream's end. Fixed in code: `StreamRelay.takeCareHold()` returns true once for a crisis event (not for a medical note), and `StreamingRelay.swift:395` calls `SpeaksFirstPhone.turnRead(.flagged)` at once, which refreshes `AliveCareSource` (read by `Live3DStage.swift:227`). Not closed: the mid-reply tone smile (see the live-3d verdict). Not measured: that nothing double-counts; a streamed crisis turn now calls turnRead(.flagged) twice (`StreamingRelay.swift:395` and `PhoneModel.swift:1559`), recorded with counted false.

<!-- librarian {"since":"2026-12-20","evidence":["c60f4510:L1391 tool","c60f4510:L1402 tool","c60f4510:L1476 agent"],"by":["claude-code"]} -->

## F-live-3d-83501 Live-3D review-52 at 0988c82: care-face probes; one smile carries into a mid-reply care hold
Probes (made-up lines, fixed seed, throwaway worktree on origin/claude/v15-live-3d at 01d334a). With care on from the start, a `[face:happy]` tag, the tag plus the stage tone cue, and `[face:surprised]` all stay at 0; without care the tag shows 0.7. Mid-reply: a happy tone cue at 10 s then care from 11 s kept happy at 0.7 from 11.5 s to 13.0 s, and at 0.01 from 13.5 s. The tag alone eased out; the smile came from the tone cue. Cause: MotionDirector acted on a tone cue only when it changed (line 175), and an emote already showing kept running through emote.update (line 181). CareCalmTest turned care on at the start, so it did not cover this case.
Resolved at 79dc23c: care clears every expression source within 0.12 s and no tone starts while care holds (CareCalmTests 11/11). Re-probe at 9314949: highest emotion 0 from 11.12 s for every case. When care lifts, the only one-frame jumps are blinks, which close fast by design; no emotion snaps back.

<!-- librarian {"since":"2026-12-20","updated":"2026-12-20","evidence":["c60f4510:L1430 tool","c60f4510:L1441 tool","c60f4510:L1445 agent","c60f4510:L1446 agent","c60f4510:L1476 agent","c60f4510:L1531 tool","c60f4510:L1542 tool","c60f4510:L1548 tool"],"by":["claude-code"]} -->

## F-live-3d-83502 TestRig.vrm is the generated replacement for pixiv's sample and regenerates byte for byte
On origin/claude/v15-live-3d, `tools/live3d/TestRig.vrm` (commit ad59cad) replaces `tools/live3d/VRM1_Constraint_Twist_Sample.vrm`, a credited third-party pixiv model (c 2022 pixiv Inc.) that was used by the springcheck tests and the Debug build. The pixiv file is gone from the tree but stays in git history (added 6b0412a). TestRig names this project as author, has no images, 7 springs and 18 expressions. Regenerating with python3 -I tools/live3d/make_test_humanoid.py --rig <out> (unverified) gives an identical file (cmp).

<!-- librarian {"since":"2026-12-20","evidence":["c60f4510:L1406 agent","c60f4510:L1417 tool","c60f4510:L1421 tool"],"by":["claude-code"]} -->

## F-merge-83501 Trial merge of claude/v15-live-3d into the lead: one conflict in docs/compile/REQUEST.md
Merging origin/claude/v15-live-3d into origin/claude/epic-brown-wgr4lg in a detached worktree conflicted only in docs/compile/REQUEST.md. Resolved by keeping both sides' lines (the regex script removed the markers). The full gate then ran from a local copy of check_all.sh with SWIFT pointed at a local toolchain, and passed: exit 0; Swift 4006 tests in 713 suites (1 known issue); springcheck 19 tests in 6 suites. Worktrees removed afterward.

<!-- librarian {"since":"2026-12-20","evidence":["c60f4510:L1380 tool","c60f4510:L1383 agent","c60f4510:L1387 agent","c60f4510:L1460 tool","c60f4510:L1473 agent"],"by":["claude-code"]} -->

## D-83505 Review of claude/v15-live-3d at 9314949 (code 79dc23c): MERGE
Decision: MERGE. Care arriving mid-reply clears every expression source (tagged face, tone cue, reaction, idle smile) to 0 within `careClear` (0.12 s), and no tone starts while care holds. Hole 13 is closed on the probes.
Why: re-probe with care from 11 s: highest emotion 0 from 11.12 s for the happy tone plus tag (was 0.7 until about 13.4 s before the fix). Trial merge into 55521d8 gate exit 0 (Swift 4101 tests in 724 suites, 1 known issue; springcheck 19; Python all passed). Compile 50602618026 at 79dc23c green.
Open SHOULDs, not blocking: MotionLipSync.swift:73 traps on Int overflow summing Kokoro durations; MotionLipSync.swift:74,96 take a non-finite audioSeconds; a streamed crisis turn calls turnRead(.flagged) twice (not measured); the pixiv sample stays in git history (user rules, D-009).

<!-- librarian {"since":"2026-12-20","evidence":["c60f4510:L1576 agent","c60f4510:L1531 tool","c60f4510:L1542 tool","c60f4510:L1548 tool","c60f4510:L1558 tool","c60f4510:L1569 tool"],"by":["claude-code"]} -->

## F-merge-83502 Trial merge of claude/v15-live-3d into the lead: project.yml and docs/compile/REQUEST.md conflict
Trial merge into origin/claude/epic-brown-wgr4lg (55521d8) conflicts in `project.yml` and `docs/compile/REQUEST.md`. In project.yml the lead adds `AmikaWatch/Models/SileroVAD.mlpackage` and the branch adds `tools/live3d/TestHumanoid.vrm`, `tools/live3d/TestRig.vrm` and `tools/live3d/TestRig_tuning.json` at the same spot. Resolved in the trial by keeping both sides; project.yml parses with yaml.safe_load. The Linux gate does not build the Xcode project, so the merged project.yml is not compiled yet.

<!-- librarian {"since":"2026-12-20","evidence":["c60f4510:L1503 tool","c60f4510:L1514 tool"],"by":["claude-code"]} -->

## F-tools-83501 Trial-merge gate needs a local check_all copy and the bridge venv symlinked
To run the full gate on a trial-merge worktree: copy .github/scripts/check_all.sh to check_all_local.sh with the SWIFT= line replaced by the local toolchain path (sed), and symlink `amika-watch-bridge/.venv` from the main checkout into the worktree. Run it in the background; it ran exit 0 on the live-3d trial merge (about 25 minutes).

<!-- librarian {"since":"2026-12-20","evidence":["c60f4510:L1512 agent","c60f4510:L1517 agent","c60f4510:L1558 tool","c60f4510:L1569 tool"],"by":["claude-code"]} -->

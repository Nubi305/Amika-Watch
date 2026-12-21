---
title: Notes from branch claude/v15-alive-phone
type: branch-notes
branch: claude/v15-alive-phone
---
# Notes from branch `claude/v15-alive-phone`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-41700 alive-phone: Home's wander runs in both layouts; full body stays off by default; UI tests at rest unless -AmikaWander
alive-phone step 1 (d90e38d): HomeWander moves her along her band in the full-body layout (below her words) and the bust layout (behind the words over her lower part); no band when her words sit beside her or at the accessibility text sizes. FullBodySwitch.defaultOn stays false. Existing UI tests keep her at rest unless they pass -AmikaWander. Rejected: flipping the full-body default in this step.
Why: Turning the full body on by default would move PhoneHomeUITests' bust layout checks; that default is the lead's and the

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-41701 alive-phone: the greeting on open is an answer, not an unprompted line
alive-phone step 2 (c0e4eba): OpenGreeting spends none of the proactive budget (D-27809). It is held by the care episode, quiet hours, a running turn and a 20-minute gap after her last greeting or the last Chat line. Her mind writes the line through its raw model stream on the aside chain, so nothing goes to her memory or history. The line is cleaned and phrase-screened; otherwise a rule-built line is used. Speaking is skipped under -AmikaUITest.
Why: The brief: opening the app counts as the person's prompt.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-41702 alive-phone: walk clip, own_head and the 512-file cap taken from desk-life; its Mac window code left out
Decision: take only the walk clip, `own_head` and the 512-file cap from origin/claude/v15-desk-life into claude/v15-alive-phone (step 1); leave desk-life's Mac window code out.
Why: the phone's Home wander needs the walk clip and its supporting pieces; the agent's stated reason at L155: "Pulling only the walk-clip pieces from desk-life (the `walk` clip, `own_head`, the 512-file cap); its Mac window code stays out."

<!-- librarian {"since":"2026-12-21","evidence":["81242ab8:L155 agent","81242ab8:L169 agent","81242ab8:L739 agent","81242ab8:L745 agent"],"by":["claude-code"]} -->

## F-build-41700 AmikaCore full swift test on this Linux PC: 4350 tests, about 373 s
On this Linux PC, `PATH=/opt/swift/usr/bin:$PATH swift test` in AmikaCore/ ran 4350 tests in 774 suites and passed after 372.753 seconds with one known issue (alive-phone step 1, d90e38d). The full check_all.sh gate ran about 30 minutes in a detached worktree.

<!-- librarian {"since":"2026-12-21","evidence":["81242ab8:L756 tool","81242ab8:L763 agent","81242ab8:L770 agent"],"by":["claude-code"]} -->

## F-ci-41700 Compile runs from several branches queue at once; a new Compile can wait behind five
On 2026-12-21, Compile runs from several claude/v15-* branches were queued or in progress together: 4 at L829 and 6 at L841. Compile 50729899916 on claude/v15-alive-phone at b53ea6b was queued behind five other runs at L857. The wait loop for at most one running Compile timed out with 4 and then 6 active, and the push went ahead anyway.

<!-- librarian {"since":"2026-12-21","evidence":["81242ab8:L829 tool","81242ab8:L841 tool","81242ab8:L848 tool","81242ab8:L857 tool"],"by":["claude-code"]} -->

## D-41703 Float's Picture-in-Picture window shares Amika's wander code from AmikaCore
Decision: float calls the same wander code as Home, which lives in AmikaCore with no UIKit and nothing inside a view. Its API: `HomeWander(seed:start:)`, then `frame(at:conditions:)` each frame, returning `WanderFrame` (x position, facing, walk phase, step phase, mirror flag for the walk clip). `WanderConditions` holds Reduce Motion, Low Power, a hot phone, a care episode, whether she is listening, thinking or talking, and the hour. The drawn body steps through `BodyPose.stepping(phase:)`. Idle life, gestures and sleepiness stay in `AliveDirector`, which gained `walking` (loops the walk clip) and `look(x:y:at:)`; the greeting wave goes through `director.cue(.greeting, at:)`. Without the full-body art pack the head-and-shoulders figure glides along its band.
Why: the lead asked for float to reuse the same motion code (lead message relayed at L924-L926); the worker answered it at L977.

<!-- librarian {"since":"2026-12-21","evidence":["81242ab8:L926 tool","81242ab8:L977 agent"],"by":["claude-code"]} -->

## F-build-41701 springcheck (live3d) can fail with WholeNumber not in scope after a lead merge
After merging lead 26b92e056 into claude/v15-alive-phone (merge 2ead62547), `bash .github/scripts/check_all.sh` run in a detached worktree (gate1) ended EXIT 1 at `FAILED: live3d springcheck`. The errors were `error: cannot find 'WholeNumber' in scope` at AmikaCore/Sources/AmikaCore/MorningDay.swift:61:56 and Recap.swift:223:60, 223:92 and 226:25. The symbol is defined in AmikaCore/Sources/AmikaCore/WholeNumber.swift. The Swift phase of that gate passed (4427 tests in 783 suites, 1 known issue) before springcheck failed. Cause not yet found: the springcheck package (tools/live3d/springcheck, last changed in 3c47f9255) may not include WholeNumber.swift among its sources.

<!-- librarian {"since":"2026-12-21","evidence":["81242ab8:L1003 tool","81242ab8:L1006 tool","81242ab8:L1011 tool"],"by":["claude-code"]} -->

## F-merge-41700 Lead's docs/compile/REQUEST.md merge conflict: keep both sides
Merging lead 26b92e056 into claude/v15-alive-phone conflicted only in docs/compile/REQUEST.md, a list where each branch adds its own line. Both sides were kept (the lead's line first, then the branch's line) with a small Python rewrite of the conflict block, then `git add`. The other lead changes (AmikaCore BodyClip.swift, AmikaPhone/AmikaPhoneApp.swift, AmikaPhone/Models/PhoneModel.swift) merged without conflict.

<!-- librarian {"since":"2026-12-21","evidence":["81242ab8:L945 tool","81242ab8:L955 tool","81242ab8:L960 agent"],"by":["claude-code"]} -->

## R-41700 Crash lint must stay at 0 on alive-phone code
The lead's crash lint `.github/scripts/lint_crash.py` is now in the gate and must stay at 0 on the worker's code. The lead's words (26b92e056): "Its crash lint (`.github/scripts/lint_crash.py`) is now in the gate and must stay at 0 on your code."

<!-- librarian {"since":"2026-12-21","evidence":["81242ab8:L926 tool"],"by":["claude-code"]} -->

## D-41704 A long press on her keeps hold-to-talk and also brings her close
alive-phone step 4: Home's long press on her does both: AliveCue.touch(.hold) (TouchReply comeClose while held, HomeWander.callHome) and, where hold-to-talk is on, model.wiring.talkTapped(). A called walk home finishes even while she is busy (the talk makes her busy). A tap is new: smile, then wave, taking turns. Care: every touch is calm (eyes only).
Why: Home's long press already started a talk (hold-to-talk); the brief's 'long press: she comes close' is added to it rather

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-41705 Step 3 split: in-app call done on alive-phone; closed-app face waits on everywhere
alive-phone step 3: with the app open, a speaks-first line or a reminder that rings (AttentionCall.calls, from Notifications' willPresent) makes her walk to the front, come close and wave for 4 s (TouchReply .call, PhoneAttention) while Home's bubble shows the filed line. The closed-app notification with her face is left for when the lead merges claude/v15-everywhere into this branch.
Why: everywhere (PhoneHerMessages, PhoneSurfaces) is not merged into claude/v15-alive-phone and the brief says use its API, d

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-alive-phone-41700 The 'she's alive' journey is AliveJourneyUITests; crash-storm's stability.yml must list it
AmikaPhoneUITests/AliveJourneyUITests.testShesAlive reads only what a Release build shows (no DEBUG probe) and prints STORM-ALIVE <step> ok|FAIL <s> lines. crash-storm's stability.yml (on claude/v15-crash-storm, not this branch) runs only classes it names with -only-testing; it needs -only-testing:AmikaPhoneUITests/AliveJourneyUITests added by crash-storm or the lead.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-41706 Step 5 art card: rule and wording live in AmikaCore
Decision: the card's rule and wording are in AmikaCore/ArtCard.swift; the view is AmikaPhone/Views/HomeArtCard.swift.
Why: so Linux tests the rule (ArtCardTests 3 pass).

<!-- librarian {"since":"2026-12-21","evidence":["81242ab8:L1376 agent","81242ab8:L1382 agent"],"by":["claude-code"]} -->

## D-41707 Step 6 frame budget: wander asks 30 a second on a walk, once a second at home
Decision: the wander view asks where she is 30 times a second only while she is out on a walk, and once a second while she is home (`HomeWander.frameInterval`). Clip frames decode through AliveClipCache (64 MB cap, already present).
Why: the brief's step 6 'cheap and safe' (the agent's reading, L1498).

<!-- librarian {"since":"2026-12-21","evidence":["81242ab8:L1498 agent","81242ab8:L1523 agent"],"by":["claude-code"]} -->

## D-41708 Openers: her recent openers are kept on the phone and told to her mind
Decision: OpenerStore keeps the last 40 openers under `amika.openers` on the phone. Her mind is told her last five, and a repeat within 3 days gets a rule-built line (`OpenGreeting.fallbacks`). `amika.openers` is kept out of DeleteAll.keptKeys so Delete All sweeps it.
Why: Delete All sweeps every UserDefaults key outside keptKeys (L1663).

<!-- librarian {"since":"2026-12-21","evidence":["81242ab8:L1649 agent","81242ab8:L1663 agent","81242ab8:L1729 agent","81242ab8:L1763 agent"],"by":["claude-code"]} -->

## D-41709 One dial sets the proactive budget (steal sweep #9)
Decision: Quiet, Balanced or Proactive (ProactiveDial) sets the proactive gate's one budget and per-topic cooldown. There is no second budget. Default is balanced (the test expects it). Quiet is a cap of 2 a day. The Balanced and Proactive numbers are in ProactiveDial.swift and were not checked here.
Why: D-27809 in memory/branches/claude-v15-batch52.md says the daily budget becomes the person's setting.
Rejected: a second budget beside the gate's.

<!-- librarian {"since":"2026-12-21","evidence":["81242ab8:L1804 tool","81242ab8:L1858 agent","81242ab8:L1889 agent"],"by":["claude-code"]} -->

## F-build-41702 Swift Testing #expect message must be a Comment; interpolate a string literal
#expect(..., told) (unverified) with a String variable fails: `cannot convert value of type 'String' to expected argument type 'Comment?'`. Fix: write the message as a string literal with interpolation, `"\(told)"`.

<!-- librarian {"since":"2026-12-21","evidence":["81242ab8:L1706 tool","81242ab8:L1715 agent"],"by":["claude-code"]} -->

## F-ci-41701 ci_summary.py takes --run, not a bare run id
Passing the run id bare fails: `python3 .github/scripts/ci_summary.py 50729899916` gives `ci_summary.py: error: unrecognized arguments: 50729899916`. Use `python3 .github/scripts/ci_summary.py --run 50729899916`.

<!-- librarian {"since":"2026-12-21","evidence":["81242ab8:L1913 tool","81242ab8:L1918 tool"],"by":["claude-code"]} -->

## F-ci-41702 HomeWanderUITests read home x once and failed on Compile
Compile 50729899916 apple: testSheWalksOutAndComesBackHome failed: `("201.00000000000003") is not equal to ("156.83333333333334") +/- ("1.0") - she is not home again (pack false)`. The test read home's midX once while she could already be walking. Fix: poll until the wander probe reads `idle 0.00`, bounded at 600 s (`homeMidX`), in HomeWanderUITests and the other alive UI tests.

<!-- librarian {"since":"2026-12-21","evidence":["81242ab8:L1928 tool","81242ab8:L1948 agent","81242ab8:L1955 agent"],"by":["claude-code"]} -->

## F-tests-41700 Proactive gate release does not uncount a committed line; settings fixtures need the full key set
`release` only undoes a reservation; a line already committed stays counted, so a test that releases it expecting the budget to free up fails. A `{}` settings JSON is not a valid saved AmikaSettings; build the saved fixture from `AmikaSettings()` with the dial key removed.

<!-- librarian {"since":"2026-12-21","evidence":["81242ab8:L1965 agent","81242ab8:L1966 agent"],"by":["claude-code"]} -->

## D-41710 Steal #8 drives feed only the open greeting; speaks-first lines get no drives here
Drives (AmikaCore/Drives.swift) give OpenGreeting.instruction one DriveFact as facts (drive, level, why, time of day), never an action. Held in care and the check-in window, within 2 h of a chat, within 4 h of the last given drive; missing waits 6 h away; capped, never worse for absence. Speaks-first could take DriveFact.note later; that is its owner's call.
Why: The open greeting is alive-phone's own prompt; speaks-first's notes and booking belong to speaks-first, and changing the

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-41711 Steal #19 HerBehaviour is a checked spec, not a runtime controller; calm leads to home or talking
HerBehaviour lists allowed next states; HerBehaviourTests drives the real parts through six made-up hours and finds no refused change. Nothing in the app consults it at run time. Steal #4 keeps MOTION_SPEC's 1-4 min fidget pace instead of the source's 8 s rotation.
Why: The parts (HomeWander, TouchReply) already hold their own rules; a runtime controller would duplicate them. Care ends on

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-gate-41700 check_all's springcheck fails 'cannot find X in scope' after new AmikaCore files in a reused worktree; clean its .build
In a reused gate worktree, tools/live3d/springcheck's incremental build does not pick up new AmikaCore source files (gate 3: WholeNumber; gate 7: DriveFact, DayPose). rm -rf tools/live3d/springcheck/.build and rerun: 19/19 passed both times. Not a code failure.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-ui-tests-41700 A DEBUG probe Text that reads a static inside body goes stale while the view's inputs stay equal; pass the value in
HomeWanderProbe read AliveTouchProbe (a static) in body; in care her walk input never changed, so SwiftUI skipped the body and the probe read none 0 for 600 s (Compiles 50766469509, 50782303153). Passing the line in as an input each TimelineView tick fixed it (50809686770: 9/9). Also: in care her face's TimelineView is paused, so no frame answers a touch; the calm answer is recorded where the touch arrives.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

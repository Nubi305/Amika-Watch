---
title: Notes from branch claude/v15-review-64
type: branch-notes
branch: claude/v15-review-64
---
# Notes from branch `claude/v15-review-64`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-78300 Review-64 trial-merges the alive branches and runs their gates in scratch worktrees, not on the branches
Decision: the review of claude/v15-alive-phone and claude/v15-watch-alive merges each onto lead be1084391 in its own git worktree under the session scratchpad, and runs the full gate there. Nothing is committed or pushed to the branches.
Why: the review-64 brief is read-only: "Commit nothing, push nothing, save no notes."

<!-- librarian {"since":"2026-12-21","evidence":["8071e180:L33 tool","8071e180:L48 agent"],"by":["claude-code"]} -->

## F-ci-78300 check_all's app-file parse step runs on nothing when origin/claude/epic-brown-wgr4lg is not fetched
In a scratch worktree the gate's "app files parse" step diffs against `origin/claude/epic-brown-wgr4lg`. That ref was not fetched, so git printed `fatal: bad revision 'origin/claude/epic-brown-wgr4lg'`, the step parsed no files, and the gate still printed ALL PASSED. Workaround used: parse the changed app files by hand, e.g. /opt/swift/usr/bin/swiftc -parse <file> (unverified) over git diff --name-only <base> HEAD -- "*.swift" (unverified) (both trees: 19 and 13 files, 0 errors).

<!-- librarian {"since":"2026-12-21","evidence":["8071e180:L252 agent","8071e180:L253 tool","8071e180:L366 tool","8071e180:L375 agent","8071e180:L376 tool"],"by":["claude-code"]} -->

## F-ci-78301 Earlier alive-phone Compile runs were red on the in-care UI tests; 18d80484b is green
Compile 50782303153 (087e0010a) failed HomeAttentionUITests testInCareHerCallIsCalm and HomeTouchUITests testATapInCareIsCalm. Compile 50766469509 (7873ec17d) also failed HomeArtCardUITests testTheCardShowsWithoutAPackOnceAndNotNowEndsIt, HomeAttentionUITests testSheComesToTheFrontWavesAndSaysIt and HomeWanderUITests testSheWalksOutAndComesBackHome. Compile 50809686770 on 18d80484b is green on apple, core-mac and release-probe (apple 50 min, core-mac 17 min).

<!-- librarian {"since":"2026-12-21","evidence":["8071e180:L195 tool","8071e180:L215 tool","8071e180:L235 tool"],"by":["claude-code"]} -->

## F-merge-78300 Trial-merging the alive branches into lead be1084391 conflicts in two files
Merging origin/claude/v15-alive-phone or origin/claude/v15-watch-alive into be1084391 conflicts in docs/compile/REQUEST.md (both sides add lines at the same place) and memory/branches/claude-v15-batch52.md. In the scratch merge, `git checkout --ours` on the batch52 file and deleting the conflict marker lines from REQUEST.md (keeping both sides) resolved both; the gate then ran on the merged tree.

<!-- librarian {"since":"2026-12-21","evidence":["8071e180:L50 tool","8071e180:L59 tool","8071e180:L64 agent"],"by":["claude-code"]} -->

## F-tests-78300 Full AmikaCore swift test in the gate takes about 650 s; counts on the two alive merges
On the Linux gate, AmikaCore's `swift test` took about 657 s with 4629 tests in 804 suites (claude/v15-alive-phone merge) and 656 s with 4628 tests in 799 suites (claude/v15-watch-alive merge), each passed with 1 known issue. live3d springcheck took about 137 s. Both gates ended ALL PASSED, exit 0.

<!-- librarian {"since":"2026-12-21","evidence":["8071e180:L409 tool","8071e180:L458 tool"],"by":["claude-code"]} -->

## F-tests-78301 Guard-off checks: a JSON list of text swaps applied to a scratch tree breaks tests when a guard is removed
Method: a script (mutate.py) reads a JSON list of {id, file, old, new} and replaces `old` with `new` only when `old` occurs exactly once; it prints "NOT applied" otherwise. Run in the alive-phone scratch tree, the first batch of 22 guards (A1 to A25 minus some) reported 19 applied guards each failing at least one test (the run failed with 3725 issues). The three guards retested later (A4, A9, A20) were run with a second batch (B2, B5, B22, B26, B27); that run failed 113 tests in 13 suites with 11038 issues. Which test caught each guard is not recorded for those three.

<!-- librarian {"since":"2026-12-21","evidence":["8071e180:L415 agent","8071e180:L419 tool","8071e180:L424 tool","8071e180:L434 agent","8071e180:L435 agent","8071e180:L439 tool"],"by":["claude-code"]} -->

## F-ci-78302 Reading UI test results from a Compile run
The release-probe job logs 'no release probe asked' unless `docs/compile/REQUEST.md` has a `release-probe` line. The UI test results are in the apple job's log: gh api repos/nubi305/amika-watch/actions/jobs/<id>/logs (unverified), lines Test Case ... passed (unverified) or `failed`. Job ids come from gh api repos/nubi305/amika-watch/actions/runs/<run>/jobs (unverified).

<!-- librarian {"since":"2026-12-22","evidence":["8071e180:L662 tool","8071e180:L667 agent","8071e180:L672 tool","8071e180:L676 agent","8071e180:L681 tool"],"by":["claude-code"]} -->

## F-merge-78301 Merging worker branches into the lead conflicts in docs/compile/REQUEST.md every time
Merging `claude/v15-alive-phone` and `claude/v15-watch-alive` into lead `claude/epic-brown-wgr4lg` at fb84ea9 stopped on a content conflict in `docs/compile/REQUEST.md`; the other files merged cleanly. The scratch merges were resolved by keeping both sides of the conflict markers and committing locally.

<!-- librarian {"since":"2026-12-22","evidence":["8071e180:L552 tool","8071e180:L561 agent","8071e180:L568 agent","8071e180:L700 tool"],"by":["claude-code"]} -->

## F-review-78300 Review 64 first pass and re-check: both alive branches NOT YET, then fixes green
First pass on the lead at be1084391 (scratch trial merges, full gate exit 0 on each: alive-phone 4629 tests, watch-alive 4628). Both NOT YET. alive-phone MUSTs: greeting, wander, wave and come-close read the care hold (`careHold`) rather than the care episode (`careEpisode`) at `AmikaPhone/Interaction/PhoneOpenGreeting.swift:52,63,73` and `AmikaPhone/AmikaPhoneApp.swift:36,38`; `Shared/AliveAvatar.swift:346` answerTouch keeps smiling on care frames after a late flag. watch-alive MUSTs: the re-sent quick_idea drop above, and no Compile on the head. Guards with no failing test: the greeting eventWord screen, drives away minimum, and body walk clip `!care`. Re-check on lead fb84ea9: fix commits bf301a9 (Compile 50905312289 success) and 236979633 (Compile 50907478916 success). Not measured: real iPhone or Watch, VoiceOver, largest Dynamic Type, battery, frame rate.

<!-- librarian {"since":"2026-12-22","evidence":["8071e180:L520 agent","8071e180:L550 agent","8071e180:L552 tool","8071e180:L590 agent","8071e180:L594 tool","8071e180:L650 agent","8071e180:L667 agent"],"by":["claude-code"]} -->

## F-tools-78300 Project hooks do not run in a session started in a scratch worktree
A session started in a scratch worktree (`/tmp/claude-0/s/397092506203/scratchpad/wt-watch-alive`) gets no brief or focus from context-librarian at compaction: 'no hook of this project has run for this Claude Code session'. Hooks run only when a session starts in the project folder. `node .context-librarian/cli.mjs search <words>` and `show <ID>` still work there.

<!-- librarian {"since":"2026-12-22","evidence":["8071e180:L608 agent","8071e180:L610 tool"],"by":["claude-code"]} -->

## F-watch-78300 Quick idea is exempt from the link gate's repeat drop
`LinkPolicy.dedupedAtGate` in `AmikaCore/Sources/AmikaCore/WatchLink.swift:43` returns isAcked(type:) && type != "quick_idea" (unverified), so a re-sent `quick_idea` is not dropped as a repeat. Before the fix, a re-sent idea was dropped for 26 h at `AmikaPhone/Services/PhoneServices.swift:451`, so it was never screened, kept or acked.

<!-- librarian {"since":"2026-12-22","evidence":["8071e180:L593 tool","8071e180:L599 tool","8071e180:L590 agent"],"by":["claude-code"]} -->

## F-ci-78303 pip-audit fails every trial merge with the lead: pillow 13.0.0 CVE-2026-137940
pip-audit -r requirements.txt (unverified) in amika-watch-bridge/ reports "Found 1 known vulnerability in 1 package": `pillow` 13.0.0, CVE-2026-137940. It fails the full gate (EXIT 1) on trial merges of the review-64 branches into lead `fb84ea9c9` and of the step 3 branch into `f5eca981d`. Neither branch touches requirements.txt; every other gate step passed. The pin belongs to the lead and is not fixed in the transcript.

<!-- librarian {"since":"2026-12-22","evidence":["8071e180:L731 tool","8071e180:L735 tool","8071e180:L740 tool","8071e180:L798 tool"],"by":["claude-code"]} -->

## F-ci-78304 Read a Compile's job, not its run conclusion: run 50992992223 said failure, its apple job passed
Compile run 50992992223 on head 78d0a5c reports conclusion `failure` because core-mac was cancelled. Its apple job 157427706280 succeeded, and its log (`gh api repos/nubi305/amika-watch/actions/jobs/157427706280/logs`) shows the wrist UI tests passing: WristTalkUITests testATalkAskedFromOutsideOpensTheTalkScreenListening and testWordsThatMayHaveArrivedAreNotSaidToBeUnsent, WristTapUITests testHerLineWithHerFace and testTheCheckInShowsOnlyItsFixedLine. The log's WATCH-FIT lines give the Talk and Retry button frames on the 40 mm Watch.

<!-- librarian {"since":"2026-12-22","evidence":["8071e180:L961 agent","8071e180:L966 tool","8071e180:L970 agent","8071e180:L971 tool"],"by":["claude-code"]} -->

## F-ci-78305 Compile 50992992223 on 78d0a5c28: overall failure, apple job's Watch tests passed, release-probe proved nothing
Run 50992992223 ran on 78d0a5c28 (not 5788645db). Its overall result is failure because core-mac was cancelled. release-probe says success but every real step was skipped ('not asked'), so it proves nothing. The apple job is real: five 'Test Case … passed' lines (WristTalkUITests x3, WristTapUITests x2) on a 162x197 window (the 40 mm Watch). No Compile was run on 0fd132d6c or the trial merge.

<!-- librarian {"since":"2026-12-22","evidence":["8071e180:L1077 agent"],"by":["claude-code"]} -->

## F-tests-78302 Guard-flip mutation: flip guards one at a time when several together mask failures
Flipping 15 step 3 guards together with python3 mutate.py . mut3.json <G> (unverified) in a scratch worktree showed only some failures; flipping six of them singly (G4, G6, G9, G11, G14, G15) with `swift test --filter 'TalkUplink|WristTalk|TalkLinkLost|WatchScreens|TalkMachine'` attributed each to its test. A git checkout of AmikaCore resets the tree between flips. The resend round cap in `due` has no failing test.

<!-- librarian {"since":"2026-12-22","evidence":["8071e180:L1066 agent","8071e180:L1072 tool"],"by":["claude-code"]} -->

## F-watch-78301 Watch-alive step 3 review at 0fd132d6c: NOT YET for a crisis-care regression
Reviewed 0fd132d6c against lead f5eca981d. Trial merge clean except docs/compile/REQUEST.md; full gate ALL PASSED (4,898 AmikaCore tests, 1 known issue; springcheck 19); crash lint 0. MUST: `startListening` sets `lastCare = nil` (AmikaWatch/ViewModels/WatchViewModel.swift:294) and after 5 min idle also clears late-flag and flagged-idea care (:286). With the iPhone away, a flagged reply's helplines disappear when Talk is tapped, and the screen says 'Not sent'; they cannot come back without the link. Fix: keep care until a reply to the new turn arrives, or restore it on linkLost. Read from code, not run on a Watch. Other behaviour (resend, not-sure, mic stop on lost link) held up in review.

<!-- librarian {"since":"2026-12-22","evidence":["8071e180:L1077 agent"],"by":["claude-code"]} -->

## F-merge-78302 Merging claude/v15-watch-alive into claude/v15-batch52 would delete 18 brief files
`docs/briefs/` on `claude/v15-batch52` (4bc24cf) has 18 brief files (bar-fix, care-after, freeze-root, her-3d, her-morning, her-sense, inject-guard, inject-redteam, motion-audit, motion-clips, one-look, release-gate, release-qa, review-68, voice-motion, watch-alone, watch-mind, week-sim). Branch `claude/v15-watch-alive` (9e1e9c6) no longer has them (its diff vs f5eca98 drops them). The 18 are absent from the lead `f5eca981d` and from the merge base, so a merge into the lead itself does not delete them; a merge into batch52 would. Found by the review-64 re-check of watch-alive.

<!-- librarian {"since":"2026-12-22","evidence":["8071e180:L1152 agent","8071e180:L1163 tool","8071e180:L1168 agent"],"by":["claude-code"]} -->

## F-tools-78301 Swift toolchain is not on the default PATH; use /opt/swift/usr/bin
`swift` on the default PATH fails with `/bin/bash: line 1: swift: command not found` (F-tools-55). Working form: `PATH=/opt/swift/usr/bin:$PATH swift test` (run inside AmikaCore/). Also /opt/swift/usr/bin/swiftc -parse <file> (unverified) checks syntax of a single Swift file (0 errors counts as a parse pass only, not a compile). Full AmikaCore test takes about 530 s.

<!-- librarian {"since":"2026-12-22","evidence":["8071e180:L1200 agent","8071e180:L1268 tool","8071e180:L1287 agent"],"by":["claude-code"]} -->

## F-watch-78302 Watch crisis card: app-side wiring never compiled on macOS at 9e1e9c6
Review-64 (watch-alive step 3, `claude/v15-watch-alive` at `9e1e9c6`, lead f5eca981d) moved every Watch card clear into one rule, WristCard.after (AmikaCore/Sources/AmikaCore/WristCard.swift). AmikaCore tests pass (4,920 tests, exit 0, trial merge). Not yet proven: WristCardStore.swift, the Close button, the Talk layout with a card and the two new UI tests in WristTalkUITests have never compiled or run on macOS. Errand screen still has its own card with no Close (WristErrandWatch.swift:349); relaunch loses the harm-to-others category (WristCard.swift:36); a bare boolean is saved on disk (WristCard.swift:63). Verdict NOT YET until a green Compile with WristTalkUITests on that head.

<!-- librarian {"since":"2026-12-22","evidence":["8071e180:L1337 agent","8071e180:L1287 agent","8071e180:L1293 agent"],"by":["claude-code"]} -->

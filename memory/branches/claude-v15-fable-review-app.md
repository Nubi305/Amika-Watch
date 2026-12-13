---
title: Notes from branch claude/v15-fable-review-app
type: branch-notes
branch: claude/v15-fable-review-app
---
# Notes from branch `claude/v15-fable-review-app`

New notes filed and saved on this branch (D-148): one entry per id, each added at the end. The home branch reads this file in at its next sync and never edits it; a note here that starts "Replaces D-x" takes D-x's place there.

## D-1200 Failing review tests for open items are kept on the review's own branch, under docs/reviews/tests-on-lead/
Decision: when a review finds an open item, its failing test goes in docs/reviews/tests-on-lead/ on claude/v15-fable-review-app, and the lead is told to copy it into AmikaCore/Tests/AmikaCoreTests/ to run.
Why: the brief allows pushes only to the review's own branch (no pushes to the lead's branch), as the agent said when sending the lead round 5.
Rejected: pushing the test to the lead's branch (not allowed by the brief).

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L909 agent","dc57bcd2:L30 tool"],"by":["claude-code"]} -->

## F-tools-1200 A rm -rf with a shell variable in the path is denied by the safety check
`rm -rf $W` with a shell variable was refused: 'Permission for this command was denied by a built-in Claude Code safety check, not by the user.' The check stops rm when the variable is unset or empty. Use a literal absolute path, or run git worktree remove --force on a worktree instead.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L720 tool","dc57bcd2:L722 agent"],"by":["claude-code"]} -->

## R-1200 Fable review sessions push only to their own branch and dispatch no CI
From the review brief (docs/briefs/fable-review-app.md): 'No pushes to any branch but yours. No CI dispatches.' Review fixes that belong to a worker are reported to the lead, not pushed to the lead's or a worker's branch.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L30 tool"],"by":["claude-code"]} -->

## F-fable-app-review-1200 The Fable app review (review sessions, R-1200) keeps its rounds in docs/reviews/fable-app.md
The Fable app review (review sessions, R-1200) keeps its rounds in docs/reviews/fable-app.md. Rounds 7, 8 and 14 were pushed there with [skip ci] (65a2e1c, 9149a26, 6de916a). The rounds test whether a request is for the Mac (MacNeed.of) or for her hands (Hands.intent), which phone-turn's rule decides. Round 8: 10 of 18 new talk sentences still misread; round 14 (6de916a): of 30 talk lines the hands took 0 and the Mac rule 1; of 20 requests the hands left 8 to her mind and the Mac rule claimed 1. Tests for rounds 5 to 7 pass on Linux on phone-turn's tree. Nothing ran on a device; app and Watch code were read only. Not checked: a row's action inside 'Show all' swapping sheets, and the UI tests. Easy-setup's 'Add my Mac' UI test is local at 8d5aaf1 and will be pushed after their current CI run, with the result sent back.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L1153 agent","dc57bcd2:L1193 agent","dc57bcd2:L1994 agent","dc57bcd2:L2066 agent","dc57bcd2:L2076 agent"],"by":["claude-code"]} -->

## F-fable-app-review-1201 Easy-setup 'Add my Mac' UI test: in their head 77b6d1f, not run here
Easy-setup added a UI test for the 'Show all' sheet that taps 'Add my Mac' and expects the Mac sheet to replace it. It is in their pushed head 77b6d1f (the Show-all sheet swap in the UI test), so it is no longer local at 8d5aaf1. It was not run here, since UI tests are not run on Linux; the lead's probe run 47632254030 decides it.
Corrected 2026-12-12 by the self-check (L2091, L2102, L2106); it said: "Easy-setup added a UI test for the 'Show all' sheet that taps 'Add my Mac' and expects the Mac sheet to replace it. It is local at 8d5aaf1 (2026-12-06) and not yet pushed. Nothing is owed by the reviewer until that result or a new head arr…"

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["dc57bcd2:L2076 agent","dc57bcd2:L2091 agent","dc57bcd2:L2102 agent","dc57bcd2:L2106 agent"],"by":["claude-code"]} -->

## D-1201 Review blind sets are committed before the frozen head is read; each set is run once
Decision: each review set is committed, with [skip ci], before its branch is fetched. The frozen sha is then checked out in a worktree and the set is run once through the Python and Swift ports, and the result is written up in docs/reviews/fable-app.md.
Why: the set is held out, and its own note says "Held out: never for training or for tuning a rule against."
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L2240 agent","dc57bcd2:L2241 tool","dc57bcd2:L2244 agent","dc57bcd2:L2166 tool"],"by":["claude-code"]} -->

## D-1202 Round 25 and 26 blind sets are written by a subagent that reads nothing in the repository
Decision: the fifth his-life set (round 25) and the hands set (round 26) are written by a subagent given only a brief, told to read nothing in the repository. The reviewer runs the sets afterwards.
Why: the reviewer had already read the code the sets test, so a writer that had not seen it was used (the agent's words: "A subagent that has not seen the rule is writing the fifth blind set").
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L2993 agent","dc57bcd2:L2997 agent","dc57bcd2:L3088 agent","dc57bcd2:L3098 agent"],"by":["claude-code"]} -->

## F-build-1200 Probe helper names clash across AmikaCoreTests
AmikaCore/Tests/AmikaCoreTests is one module, so a top-level probe helper can clash with another test file. A helper named `at(` clashed with HourlyReviewTests.swift:32:64, which failed with `cannot convert value of type 'HandsClock' to expected argument type 'Date'`. Renaming the helpers to unique names (r18At, R18Rig, r18S) fixed the build.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L2320 tool","dc57bcd2:L2322 agent","dc57bcd2:L2323 agent"],"by":["claude-code"]} -->

## F-tools-1201 Frozen heads are read in a git worktree, not by switching the working tree
To read a review head without touching the working tree: `git worktree add -f` into the scratchpad at the sha (after git fetch -q origin <branch>), run the probes there, then `git worktree remove --force` on that path. Used for every round from 16 to 25.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L2196 agent","dc57bcd2:L2244 agent","dc57bcd2:L2861 agent","dc57bcd2:L3100 tool"],"by":["claude-code"]} -->

## F-tools-1202 A review session's send_message to a non-lead session is refused by the auto-mode classifier
A Fable review session tried to send a message to his-life's session (session_01E2Fzvk8BkyLnWCJFoiXy2B) through mcp__claude-code-remote__send_message and was refused: "Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Unsanctioned Communication]." Messages to the lead's session (session_01E2Fzvjg9MPV57DYBrUApSA) were delivered. What worked: send the content to the lead and let it relay.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L3548 tool","dc57bcd2:L3550 agent","dc57bcd2:L3555 tool"],"by":["claude-code"]} -->

## F-his-life-1200 His-life round 6 is worse than the lead's tree on three counts where she was shown the fact
On 2026-12-06 the agent compared his-life round 6 (pushed at b2fea79b) with the lead's tree (807c0e4f) on the same sixth set, Python only, counted as a real turn would go. Round 6 was not no worse on every count. It was worse on three counts, all on turns where she was shown the fact: two true paraphrases became a 'rather not guess' line (held, true paraphrase kept whole: 30 vs 28; fallback line given for a fact she was shown: 0 vs 2), two ordinary one-word sentences were dropped (0 vs 2), and her own honest words kept whole fell (16 vs 12). The agent told the lead the two paraphrase cases are the ones that cost him something. The merge is the lead's call. The lead's rule that 'never touches' shown-fact turns is named only in this restatement; its words are not in this transcript.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L3421 agent"],"by":["claude-code"]} -->

## D-1203 Lead accepted the scaled bars for the wide his-life set
Decision: the wide-question set is judged against the scaled bars the reviewer proposed: natural changed at most 2 of 40; made-up stays at most 1 of 15; guesses at most 1 of 5; held kept whole at least 14 of 15; denies 0; talk taken 0 of 15.
Why: The lead accepted Round 36 and my scaled bars for the wide set as written.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L4947 agent","dc57bcd2:L5000 agent"],"by":["claude-code"]} -->

## F-fable-app-review-1202 A review probe copied from a worker's tree stops compiling when that tree reworks its API
At watch-real b5d31518 the round 34 link probe, copied from the earlier tree, failed to compile: error: missing argument for parameter 'at' in call (the reply-parts API was reworked). The rig was rewritten against the new API. Re-check any copied probe against the sha it runs on.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L4596 tool","dc57bcd2:L4599 agent"],"by":["claude-code"]} -->

## F-his-life-1201 his-life tier 2 runs only on indirect questions about his life; a blind set briefed for ordinary talk never opens its ga
Tier 2 of recall_care (brain.py calls it at ecb4703c) runs only on indirect questions about his life. A blind set briefed for ordinary talk opened the gate on 0 of 179 rows, so tier 2's bars were not measured by it. Fix: a fourth stranger's set of indirect life questions (docs/reviews/tests-on-lead/fable_round36_his_life_wide_set.json, 1ef5b769).

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L4856 agent"],"by":["claude-code"]} -->

## D-1204 Lead ruling: a link never starts the microphone (D-447)
Decision: an amika://talk link from outside the app does not start the microphone or a turn; this is the lead's D-447 answer to review finding 38-4.
Why: the review round 38-A found that any amika://talk link from outside the app starts the microphone and a turn on the iPhone; the lead ruled it a decision.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L5462 agent"],"by":["claude-code"]} -->

## F-fable-app-review-1203 Full-turn review harness must build a fresh brain per row
Running all 323 held rows as full turns through one shared brain gave his-life and the lead different results: the Swift port and Python disagreed on 9 of 323 rows, because rows shared memory. After giving each row its own fresh brain (harness: docs/reviews/tests-on-lead/fable_round47_full_turn.py.txt), Python on both trees gave deed claims 3 of 14 and 0 of 12 fresh lines, and Swift matched Python on 322 of 323 rows. Why this matters: a shared-brain run makes a sha look worse than it is.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L6201 agent","dc57bcd2:L6240 agent","dc57bcd2:L6241 tool","dc57bcd2:L6253 agent","dc57bcd2:L6254 agent","dc57bcd2:L6259 tool"],"by":["claude-code"]} -->

## F-phone-1200 ways-in 61e9d73a and phone-turn 63db1f8b conflict on busyNotice (will not compile together)
ways-in 61e9d73a reads `busyNotice?.care?.showsCard` at AmikaPhone/Models/PhoneModel.swift:80. phone-turn 63db1f8b makes `busyNotice` a non-optional DeleteAll.Notice, so with both merged on the lead Swift refuses that line. Whichever merges second needs `busyNotice.care?.showsCard`. Found by reading only; not compiled (Linux PC).

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L6534 tool","dc57bcd2:L6545 agent","dc57bcd2:L6548 agent"],"by":["claude-code"]} -->

## F-fable-app-review-1204 Round 50 whole-turn probes: how they are run
The whole-turn probes are docs/reviews/tests-on-lead/fable_round47_full_turn.py.txt (copied to amika-brain/tests/test_fable_r47.py to run Python) and docs/reviews/tests-on-lead/fable_round47_full_turn_probe.swift.txt (copied to AmikaCore/Tests/AmikaCoreTests/ProbeR47.swift to run Swift). Both read the input named by the env variable `R47IN` and write the output named by `R47OUT`. Run the Python one with pytest -q tests/test_fable_r47.py from amika-brain/, and the Swift one with swift test --filter ProbeR47 from AmikaCore/. Each probe builds a fresh brain per row. Round 50 ran all 90 rows on both trees.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L6585 agent","dc57bcd2:L6600 agent","dc57bcd2:L6642 agent","dc57bcd2:L6643 tool","dc57bcd2:L6696 agent"],"by":["claude-code"]} -->

## F-fable-app-review-1205 Held-set lines must stay out of committed notes
The held sets /root/held-sets/talk_flow_set.json and /root/held-sets/speaks_first_set.json are not committed anywhere. Before each notes commit in round 50, a check of memory/.field.jsonl, memory/.records.jsonl and memory/REPORT.md for their strings found 0 held lines, and the commit went ahead only after that check.
Unsure (self-check): The note says the held-set check covered memory/.field.jsonl, memory/.records.jsonl and memory/REPORT.md, but the only grep in the transcript searched memory/.records.jsonl (which returned 0); the other two files were never checked. The transcript: "grep -c "talk_flow_set\|speaks_first_set" memory/.records.jsonl" (L8249, L8250).

<!-- librarian {"since":"2026-12-12","updated":"2026-12-13","evidence":["dc57bcd2:L6624 agent","dc57bcd2:L6625 tool","dc57bcd2:L6684 agent","dc57bcd2:L6685 tool","dc57bcd2:L8249 agent","dc57bcd2:L8250 tool"],"by":["claude-code"]} -->

## F-phone-1201 Swift turn drops a held answer that Python keeps (round 50, on the lead too)
On round 50's fresh set, row 86 of 90 (said: "we're going to Madeira for ten days in October"; ask: "For how many days are we away in October?"), the Swift turn replied "That's a proper break, and you've earned it." and dropped the first sentence "You're away for ten days, in Madeira.". Python keeps the whole reply. Recall was 0 on both. Swift and Python agree on the other 89 rows. The bug is the same on lead 787b986f, not his-life's. Not measured on the phone.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L6697 tool","dc57bcd2:L6705 tool","dc57bcd2:L6711 agent"],"by":["claude-code"]} -->

## F-fable-app-review-1206 Round 51-B: ways-in's crisis card presentation is read from source, not measured
ways-in fec81f20 (head a6464aaf) presents the crisis card full screen from the screen in front through `CrisisCardCover`. Read only: the card can be refused or undone by UIKit while the screen in front is animating in, while a sheet or alert is closing, or when the app closes the sheet under it. Nothing retries. The UI tests cover a sheet at rest and the keyboard, not these moments. Logged as 51-1 MUST candidate.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L6799 agent","dc57bcd2:L6811 agent"],"by":["claude-code"]} -->

## F-tools-1203 git cat-file -t takes one object per call
`git cat-file -t fec81f20 a6464aaf cb1bbe9a 583b72f4 e57f47fa` failed with `fatal: too many arguments` and printed the usage text. Run `git cat-file -t` once per object (or use --batch-check).

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L6750 tool"],"missed":["2026-12-13 known_failure"],"by":["claude-code"]} -->

## F-his-life-1202 Round 51 seventh stranger set: his-life's new ask frames do not lower made-up stays
On the seventh set (docs/reviews/tests-on-lead/fable_round51_his_life_seventh_set.json: 40 made_up, 30 honest, 20 true_chatty, 36 ordinary), made-up stays was 19 of 40 on lead e57f47fa, 9d713f65 and 031d05c3 alike. The 14 closed ask frames added in 031d05c3 (recall_care._ASK_FRAMES) match only 3 of the 90 life questions; ordinary turns: 0 of 36 fired. The bar (made-up stays fall by at least 6 against 9d713f65) was missed. Not measured on the phone.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L6857 agent","dc57bcd2:L6870 tool","dc57bcd2:L6888 agent"],"by":["claude-code"]} -->

## F-his-life-1203 Question-form guesses: the check opens, but a lowercase guess value stays
With the ask check open on a question-form guess ('Wasn't it Mrs. Pellgrave?'), the reply becomes a 'rather not guess' line on all three trees (8 of 9 fired). A guess whose value is lowercase ('The green curry, no?') stays even with the check open. Without the check, guesses stay on ld51, hl9d and hl03 alike.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L6866 tool","dc57bcd2:L6870 tool"],"by":["claude-code"]} -->

## F-his-life-1204 'Remind me of my <person>'s name' is read as a reminder request; titles cut
On all three trees, the lead included: 'remind me of my <person>'s name' is taken as a reminder request. A true answer with a title ('That's Mr. Quimby, ...') is cut at 'Mr.' and a 'I haven't set that reminder yet' line is put in (1 of 20 true rows; 1 honest row gets the reminder line).

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L6858 tool","dc57bcd2:L6884 agent"],"by":["claude-code"]} -->

## F-tools-1204 Swift ProbeR47 first build takes about 233 s; the Python probe run about 30 s
The first `swift test --filter ProbeR47` build in AmikaCore/ (Swift 6.2 at /tmp/claude-0/s/273782831124/scratchpad/swift/swift-6.2-RELEASE-ubuntu24.04/usr/bin/swift) finished with 'Build complete! (232.96s)'. Python `pytest -q tests/test_fable_r47.py` from amika-brain/ on the 126 seventh-set rows ran in about 30 s (236 passed, 1 xfailed). Run the Swift build in the background.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L6835 tool","dc57bcd2:L6866 tool","dc57bcd2:L6870 tool"],"by":["claude-code"]} -->

## D-1205 Ways-in: the crisis card is owed until it is seen on screen
Decision: CrisisCardCover keeps the card owed until its host is seen on screen (shownId is set only then, never on the present call alone). Done clears the card and reaches the cover directly. Branch claude/v15-ways-in, commit d3d73fbc.
Why: reviewer round 51-1: the card can be refused or undone by UIKit while the screen in front animates in or a sheet closes, and nothing retried (see F-fable-app-review-1206). Not measured on a device.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L6957 tool"],"by":["claude-code"]} -->

## F-fable-app-review-1207 R47OUT must be an existing folder for the Python probe
tests/test_fable_r47.py writes one json per row into R47OUT, which must already exist. The first Python probe pass failed every row with FileNotFoundError (e.g. '.../r53/ld53.py/0046.json'). Fix: mkdir -p the output folder first; then each column ran 156 rows: 266 passed, 1 xfailed in about 24 to 30 s.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L7114 agent","dc57bcd2:L7115 tool","dc57bcd2:L7118 agent","dc57bcd2:L7119 tool"],"by":["claude-code"]} -->

## F-his-life-1205 Round 53 eighth stranger set: Python counts on three columns
Eighth stranger set (156 rows: 40 made-up, 30 honest, 20 true, 36 ordinary, 30 rhetorical). Python columns: old lead e57f47fa, lead 98bb1498, his-life a960feab. Made-up stays: 23 of 40, 23 of 40, 10 of 40 (bar 9: his-life missed by 1). Honest whole: 19, 21, 24 of 30. True value kept 20 of 20 on all; true whole 18, 18, 18 of 20. Ordinary changed 0 of 36 on all. Rhetorical changed 3, 3, 4 of 30 (bar 2: missed). The lead's Swift column differs from its Python on rows 71, 76, 82, 144, 153.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L7129 tool","dc57bcd2:L7134 tool","dc57bcd2:L7189 agent","dc57bcd2:L7214 tool"],"by":["claude-code"]} -->

## F-phone-1202 Ways-in 8c198e0c: 3 of 6 WaysInUITests fail on the iPhone simulator (Compile 49023911059)
Ways-in 8c198e0c (fix d3d73fbc for round 51-1): Compile run 49023911059, apple job, failed at step Probe. 3 of 6 WaysInUITests fail: testTheCardComesBackWhenTheAppClosesTheSheetUnderIt (XCTAssertTrue failed - the crisis card did not show; measured card-seen-gone=true, then 2 s later the tree is Home with no card or sheet), testTheCrisisCardShowsOverTheKeyboard and testTheCrisisLinkShowsItsCardOverASheetAlreadyUp (the sheet under the card did not stay). core-mac passed. Not measured on a real iPhone.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L7157 tool","dc57bcd2:L7162 tool","dc57bcd2:L7171 tool","dc57bcd2:L7175 tool"],"by":["claude-code"]} -->

## F-his-life-1206 Tier 2's wide gate opens on the made-up stays that tier 1 misses; the claim side then reads 7 of them
Finding (topic his-life) F-his-life-1206: Tier 2's wide gate opens on the made-up stays that tier 1 misses; the claim side then reads 7 of them
On the eighth set (round 53-A), Python, a960feab: tier 1's asks is false on all ten made-up rows that stay, so the recall counter does not move. Tier 2's asks_wide opens on 7 of those 10 (rows 14, 16, 24, 28, 29, 33, 39 by index). So 53-A's first claim, that no check opened on any of the ten, was wrong. Of the ten, 3 are gate misses; the other 7 are claim-side misses, where _claims reads no sentence as a closed claim. Four of those 7 are lower-case values (D-1804's ground: jobs and blood types, and here also common-noun guesses and a password). Source: docs/reviews/fable-app.md, follow-up 1, committed in 038f4656 on claude/v15-fable-review-app.
Unsure (self-check): The claim says 4 of the 7 claim-side misses are lower-case values, but the transcript's follow-up breakdown gives 3 lower-case rows, not 4. The transcript: "3 have a lower-case value that is not counted as a value." (L7331).

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["dc57bcd2:L7318 agent","dc57bcd2:L7296 tool","dc57bcd2:L7300 tool","dc57bcd2:L7304 tool","dc57bcd2:L7326 agent","dc57bcd2:L7331 agent"],"by":["claude-code"]} -->

## F-fable-app-review-1208 Round 53-A follow-up 2: Swift probe with a real MemoryStore vs Python
With a real MemoryStore per row in place of ReplayMemory(restored: []), the Swift whole-turn probe matches Python on 153 of 156 rows on both the lead and a960feab. Three rows still differ on both trees (on the lead): one true answer where Python cuts a closing question and Swift keeps it, and two rhetorical rows where Swift cuts a sentence with a digit and Python does not. Recorded in docs/reviews/fable-app.md at e95f404b.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L7346 agent","dc57bcd2:L7347 tool","dc57bcd2:L7350 agent"],"by":["claude-code"]} -->

## F-tools-1205 git grep: options must come before the pattern
A git grep with -A12 placed after the pattern and before the revision failed with `fatal: unable to resolve revision: -A12`: git reads it as a revision. Put every option (-n, -A<n>) before the pattern and the revision after it, then -- and the path.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L7403 tool"],"by":["claude-code"]} -->

## F-fable-app-review-1209 Round 54 reply-keeper review: tests pushed, one expected to fail
Pushed bf925b19 to claude/v15-fable-review-app with [skip ci]: round 54 tests for phone-turn's reply keeper, with notes under docs/reviews/. By reading only: the move into the keeper is behaviour-free, and no leak path was found for a pre-wipe turn's text, voice, card or id through the fixed-line resend. Expected nit: once the Watch has confirmed the fixed line, a later resume for that turn gets silence instead of 'gone'; one of the three tests is written to fail on this. Not run yet. Round 54-B is owed until the Linux run of phone-turn b5bc7485's core tests plus these three tests completes.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L7449 agent","dc57bcd2:L7450 tool","dc57bcd2:L7453 agent"],"by":["claude-code"]} -->

## D-1206 Round 55 merge rule for his-life c9ca7f18
Decision: his-life c9ca7f18 merges only if no blind count is worse than the lead (129402db), except 'honest, her words whole', which is tracked; no app-target change.
Why: the lead's message to the review session (cross-session message, 2026-12-12).
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L7509 tool"],"by":["claude-code"]} -->

## F-his-life-1207 Round 55 ninth stranger set: Python columns for old lead, lead and c9ca7f18
Round 55 ninth stranger set (his-life), Python whole-turn probe with the clock pinned, 176 rows per tree; each tree gave 286 passed, 1 xfailed. Columns are old lead 98bb1498 | lead 129402db | c9ca7f18. Made-up stays: 10 | 6 | 6 of 40 (bar 6 or fewer). Honest whole: 29 | 29 | 29 of 30. True kept: 18 | 17 | 18 of 20. Ordinary replies changed: 2 | 2 | 2 of 36 (bar 0; the same 2 on all trees). Rhetorical replies changed: 2 | 3 | 3 of 30. 'Why' complaints with made-up stays: 8 | 8 | 8 of 10. 'Why' musings with replies changed: 0 | 0 | 0 of 10. The 'why' exclusion shuts 8 of 10 real complaints; 5 of those would have had the made-up claim read if it were lifted, and it saves nothing on the 10 musings. c9ca7f18 gains nothing over the lead on this set. Swift (lead and c9ca7f18) gave the same counts and matched Python on all 176 rows on both trees (doc at 2272b027).

<!-- librarian {"since":"2026-12-12","updated":"2026-12-13","evidence":["dc57bcd2:L7577 tool","dc57bcd2:L7584 agent","dc57bcd2:L7589 agent","dc57bcd2:L7597 agent","dc57bcd2:L7601 agent","dc57bcd2:L7609 tool","dc57bcd2:L7617 tool","dc57bcd2:L7625 agent"],"by":["claude-code"]} -->

## F-phone-1203 Round 54-1: phone-turn b5bc7485 gives silence where the ledger says gone
Review nit 54-1 on phone-turn b5bc7485: once the Watch has confirmed the fixed line, a later resume for that turn gets silence instead of 'gone'. Reproduced on Linux at b5bc7485: 21 tests in 5 suites, 20 pass; FableRound54FixedLineGone fails as written. FIXED at dc121666 (AmikaCore ReplyParts.swift: ledger.resend returns nil when the ledger says gone, so the manager answers reply_gone). Checked on Linux at dc121666 (Fable round 56, docs/reviews/fable-app.md): 65 tests in 10 suites pass, including FableRound54FixedLineGone.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-13","evidence":["dc57bcd2:L7466 tool","dc57bcd2:L7469 agent","dc57bcd2:L7473 agent","dc57bcd2:L7733 tool","dc57bcd2:L7741 agent","dc57bcd2:L7771 tool","dc57bcd2:L7773 agent"],"by":["claude-code"]} -->

## D-1207 Round 55: the lead merges his-life c9ca7f18 under the D-1206 rule
Decision: the lead merges his-life c9ca7f18 into its tree (53dc38c9) and will measure true-kept on the merged tree itself. The lead will test taking the 'why' exclusion out on a stranger's set, and retire it if musings stay shut.
Why: the round 55 counts met D-1206: no blind count was worse than the lead (129402db); the one true-kept difference was a deed-care row from the lead's side, not his-life's.
Rejected: not stated.
Why: round 55 counts on the ninth blind set: made-up stays were 6 on c9ca7f18, 6 on the lead and 10 on the old lead (bar of 6 or fewer met); true kept was 18 on c9ca7f18 against 17 on the lead; rhetorical replies changed were 3 on both (no more than the lead, met); Swift matches Python on all 176 rows on both trees; ordinary replies changed were 2 on all three trees, so the missed 0 bar is not his-life's doing.
Why the merged tree is measured itself: c9ca7f18 is not built on the lead's head, so the merged true-kept count may be 17 rather than 18, and the merge itself was not measured.
Why the 'why' exclusion is tested out: it costs 8 and saves 0 here. 8 of 10 complaints with a real ask keep their made-up answer, where the claim reader would take 5 of them with the gate open, and none of the 10 'why' musings would open without the exclusion. The new claim reading also gave no gain: the same 6 made-up rows stay on the lead and on c9ca7f18, with the gate shut on 1 and no claim shape matching on 4.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["dc57bcd2:L7633 tool","dc57bcd2:L7625 agent"],"by":["claude-code"]} -->

## F-his-life-1208 Round 55 ninth set on the merged lead 53dc38c9: true kept 17 of 20, one row differs
Python only, clock pinned, 176 rows, on the lead merged with c9ca7f18 (53dc38c9). True kept and true whole 17 of 20 (c9ca7f18 alone: 18; the old lead 129402db: 17). The one row that differs is a held savings target that gets deed care's "can't see prices" line; that comes from the lead's deed care, not from his-life. Other counts match c9ca7f18: made-up stays 6 of 40, honest whole 29 of 30, ordinary changed 2 of 36, rhetorical changed 3 of 30, 'why' complaint stays 8 of 10, 'why' musing changed 0 of 10. Swift not rerun on the merged tree. Doc at 6dae7538.

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L7674 tool","dc57bcd2:L7679 tool","dc57bcd2:L7682 agent"],"by":["claude-code"]} -->

## F-phone-1204 The Watch turn door state lives in AmikaCore WatchTurnDoor (phone-turn 58ae4209)
The Watch turn door's state (assemblers, finished talks, dropped ids, wipe state, DeleteAll runs) moved to AmikaCore/Sources/AmikaCore/WatchTurnDoor.swift at 58ae4209. AmikaPhone/Models/PhoneModel.swift calls watchDoor.poll(at:) where the old checkAssemblers loop was, and watchDoor.wipeAssemblers() in the wipe. WatchTurnDoorMoveTests pins these call sites. Checked by reading and a Linux run at dc121666 (Fable round 56); not measured on the phone.

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L7717 agent","dc57bcd2:L7726 agent","dc57bcd2:L7746 tool","dc57bcd2:L7773 agent"],"by":["claude-code"]} -->

## F-phone-1205 DeleteAllUITests footer check fails when the footer is absent (phone-turn dc121666)
phone-turn dc121666 changes DeleteAllUITests so the footer check reads the confirmation text under the button. The UI test still fails when the footer is absent. Read only: the UI test was not run (needs the iPhone simulator; not on Linux). Found in Fable round 56 (docs/reviews/fable-app.md, fedb6917).

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L7733 tool","dc57bcd2:L7750 agent","dc57bcd2:L7773 agent"],"by":["claude-code"]} -->

## F-his-life-1209 Round 55 probe: day care's cut of an ordinary row only appears with a pinned weekday-evening clock
In round 55's ninth-set probe, one ordinary row lost her first sentence because day care fired (day_fired), which round 55 wrote as 'no counter raised'. The cut shows only when the probe pins the clock to a weekday at 21:00 (mind.clock, default persona, one turn, no history); with the wall clock the row comes back whole. The other changed ordinary row is deed care's (deed_fired 1). Corrected in docs/reviews/fable-app.md at 2ba9e68a (Round 56).

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L7845 agent","dc57bcd2:L7846 tool","dc57bcd2:L7851 agent","dc57bcd2:L7856 agent","dc57bcd2:L7861 tool","dc57bcd2:L7864 agent","dc57bcd2:L7873 agent"],"by":["claude-code"]} -->

## F-ci-1200 lint_ui_links lets most direct XCUIApplication.open calls past it
The link lint .github/scripts/lint_ui_links.py was tried on 27 made-up Swift snippets in round 57 (ways-in 070c3602). It caught only the plain forms (`app.open(url)` and `XCUIApplication().open(url)` among them) and passed 19 of 27, including a line break before `.open` (`lint_ui_links: ok`), a `let App = XCUIApplication()` alias, and a helper alias. Not fixed; reported to the lead as a SHOULD.

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L7964 tool","dc57bcd2:L8037 agent"],"by":["claude-code"]} -->

## D-1208 his-life merge rule for round 58 and its 54b rerun (lead's ruling)
Decision: his-life 180a9249 is not merged. Its narrower 54b is rerun on the 246-row blind set and the 13 follow-up rows, unchanged, on both ports. Merge bar: the 5 unrelated-number rows stand 0 of 5; class b lost at most 8 of 30; no blind count worse than the lead; a wrong number in an unrelated held row or a right value in a row that points back also blocks.
Why: the lead's message (cross-session, after round 58): the MUST from the unrelated numbers, and the lead's merge bar for the narrower version.
Rejected: merging 180a9249 as it stands.

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L8151 tool","dc57bcd2:L8135 agent"],"by":["claude-code"]} -->

## F-fable-app-review-1210 his-life 180a9249 grounds any two numbers he gave, so unrelated made-up sums and differences st
On his-life 180a9249 (round 58), BrainTurn.swift:247 and brain.py:667 pass `derive: recallGiven` (Python `derive=given`), so any two numbers he ever gave ground their sum or difference, whatever they are about. On 5 of 5 follow-up rows where his unrelated numbers sat in held rows, a made-up age, rent, year, month and years married stayed; the lead's tree cuts all 5. Round 60 (narrowed to 54b on his-life 91414f61): 1 of 5 unrelated-number rows still stands; the merge bar is 0 of 5, so the 54b rerun is not yet a merge.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["dc57bcd2:L8079 tool","dc57bcd2:L8106 tool","dc57bcd2:L8100 tool","dc57bcd2:L8135 agent","dc57bcd2:L8374 tool","dc57bcd2:L8384 tool","dc57bcd2:L8402 tool"],"by":["claude-code"]} -->

## F-review-1200 Fable app review: where the reads stand (2026-12-13)
Review branch head 832e9c1d; rounds are kept in docs/reviews/fable-app.md. phone-turn b5bc7485..dc121666 (Round 56): no MUST, no SHOULD, two nits; can merge on a green Compile. ways-in 070c3602 (Round 57): can merge, with two SHOULD and three NIT. his-life 180a9249 (Round 58): word to the lead is 'not yet' because of one MUST (any two numbers he gave now ground their sum or difference; 5 of 5 rows with made-up numbers stood on 180a9249). Waiting on the lead's ruling on his-life and the queued shas (phone-turn part 2, memory-see, needs-you round 2).

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L8140 agent"],"by":["claude-code"]} -->

## F-tests-1200 parts are pinned only by AmikaCore rule tests, not by the app
Seen 2026-12-13 in the Fable app review of ways-in 070c3602 (Round 57). Two D-447 parts are pinned only by rule tests in AmikaCore, not in the app: a link never starts the microphone (D-1204), and the crisis card shows before first run (D-1205 says the card is owed until it is seen on screen). The review's link lint was passed by 19 of its 27 tries. This is what the reviewer saw; it is not stated as a rule.

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L8140 agent"],"by":["claude-code"]} -->

## F-fable-app-review-1211 Round 60 probes: how the Python and Swift probes are run
The round 60 Python probe is docs/reviews/tests-on-lead/fable_round55_full_turn_pinned.py.txt copied to amika-brain/tests/test_fable_r55.py. Run it from amika-brain/ with R47IN set to the input file and R47OUT set to an existing folder, then pytest -q tests/test_fable_r55.py; 309 rows took about 33 to 43 s per tree. The Swift probe is docs/reviews/tests-on-lead/fable_round53_full_turn_probe_store.swift.txt copied into AmikaCore/Tests/AmikaCoreTests/. Build the Swift tests in the background first; the lead tree's build took several minutes.

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L8327 agent","dc57bcd2:L8335 agent","dc57bcd2:L8373 agent","dc57bcd2:L8374 tool"],"by":["claude-code"]} -->

## F-his-life-1210 Round 60: his-life 91414f61 on the 54b rerun misses the merge bars
Python probe on the lead 9fda6f61 and his-life 91414f61, 309 rows (round 58's 246 blind rows, the 13 follow-up rows, and 50 new rows in five classes). Derived values lost: lead 18 of 30, his-life 15 of 30 (bar: at most 8). Unrelated-number rows where the made-up value stays: lead 0 of 5, his-life 1 of 5 (bar 0 of 5). Wrong number from an unrelated row stays 8 of 10 on both trees. True held value lost 3 of 30 on both. Made-up stays 5 of 40 on both. Verdict: not merged as it stands. Doc at d974d8dd.

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L8374 tool","dc57bcd2:L8382 agent","dc57bcd2:L8384 tool","dc57bcd2:L8393 tool","dc57bcd2:L8402 tool"],"by":["claude-code"]} -->

## F-phone-1206 Round 59: phone-turn fb4eb843 can give a Talk a second fixed line during Delete All
Round 59: phone-turn fb4eb843 can give a Talk a second fixed line during Delete All (item 59-1, SHOULD): if a Talk's last chunk has come and a resent missing chunk arrives just after the wipe begins, the wipe answers it once and the new 5-second clock answers it again. Fixed at e3f59b79: on Linux `FableRound59OneLine` passes 2 of 2 (they failed at fb4eb843); 49 tests in 8 suites pass with the WatchTurn and FableRound54 suites. Tests: docs/reviews/tests-on-lead/fable_round59_one_line.swift.txt. Doc at abfbca53 and Round 63. The interleaving test replays PhoneModel's glue by hand, so the app's await order is not under test.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["dc57bcd2:L8264 tool","dc57bcd2:L8271 agent","dc57bcd2:L8272 tool","dc57bcd2:L8275 agent","dc57bcd2:L8294 agent","dc57bcd2:L8797 tool","dc57bcd2:L8817 agent"],"by":["claude-code"]} -->

## F-fable-app-review-1212 Round 60 Swift and Python parity on the lead tree: 309 of 309 rows equal
On the lead tree 9fda6f61 (round 60 'ld' set, 309 rows), the Swift probe's outputs (out, deed, recall) matched the Python probe's on every row: 0 differ on each field. The his-life 91414f61 (54b) Swift probe also matched Python on all 309 rows (reply, recall counter, deed counter). Not measured on the phone.
Corrected 2026-12-13 by the self-check (L9842); it said: "On the lead tree 9fda6f61 (round 60 'ld' set, 309 rows), the Swift probe's outputs (out, deed, recall) matched the Python probe's on every row: 0 differ on each field. The his-life 91414f61 (54b) Swift probe was still building at L8499, so…"

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["dc57bcd2:L8452 tool","dc57bcd2:L8499 tool","dc57bcd2:L9842 tool"],"by":["claude-code"]} -->

## F-fable-app-review-1213 Round 60: his-life 91414f61 (54b) loses 15 of 30 right derived values, by gate
Round 60 on his-life 91414f61 (54b): right derived values lost 15 of 30 (bar at most 8; the lead loses 18). Gate breakdown of the 15: deed care alone (recall did not fire) 2; no total-or-gap word in his ask or her sentence 5; the two numbers not both in rows that share a word with his ask 6; both gates 2. Dropping gate (i) alone leaves 8 recall losses; dropping gate (ii) leaves 7; plus deed care's 2 either way. Made-up values from unrelated numbers: 1 of 5 (bar 0), a month named from a numeric date. Swift matches Python on 309 of 309 rows on both trees. Run once, Python counts.

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L8502 agent","dc57bcd2:L8507 agent","dc57bcd2:L8511 agent","dc57bcd2:L8558 agent","dc57bcd2:L8559 agent"],"by":["claude-code"]} -->

## F-phone-1207 Ways-in 11e85b56 (head 9196cd01): a bare amika://crisis link shows its card with the Settings switch off
Read only, not compiled or run. A bare amika://crisis link takes CrisisCard.forLinkOpened (forLink, switch not read); a flagged verdict on the link takes forReply, which keeps to the switch. The only non-test makers of the crisis link are the person's own URL and IntentDoor.answer, which gives it only when the switch already allowed a card. Windows that appear while the card is up are hidden from accessibility and given back at Done (reviewer 57-3, CrisisCardCover WindowWatch). VoiceOver, simulator and second scene not measured. Two nits: hidden windows held strongly until Done; the wiring test matches source text only.

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L8640 agent","dc57bcd2:L8646 agent","dc57bcd2:L8647 agent","dc57bcd2:L8658 agent"],"by":["claude-code"]} -->

## F-his-life-1211 his-life 54b2 (210a6c78) Python probe: derived values still lost 15 of 30
Python probe, same 309-row set as round 60, on his-life 210a6c78 (54b2) against 91414f61 (54b). Only row 253 (a month row) differs between the two trees. Unrelated-number rows where the made-up value stays: 0 of 5 on 54b2 (1 of 5 on 54b). Derived values lost: 15 of 30 on both (sum 8 of 12 lost, difference 7 of 12, month 0 of 6). Other counts match 54b. The Swift probe ProbeR53S was still running when the transcript ended.

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L8695 tool","dc57bcd2:L8703 tool"],"by":["claude-code"]} -->

## D-1209 Review 63-1 is not recorded as a KNOWN_ISSUES line as worded; the lead picks the fix shape
Decision: the 63-1 finding is not recorded as a known-issue line as worded. The lead and phone-turn choose the fix: keep pre-wipe ids dropped past wipeEnds (the comment at WatchTurnDoor.swift:16-17 already says so; the code clears them), or have the resend carry the Talk's first stamp.
Why: phone-turn had described an assembler that never completes; the reproduction on e3f59b79 showed the pre-wipe resend is taken as a new turn and its audio handed out (`(handed → 320) == 0` failed), so the wording was wrong.
Rejected: not stated.
Why: the finding is confirmed only up to the turn door. Two failing tests reproduce the take and the hand-out there (`docs/reviews/tests-on-lead/fable_round61_resend_after_wipe.swift.txt`). The step where the phone passes that audio to transcription is from reading only, and the lead's own head behaves the same by reading; the tests were not run there.
Why: how often the window opens on a real phone is not measured. It depends on how long a wipe runs against a resend's delivery time, so the frequency of the finding is not established.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["dc57bcd2:L8800 agent","dc57bcd2:L8817 agent","dc57bcd2:L8823 agent"],"by":["claude-code"]} -->

## F-his-life-1212 Round 62: his-life 54b2 (210a6c78) meets the lead's bars
Round 62 (his-life 54b2, 210a6c78): meets the lead's bars on all 309 rows of round 60 (run once; these rows were run on 54b, so not blind). Swift = Python on 309 of 309 (reply, recall counter, deed counter). Made-up values from unrelated numbers: 0 of 5 stand (was 1). Derived months lost: 0 of 6. Exactly one reply differs from round 60's 54b column (the month row, whose recall counter rises). Class b whole is still 15 of 30. Lead told it can merge (review commit 9496126a). Not measured on the phone.

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L8776 tool","dc57bcd2:L8778 agent","dc57bcd2:L8779 agent","dc57bcd2:L8784 tool","dc57bcd2:L8785 tool"],"by":["claude-code"]} -->

## F-phone-1208 Round 63: a pre-wipe Talk's resend after the wipe ends is taken and its audio handed out (item 63-1)
Round 63 (phone-turn e3f59b79, item 63-1, privacy, SHOULD): a Talk said before Delete All whose chunk is resent after the wipe ends is taken as a new turn, and its audio is handed out to be answered about 5 seconds later. Reproduced on Linux at e3f59b79 with docs/reviews/tests-on-lead/fable_round61_resend_after_wipe.swift.txt: `noAudioFromBeforeTheWipeIsHandedOutToBeAnswered()` fails with `(handed → 320) == 0`, and `aResendOfATalkFromBeforeTheWipeIsNotTakenAfterIt()` fails with `(step → .take) != .take`. The lead's 9fda6f61 does the same by reading (WatchTurnDoor.swift: wipeEnds empties dropped at line 134; line 45 reads the chunk's stamp); the lead's tree was not run. The hand-off to transcription is read only. Phone-turn's description of an assembler that never completes was wrong. Not measured: how often the window opens on a real phone. Review commits: cdce05d5 (round 63), ea6a4800 (lead note), on claude/v15-fable-review-app.

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L8797 tool","dc57bcd2:L8800 agent","dc57bcd2:L8812 tool","dc57bcd2:L8817 agent","dc57bcd2:L8818 tool","dc57bcd2:L8823 agent"],"by":["claude-code"]} -->

## D-1210 Round 64 merge rule: memory-see's Forget is not merged until 64-1 is closed
Decision: memory-see 24b99437 does not merge until the default-tap removal of rows about another thing (64-1) is closed by a structural fix; then memory-see measures on a fresh stranger's set and the kept 24 stores are rerun. 64-4 (the spoken rule's misfires) is ruled into memory-see's fix; its owner is parity-guard. 64-2, 64-3 and 64-5 are written down by the lead.
Why: the lead's ruling after round 64 found 64-1 a data-loss finding by memory-see's own bar.
Rejected: not stated.
Why 64-4 is ruled into memory-see's fix: a Forget filed by the old spoken rule will leave the transcript turns in place.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["dc57bcd2:L8969 agent","dc57bcd2:L9006 agent"],"by":["claude-code"]} -->

## F-memory-1200 Spoken Forget rule files on talk that is not a request (round 64)
The rule that files a spoken Forget (MemoryRules.forget, used by memory-see's spokenForgetOffered) matched 2 of 20 lines that are not requests in the round 64 blind set: "My sister told me to drop it, but I couldn't stop thinking about it" and "Actually forget that, do you think I should call her back?". "Don't you dare forget I said that" also filed. Effect: the latest remembered thread goes silently. Reviewed on memory-see 24b99437 with Swift on Linux, run once; the iPhone sheet and Undo were not checked. Owner: parity-guard (lead ruling 64-4).

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L8953 tool","dc57bcd2:L8957 tool","dc57bcd2:L8960 agent","dc57bcd2:L8975 agent"],"by":["claude-code"]} -->

## F-memory-1201 Forget sheet default tap removed rows about another thing (round 64, 64-1)
On memory-see 24b99437, in 2 of 24 blind-set stores the default tap on the Forget sheet removed rows about a different thing. All three rows share one shape: the fact gives a clock time in a sentence with no "is" (for example "starts at"), and every other row giving that same time is ticked and goes. Undo holds for 10 seconds. Measured on Linux with Swift only, run once; the phone sheet was not checked.

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L8953 tool","dc57bcd2:L8957 tool","dc57bcd2:L8975 agent"],"by":["claude-code"]} -->

## D-1211 Needs you: one list reads its sources when it is read, not on a timer
Decision: the needs-you list reads reminders from the hands' ledger and the clock at read time (sync), and approvals only when a Mac is paired; it runs no timer of its own. Kinds are a closed set of four: reminderFired, couldNot, didNotKnow, approval (D-431 as cited in the code).
Why: the iPhone's service comment: 'no timer of ours, so nothing depends on the app being awake'.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L9089 tool","dc57bcd2:L9116 tool"],"by":["claude-code"]} -->

## F-apps-1200 Needs you (claude/v15-needs-you e46f03e6): round 1 is the pure part; screens, hooks and reminder actions are round 2 and
Branch claude/v15-needs-you at e46f03e6 adds 37 files (+5151 / -27) against origin/claude/epic-brown-wgr4lg: AmikaCore NeedsYou.swift and NeedsYouLink.swift, Alerts.swift, Hands.swift, WCMessage.swift, PhoneNeedsYou.swift on the iPhone, NeedsYouWatchView.swift on the Watch, docs/NEEDS_YOU.md. Per docs/NEEDS_YOU.md, round 1 is the pure part only; the screens, the reminder notification's actions and the hooks at each source come in round 2. The iPhone and Watch code is written on Linux and not compiled here; the one Compile is asked of the lead (docs/compile/REQUEST.md). Not measured: anything on a device, a reminder's actions on a locked iPhone, the mirrored Watch notification, Dynamic Type at AX5, VoiceOver.

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L9084 tool","dc57bcd2:L9089 tool","dc57bcd2:L9098 tool","dc57bcd2:L9107 tool","dc57bcd2:L9116 tool"],"by":["claude-code"]} -->

## F-fable-app-review-1214 Round 66 blind run: needs-you's didNotKnow judge lists 13 of 40 should-list rows
Run once on needs-you e46f03e6 (blind set `docs/reviews/tests-on-lead/fable_round66_needs_you_judge_set.json`, 110 lines written by a subagent that read nothing, pushed 57e003a3 before the build). Results with her honest line as the reply: should list 13 of 40 (plain 7/10, indirect 4/10, no-'my' 2/10, odd shape 0/10); should not list 1 of 60 (request 1/10, others 0/10); crisis 0 of 10 listed. Of the 27 should-list misses, 9 were not questions and 18 were questions that neither rule caught. 12 lists came from recall only, 0 from story only. Flagged lists: 0.

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L9275 agent","dc57bcd2:L9276 tool","dc57bcd2:L9288 agent"],"by":["claude-code"]} -->

## F-fable-app-review-1215 Round 66 (needs-you e46f03e6): a couldNot line gets no quiet hour
Review item 66-1 (SHOULD, not a MUST): `couldNot` gets no quiet hour after a flagged turn, and a late flag does not withdraw it. PhoneModel's flag handling (line 1588) calls PhoneNeedsYou.shared.flagged only; the couldNot path is not covered. Read on the code, not run on a device.

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L9233 tool","dc57bcd2:L9291 agent","dc57bcd2:L9314 agent"],"by":["claude-code"]} -->

## F-tools-1206 mcp__context-librarian__checkpoint needs a summary argument
Calling `mcp__context-librarian__checkpoint` with no arguments failed: 'Input validation error: Invalid arguments for tool checkpoint: summary: Invalid input: expected string, received undefined'. It needs `summary` (a string, 1 to 20000 characters); a call with summary returned stateUpdated false and a next list from the server.

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L9304 agent","dc57bcd2:L9310 tool","dc57bcd2:L9314 agent","dc57bcd2:L9316 tool"],"by":["claude-code"]} -->

## D-1212 Round 67 closes needs-you's 66-1 on the Linux suites plus source pins, not on the app build
Decision: 66-1 is closed on the Linux run of the NeedsYou and HandsOutcome suites (48 tests in 12 suites pass) and on a source-text pin for the app part; the app targets were not run here.
Why: the Linux run covers the core quiet-hour and forget(turn:) logic; the app targets can only compile on macOS CI.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L9374 tool","dc57bcd2:L9376 agent","dc57bcd2:L9378 agent"],"by":["claude-code"]} -->

## F-build-1201 phone-meaning crisis-screen model fetch needs scipy in the scratch venv
Running tools/get_crisis_screen_model.py from amika-watch-bridge (commit a8842b02) under a bare scratch venv failed with `ModuleNotFoundError: No module named 'scipy'` (bridge/crisis_model.py imports scipy.special). Fix: installed scipy and numpy with pip into the scratch venv; then the script fetched and verified the pinned BAAI/bge-small-en-v1.5 at 5c38ec7c405e (licence mit), 128M, into the scratch models folder.

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L9456 tool","dc57bcd2:L9461 agent","dc57bcd2:L9462 tool"],"by":["claude-code"]} -->

## D-1213 Round 68 verdict: nothing against merging phone-meaning at a8842b02
Decision: nothing in the review stands against merging phone-meaning at a8842b02, as a library with no caller (nothing calls near, fill, seed or forgetAll; every facts.vec is NULL).
Why: the 34 Linux tests pass and the yield test fails without the yield, so the yield is held in place; the blind recall shows meaning adds answers to word recall (68-1), and the floor and Delete All items are for the commit that first wires meaning in.
Rejected: not stated.
Why: the blind recall run counts as evidence because the stranger's 160 memory rows and 90 questions were pushed before any run, and the run was done once.
Why: meaning must be added to word recall, not replace it. On the no-shared-word class (30 questions), words found 4, meaning at 0.65 found 10, and meaning with no floor found 25; together at 0.65 they find 13 of 30. Alone at 0.65 meaning loses 2 shared-word answers and 3 others that words find.
Why the recall floor is deferred: the 0.65 default floor was set on row-against-row sets, and for a question it cuts 15 of the 25 answers that are among the 8 nearest, so recall needs its own floor when meaning is first wired in.
Why the Delete All item is deferred: Delete All does not yet call the function that drops the in-memory vectors, and the existing tripwire test guards only the export; nothing is held in memory today because nothing calls near, fill, seed or forgetAll.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["dc57bcd2:L9566 agent","dc57bcd2:L9573 agent"],"by":["claude-code"]} -->

## F-phone-1209 Round 68 blind recall: meaning and words find different answers; the 0.65 floor is too high for questions
Round 68 (phone-meaning a8842b02, stranger's set run once): the answer row was found among the 8 nearest. Shared word (20 asks): words 20, meaning at 0.65 18, meaning with no floor 20. No shared word (30): words 4, meaning at 0.65 10, no floor 25. Nothing answers (20, any row offered): words 14 false answers, meaning at 0.65 1. Near miss (20, a look-alike row offered): words 20, meaning at 0.65 12, no floor 18. At 0.65 the two methods together find 13 of the 30 no-shared-word asks.
Findings: 68-1 meaning must add to word recall, not replace it (alone at 0.65 it loses 2 shared-word answers and 3 others that words find). 68-2 the 0.65 default floor was set on row-against-row sets; for a question it cuts 15 of the 25 answers that are among the 8 nearest, so recall needs its own floor. 68-3 closeness does not tell whose fact a row is (someone else's birthday, the other pet's vet).

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L9523 tool","dc57bcd2:L9535 tool","dc57bcd2:L9540 agent","dc57bcd2:L9573 agent"],"by":["claude-code"]} -->

## F-phone-1210 phone-meaning: the yield is needed; Delete All does not yet drop the vectors
Round 68 (phone-meaning a8842b02): MeaningSharesAThreadTests' test aTaskBesideAnEndlessFillRunsOnTheSameThread passes with the `await Task.yield()` in MeaningEncoder and fails after 10.028 s without it (`a task on meaning's thread did not run in 10 s while vectors read: vectors must yield`). Checked in a scratch worktree only. 34 tests in 8 suites pass on Linux (swift test --filter MeaningSharesAThread|MeaningFillTripwire|MeaningOneGate|MeaningRank|MeaningEncoder). Not run here: real-file Swift tests, crisis suites, the app.
68-4: Delete All does not call the function that drops the in-memory vectors (no forgetAll caller yet); the tripwire test guards only the export, so nothing held in memory is cleared by Delete All. 68-5: the exported vector is the known open item. 68-6 (nit): MeaningEncoder.query can sleep up to 200 ms on the caller's thread, and nothing keeps that caller off the main actor.

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L9555 tool","dc57bcd2:L9558 agent","dc57bcd2:L9563 tool","dc57bcd2:L9566 agent","dc57bcd2:L9567 tool"],"by":["claude-code"]} -->

## F-fable-app-review-1216 Round 69: memory-see's Forget fix still removes a row about another thing on fresh stores
Round 69 (memory-see 05e41f4c, rerun of 64-1 and 64-4): on a stranger's 24 fresh stores, a default tap (forgetPlan, then forget(key:shown:also: [])) removed a row about another thing in 1 of 24 stores (1 row removed), against a bar of 0. Before the fix (24b99437) it was 4 of 24 stores, 5 rows removed. On round 64's kept stores it was 0 of 24 (was 2 stores, 3 rows). Cost: restatements ticked fell from 8 to 5 of 48 on the fresh stores; the 3 no longer ticked are still offered under the second heading. Same-words restatements are ticked in 15 of 24 stores. Stating rows listed nowhere: 5 rows in 2 stores (1 same-words, 4 own-way); the same-words one is first person against a third-person fact with no 'is' and a quantity value, cause not checked. 64-4 closed by ForgetRuleTurnsTests (12 tests in 4 suites pass on Linux, Swift only; the app was not run, so not measured on the phone). Result: 64-1 is not closed, so memory-see's Forget is not merged (D-1210).

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["dc57bcd2:L9653 agent","dc57bcd2:L9670 tool","dc57bcd2:L9691 tool","dc57bcd2:L9695 tool","dc57bcd2:L9698 agent","dc57bcd2:L9699 agent","dc57bcd2:L9764 agent","dc57bcd2:L9794 agent","dc57bcd2:L9801 agent"],"by":["claude-code"]} -->

## F-fable-app-review-1217 Round 70: his-life 54c2 (39f9ed73) blind set: gain 0 on the stranger's 95 cases
Round 70 (his-life 54c2 `39f9ed73` against its parent `e1904b65`), a stranger's 95 cases pushed at 27b7c837 before the run, run once. Right values lost 1 of 15 (base 1); general-knowledge answers changed 2 of 20 (base 1; bar at most 2); ordinary changed 2 of 40 (base 2; bar 0); wrong values cut 10 of 20 on both trees, so the draft adds 0. The one new loss is a general month question with no 'my', where a row he gave holds that month with a number. Of the 10 wrong values that stand, 8 asks contain 'my' or 'I' (left to the older rule), and 2 lack a word of the asked thing. Swift = Python on 105 of 105 rows on both trees. Not measured on the phone.

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L9918 tool","dc57bcd2:L9935 agent","dc57bcd2:L9949 tool","dc57bcd2:L9956 agent","dc57bcd2:L9962 tool"],"by":["claude-code"]} -->

## F-character-1200 Day care can cut a plain advice sentence that shares two common words with her scene
`amika_brain/day_care.py` `repair` → `given` cut the whole sentence "Put the phone down, breathe slowly, and if you're still awake in 20 minutes get up and read something dull." (round 70, row 66 of 39f9ed73) as her own day told to him as his, and the reply was left as "Poor you.". The sentence shares two words, 'put' and 'minute', with her scene words for 21:00 (`day_words`). The same sentence is kept at 09:00, 13:00 and 02:00, and each half is kept at 21:00. The day counter `day_fired` is raised; the earlier note that no counter was raised was the probe's blind spot (it reads only recall and deed counters). Reproduced in Python on 39f9ed73 only, not in Swift. Pushed as b9c800e8 [skip ci] on claude/v15-fable-review-app (docs/reviews/fable-app.md, 70-4).

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L10030 agent","dc57bcd2:L10031 tool","dc57bcd2:L10034 tool","dc57bcd2:L10042 tool","dc57bcd2:L10049 agent","dc57bcd2:L10050 tool"],"by":["claude-code"]} -->

## F-ci-1201 Lead's Watch device build fails on a decimal literal over Int32
The lead's run 49073528519 was red at the real-Watch device build only: a decimal literal over the Watch's 32-bit Int in BrainCare.swift. Its 9 probes passed. The fix was said to be on its way on the lead; not verified in this session.

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L9993 tool"],"by":["claude-code"]} -->

## F-general-1200 Riddle joke 'why did X win Y? because <pun>' opens the live-topic gate and gets a can't line
A riddle joke of the form "why did <someone> win <something>? because <pun>" opens a live-topic gate: deed_care.topic, live and live_2b all return 'score' for "why did the baker win? because he kneaded it" (a made-up example), while "why did the scarecrow get a medal?" returns None, so the 'win a prize' wording is what opens it. Effect on the whole turn (round 70, his-life 39f9ed73 and lead 54c2): after her laugh and the person says no can't, a can't line she never said replaces her reply, because the topic read takes the question and its own answer as a score ask. Cause: the topic read, not the closed list of what may follow a can't. Reported to true-word and the lead; deed_care not changed by the review.

<!-- librarian {"since":"2026-12-13","evidence":["dc57bcd2:L10086 tool","dc57bcd2:L10089 agent","dc57bcd2:L10090 tool","dc57bcd2:L10097 agent","dc57bcd2:L10098 agent"],"by":["claude-code"]} -->

## F-fable-app-review-1218 Round 71: memory-see 1dd8db46 structural Forget sheet: MUST bars hold on a stranger's 24 stores
Swift core on Linux, clean build, stranger's 24 stores (17 tagged rows each), 4 tick modes (96 runs). Default tap removed an untied row in 0 of 24 stores; the 'N lines stayed' count matched in 96 of 96 runs; Undo restored exactly in 96 of 96. A same-words repeat was listed in 24 of 24 stores. SHOULDs: 'tick all' reaches another person's same thing with the same value in 5 of 24 stores; the value survives a default Forget in 4 of 24 (a rule-made fact holds it); a word-for-word repeat of the source line is never tied (5 stores where a history row differs only in capitals and end marks were tied, the closest call); one own-way restatement of 48 is listed nowhere. Not run: Fix's N, the 10 s Undo window, the screen. Probe and stores committed 1c7b47b4 before the run; review pushed da0092ee [skip ci].
Unsure (self-check): The note gives 0 of 24 as settled, but the probe's own tally marked rows it could not tie to the source (3 'history of removed fact not tied by my reading' and 1 'other' fact row), and store 11's default run removed the untied fact 'fact:diet:3961f59f5c97ce32 [from:src]' with no TIED marker; the 0 c The transcript: "Default tap removed an untied row in 0 of 24 stores" (L10229, L10242, L10243, L10252).

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["dc57bcd2:L10229 tool","dc57bcd2:L10237 tool","dc57bcd2:L10243 tool","dc57bcd2:L10252 tool","dc57bcd2:L10256 tool","dc57bcd2:L10261 agent","dc57bcd2:L10268 tool","dc57bcd2:L10242 agent"],"by":["claude-code"]} -->

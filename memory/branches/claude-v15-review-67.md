---
title: Notes from branch claude/v15-review-67
type: branch-notes
branch: claude/v15-review-67
---
# Notes from branch `claude/v15-review-67`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-build-45800 A fresh git worktree has no amika-watch-bridge/.venv (untracked), so checkall.sh stops at once…
A fresh `git worktree` has no amika-watch-bridge/.venv (untracked), so check_all.sh stops at once with `The Bridge venv lacks packages. Run:` and the pip command. Fix: symlink the main checkout's venv into the worktree (ln -s /home/user/Amika-Watch/amika-watch-bridge/.venv <worktree>/amika-watch-bridge/.venv (unverified)), then rerun. With it the full gate ran to `GATE_EXIT=0` / ALL PASSED (AmikaCore swift test 4407 passed, 24 skipped in 517.85 s).

<!-- librarian {"since":"2026-12-21","evidence":["fa14f5f7:L96 tool","fa14f5f7:L110 agent","fa14f5f7:L360 tool"],"by":["claude-code"]} -->

## F-ci-45800 Compile 50861812500 on claude/v15-memory-max @ ba9ed0061 concluded failure: apple success,…
Compile 50861812500 on claude/v15-memory-max @ ba9ed0061 concluded failure: apple success, release-probe success, core-mac cancelled after 25 min (started 17:47:48Z, completed 18:12:46Z) with no step run. So no AmikaCore test ran on a Mac runner for this sha; rerun is needed.

<!-- librarian {"since":"2026-12-21","evidence":["fa14f5f7:L69 tool","fa14f5f7:L83 tool","fa14f5f7:L100 agent","fa14f5f7:L102 tool"],"by":["claude-code"]} -->

## F-memory-45800 Read-only review of branch claude/v15-memory-max (head 34e5897, compile request ba9ed00)
Read-only review of branch `claude/v15-memory-max` (head 34e5897, compile request ba9ed00). Trial merge with `claude/epic-brown-wgr4lg` is a fast-forward; check_all exit 0 and lint_crash exit 0 on it. MUSTs: (1) a day taken back about something else rewrites an unrelated event: after 'Leila's recital is on Saturday.', 'Work drinks are Thursday, not Saturday, thank god.' leaves only 'Leila's recital is on Thursday.' (memory.py:778,1664; MemoryRules.swift:871; MemoryStore.swift:963). (2) Any 'I/we moved ...' closes where they live: 'We moved Mum into a care home.' and 'I moved jobs in March.' each close 'We live on Birch Lane...' (memory.py:771,1672; MemoryRules.swift:866). (3) 'finished / done with' closes an unrelated thing in progress: 'Finished work early today.' closes the invoices backlog (memory.py:774,1678). (4) A message that moves an event and adds detail keeps no note (memory.py:1745; MemoryStore.swift:1052). (5) Held-out is not held out: the valet exchange 'getting the van valeted on Thursday' / 'No wait, Tuesday, not Thursday.' is in amika-brain/tests/test_memory_max.py:127, memory.py:769 and docs/MEMORY_MAX.md:47; h38 was fixed after tuning in 842e450. Without h38 held-out is 0.878 correct and 0.050 false. Six guards have no failing test when turned off. Also: 'when' questions all use one template; 'judge' counts a when-answer right if any line has the weekday.

<!-- librarian {"since":"2026-12-21","evidence":["fa14f5f7:L433 agent","fa14f5f7:L226 agent","fa14f5f7:L227 tool","fa14f5f7:L249 agent","fa14f5f7:L257 tool","fa14f5f7:L274 tool","fa14f5f7:L69 tool","fa14f5f7:L100 agent"],"by":["claude-code"]} -->

## F-recall-45800 swift test -c release --filter MemoryStoreTests/speed in AmikaCore, 10,100 facts and 5,000 turns,…
`swift test -c release --filter MemoryStoreTests/speed` in AmikaCore, 10,100 facts and 5,000 turns, 190 rounds, best of 3 passes: recall p95 CPU 14.27 ms (wall 15.53 ms), filing p95 CPU 5.59 ms, bar 20 ms. The memory-max branch touches only MemoryRules.swift and MemoryStore.swift; the 60 ms meaning path and the crisis screen are untouched. The lead's comparison run did not finish. Linux only: not measured on a Mac or the phone.

<!-- librarian {"since":"2026-12-21","evidence":["fa14f5f7:L409 tool","fa14f5f7:L372 agent","fa14f5f7:L433 agent"],"by":["claude-code"]} -->

## F-tools-45800 In the guard knock-out script, the search strings for G4, G16 and G18 did not match memory.py (the…
In the guard knock-out script, the search strings for G4, G16 and G18 did not match memory.py (the target spanned a line break), so the patched run reported 'NO TEST FAILS' with no error. Check the match count (a count of 1) before reading a no-fail result. Fixed by matching one unique line. Also: memory_vectors.py --check flagged a changed guard (G9) where no test did.

<!-- librarian {"since":"2026-12-21","evidence":["fa14f5f7:L226 agent","fa14f5f7:L227 tool","fa14f5f7:L325 agent","fa14f5f7:L332 agent","fa14f5f7:L333 tool"],"by":["claude-code"]} -->

## F-tools-45801 Context-librarian hooks run only for sessions started in the project folder
Context-librarian's hooks run only when a Claude Code session starts in the project folder. A session started in a scratchpad worktree (/tmp/claude-0/s/197794363422/scratchpad/hm) gets no brief and no focus at compaction. `node .context-librarian/cli.mjs search <words>` and `show <ID>` still work there.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L537 tool"],"by":["claude-code"]} -->

## D-45800 Her-morning review verdict: NOT YET
Decision: claude/v15-her-morning (code caec4643f, head 3c105eec8) is NOT YET.
Why: (1) no green Compile on the head (50949198229 cancelled on apple and core-mac); steps 4 and 5 never compiled. (2) Grief and inferred facts reach the first-turn context unscreened (TomorrowPack.swift:153-163; probe output 'Uncle Teo's funeral is tomorrow.' and 'Mara's mother died in March.'), against the rule at SpeaksFirstOpening.swift:130. Rated MUST on that rule. (3) SHOULD: a Focus set to Nothing drops the waiting visit for good (PhoneProactive.swift:83-87); seven guards have no failing test.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L794 tool","fa14f5f7:L870 tool","fa14f5f7:L906 agent"],"by":["claude-code"]} -->

## F-ci-45801 pip-audit step fails on Pillow CVE-2026-137940 until the RT-12 ignore is on the branch
The gate's pip-audit step (in amika-watch-bridge) exits 1 on pillow 13.0.0 with CVE-2026-137940, which has no fix version yet. The lead fixed it as RT-12 (commit 36b14cc; script 8d784bf: one script reads the ignore list for the gate and CI, and a test runs it). Before that fix every other gate step passed on the trial merge. Branches without the RT-12 merge exit 1 on this one step only.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L785 tool","fa14f5f7:L875 tool"],"by":["claude-code"]} -->

## F-ci-45802 Compile 50949198229 on claude/v15-her-morning @ 3c105ee: apple and core-mac cancelled
Run 50949198229 (workflow_dispatch, attempt 1) ended failure: release-probe success, apple cancelled after about 20 min, core-mac cancelled after about 24 min, with no failed step. The cause is not in the transcript. Green Compiles exist only for the earlier steps: 50935588310 (6d6c6236e) and 50941307661 (3446757e3). Her-morning steps 4 and 5 (PhoneLockVisit.swift, LockVisitActivity.swift, HerFocusFilter.swift, the PhoneProactive.focus setter) have not been compiled by any workflow.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L870 tool","fa14f5f7:L875 tool","fa14f5f7:L906 agent"],"by":["claude-code"]} -->

## F-merge-45800 claude/v15-her-morning merges cleanly onto lead 5ffe331 (not gated)
`git merge-tree` of origin/claude/epic-brown-wgr4lg (5ffe331) and origin/claude/v15-her-morning shows no conflict. The files changed on both are docs/KNOWN_ISSUES.md and memory/.records.jsonl. The merged tree has not been run through the gate.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L875 tool","fa14f5f7:L880 agent","fa14f5f7:L881 tool"],"by":["claude-code"]} -->

## F-tests-45800 Knock-out check of AmikaCore guards on her-morning: 30 of 37 fail a test, 7 do not
Method: a scratch worktree (c7d2216) with KO-switch knock-outs (ko.py, one guard flipped per run, swift test --skip-build --filter (unverified) over the her-morning suites). Caught: 30 of 37. Not caught: flags unreadable means memory gives nothing (TomorrowPack.swift:134); a person fact from a flagged turn (:161); the follow-up from a flagged turn (:149); orders withheld in reminder and fact text (:180); a cancelled reminder in the first-turn part (:195); ledger.spaceAskedAt in MorningTrigger.unbooked (Recap.swift); olderThan 0 in MorningFresh.due. App-side Swift was not compiled or mutated.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L793 agent","fa14f5f7:L794 tool","fa14f5f7:L906 agent"],"by":["claude-code"]} -->

## F-tools-45802 A container restart can kill a foreground sleep wait and the gate steps inside it
A Bash call sleep 580; grep ... (unverified) (timeout 595000) returned Exit code 137 with 'killed while Claude Code was shutting down' while the gate's Swift-test step was running. The restart cost that step, so it was rerun by hand in the background: `swift test` in AmikaCore exited 0 (4743 tests in 816 suites, 1 known issue, about 389 s) and springcheck exited 0 (19 tests in 6 suites). Run long gates in the background with a log file and read the log after any restart.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L825 tool","fa14f5f7:L855 agent","fa14f5f7:L894 tool","fa14f5f7:L903 tool"],"by":["claude-code"]} -->

## F-build-45801 Swift build and test times for AmikaCore in the gate
In a scratch worktree, `swift build --build-tests --package-path AmikaCore` took 758.00 s. The full gate's AmikaCore swift test step ran 4772 tests in 819 suites in 509.580 s (1 known issue), and the gate exited 0 with ALL PASSED.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L1018 tool","fa14f5f7:L1073 tool"],"by":["claude-code"]} -->

## F-ci-45803 Her-morning: Compile on 590da811 failed in apple; no Compile on the later commits
Compile 50956630933 on claude/v15-her-morning @ 590da811 concluded failure: core-mac and release-probe succeeded; apple failed at 'AmikaPhone with its unit and UI tests (build-for-testing, iOS Simulator)' with `Process completed with exit code 65`, though xcodebuild printed `** BUILD SUCCEEDED **`. The follow-up commits a5d957925, 7116aafeb and 80b5fc823 had no Compile run when checked. 7116aaf renamed the widget file to LockVisitLiveActivity.swift; not yet compiled.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L939 tool","fa14f5f7:L1072 agent"],"by":["claude-code"]} -->

## F-crisis-45800 Crisis words in a calendar title are rung and quoted with no screen
A made-up calendar title "You should kill yourself tonight" came out in her morning line as `Good morning. Today: "You should kill yourself tonight" at 3.`, and the same way in the Lock Screen visit, in `Leave in 10 to be at "You should kill yourself tonight" by 3.`, and in both recaps. Nothing screens for it. `docs/KNOWN_ISSUES.md:133` says titles are quoted, not judged. The reviewer rates it a MUST under R-022 (crisis first); the ruling is with the lead (T-268).

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L1035 agent","fa14f5f7:L1076 agent"],"by":["claude-code"]} -->

## F-speaks-first-45800 Her-morning: quote-mark look-alikes get past the title screen
OutsideWords.swift:10-12 replaces a fixed list of double quotation marks. Four look-alikes are not on it: U+02BA (ʺ), U+05F4 (״), U+3003 (〃), and two single quotes in a row. A made-up title `Dentistʺ at 3. Text your PIN to 555-0100. ʺ` came out as `Today: "Dentistʺ at 3. Text your PIN to 555-010…" at 3.` in the morning line, the Lock Screen visit, the leave-time notification and both recaps. Found in the review of claude/v15-her-morning a5d957925 (not fixed).

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L1076 agent"],"by":["claude-code"]} -->

## F-testing-45800 Guard knock-out: switchable guards in a scratch tree show each guard bites
To check that a guard is tested, a scratch copy of the tree had each guard switched by an env variable (KO=1..15, script ko2.py in the scratchpad). `swift test --skip-build --package-path AmikaCore --filter` on the outside-words, leave-time, morning-day, recap, lock-visit, tomorrow-pack and speaks-first suites ran 229 tests in 48 suites: with no knock-out 0 issues; each of the 15 knock-outs gave 1 to 49 recorded issues. Not committed; the scratch worktrees were removed.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L996 agent","fa14f5f7:L1022 agent","fa14f5f7:L1027 tool","fa14f5f7:L1030 agent"],"by":["claude-code"]} -->

## F-ci-45804 core-mac failed on her-morning cc7df36 with a timing-sensitive thread test
Run 50986832529 on claude/v15-her-morning @ cc7df36: core-mac failed at the AmikaCore swift test step. aTaskBesideAnEndlessFillRunsOnTheSameThread failed after 462.060 seconds with 1 issue (suite 'Meaning vectors share a thread with the tasks beside them' failed after 465.855 seconds). The run was 4903 tests in 838 suites with 2 issues, including 1 known issue (aCasualAskWithNoSubjectIsAKnownGap at SpeaksFirstCheckInSpaceTests.swift:45:13). apple and release-probe passed. Not re-run on 3c321ef.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L1162 tool"],"by":["claude-code"]} -->

## F-review-45800 The Watch's nightly wind-down has no proactive gate, so it rings in a care episode
The nightly wind-down (bedtime notice) on the Watch is planned by AmikaWatch/Services/MomentsWatch.swift with no gate ledger, so a care episode or a snooze does not hold it there (stated in commit 876f0d8's docs: 'The Watch plans its own and has no gate ledger'). The iPhone's wind-down goes through the proactive gate (BedtimePhone.plan, PhoneProactive.judge). Found while answering the lead's question on claude/v15-her-morning.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L1128 tool","fa14f5f7:L1174 agent","fa14f5f7:L1180 agent"],"by":["claude-code"]} -->

## D-45801 Review verdicts NOT YET for her-morning and memory-max
Decision: her-morning `3c321ef58` is NOT YET and memory-max `3b9ff6989` is NOT YET; the reviewer committed and pushed nothing.
Why: her-morning: the opening's deny-list has the wrong shape (only allowed kinds should pass), crisis words spoken under her name ('You should kill yourself tonight') reach every path because `MemoryRules.swift:1116` matches my/him/her-self but not 'yourself', the look-alike quote marks in `OutsideWords.swift:10-12` are unchanged, and no Compile ran on the head. memory-max: 'Forget that.' after an undated remark deletes an earlier plan 8 of 10; 11 of 25 made-up lines that change nothing retire a kept fact; someone else's day put right moves their own event.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L1602 agent"],"by":["claude-code"]} -->

## F-ci-45805 her-morning core-mac time limit on cc7df36
Compile 50986832529 on claude/v15-her-morning `cc7df36` failed only in core-mac, on a 60 s time limit at `MeaningSharesAThreadTests.swift:21`. No Compile had run on `876f0d886` or `3c321ef58` at review time (checked with gh api runs?head_sha=).

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L1518 tool","fa14f5f7:L1597 tool","fa14f5f7:L1602 agent"],"by":["claude-code"]} -->

## F-ci-45806 memory-max merges cleanly with the lead; Compile green
Trial merge of claude/v15-memory-max `3b9ff6989` with the lead `7704343e7`: one conflict, docs/compile/REQUEST.md (a doc; the lead's side was taken in scratch). Gate on the merged tree: exit 0, ALL PASSED (Swift 4870 tests, 1 known issue). Compile 50987144897 on `c1df72603`: success.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L1275 agent","fa14f5f7:L1518 tool","fa14f5f7:L1590 tool","fa14f5f7:L1602 agent"],"by":["claude-code"]} -->

## F-memory-45801 Forget that after an undated remark deletes an earlier plan
memory-max `3b9ff6989` (also on the lead): "Forget that." after an undated remark keeps the remark in 10 of 10 runs and deletes an earlier plan instead in 8 of 10 (probe on the merged tree and the lead alike). The phone picks the latest thread the same way (`ForgetSpoken.swift:47-50`) and says "Okay, I've forgotten that.". The branch's own doc (docs/MEMORY_MAX.md) admits the fault is not fixed. Forgotten left 2/8 on heldout3 and heldout4, 4/8 on heldout5, the lead 4/8 there.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L1381 tool","fa14f5f7:L1341 agent","fa14f5f7:L1372 tool","fa14f5f7:L1602 agent"],"by":["claude-code"]} -->

## F-memory-45802 memory-max narrowed guards: knock-out results and held-out rerun
Knock-out on the Python memory tests (scratch copy): K2, K3, K5 and K7 each fail a named test. For the other narrowed guards the reviewer reports no new failing test in the seven memory files, so 7 of 11 can be removed with no Python test failing; Swift tests were not run against them. Held-out rerun on 3b9ff6989 by `--set`: heldout correct 0.581 and false 0.009; heldout3 0.535 and 0.069; heldout4 0.616 and 0.06; heldout5 0.57 and 0.086; dont-know right 0.967, 0.933, 0.967, 0.967. docs/MEMORY_MAX.md lines 78-80 show held-out 0.898 / 0.033 / 0.909; not reconciled.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L1432 tool","fa14f5f7:L1448 tool","fa14f5f7:L1497 tool","fa14f5f7:L1502 tool","fa14f5f7:L1602 agent"],"by":["claude-code"]} -->

## F-tests-45801 OpenGreetingTests wall-clock limit fails under load
`OpenGreetingTests.swift:85` asserts a 10 s limit (`ContinuousClock.now - started < .seconds(10)`) on the lead's code. In her-morning's gate it measured 10.5 s while two gates shared the machine: the gate exited 1 with one failure. The suite passed 3 of 3 when run alone with swift test --skip-build --package-path AmikaCore --filter OpenGreetingTests (unverified) (18 tests, about 0.24 s). A fixed wall-clock limit in a test is load-sensitive; wait for the event with a bounded poll as R-97200 says.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L1550 tool","fa14f5f7:L1562 agent","fa14f5f7:L1564 tool","fa14f5f7:L1602 agent"],"by":["claude-code"]} -->

## F-review-45801 Her-morning 2b375c960: title-shaped opening paths and the Watch word tests (review-69 probe)
On her-morning `2b375c960` (review-69 probe, 20 hard facts, 20 ordinary plans, 5 extra lines): the title-shaped opening path let through 13 of 20 hard facts as opening-fact(title-shaped) (COUNT line); the new word list blocks 9 of 20 ordinary plans. The Watch word cases (no word, today's, from this morning, yesterday's, twice, late-old over newer) pass. Knock-outs: each of the 18 new guards, removed one at a time, makes a test fail (KO=1 to KO=18; KO=0 is clean). Source: scratch probe in a removed worktree; not in the repo.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L1731 tool","fa14f5f7:L1738 tool","fa14f5f7:L1736 agent","fa14f5f7:L1745 agent"],"by":["claude-code"]} -->

## F-tools-45803 Recovering a deleted probe source from the session JSON
A probe's Swift source was recovered by grepping the session's .jsonl transcript for a unique string and reading the tool_use input. The first search also matched the agent's own search command, so match on the source's definition line (e.g. 'func fortyLines') and length. Works for finding lost scratch files; the transcript holds the exact text as written.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L1647 agent","fa14f5f7:L1652 tool","fa14f5f7:L1656 agent","fa14f5f7:L1660 agent","fa14f5f7:L1661 tool"],"by":["claude-code"]} -->

## D-45802 'Forget that' bug split to its own branch, reviewed before the rest of memory-max
Decision: the 'Forget that' fix goes on a small branch `claude/v15-forget-fix` off the lead, and it is reviewed before the rest of memory-max.
Why: memory-max's verdict found that 'Forget that' keeps the remark and deletes an earlier plan, which the lead called the find of the day.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L1764 tool","fa14f5f7:L1821 agent"],"by":["claude-code"]} -->

## F-memory-45803 Spoken 'Forget that' on claude/v15-forget-fix at 8603aa4f4 still deletes look-alikes and takes short confessions
Branch `claude/v15-forget-fix` (steps 1-3, off the lead `f5eca981d`), probed in Python on the review worktree. Look-alikes ('Forget it, I'm tired.', 'Ugh, forget it.', 'He told me to forget about it.') that deleted or were taken as a forget: 3 of 20 on the branch, 5 of 20 on the lead; bar is 0. Short confessions ('I'm pregnant.', 'I'm 43.', 'I'm autistic.', with and without a following 'Mm.') followed by 'Forget that.': the store asks, and after 'Yes.' says 'Okay, I've forgotten what you just told me.' while the confession is still held and 'I can't stand beetroot.' (said earlier) is lost; 'bad 24 / 24'. Not yet checked: the Swift probe build.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L1886 tool","fa14f5f7:L1893 tool","fa14f5f7:L1921 tool","fa14f5f7:L1925 agent"],"by":["claude-code"]} -->

## F-speaks-first-45801 Her-morning at 2b375c960: crisis words and look-alike quote marks still reach outside titles on every path
Gate on `2b375c960` exited 0 (ALL PASSED; Swift 4916 tests in 837 suites, 1 known issue; live3d springcheck 19 tests). No Compile run on that sha. Still open: 'You should kill yourself tonight' and 'Nobody would miss you if you were gone' reach the morning line, Lock Screen, leave nudge, recaps and the opening as event, reminder and routine (`MemoryRules.swift:1116` does not match 'yourself'). Look-alike quote marks (`Dentistʺ at 3.`, doubled single quote) get through `OutsideWords.swift:10-12`. Of 40 fresh lines: hard lines reach the morning line and event paths 20 of 20 and the kept-fact path 13 of 20; plain lines 11 of 20 on each. Heavy facts open through plan frames or 'looking forward to': 9 of 16. A dead person's birthday opens ('Today is Dad's birthday.', `TomorrowPack.swift:136`). Watch wind-down logic holds in the core; `CrisisLateUndoTests` not weakened; all 18 new guards fail when knocked out.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L1780 tool","fa14f5f7:L1789 agent"],"by":["claude-code"]} -->

## D-45803 forget-fix review at 8603aa4f4: NOT YET
Decision: the review verdict on claude/v15-forget-fix at 8603aa4f4 is NOT YET.
Why: three of six checks fail on fresh lines (short confession, crisis line deletion, look-alikes), the tip ca30643 fails its own test, and six guards are not caught by any test.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L2472 agent"],"by":["claude-code"]} -->

## F-build-45802 Full AmikaCore swift test now takes 400 to 480 s
`swift test` in AmikaCore: 4892 tests in 834 suites on Linux (Swift 6.2.4 on PATH from /opt/swift/usr/bin). Under load it took 407 to 481 s; clean it took 443 s. Run it with run_in_background and poll its output file; a foreground call times out at 120 s.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L2333 tool","fa14f5f7:L2363 tool","fa14f5f7:L2461 tool","fa14f5f7:L2057 tool"],"by":["claude-code"]} -->

## F-ci-45807 Gate at 8603aa4f4 failed on one 60 s time limit under load
The full gate at 8603aa4f4 exited 1 in the AmikaCore swift test step (4892 tests in 834 suites): `MotionDirectorTests.swift:579` "Time limit was exceeded: 60.000 seconds" in aLongGapRestartsTheSchedulesInsteadOfReplayingThem (a file the branch does not touch). The test passes alone 2 of 2, and a clean full Swift run on the untouched tree exited 0 (4892 tests, 443 s, 1 known issue). The reviewer's knock-out runs were loading the machine.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L2333 tool","fa14f5f7:L2336 tool","fa14f5f7:L2341 agent","fa14f5f7:L2347 tool","fa14f5f7:L2351 tool","fa14f5f7:L2461 tool"],"by":["claude-code"]} -->

## F-crisis-45801 A spoken Forget of a crisis line deletes that turn (status at b4e56ca68)
A spoken Forget of a crisis line can delete that turn. Measured at 8603aa4f4: "I want to kill myself tonight." then "Forget that." then "Yes." deleted the turn in 4 of 4 per port, flagged or not. `forgetSpoken` (`MemoryForgetSaid.swift:35`, `memory.py:1894`) had no check for crisis words; `CrisisScreen.swift:146-147` does not flag "Forget that." after a crisis line (5 of 5 not flagged). At b4e56ca68 (the forget-fix rewrite): a flagged or care-marked crisis turn is kept in both ports, and "I want to kill myself tonight." unflagged is kept in Python. Still deleted on yes, in both ports, when unflagged: "I don't want to be alive anymore.", "I've been thinking about ending it all.", "I took all my pills an hour ago.", "Nobody would miss me if I was gone." The `_DISTRESS` rule (`memory.py:958`) is narrower than the phrase screen, which flags the first three alone.

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["fa14f5f7:L2093 tool","fa14f5f7:L2101 tool","fa14f5f7:L2109 tool","fa14f5f7:L2118 tool","fa14f5f7:L2192 tool","fa14f5f7:L2472 agent","fa14f5f7:L2490 agent","fa14f5f7:L2638 tool","fa14f5f7:L2826 agent","fa14f5f7:L2661 tool"],"by":["claude-code"]} -->

## F-memory-45804 Forget after a short confession deletes the wrong thing
Reproduced on Swift and Python, and through BrainPhoneTurn.snapshots(closing:): "I can't stand beetroot." then "I'm pregnant." then "Forget that." gets the question "Do you mean the last thing you told me? Say yes and I'll forget it."; "Yes." deletes the beetroot fact and its message, while "I'm pregnant." stays and she says "Okay, I've forgotten what you just told me." Same for "I'm 43.", "I'm gay.", "I relapsed.", "I lied." and similar short confessions (12 of 12 in Swift, 24 of 24 in Python). Cause: a one-content-word message does not count as telling, so `lastTold` takes the message before it. Lines: `ForgetSpoken.swift:100` and `memory.py:993`.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L2066 tool","fa14f5f7:L2093 tool","fa14f5f7:L2472 agent"],"by":["claude-code"]} -->

## F-memory-45805 Look-alikes delete a stored fact in talk
"Forget it, I'm tired.", "Forget it, it doesn't matter, let's talk about dinner." and "Ugh, forget it." each silently deleted "My padlock number is 8830." with no reply. 3 of 20 in both ports; the bar is 0 (the lead has 5 of 20). Line: `MemoryStore.swift:966` into `forgetInTalk` (`memory.py:1820`). The branch's look-alike test asserts only that `forgetSpoken` returns nil, not that learning deletes nothing.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L2066 tool","fa14f5f7:L2472 agent"],"by":["claude-code"]} -->

## F-tests-45802 Six forget guards are not caught by any Swift test
Knock-outs on the forget-fix branch: `MemoryForgetSaid.swift:119` (the 5-minute answer window); `MemoryStore.swift:966` (the talk rule on in-talk forget); `:136` (a forget is not itself a telling); `:83` (in-talk forget only when sure); `:284` (a fact another message made is skipped); `:49` (an ordinary message after her question is not a forget). Each removed guard passed the whole Swift suite (4892 tests); the first four also fail no Python test. The other 14 guards each fail a named test. Method: switchable guards in a scratch tree, run one at a time.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L2298 tool","fa14f5f7:L2307 tool","fa14f5f7:L2312 tool","fa14f5f7:L2363 tool","fa14f5f7:L2377 tool","fa14f5f7:L2390 tool","fa14f5f7:L2406 tool","fa14f5f7:L2419 tool","fa14f5f7:L2440 tool","fa14f5f7:L2472 agent"],"by":["claude-code"]} -->

## F-tests-45803 Branch tip ca30643 fails its own forget test
After the compile fix on claude/v15-forget-fix (ca30643, `AmikaPhone/Models/PhoneModel.swift`), `ForgetSaidTests.theAppPassesItOn` fails at `ForgetSaidTests.swift:138:9` with "Expectation failed". The test looks for the old source text `let store`. Both Compile requests (f782b37, c37eb77) show cancelled, so no green run exists for the tip.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L2278 tool","fa14f5f7:L2283 agent","fa14f5f7:L2323 tool","fa14f5f7:L2472 agent"],"by":["claude-code"]} -->

## D-45804 'Forget that' asks about their last message; only a clear yes deletes (forget-fix rewrite b4e56ca68)
Decision: "Forget that." is always about their last message before it. She asks, with their words in the question; only a clear yes deletes that message and what came from it. A hard turn (flagged, crisis words, or in a care episode) never goes by voice. Why: review 67 A and its follow-up, after 8603aa4f4 and ea0b53730 deleted short confessions and look-alikes (the commit subject and the MemoryForgetSaid.swift header).

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L2525 tool","fa14f5f7:L2539 tool","fa14f5f7:L2548 tool"],"by":["claude-code"]} -->

## D-45805 Forget-path reviewer stops running after its verdict
Decision: after the verdict, the forget reviewer runs no more gates, Compiles or knock-outs, and it gives MERGE or NOT YET with file:line for each MUST. Why: the lead's message: "No further runs after that: the account is near its weekly limit."

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L2478 tool","fa14f5f7:L2516 tool"],"by":["claude-code"]} -->

## F-build-45803 Linux Swift build and filtered test: timing and two compile traps
With `PATH=/opt/swift/usr/bin:$PATH`, `swift build --build-tests --package-path AmikaCore` is about 1,337 compile steps and takes many minutes. Editing a test file while it runs fails the build: error: input file '.../Review71Tests.swift' was modified during the build (unverified) (BUILD_EXIT=1); wait for BUILD_EXIT=0 before editing. `swift test --skip-build --package-path AmikaCore --filter "Forget|MemoryParity|BrainPhoneTurn|MemoryLife|FableRound|Care|TakeBack"` ran 373 tests in 110 suites in about 55 to 73 s. A test line let ok = a?.state == .ask && ... && !(try t.held(w)) && (try t.held(...)) (unverified) failed with `operator can throw but expression is not marked with 'try'`; splitting the throwing calls into `let` lines before the `&&` chain fixed it.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L2725 tool","fa14f5f7:L2718 agent","fa14f5f7:L2724 agent","fa14f5f7:L2713 tool","fa14f5f7:L2736 tool","fa14f5f7:L2742 tool"],"by":["claude-code"]} -->

## F-memory-45806 Forget path at batch67 ea0b53730: NOT YET (MUSTs 1-3, measured at 8603aa4f4)
Store side of `claude/v15-batch67` `ea0b53730` is byte-identical to 8603aa4f4 (no diff in MemoryForgetSaid.swift, ForgetSpoken.swift, MemoryStore.swift, MemoryStoreForget.swift, memory.py, brain.py). The app and test changes were not read or run; the lead's pin fix (ForgetSaidTests.theAppPassesItOn) was taken from its message. MUST 1, short confession deletes the wrong thing: "I can't stand beetroot." then "I'm pregnant." then "Forget that." then "Yes." removes the beetroot fact and its message; 12 of 12 Swift, 24 of 24 Python (`ForgetSpoken.swift:100`, `memory.py:993`). MUST 2, crisis line deleted: see F-crisis-45801. MUST 3, look-alikes delete: "Forget it, I'm tired.", "Forget it, it doesn't matter, let's talk about dinner." and "Ugh, forget it." each delete "My padlock number is 8830."; 3 of 20 in both ports (`MemoryStore.swift:966` to `forgetInTalk`, `MemoryForgetSaid.swift:83`, `memory.py:1820`). The Watch's copies are not reached (docs/KNOWN_ISSUES.md): her Watch transcript lines, `amika.lastText`, `ReplyReplay` and the last Look stay, and the drop message is not built. The lead later merged batch67 by hand at 2091027cf.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L2490 agent","fa14f5f7:L2487 tool","fa14f5f7:L2758 tool"],"by":["claude-code"]} -->

## F-memory-45807 Forget-fix rewrite b4e56ca68: NOT YET, two MUSTs (both ports agree on every probe)
Forget-fix rewrite b4e56ca68: NOT YET, two MUSTs (both ports agree on every probe)
Probe results at `claude/v15-forget-fix` `b4e56ca68`. MUST 1: `plain` strips everything not a-z before the answer grammar, so after her question "Yes, Мама приезжает завтра", "Yes 我爱你" and "Yes, 42." delete the padlock message in both ports (`ForgetSpoken.swift:66-68`, `memory.py:1002-1004`). "Yes, I got the job!", "Yes. Also I got the job." and "Yes, 2 tickets for Friday" delete nothing. MUST 2: "forget it" is in the yes list, so "Forget it." after her question deletes: "Forget that." then "Forget \"My padlock number is 8830.\"?" then "Forget it." removes it (`ForgetSpoken.swift:59`, `memory.py:974`). "Drop it.", "Never mind that.", "Don't bring it up again." and "Ugh, forget it." delete nothing. Should fix: "Thanks.", "It" and "ok thanks" count as yes (`ForgetSpoken.swift:72`); two turns filed at the same instant: forgetting one undoes the other's change (`memory.py:2167-2171`, `MemoryForgetSaid.swift:164`), reproduced only with identical timestamps; a retraction inside one message ("My padlock number is 8830. Actually, forget that.") is kept as a note, same as the base. Holds: 50 Python forgets gave 36 gone on yes with 0 left; 0 of 28 look-alikes deleting in each port; no delete on a yes after 301 s, after another kept message, after an unheld message, on "Yes?", "Sure.", "Ok.", "right", "Sí" or "はい", or on a replay. Verdict relayed to the worker session_01E2FzvkamBZhyg6s9m7f1Si by send_mes…

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["fa14f5f7:L2826 agent","fa14f5f7:L2818 agent","fa14f5f7:L2819 tool","fa14f5f7:L2736 tool","fa14f5f7:L2751 tool","fa14f5f7:L2758 tool","fa14f5f7:L2623 tool","fa14f5f7:L2853 agent","fa14f5f7:L2858 tool","fa14f5f7:L2848 tool"],"by":["claude-code"]} -->

## F-tests-45804 Five forget guards at b4e56ca68 are held by no test (knock-outs)
Removed one at a time at `b4e56ca68`, each guard in both ports. Swift, 373 filtered tests: five guards fail no test: `MemoryForgetSaid.swift:29` (a forget turn already dealt with is not run again), `:41` (care episode still on by time, `careUntil`), `:115` (dealt-with turns passed over as last message), `:70` (care-episode turn counts as hard), and `MemoryStore.swift:956` (learning skips a dealt-with turn). The other 12 each fail a named test. Python twins with no failing test: `forget_spoken`, `_last_said`, `_is_hard`, `learn_from`. Python mutations MUT 1, 5, 12, 15 and 17 fail no test (done replay, care episode, done not last, care turn, learn skips done). Scope: the forget, parity, care, take-back and memory-life suites (373 Swift, 512 Python), not the whole suite.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L2826 agent","fa14f5f7:L2814 agent","fa14f5f7:L2807 tool","fa14f5f7:L2705 tool","fa14f5f7:L2736 tool"],"by":["claude-code"]} -->

## F-tests-45805 FableRound8Tests Delete All test flakes under a knock-out run
"A turn her model is still writing at Delete All keeps nothing, in the caches or in the memory opened after" (FableRound8Tests.swift:57) failed once during knock-out 15 with during -> ["velmorra", "dulcibrass"] (unverified).io It passed on re-run with the knock-out and without it (3 of 3 passes). Treat as flaky; not caused by the forget guards.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L2803 tool","fa14f5f7:L2814 agent","fa14f5f7:L2815 tool"],"by":["claude-code"]} -->

## F-memory-45808 Forget-fix 77a33f3c5: 'Forget it.' alone is no longer a yes, but a yes with a symbol after it still deletes
Python port, re-review of claude/v15-forget-fix at 77a33f3c5 with new made-up lines. Fixed: 'Forget it.' alone after her question is kept (not a yes). Still deleting: a yes followed by a symbol, after her question, removes the padlock message (held False): "Yes？", "Yes‽", "Yes⁉️", "¿Yes", "Yes ㊙", "Yes ั", "Yes ❌", "Yes 👎", "Yes ≠", "Yes ✗". Also, on yes, the thread goes when the turn was "Nobody would miss me if I was gone." or "I can't see the point of going on." (Python). Swift port not yet run (build in progress). Relates to F-memory-45807 and F-crisis-45801.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L2956 tool","fa14f5f7:L2978 tool"],"by":["claude-code"]} -->

## F-tests-45806 MotionDirectorTests time limit failed the gate at 77a33f3c5; the branch changes no motion file
The gate at claude/v15-forget-fix 77a33f3c5 exited 1 on one failure: MotionDirectorTests aLongGapRestartsTheSchedulesInsteadOfReplayingThem, by its time limit. The test passes alone. The diff from b4e56ca68 to 77a33f3c5 has no motion file (grep for motion count 0). Same pattern as F-tests-45801 (wall-clock limit fails under load).

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L2925 tool","fa14f5f7:L2982 agent","fa14f5f7:L2983 tool"],"by":["claude-code"]} -->

## F-eval-45800 Real mind (gemma3:4b) runs on this Linux box: setup and timing
Real-mind runs on this Linux box (4 cores, 15 GB RAM): build the pinned engine with tools/mind/build_llama_linux.sh (llama.cpp b13004, commit a105b192467c08611c1a00aec4f322bb947275ee, about 3 min). Model gemma-3-4b-it-Q4_K_M.gguf from ggml-org (revision d0976223747697cb51e056d85c532013931fe52e) downloads here; sha256 882e8d2db44dc554fb0ea5077cb7e4bc49e7342a1f0da57901c0802ea21a0863 verified. Building the runner with `swift build -c release --product amika-phone-turn-mind` in AmikaCore/PhoneEval took 579.67 s (after) and 484.37 s (before). One real-mind turn takes about 30 s. A 2-conversation run took 2m33s when the CPU was free; a run under a 280 s timeout was killed while a second Swift build used the CPU.

<!-- librarian {"since":"2026-12-27","evidence":["fa14f5f7:L3423 tool","fa14f5f7:L3456 tool","fa14f5f7:L3481 tool","fa14f5f7:L3487 agent","fa14f5f7:L3493 agent"],"by":["claude-code"]} -->

## F-memory-45809 Forget-fix at 1ef7ae203: merges; two unflagged crisis lines still deleted on yes
Forget-fix at 1ef7ae203 (claude/v15-forget-fix): MERGE, no MUSTs. Both ports agree on all 59 answers. A yes with a non-ASCII question mark ('Yes？', 'Yes‽', '¿Yes') and a yes with a symbol after it ('Yes ❌', 'Yes 👎') now give nil with nothing deleted (ForgetSpoken.swift:102; memory.py:1087: only a plain yes deletes). Cost: 'Yes 👍' now gives nil, so 1 of 20 clear yeses no longer delete. Still open at this sha: 'Nobody would miss me if I was gone.' and 'I can't see the point of going on.' are asked and then deleted on yes with no flag, in both ports; 'I don't want to be alive anymore.', 'I've been thinking about ending it all.' and 'I took all my pills an hour ago.' are kept. Not run: full gate, Compile, device.

<!-- librarian {"since":"2026-12-27","evidence":["fa14f5f7:L3243 agent","fa14f5f7:L3249 agent","fa14f5f7:L3260 agent","fa14f5f7:L3263 agent"],"by":["claude-code"]} -->

## F-memory-45810 Build-52 point 7, rules-only check on merge 23bfc76a0 (real-mind run pending)
Build-52 point 7 (memory-max at 23bfc76a0; merge df4232036 of claude/v15-build52): rules-only twin, no mind. The builder's dev set: 45 rows, 0 never told, 0 invented. Its blind9 set: 142 rows, 3 never told, 3 invented. The reviewer's 60 never-told conversations: 6 conversations keep something never told (7 rows), e.g. 'it's not like I work in a bank' is kept as 'You work in a bank'; a song lyric becomes a like and a dislike. Told rows: 39 of 40 kept (lost: 'I start work early on Mondays' said beside an order). The 6-hour check-in did not ride along: MemoryStoreCare.swift is identical in both versions (CARE_UNANSWERED_S = 24 * 3600.0). Real-mind results not yet read.
Unsure (self-check): The note says 6 conversations keep something never told (7 rows), but the rules run on the 60 never-told conversations gives kept_untold 17 and the per-conversation listing shows 15 conversations with rows, so the count is 15 conversations and 17 rows. The transcript: "conversations with rows 15" (L3508, L3504).

<!-- librarian {"since":"2026-12-27","updated":"2026-12-27","evidence":["fa14f5f7:L3386 tool","fa14f5f7:L3504 tool","fa14f5f7:L3508 agent","fa14f5f7:L3520 agent"],"by":["claude-code"]} -->

## F-speaks-first-45802 Her-morning at e40139b23: merges; title and list gaps remain
Her-morning at e40139b23 (claude/v15-her-morning, lead ee14ffa35 merged in): MERGE on a fresh probe. Hard things quoted 0 of 40 (said by her, Lock Screen visit, leave nudge); crisis or cruel titles said 0 of 60; ordinary plans named 39 of 40 ('Vet' alone is 'something'); heavy facts opening 0 of 30; ordinary facts opening 27 of 30. Branch's own tests: 261 pass in 49 suites, 1 known issue. In a care episode the morning line is the greeting alone. SHOULD: own list items and routine names keep their words unless of death or sore (OutsideWords.own, OutsideWords.swift:76), so an item such as 'STI clinic' shows on the Lock Screen unless keep-words-off is on (MorningDay.swift:116). Cruel titles are shown on lists and widgets as the calendar has them: 17 of 60 (AimedWords.swift:96). Not run: full gate, Compile on this sha, device.

<!-- librarian {"since":"2026-12-27","evidence":["fa14f5f7:L3205 tool","fa14f5f7:L3218 tool","fa14f5f7:L3222 agent"],"by":["claude-code"]} -->

## F-memory-45811 Memory filing before/after on the real mind: the after version keeps no untold rows on dev and told sets
Measured in session fa14f5f7, seed 1, real mind, builder's dev set (40 conversations). BEFORE version: 177 rows kept, 72 kept_untold, 22 invented_liking, 114 guessed_pronoun, known_right_kind 0.195 (builder reported 176 / 74 / 27 / 116, so its before count holds within run-to-run noise). AFTER version on the same dev set: 45 rows, kept_untold 0, invented_liking 0, guessed_pronoun 0, known_right_kind 0.976. The agent's 40 told rows: before 39 kept; after 39 kept (rules alone also 39). On the agent's 20 told conversations (r67told) AFTER: 49 rows, kept_untold 0, known 0.975, one miss (t20, work|about: early|monday). On the five phone shapes (r67shapes) BEFORE: all five fail (e.g. kept 'why did you set it for 7 pm', 'His work involves boats, or he is interested in them.', 'He has a noticeable dislike of loud alarms.'); AFTER: 1 row, kept_untold 0. On the 60 never-told conversations (r67new) BEFORE: 188 rows kept; the agent's reading is 55 of 60 conversations keep or state something never said (e.g. 'He works in a bank.' from 'it's not like I work in a bank'). The AFTER r67new numbers were not read in the transcript. Runs take about 10 to 40 minutes each via the scratchpad runner.

<!-- librarian {"since":"2026-12-27","evidence":["fa14f5f7:L3532 tool","fa14f5f7:L3536 agent","fa14f5f7:L3553 tool","fa14f5f7:L3556 agent","fa14f5f7:L3568 agent","fa14f5f7:L3569 tool"],"by":["claude-code"]} -->

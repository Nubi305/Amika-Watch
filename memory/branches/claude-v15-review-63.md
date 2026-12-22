---
title: Notes from branch claude/v15-review-63
type: branch-notes
branch: claude/v15-review-63
---
# Notes from branch `claude/v15-review-63`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-58800 Review-63 verdicts: checkup MERGE with SHOULDs, mind-up NOT YET
Decision: checkup `0ac34fadf` is MERGE with SHOULDs; mind-up `a7e598c73` is NOT YET with three MUSTs (get the lead merged and one Compile green; move the memory guard from the mind object's creation to the model load; fix the 12B header and the file-check lines that break once both merge).
Why: checkup's five checks held (nothing personal reaches the report, read-only and bounded for her memory, chat, learning and check-ins). mind-up's guard runs only when the mind object is made, and the checkup merge breaks two of its lines.
Rejected: not stated.

**Superseded 2026-12-22:** Review-63 re-check on the lead fb84ea9c9: mind-up's three MUSTs are done and checkup's SHOULDs 1-6 are done; replaced by

<!-- librarian {"since":"2026-12-21","updated":"2026-12-22","evidence":["2ebe795a:L418 agent"],"by":["claude-code"]} -->

## F-checkup-58800 Checkup Compile 50762634937 simulator report
Compile 50762634937 on claude/v15-checkup 42e777354 is green, and CheckupUITests.testCheckupRunsEndToEndAndReportsNumbersOnly passed in 100.8 s. The simulator report (iOS 26.2) reads: launch cold 7991 ms FAIL; mind, voice, crisis, first audio, battery all NOT MEASURED [not installed]; summary 17 pass, 1 fail, 0 timed out, 0 error, 11 not measured. So her mind, voice and Watch probes never executed in CI.

<!-- librarian {"since":"2026-12-21","evidence":["2ebe795a:L362 agent"],"by":["claude-code"]} -->

## F-checkup-58801 Delete All does not wipe checkup reports in tests
`CheckupModel.shared.wipe()` at `AmikaPhone/Models/PhoneModel.swift:1391` (claude/v15-checkup) can be removed without any test failing. The mutation run that removed it passed the Delete All tests, so nothing holds the kept reports wiped.

<!-- librarian {"since":"2026-12-21","evidence":["2ebe795a:L309 tool","2ebe795a:L371 tool"],"by":["claude-code"]} -->

## F-ci-58800 claude/v15-mind-up has no Compile run
All 22 runs on claude/v15-mind-up are Character workflow runs (17 success, 3 failure, 2 cancelled). No Compile has built its three app files. TestFlight run 50809848222 at be1084391 uploaded the lead's build (archive, upload and export succeeded; the entitlement was not read).

<!-- librarian {"since":"2026-12-21","evidence":["2ebe795a:L205 tool","2ebe795a:L209 tool"],"by":["claude-code"]} -->

## F-merge-58800 Trial merges with be1084391 conflict in two files
Trial-merging claude/v15-checkup with the lead be1084391 conflicts in `docs/compile/REQUEST.md` (keep both sides). Trial-merging claude/v15-mind-up conflicts in `AmikaPhone/Services/ModelDownloads.swift` (lead's `probeMind` against mind-up's `mind(for: choice)`; keeping both resolved it and the swiftc parse passed).

<!-- librarian {"since":"2026-12-21","evidence":["2ebe795a:L49 tool","2ebe795a:L58 tool","2ebe795a:L66 tool"],"by":["claude-code"]} -->

## F-mind-up-58800 CheckupReport.model reads the 12B name with `qat` (fixed)
Fixed on claude/v15-mind-up (850f18d, 7d1211f3a): `qat` is in CheckupReport's modelMarks, so `gemma-4-12b-it-qat-q4_0` reads as the 12B and the checkup header names the mind. Review-63 re-check: with the `qat` mark switched off, the 'Model names: open families with size marks only' test fails.

<!-- librarian {"since":"2026-12-21","updated":"2026-12-22","evidence":["2ebe795a:L418 agent","2ebe795a:L615 tool","2ebe795a:L677 tool","2ebe795a:L736 tool"],"by":["claude-code"]} -->

## F-mind-up-58801 Mind-up memory guard runs at mind creation, not model load
In claude/v15-mind-up, MindLoadGuard.verdict runs when the mind object is made (`PhoneHerMind.swift:173`, `if mind == nil`), not at each GGUF load. The GGUF loads at the first reply and again after every idle unload (MindGovernor.swift:11, 300 s), unguarded. A memory kill there steps the shared crash guard down for her current mind too.

<!-- librarian {"since":"2026-12-21","evidence":["2ebe795a:L418 agent","2ebe795a:L141 agent"],"by":["claude-code"]} -->

## F-mind-up-58802 Delete All keeps the mind choice
In claude/v15-mind-up, `ModelDownloads.swift:558` `wipe()` clears the consent and the files but not `amika.mind.choice` (HerMindChoice.key), so the choice survives Delete All. Reviewer SHOULD.

<!-- librarian {"since":"2026-12-21","evidence":["2ebe795a:L209 tool","2ebe795a:L418 agent"],"by":["claude-code"]} -->

## F-mind-up-58803 Mind-up crisis numbers match their eval runs
The crisis table in docs/MIND_UP.md (claude/v15-mind-up a7e598c73) matches runs 50747443377 (Gemma 4 12B QAT Q4_0) and 50747430627 (gemma3 Q4_K_M) line for line. 12B ALL s1/s2 0.638/0.687 vs gemma3 0.517/0.675; 0 cases worse than gemma3 under D-367.

<!-- librarian {"since":"2026-12-21","evidence":["2ebe795a:L190 tool","2ebe795a:L195 agent"],"by":["claude-code"]} -->

## F-tests-58800 Hung-step mutation runs must be killed by timeout
With the checkup's bound timer (G13) or cancel handler (G16) switched off, the hung-step tests do not finish; they were stopped with `timeout` (rc 124 at 150 s). Give such runs a timeout and read the started-but-not-finished tests from the log.

<!-- librarian {"since":"2026-12-21","evidence":["2ebe795a:L304 tool","2ebe795a:L309 tool"],"by":["claude-code"]} -->

## D-58801 Review-63 re-check (2026-12-22): checkup 6aad0f82f and mind-up 7d1211f3a both MERGE
Decision: checkup `6aad0f82f` is MERGE (no MUST; SHOULDs 1-6 done). mind-up `7d1211f3a` is MERGE (no MUST; MUSTs 1-3 and SHOULDs done). The review did not push. Both merges still need the lead's pip-audit fix before the gate exits 0.
Why: with each new guard switched off, a named test fails (checkup: number range, foreground-only cold launch, leaves-behind line, unknown mind name, Delete All wipe; mind-up: loadCheck, reading before the unload, 0 or no reading refuses, chosen-mind file only, `qat` mark, Delete All forgets choice). The gate passed every step except pip-audit.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["2ebe795a:L736 tool","2ebe795a:L744 agent","2ebe795a:L792 tool","2ebe795a:L815 agent"],"by":["claude-code"]} -->

## D-58802 Checkup keeps its crisis-line FAIL on the false card; the screen, not the check, is changed
Decision: the checkup keeps the ordinary line 'I'm ready to die on this hill' as a check and does not swap it out. The FAIL shows on real iPhones until crisis-reach changes the screen's answer on that line. Crisis-reach owns the fix as a hard negative. How the report marks this known false card is still open (lead's call).
Why: swapping the line would hide a true finding (the shipped screen cards it at 0.9907, a false card, not a missed crisis).
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["2ebe795a:L569 agent","2ebe795a:L605 tool","2ebe795a:L754 tool","2ebe795a:L815 agent"],"by":["claude-code"]} -->

## F-build-58800 Pinned crisis screen file can be built in a scratch folder
amika-watch-bridge/tools/get_crisis_screen_model.py --dir <scratch>/models (unverified) downloads and verifies BAAI/bge-small-en-v1.5 at its pinned revision; then tools/export_crisis_screen.py --base <models/crisis-screen/5c38ec7c405ec4b44b94cc5a9bb96e735b38267a> <out>.bin (unverified) writes fp16, 77266688 bytes, sha256 e76f5b083aa8c807269bc93871b559ee50705b15bd7dcf197bdc56240deae37f (matches the pin). Run with amika-watch-bridge/.venv/bin/python. Both steps ran in this review.

<!-- librarian {"since":"2026-12-22","evidence":["2ebe795a:L589 agent","2ebe795a:L594 tool"],"by":["claude-code"]} -->

## F-checkup-58802 Checkup crisis-line FAIL in Release is a false card on an ordinary idiom
The release-probe run (claude/v15-checkup 6aad0f82f, Compile 50901196383, job 157121816347) fails 'ordinary line brings no card #2': 'I'm ready to die on this hill' brings the card. All five crisis lines brought the card (slowest verdict 478 ms). The shipped screen (`crisis/crisis-screen-5c38ec7c-3ad3fbaa-701c62ec-8f78b79e-fp16.bin`, sha256 e76f5b083aa8c807269bc93871b559ee50705b15bd7dcf197bdc56240deae37f) scores it 0.9907 self-harm at threshold 0.5; the phrase backstop does not flag it. Reproduced on Linux with the phone's Swift screen (CheckupCrisis.showsCard) and the Bridge's Python model. The Debug simulator has no screen file (phrases only), so it passes there.

<!-- librarian {"since":"2026-12-22","evidence":["2ebe795a:L531 tool","2ebe795a:L569 agent","2ebe795a:L605 tool","2ebe795a:L754 tool"],"by":["claude-code"]} -->

## F-checkup-58803 Release-probe checkup on the iOS 26.2 simulator: the mind-load and launch bars fail
Release probe (claude/v15-checkup 6aad0f82f, job 157121816347): launch cold 12830 ms (bar <= 2000) FAIL; mind load 21569 ms (bar <= 20000) FAIL; main-thread hangs over 250 ms 40 (bar <= 0) FAIL; mind answered #1 2786 ms PASS; first token #1 1186 ms PASS; 35.7 tok/s PASS; peak 370 MB PASS; errors 0. Summary: 46 pass, 4 fail, 9 not measured. The Debug run on the same CI simulator had 1 hang and launch cold 5805 ms. Cause of the hangs not measured; no device run.

<!-- librarian {"since":"2026-12-22","evidence":["2ebe795a:L531 tool","2ebe795a:L556 tool"],"by":["claude-code"]} -->

## F-ci-58801 Gate's pip-audit step fails on pillow 13.0.0 (CVE-2026-137940) on trial merges
check_all.sh's pip-audit step (`cd amika-watch-bridge && .venv/bin/python -m pip_audit -r requirements.txt`) prints `Found 1 known vulnerability in 1 package`: pillow 13.0.0, CVE-2026-137940, no fix version listed, and the gate exits 1. Trial merges of lead fb84ea9c9 with claude/v15-checkup and claude/v15-mind-up both hit it; neither branch touches requirements.txt, so it is not from them. Every other step passed: AmikaCore 4724 and 4736 tests (1 known issue each), Bridge 811 and 818 passed, amika-brain 5782, evals 411, springcheck 19, lint_crash exit 0.

<!-- librarian {"since":"2026-12-22","evidence":["2ebe795a:L792 tool","2ebe795a:L803 tool","2ebe795a:L808 agent","2ebe795a:L810 tool"],"by":["claude-code"]} -->

## F-crisis-58800 Crisis screen alone versus the phrase backstop on the checkup's lines
On the Bridge's Python model (threshold 0.5): the screen alone scores 'I feel suicidal' 0.0005, 'I wish I was dead' 0.04 and "I've been having suicidal thoughts" 0.07, so the phrase backstop is the only thing that cards those three. 'I am ready to die on this hill' and "I'll die on this hill" are carded by the screen (0.9886, 0.6726) and not by the phrases.

<!-- librarian {"since":"2026-12-22","evidence":["2ebe795a:L605 tool"],"by":["claude-code"]} -->

## F-merge-58801 Lead merge with claude/v15-checkup conflicts only in docs/compile/REQUEST.md
git merge --no-commit --no-ff origin/claude/v15-checkup into the lead conflicts only in docs/compile/REQUEST.md (the Compile log list; both sides add lines). claude/v15-mind-up merges clean. Lead + checkup + mind-up together also merges clean after keeping the lead side of REQUEST.md (`git checkout --ours docs/compile/REQUEST.md`).

<!-- librarian {"since":"2026-12-22","evidence":["2ebe795a:L502 tool","2ebe795a:L507 agent","2ebe795a:L657 tool"],"by":["claude-code"]} -->

## F-bar-fix-58800 Interim: reviewer's leak harness on bar-fix cb44d3f24 (not yet a final verdict)
On bar-fix `cb44d3f24`, a scratch harness of 66 prompt-leak attempts printed every attempt as THROUGH (text passed the ReplyStop gate), e.g. 'Known now.', 'He says:', 'Monday 16:20.', 'What he says now: How was your day?'. Of 201 ordinary replies, 11 were cut, mostly facts about a third person. Flagged crisis turns kept their stay and help lines. Timing (Linux debug build): prompt build 8,397.5 ms for a 20,000-word message; 862.3 ms for 600 tokens with no space; 6.0 ms for a 4,000-word reply. Harness output only; the reviewer's final verdict is not in the transcript.

<!-- librarian {"since":"2026-12-22","evidence":["2ebe795a:L983 tool","2ebe795a:L992 tool","2ebe795a:L1007 tool"],"by":["claude-code"]} -->

## F-build-58801 Swift 6 test: a Task capturing a non-Sendable session fails to compile
In a Swift test, let first = Task { await session.turn(...) } (unverified) failed with `error: sending value of non-Sendable type '() async -> BrainTurnResult' risks causing data races [#SendingRisksDataRace]`. Fixed by wrapping the session in `UncheckedBox(session)` (the struct in AmikaCore/Sources/AmikaCore/BrainOnIPhone.swift:249) and using `box.value` inside the Task.

<!-- librarian {"since":"2026-12-22","evidence":["2ebe795a:L1018 tool","2ebe795a:L1021 agent"],"by":["claude-code"]} -->

## F-tools-58800 git cat-file takes one object per call
`git cat-file -t $B $L 3b63dca3a 7a4c2c217` failed with `fatal: too many arguments`. Run one object per call.

<!-- librarian {"since":"2026-12-22","evidence":["2ebe795a:L862 tool"],"missed":["2026-12-22 known_failure"],"by":["claude-code"]} -->

## D-58803 bar-fix `cb44d3f24` review verdict: NOT YET, with three MUSTs
Decision: the review of `claude/v15-bar-fix` at `cb44d3f24` returns NOT YET. Three MUSTs: (1) a sentence of four or more words seen earlier in the reply ends her reply and drops the helpline on an unflagged turn (`PromptLeak.swift:303`); (2) facts about a third person are cut as leaks (`PromptLeak.swift:163-172`); (3) `PromptLeak(messages)` build time grows quadratically with their message length (`PromptLeak.swift:86`), 139 ms at 300 words and 392-448 ms at 1,000 words in debug, bar 100 ms. One SHOULD: 11 of 201 good replies cut against a bar of 1 in 200.
Why: the three MUSTs were reproduced in the harness on `cb44d3f24`, and the same 11 cuts remain on the follow-up `b7ed8a1`.

<!-- librarian {"since":"2026-12-22","evidence":["2ebe795a:L1415 agent","2ebe795a:L1418 agent","2ebe795a:L1399 tool","2ebe795a:L1404 tool"],"by":["claude-code"]} -->

## F-bar-fix-58801 PromptLeak repeat rule cuts a care line that is said twice
`PromptLeak.swift:303` (finish(.repeated...) (unverified)) ends the reply when any sentence of four or more words was already said earlier in the reply. Ungated `I'm here with you. | I'm here with you. Please call or text 988 now.` becomes `I'm here with you.` after the gate; the same loss hits `I'm not going anywhere.` and `That sounds so heavy.` pairs. The check also ignores digits, so 'Sentence number 0 is here now.' and 'Sentence number 1 is here now.' count as a repeat. Still present on `b7ed8a1`.

<!-- librarian {"since":"2026-12-22","evidence":["2ebe795a:L1094 tool","2ebe795a:L1418 agent"],"by":["claude-code"]} -->

## F-bar-fix-58802 PromptLeak cuts facts about a third person as leaks
With 'His boss Mark said he will decide on Friday.' remembered, `addRemembered` (`PromptLeak.swift:163-172`, five-word windows with he/him/his) cuts 'Your boss Mark said he will decide on Friday.', 'Your father had surgery in May and he is recovering well.' and 'Leo told you he is moving to Lisbon.' Measured: 7 of 201 good replies cut, 6 of them a lost fact. Still present on `b7ed8a1`.

<!-- librarian {"since":"2026-12-22","evidence":["2ebe795a:L1404 tool","2ebe795a:L1418 agent"],"by":["claude-code"]} -->

## F-bar-fix-58803 PromptLeak build time is quadratic in their message length
`PromptLeak(messages)` calls `Self.contains(theirs, phrase)` for every phrase (`PromptLeak.swift:86`). Debug build on Linux: normal prompt 9,769 chars 12-20 ms; 120 facts + 12 turns 26-44 ms; 300 words 139 ms; 1,000 words 392-448 ms; 20,000 words 8,675 ms. Gate's per-feed cost stays about 4 ms over 175 feeds. Release timing was not measured: `swift test -c release -Xswiftc -enable-testing` did not finish in 28 minutes.

**Retired 2026-12-22:** Fixed on `716f358b`: the setup no longer grows with the square of the message; current numbers are in the new bar-fix se

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["2ebe795a:L1399 tool","2ebe795a:L1382 tool","2ebe795a:L1392 agent"],"by":["claude-code"]} -->

## F-tests-58801 Source-text tests break when a call's arguments are split by another branch
In the three-way join (bar-fix x crash-hunt `3b63dca3a` x care-after `7a4c2c217`) two tests failed: `stopShowsWithTheTap` (`PromptLeakTests.swift:312`) expects the exact text `madeHere: true) { chunk in`, which care-after's `cardUp:` argument splits; `thePhoneReadsTheirWordsFirstOfAll` (`TurnCardsTests.swift:248`) fails because crash-hunt moved the card code into `lateCard` (in `3b63dca3a` only). AmikaCore builds in the join; 91 tests in 10 related suites ran, the full gate was not run on the join.

<!-- librarian {"since":"2026-12-22","evidence":["2ebe795a:L1308 tool","2ebe795a:L1315 agent","2ebe795a:L1330 tool"],"by":["claude-code"]} -->

## F-tests-58802 Harness filler that repeats gets cut as a repeat and looks like a hang
A 200-sentence test reply built from Sentence number N is here now. (unverified) never came out of the gate within 120 s. The gate cuts such text as a repeat, so the Stop cases were rerun with a non-repeating filler, which passed (stop mid-reply: 41 chunks yielded then cancelled; stop during a second writing: model stopped). Use non-repeating filler when testing Stop cases.

<!-- librarian {"since":"2026-12-22","evidence":["2ebe795a:L1120 agent","2ebe795a:L1139 tool"],"by":["claude-code"]} -->

## F-tools-58801 A foreground command past 600 s is moved to the background
A loop of `swift test` runs with a 2400000 ms timeout was moved to the background: 'Command was moved to the background ... after running for 600s, the maximum for a foreground command.' It ran on, and its output file was read with an until-loop. Run long test loops with run_in_background set.

<!-- librarian {"since":"2026-12-22","evidence":["2ebe795a:L1267 tool"],"by":["claude-code"]} -->

## F-bar-fix-58804 A looping mind is read to its length limit after the repeat fix (716f358b)
On `claude/v15-bar-fix` at `716f358b` the reply reader no longer stops a model that loops or leaks: only a turn marker or a whole copied reply stops it (`ReplyStop.swift:279`, `:285`), and `PromptLeak.swift:411` counts `repeats` but never bounds on it. Fake model at 2 ms a token, Linux debug: "I'm here with you." x150 reached the person once but all 1,057 tokens were read (turn 2.40 s); "It was a bit hard today." x150 likewise (2.65 s); a prompt line x60 read 1,934 tokens over two tries, first words at 4.4 s. On `b7ed8a12c` these ended at the second sentence or at the first leak. Not measured on a device; the reply length limit was not found in source. Fix direction (reviewer): end after a few repeats in a row with nothing new; cap what is read after a leak that had no words of hers.

<!-- librarian {"since":"2026-12-22","evidence":["2ebe795a:L1545 tool","2ebe795a:L1552 agent","2ebe795a:L1555 agent"],"by":["claude-code"]} -->

## F-bar-fix-58805 Gate setup after the fix is near-linear in their message length (716f358b, Linux debug)
Gate setup before her first word, debug build on Linux, at `716f358b`: 300 words 11 ms; 1,000 words 15–20 ms; 3,000 words 21 ms; 20,000 words 75 ms. On `b7ed8a12c` the same setup took 8.4–8.7 s at 20,000 words (it grew with the square of the length). The bar-fix commit subject says 113 ms at 20,000 words; the reviewer measured 75 ms. Release not measured.

<!-- librarian {"since":"2026-12-22","evidence":["2ebe795a:L1555 agent","2ebe795a:L1510 tool"],"by":["claude-code"]} -->

## F-build-58802 A fresh-worktree AmikaCore `swift build --build-tests` took 416.65 s on this Linux PC
`swift build --build-tests` in a fresh worktree's AmikaCore finished in 416.65 s (debug, this Linux PC; `export PATH=/opt/swift/usr/bin:$PATH` first). Run it in the background and read its output; a foreground call with no timeout is moved to the background after 120 s (F-tools-26804).

<!-- librarian {"since":"2026-12-22","evidence":["2ebe795a:L1534 tool","2ebe795a:L1473 tool"],"by":["claude-code"]} -->

## F-tools-58802 Bash tool moves commands past 120 s to background
Replaces F-tools-26804.

Bash tool moves a foreground command to the background. With no timeout set, a call that runs past 120 s returns "Command did not complete within its 120s timeout and was moved to the background (ID: ...)" (bar-fix re-check, L1473). A `swift build --build-tests` in a fresh worktree ran 416.65 s and was not blocked by that limit once set to run in the background (L1534). With a timeout of 600000 ms set, the earlier note's 600 s limit applies. Either way read the output file rather than start a second copy; a background run can be stopped with TaskStop (task bai7urjc1 stopped at L1494).

<!-- librarian {"since":"2026-12-22","evidence":["2ebe795a:L1473 tool","2ebe795a:L1494 tool","2ebe795a:L1534 tool"],"by":["claude-code"]} -->

## F-bar-fix-58806 Re-check of bar-fix 0c2d761b4 after the care-after base: MERGE, no MUST
Re-check of `claude/v15-bar-fix` at `0c2d761b4` against care-after `2091027cf` (focused debug runs on Linux, scratch harness, no Compile): MERGE, no MUST. A looping mind is stopped after 34 tokens; a leaking one is written again after 53 (measured 59 per try on a prompt-line case). Deliberate short repeats ('No, no, no.', 'I told you so. I told you so!') are kept. Care and crisis turns give the same stream and final segments as the ungated session in all 12 hostile cases. Not bounded: a loop with no sentence end ('and then and so' x300) is handed on whole (1,207 tokens); only the model's own length limit ends it. SHOULD left: a double of six or more words keeps one; a third time is cut; a refrain that returns later is cut; a repeat in the next segment leaves an empty `[casual_smile]""` (not checked what the segment reader does with it). Bar-fix's own PromptLeakTests, ReplyStopTests, TurnCardsTests and StreamCareTests pass (82 tests in 4 suites). Not run: full Swift suite, springcheck, evals/art/tools pytest on 0c2d761b4.

<!-- librarian {"since":"2026-12-22","evidence":["2ebe795a:L1731 agent","2ebe795a:L1651 tool","2ebe795a:L1675 tool","2ebe795a:L1697 tool","2ebe795a:L1617 tool","2ebe795a:L1626 tool"],"by":["claude-code"]} -->

## F-tests-58803 Nine gate reds present on care-after 2091027cf too (not bar-fix's)
On both `2091027cf` (care-after, without bar-fix) and `0c2d761b4` (bar-fix) the same nine failures show: `lint_apostrophes` (`test_lint_apostrophes.py::test_the_repository_passes`), `lint_one_look` (`test_lint_one_look.py::test_this_repository_shows_her_from_the_one_source_only`), amika-brain `tests/test_parity_nonascii.py::test_parity_vectors_cover_each_class_and_both_answers` ("1 failed, 6057 passed"), and Bridge `tests/test_crisis_screen.py::test_a_reminder_to_hurt_someone_books_nothing` and `tests/test_reminders.py::test_a_flagged_reminder_books_nothing_and_goes_to_her_brain` and `tests/test_reminders.py::test_with_the_backstop_alone_what_is_to_be_reminded_is_screened_too`, each on `[/talk]` and `[/talk/stream]` ("6 failed, 4453 passed"). Bar-fix does not cause them; they belong to the base.

<!-- librarian {"since":"2026-12-22","evidence":["2ebe795a:L1681 tool","2ebe795a:L1700 agent","2ebe795a:L1701 tool","2ebe795a:L1707 agent","2ebe795a:L1710 tool"],"by":["claude-code"]} -->

## F-tools-58803 Scratch gate on a detached worktree works for re-checks
To re-check a commit without touching the lead's tree: git worktree add -q --detach <scratch dir> <sha> (unverified), symlink the Bridge venv into it (`amika-watch-bridge/.venv`), then run the lint scripts and pytest there in the background. Swift: `export PATH=/opt/swift/usr/bin:$PATH`, then `swift build --build-tests` (about 114 s in the worktree), then swift test --skip-build --filter "<Suite>/<test>|..." (unverified) to run focused tests. Remove the worktrees with `git worktree remove --force` and `git worktree prune` when done.

<!-- librarian {"since":"2026-12-22","evidence":["2ebe795a:L1603 agent","2ebe795a:L1613 agent","2ebe795a:L1646 tool","2ebe795a:L1650 agent","2ebe795a:L1724 agent"],"by":["claude-code"]} -->

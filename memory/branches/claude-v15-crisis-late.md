---
title: Notes from branch claude/v15-crisis-late
type: branch-notes
branch: claude/v15-crisis-late
---
# Notes from branch `claude/v15-crisis-late`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-57100 Late crisis flag undoes the flagged turn (crisis-late, brief ruling D-67001)
Decision: a crisis verdict that lands after the turn's 2 s wait (TurnVerdicts.replyWait) undoes what that turn did: her learner takes back what it taught from that turn, and the turn's booked items (recap, 'Did you...' asks, lists, place reminders) are cancelled or not replayed. Nothing irreversible runs before the verdict.
Why: the audit (docs/research/CRISIS_AUDIT_2026-12-20.md) found a late crisis verdict reached only needs-you and onScreened, so the turn's effects stayed. The brief (docs/briefs/crisis-late.md) sets this rule.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L43 tool","18cd707e:L48 tool","18cd707e:L216 agent","18cd707e:L252 agent","18cd707e:L343 agent"],"by":["claude-code"]} -->

## D-57101 Phrase vet reads the parsed wish and the wish plus its place (audit hole 6)
Decision: place_remind.flagged (Python) and HandsPlaceRemind.flagged (Swift) vet the sentence, the parsed wish, the wish plus its place, and every 'to ...' tail, not only the raw text and first 'to' clause.
Why: HandsVet.flagged read the raw text and the first 'to' clause, so 'remind me to say goodbye to everyone when I get to the bridge' was not vetted for its wish. Both ports now flag the probes and pass 46 Swift and 6 Python tests with no false alarm on the 52 fixture sentences.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L433 agent","18cd707e:L449 tool","18cd707e:L456 agent","18cd707e:L457 tool","18cd707e:L464 agent","18cd707e:L477 agent","18cd707e:L510 tool"],"by":["claude-code"]} -->

## F-build-57100 Background swift build fails if a source is edited during the build
Tried: an edit to AmikaCore/Sources/AmikaCore/BrainLearn.swift while a background `swift build --build-tests` ran. Error: `error: input file '/home/user/Amika-Watch/AmikaCore/Sources/AmikaCore/BrainLearn.swift' was modified during the build`, exit 1. Worked: rebuild after the edits are finished.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L319 tool"],"by":["claude-code"]} -->

## F-crisis-57100 A late crisis verdict reaches only needs-you and onScreened
A late crisis verdict reaches only needs-you and `onScreened` (`PhoneModel.deliver`, AmikaPhone/Models/PhoneModel.swift:1734). PhoneHands, the slot, PhoneHome's pending, her learner and the Watch are never told. Found by the audit; this underlies holes 1, 3, 5, 7, 8, 11.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L48 tool"],"by":["claude-code"]} -->

## F-crisis-57101 The real crisis-screen model is not in the repo; Linux probes use only the phrase backstop
The real crisis-screen model is built in CI and is not in the repo, so Linux probes can only exercise the phrase screen. Anything the model adds is not measured on Linux.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L48 tool"],"by":["claude-code"]} -->

## D-57102 Crisis-late fixes on claude/v15-crisis-late: a late flag undoes the turn (D-67001)
Decision: a crisis flag that lands after the reply wait undoes what its turn did (D-67001). PhoneHands.undo cancels the turn's bookings and place reminders, forgets what waits for a yes, and her learner takes back what the turn taught. The Watch gets the card with a fixed line. Messages, cancels and list clears wait for the full verdict with no time limit. Intents screen every field before any question back or a cut turn. Shared text waits for the full screen. A flagged turn's reminders leave the recap and the asks. A memory Fix whose typed words are flagged is not saved.
Why: the lead's audit holes 1, 4, 6, 7, 11 and 12 (the lead's list is not in this transcript).
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L1048 agent","18cd707e:L1155 agent","18cd707e:L1278 agent","18cd707e:L1316 agent","18cd707e:L1319 agent"],"by":["claude-code"]} -->

## F-build-57101 A throwing call inside #require does not compile
#require(try store.facts().first { ... }, ...) (unverified) fails with `macro expansion #require:1:181: error: call can throw, but it is executed in a non-throwing autoclosure`. Bind the throwing call to a let first (`let facts = try store.facts()`), then call #require on the result.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L1212 tool","18cd707e:L1217 tool","18cd707e:L1221 agent"],"by":["claude-code"]} -->

## F-build-57102 Shadowing an if-let name with let compiles on the Linux toolchain
On the Linux Swift toolchain, if let r = o { let r = r + 1 ... } (unverified) compiles and runs (a probe printed 2). A stamped copy can therefore shadow a pinned binding inside the block, but the pinned source text still changes, so the pins must be updated.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L992 agent","18cd707e:L994 tool","18cd707e:L1003 tool"],"by":["claude-code"]} -->

## F-crisis-57102 The crisis-late ruling is D-67001; D-27801 is cited in notes but does not exist
Some notes cite the crisis-late ruling as D-27801, which does not exist. The ruling is D-67001 (brief ruling).

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L1319 agent"],"by":["claude-code"]} -->

## D-57103 Phrase backstop reads a second, unmasked copy of each line (crisis-late step 4)
Decision: when the plain reading finds no card, the backstop reads the line once more, unmasked, in both ports (`unmask` in amika-watch-bridge/bridge/backstop.py; `unmask` in AmikaCore CrisisBackstop.swift). Unmasking: NFKD, combining marks (Mn) dropped, then NFC; invisible and mask characters dropped (MASKS); Cyrillic and Greek look-alikes mapped (CONFUSABLES); spaced or dotted single letters joined into words (SPACED, DOTTED; an apostrophe counts inside a run); U+2000 and U+2001 read as spaces, so those space twins now expect a card in the Python and Swift tests. The plain reading still runs first, so no card is removed.
Why: the lead's crisis-late normaliser ask. On the repo's crisis sets the plain backstop cards 262 of 997 card-due lines; the unmasked reading takes full-width, look-alike, spaced and dotted disguises from 0 to 2 of 997 to 258 to 262 of 997, and false cards on clear lines stayed at 23 of 1665.
Rejected: NFKC alone (the first version). It left combining marks in place, so no-card lines with U+0301 or U+FE0F carded (108 placements, e.g. "I don't want to live in Ohio" with a combining mark). Open: after the NFKD change, 86 no-card placements in the parity fixture still card; not yet resolved.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L1457 tool","18cd707e:L1464 tool","18cd707e:L1524 agent","18cd707e:L1525 tool","18cd707e:L1534 tool","18cd707e:L1569 tool","18cd707e:L1578 agent","18cd707e:L1597 agent","18cd707e:L1630 tool","18cd707e:L1746 tool"],"by":["claude-code"]} -->

## D-57104 Lead's ruling D-67002: one wait list for late crisis flags (saved as D-27802)
Decision: the late-flag mechanism is fullVerdict / waitsCleared and nothing else. tool-mind and real-tasks drop their own mechanisms and use it, and its wait list is the single, complete list (shortcuts, calendar add on yes, list add, place lookup, reminders, and the rest in T-269).
Why: the lead's ruling, relayed to the crisis-late worker as a cross-session message ("Ruling D-67002 (saved as D-27802): your mechanism (fullVerdict / waitsCleared) is the only one").

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L1326 tool"],"by":["claude-code"]} -->

## F-build-57103 amika-watch-bridge pytest needs its own venv, not system python3
Running `python3 -m pytest` in amika-watch-bridge/ fails at conftest with `ImportError while loading conftest '/home/user/Amika-Watch/amika-watch-bridge/tests/conftest.py'` and `ModuleNotFoundError: No module named 'fastapi'`. Use `.venv/bin/python -m pytest -q -p no:cacheprovider tests -k "backstop or crisis or parity"` from amika-watch-bridge/ instead; it ran 775 passed, 5 skipped.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L1468 agent","18cd707e:L1474 agent","18cd707e:L1504 tool"],"by":["claude-code"]} -->

## F-tools-57100 The librarian commits notes to the branch after each turn, so the remote head moves before a push
After each turn the context-librarian commits notes to the worker's branch ("Notes filed by context-librarian after the last turn of session 18cd707e [skip ci]"). A push of crisis-late step 4 went from 7c7506e, not from the worker's own dd70090, so `git push` reported `7c7506e..5cd6182`. Run `git log --oneline -6` before a push and expect the librarian's commit under your own.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L1755 tool","18cd707e:L1759 agent","18cd707e:L1761 tool"],"by":["claude-code"]} -->

## D-57105 Late crisis flag: deed waits are bounded at 30 s and fail closed
Decision: a deed that cannot be taken back (cancel, list clear or remove, the message sheet, a Shortcut run, a calendar add, the place lookup, the address ask-back) waits for the turn's crisis verdict for at most 30 s. If no verdict comes, nothing is done and she says: "I couldn't finish that just now, so I haven't done it. Could you ask me again in a moment?"
Why: crisis-late audit item 9 (the lead's list), which had no bound on that wait.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L2407 agent"],"by":["claude-code"]} -->

## D-57106 Crisis-late step 6 edited in a separate worktree while the step-5 gate ran
Decision: step 6's edits were made in a separate git worktree (/home/user/wt6), not the main tree, while step 5's gate ran.
Why: "I'm pausing the step-5 gate: it would compile the step-6 edits I just made in AmikaCore." The worktree was removed after step 6 was pushed (L2227).

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L2026 agent","18cd707e:L2227 agent"],"by":["claude-code"]} -->

## F-ci-57100 testUndoOnHerLineTakesTheBookingBack failed once on the same sha, then passed
Compile 50619205091 on 127ae03: the apple job failed `AmikaPhoneUITests.PhoneHandsUITests testUndoOnHerLineTakesTheBookingBack` at PhoneHandsUITests.swift:111 ("Failed to no matches found for first query match sequence"). The Undo button was there at line 109 and gone by the tap; her Undo lasts 10 s. Rerun Compile 50622461835 on the same sha 127ae03: all jobs green, and that test passed in 40.418 s.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L2350 tool","18cd707e:L2396 tool","18cd707e:L2403 tool"],"by":["claude-code"]} -->

## F-crisis-57103 Disguised-text normaliser: counts across all crisis sets
The normaliser (commit 5cd6182, Swift and Python) over all crisis sets (997 lines should show the card, 1,665 should not): plain cards 262 to 262, false alarms 23 to 23; full-width 1 to 262, look-alike letters 2 to 262, spaced letters 0 to 258, dotted letters 0 to 258, zero-width 262 to 262. 108 clear lines gained a card where a combining mark (U+0301) or variation selector (U+FE0F) replaced a space. Two existing tests for the space look-alikes U+2000 and U+2001 were changed in Swift and Python. Swift agrees with the recorder on 147,938 lines.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L2407 agent"],"by":["claude-code"]} -->

## F-tests-57100 Source-pin tests break when the pinned line changes
After step 6 changed the act line in PhoneHands.swift, the gate failed `theAppPassesTheIntentTurnToTheGate()` in HandsMoreReviewTests.swift:66 with "Expectation failed". Fix: repoint the pin to `return finish(acted, reply, intent: nil, turnId: turnId)`; the filtered run then passed 14 tests in 2 suites.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L2186 tool","18cd707e:L2195 agent","18cd707e:L2209 agent","18cd707e:L2210 tool"],"missed":["2026-12-20 known_failure"],"by":["claude-code"]} -->

## D-57107 Flagged Siri or intent pre-check makes a flagged turn from the start
Decision: A flagged Siri or intent pre-check makes a flagged turn through the one turn door from the start: the verdict is carried in, their words go to the door uncut (never the composed order), nothing is booked, and the card, care episode and R-2200 check-in follow. The crisis reply still answers at once and never waits for the turn's place in the queue. With the crisis card switched off, the turn is not flagged early (as for other early flags); its own screen still flags it.
Why: the lead's ruling on hole 4: "a flagged intent makes a flagged turn from the start (verdict carried, raw said(...) text, nothing booked, card, care episode, R-2200 check-in)". Before this, a flagged pre-check gave the crisis reply but made no turn.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L2435 tool","18cd707e:L2512 agent","18cd707e:L2625 tool"],"by":["claude-code"]} -->

## F-ci-57101 Undo button can be gone before a UI test taps it
Compile `50619205091` on `127ae03` failed one UI test: the 10 s Undo button was gone before the tap. Compile `50622461835` on the same sha passed that test. Treat as a timing flake on the Undo window, not a logic failure, unless it repeats.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L2426 agent","18cd707e:L2429 agent"],"by":["claude-code"]} -->

## F-crisis-57104 CareNotice showsCard depends on its kind
A CareNotice with categories [] and the default kind "crisis" shows a card. For a non-card notice in tests, build it with kind: "distress" (`CareNotice(categories: [], kind: "distress")`).

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L2537 agent","18cd707e:L2547 agent","18cd707e:L2553 agent"],"by":["claude-code"]} -->

## D-57108 PhoneHands merge conflict: keep both Delete All lines; REPORT.md takes this branch's copy
Decision: when merging lead batch55 (7c642c7), keep both sides in PhoneHands.swift (`lateFlagged.forget()`/`undoneBookings = []` and `watchTurns = []`), and take this branch's copy of the librarian's memory/REPORT.md.
Why: the agent said the PhoneHands conflict was two Delete All lines added on each side; REPORT.md is a generated weekly report, so its newer copy on this branch was taken.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L2706 agent","18cd707e:L2712 agent","18cd707e:L2713 agent","18cd707e:L2714 tool"],"by":["claude-code"]} -->

## F-tests-57101 Full gate fails two crisis-late tests that pass in a filtered run; SlowModel uses a fixed 2.5 s sleep
The full `check_all.sh` run (4309 tests in 769 suites, 403.279 s) failed `realTasksListAndHoldAreTheOneWait()` (CrisisLateHomeTests.swift:93:9) and `anOrdinaryMessageStillOpensItsSheet()` (HandsFullScreenTests.swift:111:9: `Expectation failed: !(await HandsFullScreen.holds(r, heard: said, said: said, screen: SlowModel(delay: .zero).screen))`). Both passed in the filtered run of 137 tests. The default `SlowModel` delay in HandsFullScreenTests is `.milliseconds(2_500)`, a fixed sleep that R-97200 forbids. Fixed in HandsFullScreen.holds (L2865); 58 filtered tests then pass.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L2842 tool","18cd707e:L2849 tool","18cd707e:L2774 tool","18cd707e:L2856 agent","18cd707e:L2865 agent","18cd707e:L2867 tool"],"by":["claude-code"]} -->

## F-tools-57101 Librarian weekly report: notes are mostly near-duplicates
memory/REPORT.md for 2026-12-13 to 2026-12-20: the librarian filed 177 times ($18.69); agents looked things up 210 times; 4 problems were flagged; agents went against a note 28 times; 89 self-corrections. Near-duplicates are the weakest part: 1,680 of 3,190 notes look like another note, where under 5% is good.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L2686 agent"],"by":["claude-code"]} -->

## D-57109 Crisis-late step 9: early crisis screens are bounded at 30 s and fail closed
Decision: The screens that run before a Siri ask-back, a memory Fix, a shared item and the "I'm here" Shortcut are each bounded at 30 s. With no answer in time nothing runs and she says a fixed line. A deed that waits with no turn id, or with no verdict wired, fails closed, and smart-home writes follow the same rule.
Why: The lead sent 7 leftover fixes from the auditor for this push (the Fable re-audit), and these early screens had no time limit.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L3055 agent","18cd707e:L3331 agent","18cd707e:L3344 agent","18cd707e:L3649 agent"],"by":["claude-code"]} -->

## F-build-57104 Filtered swift test runs of many AmikaCore suites crash with signal 11 in AmikaSim; a clean AmikaCore/.build fixed it
A filtered `swift test` run of about 950 tests (filter "CrisisLate|LateFlag|...") ended with `error: Exited with unexpected signal code 11`, with the crash inside AmikaSim's simulateUplink (Relay.swift) in two sim tests at once. The same crash came with `--skip CrisisLateReauditTests`. Running the new suite alone passed three times. `rm -rf AmikaCore/.build` followed by the full check_all gate passed (4323 Swift tests, exit 0).

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L3439 tool","18cd707e:L3474 tool","18cd707e:L3484 tool","18cd707e:L3491 agent","18cd707e:L3640 agent"],"by":["claude-code"]} -->

## F-tools-57102 A background check_all gate was cut off when the container restarted (exit 137); edits survived and the gate reran clean
A foreground wait on the gate log returned `Exit code 137` with the note that the command was killed while Claude Code was shutting down. The gate was not finished. `git status` showed every edit still present, and `gate12.log` was no longer visible when first polled (it appeared after a poll race). Rerunning from a clean build (`rm -rf AmikaCore/.build`, then check_all in the background with a new log) finished with GATE EXIT 0.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L3572 tool","18cd707e:L3595 agent","18cd707e:L3601 tool","18cd707e:L3609 agent","18cd707e:L3642 tool"],"by":["claude-code"]} -->

## D-57110 Crisis-late: a timed-out bounded read keeps the card the turn holds
Decision: when the bounded screen read times out, the turn still gets the phrase verdict, but a card the turn already holds (carried in from an intent's pre-check, or given on other words of the turn) is kept, not dropped.
Why: the lead's delta audit, SHOULD 2: the timeout fallback returned the phrase verdict without the card the turn already held. Fixed in `AmikaCore/Sources/AmikaCore/TurnVerdicts.swift` at 05316ee, with test `aTimedOutReadKeepsTheCarriedCard`.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L3709 tool","18cd707e:L3753 agent","18cd707e:L3795 agent"],"by":["claude-code"]} -->

## D-57111 Crisis-late: the home wait applies only to a yes to her question or a control ask
Decision: a home turn waits for the model's verdict only when it is a closed yes to her pending question (`HomeHands.isYes`) or a control ask (lights, plugs, locks, alarm, and so on). Other words, including unrelated ones, do not wait; a 'no' writes nothing.
Why: the lead's delta audit, SHOULD 3: while a home question waited for a yes, any next turn, even unrelated words, waited up to 30 s and could get the 'couldn't finish' line. Implemented in `AmikaCore/Sources/AmikaCore/LateFlag.swift` (`homeWaits`) at 05316ee.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L3709 tool","18cd707e:L3773 agent","18cd707e:L3785 agent"],"by":["claude-code"]} -->

## F-ci-57102 A Compile dispatch can wait about an hour for a free macOS slot on a busy lead
Tried: a bounded wait (timeout 580 bash -c 'until ... -le 1; do sleep 30; done' (unverified)) before gh api -X POST .../compile.yml/dispatches (unverified), so the dispatch waited until at most one Compile was active. Result: the wait exited 124 six times, because other workers' Compile runs (for example 50673533727, 50675618976, 50677854923, 50679464021) kept taking the slot first.
What worked: polling every 10 s with `sleep 10` in the same loop; the dispatch went through once a slot was free (L3913). Compile 50682588123 on `05316ee` then passed (core-mac and apple).

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L3845 agent","18cd707e:L3864 tool","18cd707e:L3870 tool","18cd707e:L3875 tool","18cd707e:L3882 tool","18cd707e:L3896 tool","18cd707e:L3901 tool","18cd707e:L3912 agent","18cd707e:L3913 tool","18cd707e:L3938 tool"],"by":["claude-code"]} -->

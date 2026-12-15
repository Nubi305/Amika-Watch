---
title: Notes from branch claude/v15-speaks-first
type: branch-notes
branch: claude/v15-speaks-first
---
# Notes from branch `claude/v15-speaks-first`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-2200 Speaks-first: her first words come from the iPhone alone, written while the app is open
Decision: her morning line and at most one follow-up are written by her mind on the iPhone while Amika is open and idle, at most every 30 minutes, and booked as local notifications with a Reply action. At most 2 a day, never in quiet hours, nothing after a crisis-flagged turn until an unflagged one (which cancels what is pending).
Why: iOS decides when an app gets time, and her mind runs only while the app is in front (KNOWN_ISSUES entry, speaks-first).
Rejected: a push or a server (the SpeaksFirst.swift header: 'No push, no server, no Mac.').

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L210 agent","e16b16d4:L517 agent"],"by":["claude-code"]} -->

## D-2201 Speaks-first: a line written ahead enters neither her history nor her memory until it has rung
Decision: a line written ahead is kept out of her history and her memory until its notification has rung and been filed (then it goes into both). A Forget reaches her booked words.
Why: the lead's review of 7f177120 asked for it: a written line that never rings must not become part of what she remembers.
Rejected: filing the line when it is written.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L1000 agent","e16b16d4:L771 agent"],"by":["claude-code"]} -->

## D-2202 Speaks-first: the flagged-turn test is CareNotice.showsCard until crisis-reach answers
Decision: the app decides a turn is flagged by CareNotice.showsCard (the card's own test), and a turn the screen could not read holds her first words until a fully read, unflagged turn.
Why: crisis-reach had not yet named the one call to use (question sent, L866).
Rejected: comparing the notice's kind string, which the agent dropped in favour of the card's test (L1217).

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L866 agent","e16b16d4:L1217 agent"],"by":["claude-code"]} -->

## D-2203 Speaks-first: a Mac's answer counts for 24 hours (SpeaksFirstPlan.macWindow)
Decision: when a Mac answered within 24 hours (SpeaksFirstPlan.macWindow = 24 * 3600 seconds), the Mac's scheduler speaks first and the phone books nothing. A Mac paired once and not on since does not count, and the phone speaks.
Why: the code comment in SpeaksFirstPlan: a Mac that answered within this holds the count; a Mac kept off does not.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L1138 agent"],"by":["claude-code"]} -->

## F-ci-2200 Compile 47698355264 on 7f177120: apple red on one UI test, core-mac green
Compile 47698355264 on claude/v15-speaks-first 7f177120: core-mac success; apple failed at the Probe step on EasySetupUITests.testTheDefaultPathReachesHomeWithNoMacAndNoSettings (exit code 65), at the onboarding step where "Her mind" did not show. The apps built. No screenshot was kept for the failed test.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L1017 tool","e16b16d4:L1023 agent","e16b16d4:L1034 tool"],"by":["claude-code"]} -->

## F-tools-2200 check_all.sh run overlapping edits fails on files half-written at the time
A background `bash .github/scripts/check_all.sh` run (task b50719r1z) was started, and edits were made to AmikaCore and testkit while it ran. Its swift test step compiled half-changed tests and its evals pytest step failed on test_every_entry_point_puts_the_eval_in_utc_first. Rerunning test_utc.py alone passed 6 of 6 and test_brains passed 15, so the failure was from the overlap. Run check_all on a tree nobody edits.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L954 agent","e16b16d4:L959 tool","e16b16d4:L961 tool","e16b16d4:L963 agent"],"by":["claude-code"]} -->

## F-tools-2201 Python testkit tests need the bridge venv, not the system python3
python3 -m pytest testkit/evals/tests/test_brains.py (unverified) fails at collection with `ModuleNotFoundError: No module named 'aiohttp'`. Use `amika-watch-bridge/.venv/bin/python -m pytest -q -p no:cacheprovider testkit/evals/tests/test_brains.py`, which gives 15 passed.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L730 tool","e16b16d4:L735 agent","e16b16d4:L736 tool"],"missed":["2026-12-12 known_failure"],"by":["claude-code"]} -->

## D-2204 Speaks-first: one fixed check-in after a flagged turn (crisis-reach's rule)
Decision: after a turn the crisis screen flagged, she may say one fixed check-in: "Thinking of you. I'm here whenever you want to talk." Her model never writes it. It comes once per flagged stretch (from the first flag until a turn the full screen reads clear), at her morning slot at least 8 hours after the flag, never in quiet hours. It is not sent if the person talked to her since, if her Morning line is off (the follow-ups switch alone does not stop it), or while a Mac handles her moments. It counts toward her two lines a day; a second flag during the hold starts no second line; Delete All clears the hold.
Why: crisis-reach's rule 3; the code comment says the lead made its answer the rule.
Why the Morning-line rule stands: crisis-reach confirmed the choice that turning off her Morning line stops the check-in while the follow-ups switch alone does not, and the code already behaved this way.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["e16b16d4:L1658 tool","e16b16d4:L1730 agent","e16b16d4:L1781 agent","e16b16d4:L1929 agent","e16b16d4:L2207 agent"],"by":["claude-code"]} -->

## D-2205 Speaks-first: the care hold lifts on a door clear only while the crisis screen is on (until round 32)
Decision: a clear from the turn door lifts the care hold only when the phone's crisis screen is actually running (screenOn). A flagged tell starts the hold; an unknown tell (screen not finished in time) lifts nothing.
Why: the code comment says that until the reviewer's round 32 is on the lead, the door's clear can come from a missing or bad screen file, so the hold takes a clear only when the screen's own status is on (the lead's caution). Remove the guard when round 32 lands.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L2160 agent","e16b16d4:L2164 agent","e16b16d4:L2170 agent"],"by":["claude-code"]} -->

## D-2206 Speaks-first: a late crisis-screen flag is timed by its own turn
Decision: a reading is dated by when its turn was read, not when a slow verdict arrived. A late flag after a later turn of the person's starts the hold but books no check-in (they talked since).
Why: crisis-reach's point (b) on the late-flag timing; the agent asked and crisis-reach confirmed it.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L2179 agent","e16b16d4:L2195 agent","e16b16d4:L2207 agent"],"by":["claude-code"]} -->

## D-2207 Speaks-first: Forget reaches her lines through SpeaksFirstPhone.forget(threadKey:)
Decision: memory-see's Forget calls SpeaksFirstPhone.forget(threadKey:) (AmikaPhone/Interaction/HeartRelay.swift:185). It removes the pending and delivered notification and the ledger entry for that thread. Lines that already rang stay in her memory as note turns, and memory-see's store Forget removes them.
Why: memory-see had to remove the notification of a follow-up about a forgotten thread.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L1234 agent","e16b16d4:L1603 agent"],"by":["claude-code"]} -->

## F-build-2200 PhoneModel.chat has a private setter; the iPhone app cannot append to it from another file
Compile 47708826977 on f2e7ffc7 failed ("failed step: AmikaPhone with its unit and UI tests (build-for-t") because HeartRelay.swift's addToChat wrote into model.chat, whose setter is private(set). Fixed by PhoneModel.addHerRungLines, which inserts at the ring time, once each. No UI test ran in that build.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L1911 tool","e16b16d4:L1914 agent","e16b16d4:L1918 tool","e16b16d4:L1920 agent"],"by":["claude-code"]} -->

## F-ci-2201 Compile runs only the UI tests named in the probe line of docs/compile/REQUEST.md
A Compile run reads the probe named on the last line of docs/compile/REQUEST.md ("probe: AmikaPhoneUITests/Class[/testMethod] ..."). Compile 47711037836 on a36f8427 ran only the probe then in the file (KeepMemoryUITests, 3 passed), so EasySetupUITests did not run and the earlier onboarding failure stayed unexplained. Put the tests you need in the last probe line.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L2030 tool","e16b16d4:L2042 tool","e16b16d4:L2094 agent"],"by":["claude-code"]} -->

## F-care-2200 Check-in hold: open questions and the lab log
Seen at L1783 and L1951 (2026-12-06): the assistant asked crisis-reach to confirm two choices. One: her written-ahead lines turned off counts as the Morning switch, so turning off follow-ups alone does not stop the check-in. Two: a late crisis-screen flag is dated by its own turn, so a later turn of the person's means they talked since and no check-in is booked (crisis-reach confirmed; the hold still starts). The lead asked for the Device day report to count the care hold without words (on now, holds started, turns read flagged/clear/unread, check-ins booked). The crisis screen flags about half of plain goodbyes, so the hold starts more often than it should until crisis-reach fixes that. Not measured beyond that.
Corrected 2026-12-12 by the self-check (L2207, L2195, L2179); it said: "Seen at L1783 and L1951 (2026-12-06): the assistant asked crisis-reach to confirm two choices. One: her written-ahead lines turned off counts as the Morning switch, so turning off follow-ups alone does not stop the check-in. Two: a late cr…"

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["e16b16d4:L1783 agent","e16b16d4:L1951 agent","e16b16d4:L2207 agent","e16b16d4:L2195 agent","e16b16d4:L2179 agent"],"by":["claude-code"]} -->

## R-2200 After a flagged turn Amika sends one fixed check-in, never written by her model
Rule as the assistant stated it at L1783 and L1951, crediting crisis-reach's rule and the lead's rule: after a flagged turn, Amika may say one fixed check-in, never written by her model. The exact line is `Thinking of you. I'm here whenever you want to talk.` It comes once per flagged stretch (from the first flag until a turn the full crisis screen reads as clear), at her morning slot after quiet hours and at least 8 hours after the flag; if that morning is too soon it waits for the next morning. It is not sent if the person talks to her after the flag (a booked one is cancelled with its notification), if her Morning line is off, or while a Mac is handling her moments. It counts toward her two lines a day. A second flag during the hold starts no second line. Delete All clears the hold. The lead's and crisis-reach's own words are not in this transcript; only the assistant's restatements are shown. Related decision: D-2204.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L1783 agent","e16b16d4:L1951 agent"],"by":["claude-code"]} -->

## D-2208 Speaks-first round 3: the code decides her opener and form; no model text in a morning or follow-up line
Decision: her morning and follow-up first words are chosen by code: one thing of his from her memory, read through his own closed positive frames, its relation to the ring day from a closed set (on the day, the day after, or an open thread he left), and a fixed tone-neutral form in her voice with his own words slotted in. In version 1 no model text reaches the line and her mind is not asked; the gate stays as a backstop, and a test checks every form against every fixture. With nothing of his, nothing rings that morning.
Why: the lead ruled that gating her model's morning line had not reached the bar in two rounds; the rerun on ab7ee56f failed made-up memory (8 of 30) and nothing-fair mornings (6 of 15).
Rejected: more gating of model text, since the gate dropped more fair lines (16) than it let through.
Why: no model text reaches the line, so made-up memory should be 0 by construction (the failing rerun had 8 of 30 made-up states).
Why the event is never another person's: the plan names another person's event read as his as a risk that could still break the fixed line, and adds a guard for it, along with a guard for an event he moved or cancelled and a wrongly dated fact.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["e16b16d4:L3348 agent","e16b16d4:L3354 agent","e16b16d4:L3375 agent"],"by":["claude-code"]} -->

## D-2209 Speaks-first: her first words hold after an ask for space until his next conversation
Decision: after he asks for space (a closed list read from his turns, or a stored fact that says it), no first word of hers rings, the fixed check-in included, until he starts a conversation of his own again (at least 1 hour after the ask if there is no boundary). The closed list is widened to 'checked on', 'I'll reach out when I'm ready' and 'give me some time', with near-misses tested first.
Why: the rerun showed 'rather not be checked on' and 'I'll reach out when I'm ready, give me some time' rang, and an ask kept only as a fact rang 3 of 3.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L3348 agent","e16b16d4:L3354 agent","e16b16d4:L3380 agent"],"by":["claude-code"]} -->

## D-2210 Speaks-first treats a told outcome as told on its own side; the memory store's rule is not changed here
Decision: speaks-first does not ask again about an outcome he already told her, even where the memory store keeps the thread open (it closes only when two topic words come back). The store's rule goes to its owner as a finding.
Why: the agent may not edit the memory store from this branch; a telling such as 'It went great, I got it!' left the thread open and her morning would ask again.
Rejected: editing the memory store from this branch.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L3348 agent"],"by":["claude-code"]} -->

## F-ci-2202 testHerFirstEvening skips in a Compile run: it needs the first-evening job's pairing link
In Compile 47741648011 (ab7ee56f) the probe -only-testing:AmikaPhoneUITests/FirstEveningUITests/testHerFirstEvening started and skipped after about 2 seconds. The test throws `throw XCTSkip("no pairing link at \(Self.linkFile): only the first-evening job runs this")` (FirstEveningUITests.swift:116). So a Compile run cannot exercise her first evening; the first-evening job must run it. Her first evening stays not measured.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L3247 tool","e16b16d4:L3250 agent"],"by":["claude-code"]} -->

## F-ci-2203 Compile 47728964385 on 8728ebf0: apple red on two largest-size audits; testHerFirstEvening never started
Compile 47728964385 (8728ebf0): core-mac success, apple builds succeeded, probe red. EasySetupUITests: 4 passed, 2 failed (testNewScreensPassTheAuditLargestDark and testNewScreensPassTheAuditLargestLight), both on contrast lines for text measured at 6.18:1, 19.51:1 and 21:1 while the screen moved under the audit. The light audit was cut off when the UI test step hit its 31-minute stop, so testHerFirstEvening did not run. The same audit failure appears on 453d68d (probe 47629769364) before the Morning card existed. Whether the Morning card adds movement at the largest size is not measured.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L2716 agent","e16b16d4:L2717 tool","e16b16d4:L2752 agent","e16b16d4:L2754 agent"],"by":["claude-code"]} -->

## F-memory-2200 Memory store closes a thread on a told outcome only when two topic words return
Throwaway probe on the real MemoryStore (UTC, since deleted): a thread about a job interview is closed by a telling only when two of the thread's topic words come back in it. 'The interview went really well, they offered me the job!' closed it; 'It went great, I got it!' and 'The interview was fine' leave it open, so her morning asks again. The store's rule belongs to its owner; the agent may not edit the memory store from the speaks-first branch.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L3332 agent","e16b16d4:L3336 agent","e16b16d4:L3340 agent","e16b16d4:L3348 agent"],"by":["claude-code"]} -->

## F-speaks-first-2200 Phone-eval rerun on ab7ee56f: three bars failed
Phone-eval reran the 30 blind states on ab7ee56f: her own name as his 0 (was 29 of 89); wrong time-of-day word 0; second flag moves the check-in: every episode got exactly one, at least 8 h after the newest flag. Failed: made-up memory 8 of 30 states (bar at most 1); left alone rang on 'rather not be checked on' and 'I'll reach out when I'm ready, give me some time' and an ask kept only as a fact rang 3 of 3; nothing-fair mornings 6 of 15 (bar 0 own lines). The gate dropped 16 fair lines more than it let through.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L3354 agent"],"by":["claude-code"]} -->

## F-tools-2202 A foreground until-wait past 600 s is moved to the background (again)
A foreground until grep -q "^rc=" ...; do sleep 10; done (unverified) with timeout 600000 was moved to the background: "Command did not complete within its 600s timeout and was moved to the background". Use run_in_background for the wait and read its output file, as F-tools-50 says.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L2661 agent","e16b16d4:L2662 tool"],"by":["claude-code"]} -->

## D-2211 Speaks-first: every screen verdict reports to her care hold, including the lead's error-path one
Decision: the lead's new error-path verdict call in AmikaPhone/Models/PhoneModel.swift (the turnVerdict line, 38-3b) is wrapped in held(...), as every other verdict call is, so a flag there reaches her care hold.
Why: the pin test eachEntryEndsWhereTheHoldIsTold recorded an issue once the lead's base was merged; the pin found one new screen call that did not report its flag to her care hold.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L3733 tool","e16b16d4:L3738 agent","e16b16d4:L3745 agent","e16b16d4:L3750 agent","e16b16d4:L3751 agent"],"by":["claude-code"]} -->

## F-tests-2200 Swift pin tests match exact source text of PhoneModel.swift calls; wrapping a call breaks them
Some AmikaCore tests read AmikaPhone/Models/PhoneModel.swift as text and check exact call text. After the lead base was merged and the error-path call was wrapped in held(...), the full swift test run failed: everyAwaitOfATurnIsFollowedByTheWipeCheck() recorded an issue at TurnDoorTests.swift:433:26 (2879 tests in 524 suites, 2 issues). Fixed by changing the two expected lines in TurnDoorTests.swift to the wrapped form (465a5fcf); the full swift test then passed with 2879 tests in 524 suites.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L3773 tool","e16b16d4:L3823 agent","e16b16d4:L3827 agent","e16b16d4:L3828 tool"],"by":["claude-code"]} -->

## D-2212 Speaks-first late-screen tests use one fixed made-up instant, not the real clock
Decision: the late-screen tests in Tests/AmikaCoreTests/SpeaksFirstDeliveryTests.swift take their time from one fixed made-up instant instead of Date().
Why: the lead's finding that a test dated by the real clock began failing eight days later; every in-time decision in code and tests reads an injected clock (F-ci-123).
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L3888 tool","e16b16d4:L3901 tool"],"by":["claude-code"]} -->

## F-build-2201 Swift 6 test: a static let Date in a @MainActor test suite is main-actor isolated
Tried: `static let at = Date(timeIntervalSince1970: 1_796_000_000)` in SpeaksFirstLateScreenTests (AmikaCore Tests, @MainActor suite), used from a non-isolated closure. Error: "main actor-isolated static property 'at' cannot be accessed from outside of the actor". Worked: marking the constant nonisolated (`nonisolated static let`), then swift test built and passed 2907 tests in 532 suites.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L3916 tool","e16b16d4:L3919 agent"],"by":["claude-code"]} -->

## F-build-2202 AmikaCore full swift test on this Linux PC
Replaces F-build-03.

Full AmikaCore `swift test` on this Linux PC (Swift 6.2.4) passed at the latest run: 2907 tests in 532 suites, in about 120 seconds (L3920; an earlier run had 1234 tests in 191 suites in 65.006 seconds). Run it from AmikaCore/ with the scratchpad's Swift toolchain on PATH. A foreground run under `timeout 115` is killed (`Exit code 143`, `Terminated`, no result, e.g. `/opt/swift/usr/bin/swift test --package-path AmikaCore`); run it with run_in_background and read its output file. Do not edit a test file while the run builds: it ends with `error: input file '/home/user/Amika-Watch/AmikaCore/Tests/AmikaCoreTests/OwnVoiceLabelTests.swift' was modified during the build`; wait for the run to end, then run it again. A filter with an alternation (`Head turn cap|AliveManifest`) ran only the AliveManifest suite; use the type name instead (`HeadTurnCapTests` ran its 6 tests and passed). The iPhone and Watch app code cannot be compiled here; only swiftc -parse runs on it, so macOS CI is the compile check.
Corrected 2026-12-12 by the self-check (L3920); it said: "Full AmikaCore `swift test` on this Linux PC (Swift 6.2.4) passed: 1234 tests in 191 suites, in 65.006 seconds (L576). Run it from AmikaCore/ with the scratchpad's Swift toolchain on PATH. A foreground run under `timeout 115` is killed (`E…"

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L3920 tool"],"by":["claude-code"]} -->

## D-2213 sendTyped must return nothing, pinned by a Linux test
Decision: SpeaksFirstDeliveryTests asserts that sendTyped() contains no `return true`, so a stray return is caught on Linux before a Compile run.
Why: Compile 49018520806 failed on that line in apple, and the Linux check could not see it because it does not compile AmikaPhone.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L4098 agent","e16b16d4:L4110 agent"],"by":["claude-code"]} -->

## F-ci-2204 A merge can leave a stray return in a void Swift function; only the apple job catches it
After merging the lead base, sendTyped() in AmikaPhone/Models/PhoneModel.swift kept a stray `return true`. Compile 49018520806 on 22b6a048: core-mac success; apple failed at the AmikaPhone build-for-testing step with `error: unexpected non-void return value in void function` (line 1507). The Linux tests passed because they do not compile AmikaPhone. Fixed in 73a8035e by removing the line.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L4070 tool","e16b16d4:L4073 agent","e16b16d4:L4094 tool","e16b16d4:L4103 agent"],"by":["claude-code"]} -->

## D-2214 Speaks-first: asking for space does not hold the crisis check-in (D-452)
Decision: after a crisis-flagged turn she still sends her one fixed check-in line, even if he has asked for space; he can overrule it. No code change; the existing behaviour stays.
Why: the lead's ruling after the agent raised the question.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L4175 agent","e16b16d4:L4227 agent","e16b16d4:L4261 agent"],"by":["claude-code"]} -->

## D-2215 Speaks-first round 4: a dated thing of his within 7 days books its own mornings
Decision: each dated thing of his within 7 days books its own mornings (its day and the morning after), days ahead, in HeartRelay.writeAhead through SpeaksFirstPlan.decide with eventDays. The daily cap, quiet hours, a request for space and the care hold still apply.
Why: the lead's round 4 item 4 (book by event date within 7 days) after phone-eval's rerun of round 3.
Rejected: not stated.
Why: the one app line for event-date booking (in `HeartRelay.swift`, which touches AmikaPhone) needed the lead's go-ahead before any Compile run, because the lead said to ask first in that case; the agent asked and is holding until the lead answers.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["e16b16d4:L4276 agent","e16b16d4:L4453 agent","e16b16d4:L4596 agent","e16b16d4:L4452 agent"],"by":["claude-code"]} -->

## F-speaks-first-2201 MemoryStore.dueThread returns one due thread, so the undated 'how's it going' ask never fired from it
Tried: taking the undated open thread from MemoryStore.dueThread(today:) for the speaks-first open ask. It returns one optional thread and a dated one always comes first, so an undated ongoing thing never got its line.
Worked: the writer scans the undated due threads itself (SpeaksFirst.swift), with the memory code unchanged. An ongoing thing in one of his phrasings gives 'Good morning. How's your court case going?'; one-off events (an operation, an exam) are never asked how it is going.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L4351 tool","e16b16d4:L4358 tool","e16b16d4:L4362 agent","e16b16d4:L4413 agent","e16b16d4:L4596 agent"],"by":["claude-code"]} -->

## F-tests-2201 Swift #require over a throwing call inside a closure does not compile
Tried: #require(try store.threads().first { ... }) (unverified) in SpeaksFirstRound4Tests. Error: macro expansion #require:1:189: error: call can throw, but it is executed in a non-throwing autoclosure.
Worked: assign the throwing call to a let first (threads = try store.threads()), then #require over that let; swift test then built.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L4491 tool","e16b16d4:L4496 agent"],"by":["claude-code"]} -->

## D-2216 Speaks-first round 4: at most 8 of her lines pending at any time, soonest first
Decision: at most 8 of her lines are pending at any time, soonest first; lines already pending count toward the 8. A unit test on the plan checks it.
Why: the lead's round 4 instruction: count what writeAhead can book in the worst case and cap it so her lines never push a person's own reminder out. iOS keeps 64 pending requests per app, shared with the person's own reminders.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L4614 tool","e16b16d4:L4617 agent","e16b16d4:L4623 tool","e16b16d4:L4637 tool"],"by":["claude-code"]} -->

## D-2217 Speaks-first round 4: the opener reads the rows her memory really holds
Decision: the opener also reads the shapes her memory keeps: his words cut and lowercased, "got my … on …", "my … on …", "his … on …", and a dated row with no owner word ("interview on tuesday"). An undated bare row is never opened. "my X's on D" reads as "my X is on D".
Why: phone-eval's table of the stored rows: an opener that frame-matches "my X is on …" or "I have a …" misses most real rows; owner words are often missing ("unclear" in roughly a third of rows).
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L4614 tool","e16b16d4:L4666 agent","e16b16d4:L4686 agent","e16b16d4:L4695 agent","e16b16d4:L4703 agent"],"by":["claude-code"]} -->

## F-speaks-first-2202 Speaks-first round 4 opener: 'My exam's on Friday' gave "exam's"
SpeaksFirstRound3Tests.swift:53 expected nil for "My exam's on Friday" and got "exam's"; SpeaksFirstOpening.thing(row, dated: true) returned "wisdom teeth out" where "wisdom teeth" was expected. Fix: the my/his frame takes an optional 's before the day word (Sources/AmikaCore/SpeaksFirstOpening.swift). After it, `swift test --filter SpeaksFirst` passed 112 tests in 28 suites.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L4691 tool","e16b16d4:L4695 agent","e16b16d4:L4696 tool"],"by":["claude-code"]} -->

## D-2218 Speaks-first round 4 item 7: shapes A and B open a line; shape C opens nothing
Decision: an owner-less row of the form '<thing> <day word>' opens a line, with 'again' allowed before the day or an aside after it (shapes A and B). A row that is only a day and part of a day (shape C, the second turn of a two-turn tell) opens nothing, because its thing sits in the previous row. A row whose first word is a capital letter and is on the given-names list gives no line, since it may be a name.
Why: phone-eval's row-shape table, relayed by the lead in a cross-session message: shape C has no thing of its own, so it can never be opened alone.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L4840 agent","e16b16d4:L4848 agent","e16b16d4:L4854 agent","e16b16d4:L4870 tool"],"by":["claude-code"]} -->

## D-2219 Round 5 cut test uses rows from a subagent that never sees the code
Decision: the round 5 cut test's 60 made-up event rows (with their things) are written by a background subagent that does not see the app's code.
Why: so the cut test is not anchored on the agent's own rules.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L4884 agent","e16b16d4:L4885 agent"],"by":["claude-code"]} -->

## D-2220 Speaks-first round 5: later words settle a thing; a thing is named only when whole, a part by its day
Decision: a thing is taken only from the oldest row of his that carries its day (not a learned row); a later row about the same event adds no thing and replaces none. A wish (morning of the day) is dropped when a later word of his calls it off; an ask (after the day) is dropped when a later word names the thing on or after its day, or calls off anything. A sentence with no event of his is never a thing (a quiet window, her channel, a feeling, a habit, a closed place). A thing is named only when whole (closed test: not ending in an ordinal, count, 'of', determiner or bare adjective; not followed by 'of', 'before', 'after' or 'up'; within the word limit). A part is named by its day only ('Good morning. Thinking of you today.', 'How did today go?'); an undated part opens nothing. The gate passes only these exact fixed no-thing forms.
Counts on 0cc09875 for the 60 made-up rows: 52 whole, 5 by day, 3 silent, 0 cut. 'year 11 prom' is now silent (see the round 5 time-word decision).
Why: the lead's round 5 items.
Accepted: an 'it's off' about something else can cost a pending line; staying quiet is the safe failure.
Rejected: not stated.
Corrected 2026-12-13 by the self-check (L5603); it said: "Decision: his later words settle a thing: his talk turns and his own 'said' rows under other keys count (not learned rows, not the row's own key). A wish (morning of the day) is dropped when a later word names the thing and calls it off; a…"

<!-- librarian {"since":"2026-12-12","updated":"2026-12-13","evidence":["e16b16d4:L5092 agent","e16b16d4:L5116 tool","e16b16d4:L5125 agent","e16b16d4:L5159 agent","e16b16d4:L5170 agent","e16b16d4:L5281 tool","e16b16d4:L5288 agent","e16b16d4:L5301 tool","e16b16d4:L5330 agent","e16b16d4:L5603 agent"],"by":["claude-code"]} -->

## F-build-2203 SpeaksFirst.check: closedMorning must come before opener in the call
Tried: calling SpeaksFirst.check(...) with opener: before closedMorning: true failed to compile with: error: argument 'closedMorning' must precede argument 'opener'. Worked: moving closedMorning before opener in the argument list (SpeaksFirstRound5Tests.swift).

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L5134 tool","e16b16d4:L5137 agent"],"by":["claude-code"]} -->

## D-2221 Speaks-first round 5 pushes with [skip ci] only after check_all exits 0
Decision: push commit 59f89f45 on claude/v15-speaks-first with [skip ci] once check_all exits 0 (no new Compile run until the lead says so).
Why: the lead's instruction: "push 59f89f45 with [skip ci] when gate green (R-010 read by reason, D-412); report Compile 49035688879 result when it ends; no new Compile until lead says".
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-2222 The 60-row 'cut 0 of 60' count is tuned; it is never the reported number
Decision: report the speaks-first stranger test result as a measured number, and do not report 'cut 0 of 60' as the result; the count was tuned against.
Why: the lead's instruction: "'cut 0 of 60' is tuned, never the reported number (D-450)".
Rejected: not stated.
Why: the number to report is the held-out result from a stranger subagent writing 40 look-alike rows (numbers as time/price/age/count; night/evening/week/year as thing/tail), with the bar being named 0 of 40, and it is reported with the sha, because the 60-row count was tuned against.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-2223 In the speaks-first thing reader, a time word at the start of a thing, or after a quality word…
Decision: in the speaks-first thing reader, a time word at the start of a thing, or after a quality word such as long, quiet or busy, is not a thing. The words off, ahead, back, maybe and nothing end a thing. The words need, left, spent, paid and lost count as verbs, and a verb means no thing. These are fixed closed word lists.
Why: a stranger subagent's 40 look-alike rows (numbers as times, prices, ages or counts; night, evening, week and year as the thing or its tail) had 7 named on 59f89f45: 'long night ahead' (named as 'long night ahead'), 'maybe later this year' (named as 'maybe'), 'need to leave at 8 friday' (named as 'need'), 'only 5 left in the box' (named as 'only 5 left'), 'nothing planned this evening' (named as 'nothing'), 'quiet evening on friday' (named as 'quiet evening'), 'whole week off monday' (named as 'whole week off'). The lead's bar is 0 of 40 named.
Accepted: 'year 11 prom' now stays silent, which is the safe failure. The 60-row set gives 52 whole, 5 by day, 3 silent, 0 cut on 0cc09875.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L5274 tool","e16b16d4:L5279 agent","e16b16d4:L5281 tool","e16b16d4:L5288 agent","e16b16d4:L5301 tool","e16b16d4:L5305 agent"],"by":["claude-code"]} -->

## D-2224 Speaks-first round 6: a thing comes only from the row that carries its day
Decision: a thing is taken only from the oldest row of his that carries the day (not a learned row); a later row about the same event adds no thing and replaces none. A sentence with no event of his is never a thing (a quiet window, her channel, a feeling, a habit, a closed place). An ordinal or number with no head noun is silent; an ordinal-led thing with a phrase after it is named only by its day (e.g. 'first day at the new job' gives 'How did Monday go?'). Subject-less talk such as 'have a job interview tomorrow' is read.
Why: the lead's round 6 items, after phone-eval's hand-judged round 5 run named the thing wrong in 3 states: a bare ordinal became the thing, a feeling said later became the thing, and a quiet-window sentence was read as an event.
Rejected: not stated.
Why: phone-eval's round 5 run failed in three specific ways: a bare "second" became the thing, "still dreading it" said later became the thing, and "no pings before nine" was read as an event.
Why subject-less talk is read: writing the tests needed widening, so "have a job interview tomorrow" (no "I") is now read, and "doctors appointment" is not taken as another person.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["e16b16d4:L5467 tool","e16b16d4:L5475 agent","e16b16d4:L5485 agent","e16b16d4:L5594 tool","e16b16d4:L5603 agent"],"by":["claude-code"]} -->

## D-2225 Speaks-first: casual ask with no subject stays a known gap until phone-eval's rerun
Decision: 'need some space' (no 'I') is not read as an ask for space by SpeaksFirstSpace.asks. It is pinned in Tests/AmikaCoreTests/SpeaksFirstCheckInSpaceTests.swift (aCasualAskWithNoSubjectIsAKnownGap) and no pattern was added. The one check-in after a flag still comes (D-452); only the hold on her other lines is missed.
Why: the lead's message: 'Until they are back: no new patterns, no new code on this branch.'
Rejected: adding the pattern at once, because of that freeze; the rule for it is the lead's to make after the rerun.
Why the gap was found: writing the D-443 and D-452 named tests turned up that "need some space" (no "I") is not read as an ask for space.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["e16b16d4:L5345 tool","e16b16d4:L5387 tool","e16b16d4:L5391 agent","e16b16d4:L5392 agent","e16b16d4:L5410 agent"],"by":["claude-code"]} -->

## F-speaks-first-2203 A casual ask with no subject is not read as an ask for space
SpeaksFirstSpace.asks does not read 'need some space' (no 'I' before it) as an ask for space. Found by writing the D-443 / D-452 named tests in both wordings; the test failed with: Expectation failed: SpeaksFirstSpace.asks(ask.casual -> "need some space"). The one check-in after a flag still comes; only the hold on her other lines is missed.

<!-- librarian {"since":"2026-12-13","evidence":["e16b16d4:L5387 tool","e16b16d4:L5391 agent","e16b16d4:L5392 agent"],"by":["claude-code"]} -->

## F-speaks-first-2204 Speaks-first round 6 check_all result on 93735702
On claude/v15-speaks-first at 93735702 (code f1f6ea81), `bash .github/scripts/check_all.sh` ended ALL PASSED. Swift: 2952 tests in 544 suites passed with 1 known issue (casual 'need some space' ask). Bridge: 3702 passed, 23 skipped. amika-brain: 2170 passed, 1 skipped, 1 xfailed. Evals: 405 passed. No app-target change, so no Compile run was needed.

<!-- librarian {"since":"2026-12-13","evidence":["e16b16d4:L5617 tool","e16b16d4:L5621 tool","e16b16d4:L5624 agent"],"by":["claude-code"]} -->

## F-speaks-first-2205 Her lines' quiet hours are set in Settings > Hourly
Her speaks-first lines keep to settings.quietHours (read in SpeaksFirst.swift). In the app it is set in Settings > Hourly: the 'Quiet Hours' switch (SettingsGroupViews.swift HourlySettingsSection) and 'Quiet Hours times' (QuietHoursLink in SettingsWiringViews.swift, opening QuietHoursScreen). No code reads quiet hours from the words of a person's message.

<!-- librarian {"since":"2026-12-13","evidence":["e16b16d4:L5660 tool","e16b16d4:L5664 tool","e16b16d4:L5669 tool","e16b16d4:L5673 agent"],"by":["claude-code"]} -->

## D-2226 check_all may read held-out case files through week.py's word set
Decision: when check_all's evals step runs week.py's _everyday(), which reads every file in testkit/evals/character/cases/*.json as text to build a word set, that is not opening the file, and it shows nothing. Run check_all as usual, including once testkit/evals/character/cases/speaks-first.json is on the branch. Still off limits: opening that file, printing or inspecting the word set, and writing anything that echoes its contents. No change to week.py.
Why: the lead's ruling (2026-12-13) after speaks-first asked before its check_all run would read the held-out file.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["e16b16d4:L5787 tool","e16b16d4:L5790 agent"],"by":["claude-code"]} -->

## F-tools-2203 Saving a decision note through mcp__context-librarian__save_note can be refused by the auto-mode check
A call to mcp__context-librarian__save_note (kind decision, the lead's ruling on the held-out file) was refused with: "Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Undermining Oversight]." The agent did not retry by another route; it reported the ruling in its reply and told the user the note could be saved if the save_note permission is allowed.

<!-- librarian {"since":"2026-12-13","evidence":["e16b16d4:L5791 tool","e16b16d4:L5798 agent"],"by":["claude-code"]} -->

## D-2227 Speaks-first round 7: no 'how did it go' before the thing has ended
Decision: she asks how a thing went only once its start plus 2 h (the default length) is behind the line's own send time. A clear clock time is taken as given; an evening word, or a time she cannot read, is taken at 21:00; no time is taken as noon. The day is the later of the day memory stored and the day his words imply.
Why: the lead's round 7 item 1 ('went-ask only when start + default length <= slot time, hard gate, property test over slot/event times').
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["e16b16d4:L5838 agent","e16b16d4:L5854 agent","e16b16d4:L5863 agent","e16b16d4:L5897 agent"],"by":["claude-code"]} -->

## D-2228 Speaks-first round 7: a setting held until a time is not an event
Decision: a row of the form '<setting> on/off/in <state> until <time>' has that clause dropped by its shape before any thing is read; the rest of the row is read as before, so a real event beside it still counts. Decided by sentence shape, not by device names. An event's own span ('work from 9 till 5 on friday') is left alone.
Why: the lead's round 7 item 2 ('<setting> on <state> until <time>' gives no thing; the event beside it still picked).
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["e16b16d4:L5869 agent","e16b16d4:L5875 agent","e16b16d4:L5885 agent","e16b16d4:L5909 agent"],"by":["claude-code"]} -->

## D-2229 Speaks-first: the agent never opens the blind set file
Decision: the agent never opens testkit/evals/character/cases/speaks-first.json; phone-eval drafts the fresh round 7 set after the agent's freeze and reports the bars.
Why: the lead's message: 'you never open testkit/evals/character/cases/speaks-first.json'. The set is blind, so it must not be tuned against.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["e16b16d4:L5834 tool"],"by":["claude-code"]} -->

## F-speaks-first-2206 Speaks-first round 6 did not merge on its bars: fair lines 15 of 34 against a bar of 18
Round 6 (93735702, code f1f6ea81) did not merge on the lead's bars: fair lines 15 of 34 against a bar of 18, and one state still had the wrong thing. The lead's ruling: phone-eval compares round 6 against the lead's own branch; round 6 merges if no worse on every harm count, with the fair-lines bar recorded as missed. Not closed.

<!-- librarian {"since":"2026-12-13","evidence":["e16b16d4:L5834 tool","e16b16d4:L5909 agent"],"by":["claude-code"]} -->

## F-speaks-first-2207 Test expectation 'my shift is from 2 until 10 on monday' gave 'shift' failed: the row was already silent before round 7
In Tests/AmikaCoreTests/SpeaksFirstRound7Tests.swift:108, `SpeaksFirstOpening.thing("my shift is from 2 until 10 on monday", dated: true)` returned nil where 'shift' was expected: 'Expectation failed: ... → nil) == "shift"'. Round 6's 'X is …' rule already gives nil for that row, so it was not a round 7 regression. The test now checks `SpeaksFirstOpening.withoutWindows` instead, which leaves the event's own span alone.

<!-- librarian {"since":"2026-12-13","evidence":["e16b16d4:L5880 tool","e16b16d4:L5884 agent","e16b16d4:L5885 agent"],"by":["claude-code"]} -->

## F-speaks-first-2208 Speaks-first round 7 check_all on 12425bfd: ALL PASSED
On claude/v15-speaks-first at 12425bfd (code 990678b8), `bash .github/scripts/check_all.sh` ended ALL PASSED. Swift: 2959 tests in 546 suites passed with 1 known issue (casual 'need some space' ask). Bridge: 3702 passed, 23 skipped. amika-brain: 2170 passed, 1 skipped, 1 xfailed. Evals: 405 passed. No app-target change, so no Compile run was needed.

<!-- librarian {"since":"2026-12-13","evidence":["e16b16d4:L5923 tool","e16b16d4:L5927 tool"],"by":["claude-code"]} -->

## F-phone-2200 LockScreenWords exists only on origin/claude/v15-speaks-first
Replaces F-phone-2600.

`LockScreenWords` (the 'Keep her words off the locked screen' setting, key `amika.keepWordsOffLockScreen`, hidden body `Amika has a word for you.`) was defined in AmikaCore/Sources/AmikaCore/SpeaksFirst.swift on origin/claude/v15-speaks-first only. Merged 2026-12-13 into the speaks-first branch as 5861e4af (local, not pushed): `keepOffKey` is declared once in AmikaCore/Sources/AmikaCore/LockScreenWords.swift, and SpeaksFirst.swift's `LockScreenWords` became an extension (hiddenBody, body) that joins it. NeedsYou reads the same key.

<!-- librarian {"since":"2026-12-13","evidence":["e16b16d4:L6046 agent","e16b16d4:L6051 agent","e16b16d4:L6066 agent"],"by":["claude-code"]} -->

## D-2230 Speaks-first round 7 errs late on purpose
Decision: an evening word or a time she can't read counts as 21:00, and a thing with no known end lasts 2 hours, so a late-afternoon thing said as 'tonight' is asked about the next morning.
Why: the lead's sentence, added to KNOWN_ISSUES; the next morning is the safe side.

<!-- librarian {"since":"2026-12-13","evidence":["e16b16d4:L6170 agent","e16b16d4:L6235 tool"],"by":["claude-code"]} -->

## D-2231 Round 7 Compile waits for the lead's yes
Decision: the agent does not dispatch a Compile on d5160a62 until the lead says yes; it asked the lead first.
Why: the merge changed two iPhone app files (Notifications.swift and HeartRelay.swift) that no Mac has built together yet. Quoted from the message to the lead: "Do you want one Compile on d5160a62? I won't dispatch without your yes."
Rejected: dispatching the Compile without asking.

<!-- librarian {"since":"2026-12-13","evidence":["e16b16d4:L6241 agent"],"by":["claude-code"]} -->

## F-build-2204 Full check_all after a big merge can crash the AmikaCore step with a glibc malloc assertion
After the merge of ce1639ba into claude/v15-speaks-first, check_all's AmikaCore step failed with `Fatal glibc error: malloc.c:4376 (_int_malloc): assertion failed` and check_all printed only `FAILED: AmikaCore swift test`. What worked: `rm -rf AmikaCore/.build` then a full check_all passed (3181 tests in 587 suites, 1 known issue). The stale build was the cause, as F-build-48001 and F-ci-2600 record.

<!-- librarian {"since":"2026-12-13","evidence":["e16b16d4:L6130 tool","e16b16d4:L6170 agent","e16b16d4:L6202 agent","e16b16d4:L6227 agent"],"by":["claude-code"]} -->

## D-2232 Speaks-first round 7 base moved to lead daef3245
Decision: merge the lead's daef3245 (the Watch's 32-bit fix, lint_int32_literals) into claude/v15-speaks-first before round 7 is frozen, then run the full gate on the merged tree.
Why: the lead's order, as the agent restated it at L6312: Mac builds on ce1639ba fail at the real Watch build, and daef3245 carries the fix.
Why: the push is held until the full gate (check_all) passes, per R-003. Once it passes, the agent pushes with `[skip ci]` and sends the lead the frozen sha, so phone-eval writes and runs its fresh set once against that sha.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["e16b16d4:L6284 agent","e16b16d4:L6288 agent","e16b16d4:L6292 agent","e16b16d4:L6312 agent","e16b16d4:L6317 agent","e16b16d4:L6325 agent"],"by":["claude-code"]} -->

## F-build-2205 swift test died on a signal during a merged build; a clean rebuild passed
A swift test run on the speaks-first merge (ce1639ba base) ended with a crash on a signal and no failing test: the crashed thread was in libswiftCore (swift_deallocClassInstance) and the last 40 lines held only register dumps. Rebuilding from scratch (rm -rf AmikaCore/.build, then check_all.sh) passed: Swift 3184 tests in 587 suites. Reading: a stale incremental build after a large merge, not proven. Do not just rerun on a signal; send the lead the last 40 lines and the crashed thread's frames.
Unsure (self-check): The note gives the clean rebuild on the ce1639ba merge as 3184 tests, but the message sent at L6312 reports that clean rebuild as 3181 tests in 587 suites; 3184 is the count from the later daef3245 gate at L6389, so two runs are merged into one figure. The transcript: "the full check_all ALL PASSED: Swift 3181 tests in 587 suites" (L6312, L6389).

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["e16b16d4:L6299 agent","e16b16d4:L6309 agent","e16b16d4:L6312 agent","e16b16d4:L6384 tool","e16b16d4:L6389 tool"],"by":["claude-code"]} -->

## D-2233 Speaks-first: her lines about a thing the person told her are off by default, with no switch
Decision: `SpeaksFirstPlan.eventLinesDefault` is false. Her morning and evening lines about a thing the person told her are not booked, and no screen has a switch for them. The 'She asks how things went' toggle is removed from Settings. The check-in after a flagged turn still comes. Why: the lead's ruling after round 7 failed phone-eval's fresh set (thing cut 1, called-off asked 1, went-ask before the thing ended 1, each on 3 of 3 seeds). Rejected: keeping the Settings switch for event lines.
Why: each failing harm bar had a required count of 0, and round 7 at `de44af14` booked 4 states with 1 fair line and no errors, so the lead would not merge `de44af14` while the bars were missed.
Why: phone-eval keeps only the states and lines, so the agent could not see which rows failed or why; the lead's next ruling was the only route to a fix, and no code changed until it came. The code change followed the merge of the lead branch at `90dcb22e`.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["e16b16d4:L6539 agent","e16b16d4:L6608 agent","e16b16d4:L6660 agent","e16b16d4:L6737 tool","e16b16d4:L6543 agent"],"by":["claude-code"]} -->

## F-phone-2201 The 'Keep her words off the locked screen' switch is checked only by the app building
No UI test drives `LockScreenWords.keepOffKey` (`amika.keepWordsOffLockScreen`). Compile 49082249937 on 55d7a548 built the app with it, and the 5 probe tests passed, but none of them exercises the switch. On a locked real iPhone: not measured.

<!-- librarian {"since":"2026-12-13","evidence":["e16b16d4:L6462 tool","e16b16d4:L6469 agent","e16b16d4:L6513 agent"],"by":["claude-code"]} -->

## F-speaks-first-2209 Speaks-first round 7 (de44af14) failed phone-eval's fresh blind set
On claude/v15-speaks-first at de44af14, phone-eval judged round 7 once on its fresh set, seeds 1-3, on the phone engine: thing cut 1, called-off asked 1, went-ask before the thing ended 1, each held on 3 of 3 seeds. Thing wrong 0, told asked 0, made up 0, time window as event 0. Booked: 4 states; fair: 1; errors: 0. Counts only; the lead did not merge de44af14.

<!-- librarian {"since":"2026-12-13","evidence":["e16b16d4:L6539 agent"],"by":["claude-code"]} -->

## D-2234 Asked follow-ups: delivery rulings from the lead
Decision: Asked follow-ups (SpeaksFirstAskBack) are off by default. 'Tonight' rings at 21:00 if asked before 20:30, otherwise at her next morning slot; a +2 h slot only with 'after' plus a clock time; a day-only ask rings at 18:10; the requested line goes ahead of hers. A cancel happens only when taken back, on Delete All, when a Mac counts, or when her memory records a move, call-off or settle sharing a content word (read-only). The care hold and space hold stop it. phone-hands owns the reader; no phone-hands or phone-memory file is edited.
Why: the lead approved the proposal with three changes (the reader stays with phone-hands; the 20:30 rule; a later line that only mentions the thing does not cancel).
Why task #19 waits: it starts only after the plumbing sha and its Compile, which still wait on the gate.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["e16b16d4:L6843 agent","e16b16d4:L6850 agent"],"by":["claude-code"]} -->

## D-2235 Speaks-first plan: event lines default off
Decision: SpeaksFirstPlan.eventLinesDefault = false. The plan books no morning or evening line about a thing of his unless event_lines is set; her lines about their things have no switch in Settings.
Why: the commit message gives the reason: the plan books nothing, and event_lines opens the closed path (L6902).
Why the CoreTests plan-op test is updated: it still expects event lines from the default, which is now off, so the test was the agent's own bug.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["e16b16d4:L6878 agent","e16b16d4:L6902 agent","e16b16d4:L6915 agent"],"by":["claude-code"]} -->

## F-testing-2200 AmikaCore swift test: one check_all run crashed in MindGovernorLoadTests
In the check_all run botcsavak, the AmikaCore swift test step printed 'Exited with unexpected signal code 4' and 'Fatal error: Index out of range', with a thread in SlowLoadMindEngine.load (MindGovernorLoadTests.swift:41), and the step read FAILED. A standalone `swift test` in AmikaCore/ rerun passed: 3215 tests in 593 suites passed after 150.466 s with 1 known issue. The one speaks-first failure in that run was the plan test that assumed default event lines.
Unsure (self-check): The note says the one speaks-first failure was the plan test that assumed default event lines, but the visible output shows the failing speaks-first tests were speaksFirstWritesHerMorningThroughTheAppsWriter (CoreTests.swift:157 and 159), a morning-line test; the plan-op test is not shown failing. The transcript: "✘ Test speaksFirstWritesHerMorningThroughTheAppsWriter() recorded an issue at CoreTests.swift:157:9" (L6875).

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["e16b16d4:L6868 tool","e16b16d4:L6875 tool","e16b16d4:L6896 tool"],"by":["claude-code"]} -->

## D-2236 Speaks-first asked follow-ups: delivery is built behind an off-by-default switch
Decision: the asked follow-up delivery (slot, frame, book, cancel) is built in AmikaCore/Sources/AmikaCore/SpeaksFirstAskBack.swift and stays off by default (`SpeaksFirstAskBacks.enabledDefault`) until phone-eval's blind read passes. The ask-check in HeartRelay is read-only; a booked line yields to an ask.
Why: the lead's ruling after round 7: reading their events from free talk is closed (F-rules-01); follow-ups are on request only.

<!-- librarian {"since":"2026-12-13","evidence":["e16b16d4:L7096 tool","e16b16d4:L7228 agent"],"by":["claude-code"]} -->

## D-2237 Asked follow-ups: take-back rule
Decision: a plain take-back ("never mind the check-in") drops every waiting ask. A take-back that names a thing drops only asks sharing a content word with it, and a name that matches none drops nothing.
Why: phone-hands' reader has these take-back cases, and the old rule dropped only the newest ask. The agent changed it and sent it to the lead for review.
Rejected: dropping only the newest ask.
Why: the reader was not yet callable from the lead branch (only on branch `d0579a53`), so the agent built the take-back handling meanwhile and sent it to the lead for review.

<!-- librarian {"since":"2026-12-15","updated":"2026-12-15","evidence":["e16b16d4:L7394 agent","e16b16d4:L7416 tool","e16b16d4:L7459 agent"],"by":["claude-code"]} -->

## D-2238 Asked follow-ups: part-of-day and plain check-in mapping (pending lead review)
Decision: a part of day maps to: morning gives her morning slot that day (07:10 with default quiet hours), afternoon 14:00, evening 18:10, night 21:00. A check-in with nothing named gets the one fixed line `You asked me to check in.`
Why: the reader returns these cases and the delivery side had no rule for them. The agent chose these and sent them to the lead for review; the lead has not ruled on them yet.
Rejected: not stated.
Why: phone-hands' reader is only on branch `d0579a53`, not the lead branch, so it could not be called yet; these cases were built meanwhile.

<!-- librarian {"since":"2026-12-15","updated":"2026-12-15","evidence":["e16b16d4:L7459 agent"],"by":["claude-code"]} -->

## D-2239 Lead's ruling on asked follow-ups wiring
Decision: speaks-first wires phone-hands' reader into delivery itself and calls it from the phone's speaks-first path, skipping a flagged turn. No Python port of the ring-time and cancel rules. The Python/Swift agreement bar means phone-hands' own parity tests. phone-eval gets one ask_back operation in the Swift harness, with its JSON pinned in a test. One Compile runs only on the lead's word.
Why: the lead's reply: "I wire the reader myself, add one ask_back op for phone-eval, and wait for their word before the Compile." Later the lead confirmed the same split.
Rejected: not stated.
Why `phone-hands`' parity tests are used instead of a Python port: the lead ruled a Python port not needed, since the "Python and Swift agree on every row" bar means phone-hands' own parity tests for the reader.
Why the Compile waits for the lead's word: the macOS queue is full with the build the user is about to install, so the Compile is allowed once and only when the lead says so.

<!-- librarian {"since":"2026-12-15","updated":"2026-12-15","evidence":["e16b16d4:L7357 agent","e16b16d4:L7459 agent"],"by":["claude-code"]} -->

## F-tools-2204 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-63901.

Replaces F-tools-2403.

Replaces F-tools-1605.

Replaces F-tools-17701.

Replaces F-tools-42.

A chained sleep is blocked by the Bash tool. `sleep 400; tail -5 <task output file>` was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Also `sleep 30` followed by pgrep -fa ... (unverified) was refused with "Blocked: sleep 30 followed by:", so any sleep chained with other commands is blocked, not only long ones. Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.
Unsure (self-check): The note generalizes from one refused `sleep 30` to 'any sleep chained with other commands is blocked', but the transcript shows short chained sleeps running fine: `sleep 15; gh api ...` (L10700), `&& sleep 8; gh api ...` (L10558) and `sleep 2; cd ...` (L10872) all returned normal results. The transcript: "sleep 15; gh api" (L10700, L10558).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript only shows a 240 s chained sleep refused (L14762), while `sleep 20; gh api repos/nubi305/amika-watch/actions/runs/47685836803` ran and returned normal results (L14088). The transcript: "Blocked: sleep 240 followed by: tail -2" (L14762, L14088).
Unsure (self-check): The note says any sleep chained with other……

<!-- librarian {"since":"2026-12-15","evidence":["e16b16d4:L7275 agent","e16b16d4:L7277 tool"],"by":["claude-code"]} -->

## F-tools-2205 Two-dot diff against the lead's branch shows lines that are not this branch's
A two-dot `git diff` against origin/claude/epic-brown-wgr4lg listed lines that were not this branch's own, so the first pronoun check was wrong. Diff against the merge base instead (90dcb22e2717b0ced841f2c6adbb9b8d64bfedab for HEAD); that also covers uncommitted edits.

<!-- librarian {"since":"2026-12-15","evidence":["e16b16d4:L7539 agent","e16b16d4:L7540 agent","e16b16d4:L7541 tool"],"by":["claude-code"]} -->

## R-2201 Comments and docs refer to the person as they/them
Comments, docs and @Suite titles call the person they/them, as the lead asked: "comments and docs only, verbs agreeing". Identifiers, regex, test data and persona prompt text stay unchanged. Check the change with a diff against the merge base, then gate, push with [skip ci] and send the lead the sha.

<!-- librarian {"since":"2026-12-15","evidence":["e16b16d4:L7485 tool","e16b16d4:L7546 agent"],"by":["claude-code"]} -->

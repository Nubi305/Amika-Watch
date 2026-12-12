---
title: Notes from branch claude/v15-speaks-first
type: branch-notes
branch: claude/v15-speaks-first
---
# Notes from branch `claude/v15-speaks-first`

New notes filed and saved on this branch (D-148): one entry per id, each added at the end. The home branch reads this file in at its next sync and never edits it; a note here that starts "Replaces D-x" takes D-x's place there.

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

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L730 tool","e16b16d4:L735 agent","e16b16d4:L736 tool"],"by":["claude-code"]} -->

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

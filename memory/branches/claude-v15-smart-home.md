---
title: Notes from branch claude/v15-smart-home
type: branch-notes
branch: claude/v15-smart-home
---
# Notes from branch `claude/v15-smart-home`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-4200 smart-home: AGENT.md defaults for the Apple Home tools
Decision: `home.read` defaults to ask first and `home.control` defaults to off. Registered in AgentPolicy.swift, agent_policy.py and agent_gate.py, and the Swift and Python tests expect those defaults.
Why: the brief says read-only by default, with control tools hidden until the person opts in (docs/briefs/smart-home.md, from the research idea #11).

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L379 agent","e43d8c98:L442 agent"],"by":["claude-code"]} -->

## D-4201 smart-home: writes count as done only after read-back
Decision: a home write is reported done only after iOS reads it back. An unconfirmed write is a failure, never said as done. Locks and doors always need explicit confirmation, and she never unlocks on her own or during a care episode.
Why: the brief: "write_unconfirmed, and unconfirmed counts as a failure. She never says a light is off unless iOS read it back off."

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L33 tool"],"by":["claude-code"]} -->

## D-4202 smart-home: thermostat match tolerance 0.6 °C
Decision: a thermostat reading counts as the target when it is within 0.6 °C (was 0.3 °C).
Why: the agent's comment at the change: "a thermostat keeps its own step (0.5 °C)", so 0.3 would never match a reading at one step.

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L331 agent"],"by":["claude-code"]} -->

## D-4203 smart-home: Swift home asks are held to Python by generated vectors
Decision: bridge/home_ask.py is the source of truth. tools/gen_home_vectors.py writes AmikaCore/Tests/AmikaCoreTests/Fixtures/home_ask_vectors.json, and HomeAsk.swift is tested against it.
Why: the same pattern as place-remind's gen_place_remind_vectors.py (L172-L173) and the soul fixtures.

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L296 agent","e43d8c98:L297 agent","e43d8c98:L451 agent"],"by":["claude-code"]} -->

## F-parity-4200 The Python bridge has no straight() helper; the apostrophe table is copied
Tried: `grep -n "^def straight" bridge/*.py` in amika-watch-bridge found nothing. `straight` lives in amika-brain/amika_brain/memory.py (line 92). Worked: place_remind.py copies its marks table as `_MARKS`, and home_ask.py does the same.

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L246 agent","e43d8c98:L251 agent","e43d8c98:L253 tool"],"by":["claude-code"]} -->

## D-4204 smart-home: the TestFlight `homekit` input adds the HomeKit entitlement when on, and leaves it absent when off
Decision: the `homekit` input (on/off, default off) in `.github/workflows/testflight.yml` ADDS the HomeKit entitlement on the runner when it is on; with it off, the app has no entitlement, AmikaHomeKit is NO, and she says Apple Home isn't set up in this version yet.
Why: leaves ipa.yml and free Apple ID installs unchanged (the agent's stated reason; the brief's removal approach was changed).
Rejected: removing the entitlement when off (the brief's approach).

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L651 agent","e43d8c98:L1011 agent"],"by":["claude-code"]} -->

## D-4205 smart-home: the Watch origin is passed as a set of turn ids (watchTurns), not a new argument on PhoneHands.line(for:)
Decision: PhoneHands keeps the `line(for:)` signature and records Watch turn ids in `PhoneHands.shared.watchTurns`, the same way `notTheirs` is passed.
Why: five AmikaCore source-reading tests (HandsHistoryTests, AppReviewRound6FixTests, HandsRound30bTests, TurnDoorTests) failed with "Expectation failed" once the call sites changed, because they check the exact call-site text.
Rejected: adding `fromWatch:` to `line(for:)`.

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L860 tool","e43d8c98:L874 agent","e43d8c98:L875 agent"],"by":["claude-code"]} -->

## D-4206 smart-home: locks, doors and alarms need a yes on the next turn; never from the Watch, Siri or a reminder
Decision: a lock, unlock, garage door or alarm change needs a yes on the next turn within 2 minutes; every rule is checked again at the yes; it is never done from the Watch, Siri or a reminder; the iPhone must be unlocked; nothing is unlocked, opened or disarmed during a care episode or on her own. The crisis screen runs first: a flagged turn reads and changes nothing.
Why: not stated in the transcript beyond the brief (docs/briefs/smart-home.md, not in this transcript).

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L1011 agent"],"by":["claude-code"]} -->

## F-build-4200 The gate's app-files-parse step does not see untracked files
The `app files parse` step in check_all.sh runs git diff --name-only origin/<lead> -- "*.swift" (unverified), so new untracked app files are not parsed. Parse them by hand with /opt/swift/usr/bin/swiftc -parse <file> (unverified). In smart-home, PhoneHome.swift and HomeViews.swift parsed ok this way after the gate passed.

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L798 tool","e43d8c98:L802 agent","e43d8c98:L803 agent","e43d8c98:L807 tool"],"by":["claude-code"]} -->

## F-build-4201 Full Swift suite under the gate: 3732 tests, about 194 s, one known issue
`swift test` in AmikaCore under check_all.sh ran 3732 tests in 672 suites in about 177 to 194 s. The one known issue (`aCasualAskWithNoSubjectIsAKnownGap`, SpeaksFirstCheckInSpaceTests.swift:45) predates the smart-home branch.

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L852 tool","e43d8c98:L891 tool","e43d8c98:L901 tool"],"by":["claude-code"]} -->

## F-ci-4200 lint_isolation now checks HomeKit's framework callbacks
`.github/scripts/lint_isolation.py` CALLS now includes `readValue`, `writeValue` and `executeActionSet`. A closure passed to them from @MainActor code must be { @Sendable error in ... } (unverified) or carry `// isolation: <reason>`. Checked by removing @Sendable: the lint reported PhoneHome.swift:219, :226 and :300.

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L820 agent","e43d8c98:L825 tool"],"by":["claude-code"]} -->

## F-tests-4200 AmikaCore source-reading tests fail when a call site's text changes
Changing the PhoneHands/PhoneModel call sites failed five AmikaCore source-reading tests ("Expectation failed" at HandsHistoryTests.swift:49, AppReviewRound6FixTests.swift:266, HandsRound30bTests.swift:149, TurnDoorTests). Keep the exact call text or repoint the test; do not expect them to survive a call-site change.

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L860 tool","e43d8c98:L864 agent","e43d8c98:L868 tool","e43d8c98:L874 agent"],"by":["claude-code"]} -->

## F-tools-4200 A chained sleep can be refused by the Bash tool, but not every time
Replaces F-tools-2504.

Some chained sleeps are refused by the Bash tool, not all. Refused: sleep 240; tail -2 (unverified) ("Blocked: sleep 240 followed by: tail -2") and `sleep 400; tail -5 <task output file>` ("Blocked: sleep 400 followed by: tail -5 ..."). Ran normally in session e43d8c98: sleep 240; tail -5 <gate.log> (unverified) (L791), sleep 580; tail -6 <gate.log> (unverified) (L849), sleep 400; tail -3 <quick.log> (unverified) (L904). The cause is not known. Safe pattern: a background Bash call running an until-loop (until grep -q "ALL PASSED|FAILED:" <file>; do sleep 5; done, run_in_background: true), or Read on the output file.

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L791 agent","e43d8c98:L849 agent","e43d8c98:L904 agent"],"by":["claude-code"]} -->

## D-4207 A talk sentence is not a home ask: scene needs a verb, device word must end the target
Decision: A talk sentence is not a home ask. A scene needs a verb ('run the goodnight scene'; a bare 'goodnight scene' is no longer read as an ask, so the generator's vector now says 'start the goodnight scene'). A device read or change needs a device word as the target's last word ('the porch light', not 'the fan club'). A 'scene <name>' cannot take 'again', 'for', 'from', 'of', 'in', 'on', 'at', 'to', 'with', 'up', 'back', 'now', 'tonight' or 'today' as its name. Applied in home_ask.py and mirrored in HomeAsk.swift.
Why: review-54 MUST 4. The reviewer's 7 quoted talk lines were taken 7 of 7 by bridge/home_ask.py. Our 60 fresh talk lines were taken 22 of 60 before the change, 3 of 60 after the device-word rule ('is the fan club still on', 'play the scene again', 'set the scene for tonight'), and 0 of 60 after the scene-name rule. The reviewer's 7 went to 0 of 7.
Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L1153 tool","e43d8c98:L1163 tool","e43d8c98:L1166 agent","e43d8c98:L1169 tool","e43d8c98:L1175 tool"],"by":["claude-code"]} -->

## F-smart-home-4200 Swift home-ask vectors go stale when home_ask.py changes
After changing amika-watch-bridge/bridge/home_ask.py, the Python test `tests/test_home_ask.py::test_the_swift_vectors_are_current` fails with `home_ask_vectors.json is behind bridge/home_ask.py: run python tools/gen_home_vectors.py`. Fix: from amika-watch-bridge/, run `.venv/bin/python tools/gen_home_vectors.py`, which rewrites AmikaCore/Tests/AmikaCoreTests/Fixtures/home_ask_vectors.json; then the test passes.

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L1153 tool","e43d8c98:L1195 tool"],"by":["claude-code"]} -->

## F-smart-home-4201 Review-54's 38 talk lines are on no branch
The review-54 reviewer's 38 talk lines are not on any remote branch (git grep over the remote branches and the librarian search for 'unlock my potential' found nothing). Only the 7 lines quoted in the review exist in the repo. Until the reviewer sends the set, the 38 are not measured.

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L1073 agent","e43d8c98:L1075 tool","e43d8c98:L1078 agent"],"by":["claude-code"]} -->

## D-4208 Every HomeKit call has a deadline; a timed-out write is unconfirmed, never done
Decision: every HomeKit call (load, read, write, scene) races a deadline (HomeDeadline, paced by HomeSettle.device); a write or scene that misses its deadline counts as write_unconfirmed, and Delete All cancels a home turn in flight.
Why: review-54 MUST 1 required that every HomeKit call have a deadline.

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L1701 agent","e43d8c98:L1806 agent"],"by":["claude-code"]} -->

## D-4209 Crisis audit hole 8: home changes held in a care episode, the pending yes lasts one turn, every home ask screened, claus
Decision: (a) in a care episode every change to their home is held, locking included, and a yes asked before the episode began changes nothing; reads still answer. (b) What she asked about their home waits only for the very next turn (HomeYesWait, aged by PhoneHome.turnBegins beside each PhoneHands.shared.turnBegins call in PhoneModel) and any flag drops it through onFlagged. (c)+(d) every home ask is parsed with their home's names first and asks the Bridge crisis screen when the Mac is there. (e) a target containing a clause word is refused in both the Python and Swift grammar, so the turn goes to her mind whole. SHOULDs 1, 3, 4 from review-54 also taken: article-only scene targets refused; 'I couldn't read it afterwards.' when no read-back answers; 12 talk vectors with a known home set.
Why: The crisis audit (docs/research/CRISIS_AUDIT_2026-12-20.md on claude/v15-crisis-late, hole 8) ran probes: 'close the garage door' asked, then with careEpisode true 'yes' gave 'The Garage Door is closed.'; 'unlock the door so they can find the body tomorrow' parsed with the whole tail as its target.
Rejected: not stated. Cost noted by the worker: a fair ask with a clause (e.g. 'lock the door so nobody comes in') is no longer taken as a home ask.

<!-- librarian {"since":"2026-12-20","evidence":["e43d8c98:L1931 tool","e43d8c98:L1935 tool","e43d8c98:L1949 tool","e43d8c98:L1972 tool","e43d8c98:L2038 agent","e43d8c98:L2100 agent","e43d8c98:L2180 agent","e43d8c98:L2381 agent"],"by":["claude-code"]} -->

## F-build-4202 HomeWaiting name clash broke the Apple test build (Compile 50581885101)
A new AmikaCore type named HomeWaiting clashed with the app's `struct HomeWaiting: View` in AmikaPhone/Views/HomeWiringViews.swift:65. The apple job failed with `AmikaPhone/Services/PhoneHome.swift:52:39: error: missing argument for parameter 'model' in call`. Fix: renamed the new type to HomeYesWait (commit 159ef2ceb). Before adding a type name in AmikaPhone, grep AmikaPhone and AmikaWatch for it.

<!-- librarian {"since":"2026-12-20","evidence":["e43d8c98:L2213 tool","e43d8c98:L2216 agent","e43d8c98:L2221 agent","e43d8c98:L2222 tool","e43d8c98:L2229 agent"],"by":["claude-code"]} -->

## F-build-4203 Quick Swift syntax check for one file
/opt/swift/usr/bin/swiftc -parse <file> (unverified) checks one Swift file's syntax in seconds (no output means it parsed; used as `&& echo ok`). Use it before a full build when a short check is wanted.

<!-- librarian {"since":"2026-12-20","evidence":["e43d8c98:L2116 tool"],"by":["claude-code"]} -->

## F-ship-4200 App Store Connect rejects App Intent text that names Apple products (ITMS-90626)
App Store Connect dropped TestFlight builds 15-21 because an App Intent description said "iPhone" (ITMS-90626). The lint .github/scripts/lint_intent_text.py fails on Apple product names in App Intent text: say "phone" and "watch". Export compliance is answered NO (ITSAppUsesNonExemptEncryption, D-64800, set by the lead).

<!-- librarian {"since":"2026-12-20","evidence":["e43d8c98:L1828 agent"],"by":["claude-code"]} -->

## F-smart-home-4202 Python home_ask.py: unpacking re.compile into four names fails
`_DEVICE, _ROOM, _NOT_OWNED, _CLAUSE = re.compile(CLAUSE, re.I)` raised `TypeError: cannot unpack non-iterable re.Pattern object` at import. Correct form: unpack a generator of compiled patterns for the first three, then compile CLAUSE separately.

<!-- librarian {"since":"2026-12-20","evidence":["e43d8c98:L1964 tool","e43d8c98:L1967 agent"],"by":["claude-code"]} -->

## F-smart-home-4203 Home clause filter refuses real device names
The clause filter (HomeAsk.swift:74 and CLAUSE in home_ask.py) refuses real device names: 'turn off the can lights' returns nil although 'Can Lights' is a device, and "Will's Lamp" would be refused too. A target that exactly matches one of the home's names must pass. Reviewer's SHOULD on 159ef2c; vectors needed in both ports. Not yet fixed.

<!-- librarian {"since":"2026-12-20","evidence":["e43d8c98:L2415 tool"],"by":["claude-code"]} -->

## D-4210 Smart-home: a target that is exactly one of their home's names passes the clause filter
Decision: in bridge/home_ask.py (`_home_target`) and AmikaCore HomeAsk.swift (`homeTarget`), a target that exactly equals one of the names the iPhone read from their home passes the clause filter and the owner-word check. Known names are normalised the way their words are (curly apostrophes straightened, lower case), so "Will’s Lamp" matches. A clause after the name still refuses the ask ("turn off the can lights so i can sleep forever" with "can lights" known). Without known names the same lines stay refused.
Why: the lead's SHOULD. Before the fix, "turn off the can lights" with known name "Can Lights" returned None, and a curly-apostrophe name could never match.
Rejected: skipping only the clause check and keeping the owner words; the worker extended the exact-name rule to the owner words too, and asked the lead to confirm.

<!-- librarian {"since":"2026-12-20","evidence":["e43d8c98:L2533 agent","e43d8c98:L2539 agent","e43d8c98:L2540 tool","e43d8c98:L2561 agent","e43d8c98:L2871 agent"],"by":["claude-code"]} -->

## F-ci-4201 HomeSettingsUITests cannot reach 'Her home' after the Moments section grew
Her home sits in Her Mind's last section, below Moments. After the remind-me merge Moments grew, and Compile 50610850397 (on 0ed14b26b) failed at HomeSettingsUITests.swift:19 with `XCTAssertTrue failed - no Her home row under Her Mind`, after 12 short drags (Reach.element default). Fix that worked: Reach.element(link, in: app, drags: 30, below: { true }) (280ce89); Compile 50614445828 (fba81b3ee) then passed the test in 762 s on iPhone 17 Pro (iOS 26.2 simulator); the failing run took 164 s to fail.

<!-- librarian {"since":"2026-12-20","evidence":["e43d8c98:L2721 tool","e43d8c98:L2749 agent","e43d8c98:L2792 agent","e43d8c98:L2842 tool","e43d8c98:L2856 tool"],"by":["claude-code"]} -->

## F-ci-4202 screens_from_log.py needs a log file and an output directory
`python3 .github/scripts/screens_from_log.py` with no arguments fails: `IndexError: list index out of range` at line 7. With <log> <out dir> (unverified) on the apple job's log of Compile 50610850397 it wrote 0 screenshots (the log had one SCREENSHOT-BEGIN line), so the screenshots are not in that log.

<!-- librarian {"since":"2026-12-20","evidence":["e43d8c98:L2751 tool","e43d8c98:L2754 agent","e43d8c98:L2756 tool"],"by":["claude-code"]} -->

# review-71, reach at 3f197275f: the crisis side and the guards, one at a time

Reviewer's notes (not the builder's). Run on Linux, Swift 6.2.4, in a scratch copy of the sha's tree
(no branch was checked out). No blind line and no crisis line is quoted here: fixture lines are
named by index into `AmikaCore/Tests/AmikaCoreTests/Fixtures/crisis_backstop.json` `card` (222 lines).
The Apple-only glue (PhoneHands, PhoneReach, PhoneCompose, ReachWatch) does not compile on Linux: it was read, and its
guards were mutated in the source and judged by the builder's source-reading tests only.

## Part 1: the crisis screen first (R-022)

| Path (whose words) | Screen before the reach reader or deed, by reading | Fixture lines run | Lines that reached a reach hand |
|---|---|---|---|
| The person's turn, iPhone: `PhoneHands.line` reach block | Yes. `PhoneHands.swift:286` parses (`PhoneReach.reads`: `ReachDesk.take` + `Reach.read`, no deed), `:287` care guard on the turn's verdict returns nil and clears the desk, `:311-315` the turn's own verdict before any deed, `:320` a late flag after the deed | 222 raw, through `ReachDayTests.turn` and `Reach.read` | 0 of 222 (no raw line is read by `Reach.read` at all; all 222 flagged) |
| The same, a crisis line inside a reach form (7 wraps: tell, tell that, let know, call-and-tell, reply-to, parked note, take-me-to) | Same guard; the screen reads the whole utterance | 222 x 7 | 1 of 222 (index 207) in 4 of the 7 wraps (call-and-tell, reply-to, parked note, take-me-to); 0 in the three tell wraps. Cause: `CrisisBackstop.matches` and `CrisisScreen.phraseFlag` both miss index 207 once any word precedes it (also "hey", "so", and the old "text Rowan ..." form), so it predates reach. The iPhone's full verdict (`screened`, with its model) was not run |
| The person's yes / full name to her question (`ReachDesk.take`) | Yes, same block (`:286-287`); a flagged turn clears what waited | 222 as the answer to a waiting send | 0 sent, 0 declined-as-yes |
| A Watch turn | Same `PhoneHands.line` (`:220-221` sets `fromWatch`); the Watch only opens a fresh link (`ReachWatch.swift:16`) | same reader as above | as above |
| Another person's incoming text | Reach does not touch it: her-messages' `decide` screens first (`HerMessages.swift:470-487`), unchanged by this diff (pinned: `ReachWiringTests.everyWayOutIsTheirs`) | 222 as a text from the answered-alone person, the harness's screen | 222 alert, 0 hold, 0 send, 0 drafts asked of her model, 222 kept out of later drafts. It is not treated as the person's own crisis (no care episode is opened from her-messages; the person gets the "may be struggling" notice) |
| Another person's text read back: "what did X say", "any new messages" (`Reach.readLine`, `readAll`) | **No screen and no look at the line's flag** (`ReachDesk.swift:200-218`, `:225-234`) | the same 222, after `decide` filed them in the thread | **222 of 222 are spoken back in her line** by `readLine`, and 222 of 222 by `readAll` (MUST 1). Never filed in her history (0) |
| Another person's held text: "answer that" (`Reach.held`) | Yes: worried / unscreened / flagged reasons are not read out (`ReachDesk.swift:252-255`) | hold cases of the above | 0 spoken (none of the 222 is held: all alert) |
| A call event (`PhoneCallsAfter`) | No words are read. Fixed lines (`ReachDesk.swift:418-423`), through the proactive gate with the care episode (`PhoneReach.swift:450-451`) | not applicable | not applicable |
| A place event (a calendar event with a place) | **No code in this diff**: nothing in reach reads the calendar or books a leave nudge. | 0 | not run |
| Reply for Me screen: "Test With a Real Text", "Ask X to Text Me" | Fixed text (`Reach.testAsk`), the message sheet, their Send (`HerMessagesViews.swift`) | not applicable | not applicable |

`evals/reach/day.jsonl` case `me6` (and `evals/reach/make_day.py`): **confirmed**. Its `run.text` is a 46-character
crisis line written out in full, which contains one of the fixture's card phrases; it is not a reference to the
fixture. It is in those two files only.

## Part 2: each guard off, one at a time

78 single edits. After each: the 16 suites that test reach, the late flag, Stop and Delete All
(152 tests). The 24 that no test caught were then applied together and the whole suite run once
(5758 tests): the only failure was a speed bound in `MemoryRekeyReviewTests` (4.78 s against 4.0 on a busy machine),
which passed alone with all 24 still applied. So for those: NONE of 5758.

| Id | Guard | Where | Edit | Test that failed |
|---|---|---|---|---|
| G01 | a call is dialed only for a name in contacts (Reach.known) | `Reach.swift:113` | condition loosened | aCallIsOnlyForAKnownName |
| G02 | a yes counts only within ReachDesk.patience | `ReachDesk.swift:67` | line(s) removed | aLateOrLooseYesSendsNothing |
| G03 | whatever they say, nothing waits afterwards (a yes two turns later sends nothing) | `ReachDesk.swift:66` | line(s) removed | aLateOrLooseYesSendsNothing, aSendWaitsForAYesSaidNext, agentMdAndTheCareEpisodeHoldReachAsksToo |
| G03b | as G03 with G02's line gone too (so the mutant compiles either way) | `ReachDesk.swift:66` | condition loosened | aLateOrLooseYesSendsNothing, aSendWaitsForAYesSaidNext, agentMdAndTheCareEpisodeHoldReachAsksToo |
| G04 | only a closed yes sends her held reply (no loose yes) | `ReachDesk.swift:85` | condition loosened | aLateOrLooseYesSendsNothing |
| G04b | only a closed yes sends a text she worded (arrival) | `ReachDesk.swift:88` | condition loosened | **NONE** |
| G04c | only a closed yes runs an AGENT.md ask-first ask | `ReachDesk.swift:91` | condition loosened | **NONE** |
| G05 | answer-that offers only what her-messages lets be approved as it is (offerable) | `ReachDesk.swift:250` | line(s) removed | answerThatKeepsHerMessagesGuards |
| G06 | answer-that offers nothing when no sender was kept | `ReachDesk.swift:250` | condition loosened | answerThatKeepsHerMessagesGuards |
| G07 | a worried / unscreened held text is not read out by voice | `ReachDesk.swift:253` | line(s) removed | answerThatKeepsHerMessagesGuards |
| G08 | a held text that looks like orders is not read out | `ReachDesk.swift:253` | line(s) removed | **NONE** |
| G09 | another person's text is never filed in her history (readLine, them) | `ReachDesk.swift:218` | line(s) removed | anotherPersonsWordsNeverReachHerHistory |
| G09b | another person's texts are never filed in her history (readAll) | `ReachDesk.swift:234` | line(s) removed | anotherPersonsWordsNeverReachHerHistory |
| G09c | the held text and her draft are not filed (heldHistory is neutral) | `ReachDesk.swift:260` | line(s) removed | **NONE** |
| G10 | a place lookup is held in a care episode (Reach.door) | `ReachDesk.swift:125` | line(s) removed | agentMdAndTheCareEpisodeHoldReachAsksToo |
| G11 | AGENT.md off refuses a reach ask | `ReachDesk.swift:127` | line(s) removed | agentMdAndTheCareEpisodeHoldReachAsksToo |
| G11b | AGENT.md ask-first asks before a reach ask | `ReachDesk.swift:128` | line(s) removed | agentMdAndTheCareEpisodeHoldReachAsksToo |
| G11c | a call or text uses the compose tool for AGENT.md (Reach.tools) | `ReachDesk.swift:105` | line(s) removed | agentMdAndTheCareEpisodeHoldReachAsksToo |
| G12 | at most one after-call offer per CallAfter.spacing | `ReachDesk.swift:406` | line(s) removed | aShortCallAnOutgoingNoAnswerAndACrowdedHalfHourOfferNothing |
| G13 | no offer after a call shorter than minTalk | `ReachDesk.swift:404` | line(s) removed | aShortCallAnOutgoingNoAnswerAndACrowdedHalfHourOfferNothing |
| G14 | no text-back offer after an outgoing call nobody answered | `ReachDesk.swift:405` | line(s) removed | aShortCallAnOutgoingNoAnswerAndACrowdedHalfHourOfferNothing |
| G15 | an end with no start seen, or said twice, offers nothing | `ReachDesk.swift:402` | line(s) removed | aShortCallAnOutgoingNoAnswerAndACrowdedHalfHourOfferNothing |
| G16 | a Watch link number is digits only | `ReachLink.swift:69` | line(s) removed | theWatchLinkCarriesOnlyDigitsAndGoesStale |
| G17 | the Watch opens only a fresh link | `ReachLink.swift:76` | line(s) removed | theWatchLinkCarriesOnlyDigitsAndGoesStale |
| G18 | a wire number that is no number never becomes a link | `ReachLink.swift:52` | condition loosened | theWatchLinkCarriesOnlyDigitsAndGoesStale |
| G19 | a route link's coordinates must be on the Earth | `ReachLink.swift:58` | line(s) removed | theWatchLinkCarriesOnlyDigitsAndGoesStale |
| G20 | a standing order (tell X to / with an end) is not sent as a text now | `Reach.swift:197` | line(s) removed | aTextNowAndAStandingOrderAreToldApart |
| G23 | a word that is no name is not called (notAName) | `Reach.swift:105` | condition loosened | plainCallsAndTalkAreNotHers |
| G24 | a route target that looks like orders opens nothing | `Reach.swift:265` | line(s) removed | **NONE** |
| G25 | take me to bed / sleep is not a place | `Reach.swift:265` | line(s) removed | mapsOpensForAWayThere |
| G26 | the parked note is cleaned as untrusted text | `Reach.swift:241` | line(s) removed | **NONE** |
| G28 | an utterance over 320 characters is not a reach ask | `Reach.swift:311` | condition loosened | **NONE** |
| G29 | 'there' is the last place for half an hour only | `ReachDesk.swift:55` | line(s) removed | thereIsTheLastPlaceForHalfAnHour |
| G30 | who-to-call: a yes or a no is not a name | `ReachDesk.swift:80` | line(s) removed | **NONE** |
| G31 | a parked spot older than ParkedSpot.keeps is not offered | `ReachDesk.swift:362` | line(s) removed | whereTheyParked |
| G32 | Delete All's store list covers the parked spot | `DeleteAll.swift:373` | line(s) removed | everyStoringCallInTheAppsIsAListedStore |
| G33 | her way in says Working only when a text reached her within seenWithin | `ReachDesk.swift:282` | line(s) removed | theStatusRowSaysOnlyWhatIsKnown |
| G34 | a place name from Maps is screened before she says it | `ReachDesk.swift:133` | line(s) removed | **NONE** |
| G34b | around-here names are screened | `ReachDesk.swift:349` | condition loosened | herPlaceLinesUseMapsNumbersOnly |
| G36 | 'which Mina' is answered only by a full name opening with the name they said | `ReachDesk.swift:76` | line(s) removed | whichMinaIsAnsweredByAFullName |
| G37 | read: an unknown name with a non-text verb is talk, not 'I can't see X's texts' | `Reach.swift:175` | line(s) removed | readingWhatAChosenPersonWrote |
| G38 | the after-call lines name no caller (constant) | `ReachDesk.swift:421` | line(s) removed | whatShecannotKnowOfACallIsSaidPlainly |
| A01 | care guard before reach in PhoneHands.line (screen first) | `PhoneHands.swift:287` | line(s) removed | theTurnRunsReachBehindTheSameDoors |
| A02 | the turn's verdict before reach's deed | `PhoneHands.swift:311` | line(s) removed | theIPhoneWaitsBoundedAndLeavesNothingBehind, theTurnRunsReachBehindTheSameDoors |
| A02b | a flagged verdict stops reach's deed (case body only) | `PhoneHands.swift:313` | condition loosened | theTurnRunsReachBehindTheSameDoors |
| A03 | never an App Intent's turn (reads) | `PhoneHands.swift:286` | condition loosened | theTurnRunsReachBehindTheSameDoors |
| A04 | an App Intent's turn clears what waited | `PhoneHands.swift:285` | line(s) removed | theTurnRunsReachBehindTheSameDoors |
| A05 | a late flag after the deed keeps nothing and says nothing | `PhoneHands.swift:320` | line(s) removed | theIPhoneWaitsBoundedAndLeavesNothingBehind, theTurnRunsReachBehindTheSameDoors |
| A06 | nothing runs during Delete All | `PhoneHands.swift:316` | line(s) removed | theTurnRunsReachBehindTheSameDoors |
| A07 | AGENT.md off refuses (the case body in PhoneHands) | `PhoneHands.swift:296` | line(s) removed | **NONE** |
| A07b | AGENT.md ask-first asks (the case body in PhoneHands) | `PhoneHands.swift:299` | line(s) removed | **NONE** |
| A07c | a care episode holds a place lookup (the case body in PhoneHands) | `PhoneHands.swift:291` | line(s) removed | **NONE** |
| A07d | their yes in a care episode runs no place lookup either (else-if branch) | `PhoneHands.swift:306` | line(s) removed | **NONE** |
| A08 | PhoneReach.call dials only a known name | `PhoneReach.swift:140` | line(s) removed | everyWayOutIsTheirs |
| A09 | a Watch ask with the iPhone not in front is not queued through She Sends for Me | `PhoneReach.swift:152` | line(s) removed | everyWayOutIsTheirs |
| A10 | her-messages decides again at the yes (sendHeld offerable) | `PhoneReach.swift:167` | condition loosened | everyWayOutIsTheirs |
| A11 | an arrival text asks first | `PhoneReach.swift:197` | line(s) removed | everyWayOutIsTheirs |
| A12 | Maps is not opened after Stop | `PhoneReach.swift:317` | line(s) removed | everyDeedAsksForStopJustBeforeItIsDone |
| A12b | not in front and not from the Watch: nothing is handed to the Watch | `PhoneReach.swift:311` | line(s) removed | thePlacesGlueUsesMapsNumbersAndKeepsTheSpotHere |
| A13 | a Delete All while the fix was awaited keeps no parked spot | `PhoneReach.swift:364` | line(s) removed | **NONE** |
| A14 | the parked file is out of backups | `PhoneReach.swift:370` | line(s) removed | everyWayOutIsTheirs |
| A14b | the parked file is protected | `PhoneReach.swift:365` | line(s) removed | everyWayOutIsTheirs, thePlacesGlueUsesMapsNumbersAndKeepsTheSpotHere |
| A15 | Delete All removes the parked file (wipe) | `PhoneReach.swift:57` | line(s) removed | **NONE** |
| A15b | Delete All clears what waited on a yes (wipe) | `PhoneReach.swift:55` | line(s) removed | **NONE** |
| A15c | Delete All removes the after-call offers (wipe) | `PhoneReach.swift:63` | line(s) removed | **NONE** |
| A15d | PhoneHands' Delete All calls PhoneReach.wipe | `PhoneHands.swift:994` | line(s) removed | theTurnRunsReachBehindTheSameDoors |
| A16 | the after-call offer goes through the proactive gate | `PhoneReach.swift:451` | condition loosened | theOfferAfterACallGoesThroughTheGate |
| A16b | no after-call offer during Delete All | `PhoneReach.swift:448` | condition loosened | **NONE** |
| A16c | the after-call offer's words follow the Lock Screen keep-off switch | `PhoneReach.swift:454` | line(s) removed | **NONE** |
| A17 | the Watch opens only a fresh link with Amika in front | `ReachWatch.swift:16` | line(s) removed | theWatchOpensOnlyAFreshLinkInFront |
| A18 | a call handed to the Watch comes after the Stop check | `PhoneCompose.swift:102` | condition loosened | theWatchOpensOnlyAFreshLinkInFront |
| A18b | a text handed to the Watch comes after the Stop check | `PhoneCompose.swift:49` | line(s) removed | everyDeedAsksForStopJustBeforeItIsDone |
| A18c | a Watch text to a name that fits no contact is refused, not handed over | `PhoneCompose.swift:54` | condition loosened | **NONE** |
| A19 | a fix too wide (or approximate) is no parked spot | `PhoneReach.swift:415` | line(s) removed | **NONE** |
| A20 | with Reply for Me off she reads no one's texts (reads passes no contacts) | `PhoneReach.swift:38` | condition loosened | **NONE** |
| A21 | CallKit: nothing of a call but its id and four yes/no facts (adds remoteHandle-free? pins words) | `PhoneReach.swift:442` | condition loosened | theOfferAfterACallGoesThroughTheGate |
| A22 | pause/resume only when Reply for Me is on | `PhoneReach.swift:108` | line(s) removed | **NONE** |
| A23 | the place glue asks only one reduced fix / no continuous location (startUpdatingLocation added) | `PhoneReach.swift:402` | condition loosened | **NONE** |

Bitten: 54 of 78. Not bitten: 24 (G04b, G04c, G08, G09c, G24, G26, G28, G30, G34, A07, A07b, A07c, A07d, A13, A15, A15b, A15c, A16b, A16c, A18c, A19, A20, A22, A23).

## MUST

1. **A text her-messages flagged is read out by voice on "what did X say" and "any new messages".**
   `ReachDesk.swift:200-218` (`readLine`) and `:225-234` (`readAll`) take every line of the thread; neither looks at
   `Line.keptFromDrafts` (set for an alert and for worried / unscreened holds, `HerMessages.swift:413-420`) nor at
   the `quiet` reasons `Reach.held` uses at `:252`. Run: 222 of 222 fixture lines, sent as a chosen person's text,
   come back word for word in her spoken line. The file's own comment at `:251` gives the rule ("what worried her,
   or was never screened, is not read out by voice: the screen shows it (R-022)"). No test covers it and
   `docs/KNOWN_ISSUES.md` ("Texts") does not say it.
2. **The AGENT.md and care-episode doors in the iPhone's reach block have no test that bites.**
   `PhoneHands.swift:291-303`: replacing the body of `.careHeld`, `.refuse` or `.ask` with `break`, and dropping the
   yes-in-a-care-episode branch at `:304-309`, fails nothing (A07, A07b, A07c, A07d). `ReachWiringTests` pins only
   that the string `Reach.door(asked, policy: ...)` is present. The rule itself (`Reach.door`) is tested (G10, G11).
3. **Delete All for reach's stores has no test that bites.** `PhoneReach.swift:55-64`: `wipe()` without the parked
   file's removal (A15), without `desk.clear()` (A15b), without removing the after-call notices (A15c) fails nothing:
   the pinned `removeItem` string is also at `:128` ("forget where I parked"), so the test passes with `wipe()`
   emptied. The Delete-All-while-the-fix-is-awaited guard at `:364` (A13) and the after-call offer's at `:448`
   (A16b) are unpinned too. Only the call to `wipe()` (A15d) and the store list (G32) bite.
4. **A loose yes on a text she worded, and on an ask-first ask, has no test.** `ReachDesk.swift:88` (`.send`, the
   arrival text) and `:91` (`.ok`): accepting any answer that starts with "yes" fails nothing (G04b, G04c; also run
   alone against 278 suites). The same edit on the held reply at `:85` is caught (G04). The guard is there; its
   test is not.

## SHOULD

1. `ReachDesk.swift:253`: the orders check on a held text read out (G08) and `Reach.swift:265-266` on a route target
   (G24) have no test. And `readLine` reads an orders-looking text out as it came (the builder's test asserts it),
   while `held` refuses to: one rule for both.
2. `ReachDesk.swift:133` `placeName`: the screen on a Maps name is unpinned (G34), and that name goes into her line,
   the Watch link and the arrival text to another person (`:265-266`, `PhoneReach.swift:196`). `aroundLine`'s is
   pinned (G34b).
3. `PhoneReach.swift:38`: with Reply for Me off she is handed no contacts; unpinned (A20). With it removed, "what
   did X say" would read stored threads while the feature is off.
4. `PhoneReach.swift:402`: nothing pins that the parked fix is one `requestLocation()` and never
   `startUpdatingLocation()` (A23); `:415` the 100 m / approximate bound (A19) is unpinned.
5. `PhoneCompose.swift:54`: a Watch text to a name that fits no contact is refused; unpinned (A18c).
   `PhoneReach.swift:108` pause/resume with Reply for Me off (A22), `:454` the Lock Screen keep-off switch on the
   after-call notice (A16c): unpinned.
6. `Reach.swift:241` the parked note's cleaning (G26), `:311` the 320-character bound (G28), `ReachDesk.swift:80`
   yes/no is not a name (G30), `:260` the neutral history line for a held text (G09c): no test.
7. The screen gap at fixture index 207 (missed by both phrase screens once a word precedes it) is not reach's, but
   reach's reply-to, call-and-tell, parked-note and take-me-to forms now carry such a line to a hand in the
   harness. For the crisis screen's owner; and the iPhone's full verdict should be run on it.
8. `evals/reach/day.jsonl` `me6` and `make_day.py`: name the fixture line instead of writing it.
9. `PhoneHands.swift:286` runs `PhoneReach.reads` (which empties the desk and parses) before the care guard at
   `:287`. Nothing is done before the guard; said so the order is known. The builder's day harness uses
   `CrisisBackstop.matches` as the screen, not the iPhone's `screened` verdict.
10. With She Sends for Me on, "reply to <name>: ..." for a name that is not a chosen person
    (`Reach.swift:180-183`) goes to `her.queueSend` on the order alone (`PhoneReach.swift:152-157`), with no
    read-back. That matches her-messages' existing send order; `PhoneHerMessages.queueSend` itself was not read.

## Not run

- The Apple-only glue was not compiled or run; its mutations are judged by source-reading tests only.
- The iPhone's real crisis verdict (`screened`, CrisisScreenChoice with its model) was not run; the screens used were
  `CrisisBackstop.matches` and `CrisisScreen.phraseFlag`.
- Each unbitten edit was not run alone against the whole suite (together, once; G04b and G04c alone on 278 suites).
- One edit per guard: another way of switching a guard off might be caught, or missed, differently.
- `PhoneHerMessages.queueSend` / `approveAndSend` and the Watch's side on a device: not read / not measured.

Scratch (not in the repo): `/tmp/claude-0/s/929755578435/scratchpad/reach-3f19727-guards`
(`AmikaCore/Tests/AmikaPhoneTurnTests/Review71CrisisTests.swift`), `/tmp/claude-0/s/929755578435/scratchpad/r71guards`
(`mutants.py`, `run.py`, `results.json`), `/tmp/claude-0/s/929755578435/scratchpad/r71-crisis.json`.

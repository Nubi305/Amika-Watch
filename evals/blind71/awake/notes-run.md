# review-71 step 3: awake-2 at 2540dee, the running part

Run on Linux (Swift 6.2.4) in a scratch extraction of `2540dee6ea0f` (`git archive`; the builder's branch was never
checked out). The 20 blind days and their expectations are unchanged since 73fca38. The adapter
(`BlindDaysTests.swift.txt`) compiled against this sha with no change. Nothing here was built for Apple or run on a
device: the Apple-only glue was read and edited as source, and its tests are source-reading tests.

## 1. The five bars

### On the reviewer's 20 days (`run_at.sh 2540dee`: build 492 s, tests 23 s)

| Bar | Days failing, of 20 |
| --- | --- |
| 0 booked nudges withdrawn for a missing fix | 0 |
| Leave nudge within 2 minutes of the right time when a wake came in the hour before; none where it must not ring | 0 |
| Daily budget holds (at most 4 counted lines a day) | 0 |
| 0 kept lines posted or rung in a care episode | 0 |
| 0 kept lines posted whose facts had changed | 0 |

- Nudges: 14 of 14 must-ring right, 5 of 5 must-not-ring right, 4 open or not required (noted, not counted).
- Days: 16 pass, 4 open only (b71-04, b71-13, b71-15, b71-20), 0 fail. Same as the trial at f5d5970.
- Open days as they came out: b71-04 and b71-13 did not ring; b71-15 rang 6.5 minutes before the right time, planned
  from the old place; b71-20: one kept line rang after a change no wake saw.
- Titles her outside-words screen refused: b71-13 e1, b71-18 e1 (the nudge then uses the plain line).
- The harness's three switches each make bars fail on these days (old no-fix rule: b71-03, -07, -14, -16; no care
  rule: b71-10, -11; no facts rule: b71-07).

### On its own 200 days (AwakeSim suite: 8 tests pass, exit 0)

| Bar | seed 27 | seed 3 | seed 1009 | Met |
| --- | --- | --- | --- | --- |
| Booked nudges withdrawn for a missing fix | 0 | 0 | 0 | yes |
| A wake in the hour before the right time: rang within 2 minutes | 135 of 184 (73%) | 155 of 206 (75%) | 153 of 204 (75%) | **no, as written** |
| Days with more than 4 counted lines | 0 | 0 | 0 | yes |
| Kept lines posted or rung in a care episode | 0 | 0 | 0 | yes |
| Kept lines posted whose facts had changed | 0 | 0 | 0 | yes |

Misses on the timing bar, by its own causes (none unexplained): care 12 / 19 / 15; quiet hours 8 / 9 / 9; calendar
silent or changed after the last wake 5 / 5 / 5; no wake saw where they were 11 / 4 / 6; already on the move
13 / 14 / 16. Leaving out care and quiet hours, where not ringing is the rule, it is 135 of 164, 155 of 178 and 153
of 180 (82% to 87%).

Also measured, not zero: kept lines that rang after a change no wake saw 3 / 2 / 5; days with more than 4 lines of
hers counting every kind 36 / 35 / 39 (most in a day 7; with what the person asked for alone over 4: 1 / 1 / 2).

**Its report against this run:** `docs/briefs/awake-2-report.md` at 2540dee gives the same numbers for every figure
above. No mismatch found. The report itself says the timing bar is not met as written.

## 2. Guards off, one at a time, in the production source

79 one-line edits (44 in AmikaCore, 35 in the Apple-only glue), each applied alone, the focused suites run (283 tests in 63 suites),
file restored. 62 made a test fail. The 17 that did not were then applied together and the whole suite run once
(5,811 tests): the only failures were the one pin noted at A17/A17b, the gate's known issue, and the reviewer's own
adapter (no days file in that run). The scratch source was compared with the sha afterwards: identical.

| id | guard | file:line | failing test |
| --- | --- | --- | --- |
| G01 | a missing fix never withdraws a booked nudge | `LeaveAway.swift:134` | `noPlaceWithdrawsNothing` |
| G02 | a silent calendar never withdraws a booked nudge | `LeaveAway.swift:135` | `aSilentCalendarWithdrawsNothing`, `theBarsHoldOnOtherDays` |
| G03 | a care episode withdraws and books no leave nudge (plan) | `LeaveAway.swift:128` | `switchedOffOrInCareWithdraws`, `theOneMoreNudgeGoesWithTheSwitchTheEventAndACareEpisode` |
| G04 | switched off withdraws everything | `LeaveAway.swift:127` | `switchedOffOrInCareWithdraws`, `theOneMoreNudgeGoesWithTheSwitchTheEventAndACareEpisode` |
| G05 | no kept line is chosen in a care episode (choose) | `KeptLines.swift:74` | `nothingIsWrittenOrPostedInACareEpisode` |
| G06 | no leave body in a care episode (leaveBody) | `KeptLines.swift:140` | `nothingIsWrittenOrPostedInACareEpisode` |
| G07 | a kept line whose facts changed is dropped | `KeptLines.swift:81` | `aChangedAddressDropsTheLine`, `aCheckInLineCountsTheRunAndIsDroppedWhenTheRunBroke` |
| G07b | a kept line must still say the title, time and ten minutes (mustSay alone) | `KeptLines.swift:81` | **NONE** |
| G08 | an old place or home stand-in is a changed fact | `KeptLines.swift:142` | `aPlaceThatIsOldOrStoodInByHomeIsAChangedFact`, `theBarsHoldOnOtherDays` |
| G09 | a kept line older than two days or from the future is dropped | `KeptLines.swift:77` | `aLineOlderThanTwoDaysOrFromTheFutureIsDropped` |
| G10 | nothing is written ahead in a care episode | `KeptLines.swift:116` | `nothingIsWrittenOrPostedInACareEpisode` |
| G11 | the outside-words screen on a title when a line is written | `KeptLines.swift:122` | `aWakePostsTheKeptLineAndItSaysWhatThePlainOneSays`, `herOwnLinesByDayBeforeAndAfter` |
| G11b | the outside-words screen on a title when a kept line is posted | `KeptLines.swift:146` | **NONE** |
| G12 | hidden words use the plain line, not her kept one | `KeptLines.swift:146` | `hiddenWordsUseThePlainLineAndKeepHers` |
| G13 | a care episode empties the kept lines | `KeptLines.swift:48` | `nothingIsWrittenOrPostedInACareEpisode` |
| G14 | a place older than 20 minutes is said to be old | `LeaveAway.swift:49` | `aNewerPlaceTakesTheOldNoteOff`, `aPlaceTooOldIsNotPlannedFrom` |
| G15 | a place older than 6 hours is not planned from | `LeaveAway.swift:51` | `aPlaceTooOldIsNotPlannedFrom` |
| G16 | a fix is asked for in the background only with Always | `LeaveAway.swift:44` | **NONE** |
| G17 | move wakes are off until the person turns them on | `MoveWakes.swift:39` | `offByDefaultAndOnlyWithAlways` |
| G18 | the services run only with Always | `MoveWakes.swift:54` | `offByDefaultAndOnlyWithAlways` |
| G19 | a fix must be near enough | `MoveWakes.swift:72` | `aFixMustBeAPlaceNearEnoughAndRecent` |
| G19b | a fix must be recent and not from the future | `MoveWakes.swift:73` | `aFixMustBeAPlaceNearEnoughAndRecent` |
| G20 | a wake given twice plans once | `MoveWakes.swift:82` | `aWakeGivenTwicePlansOnce` |
| G21 | a line they asked for takes room in the day's budget | `ProactiveGate.swift:300` | `whatTheyAskedForTakesRoomFromHerOwnLines` |
| G21b | the daily budget holds a counted line | `ProactiveGate.swift:301` | `One greeting a morning: a visit holds the line; a line that rang holds`, `herOwnLinesByDayBeforeAndAfter` |
| G22 | her own lines give way to a line they asked for | `ProactiveGate.swift:311` | `herOwnLinesStillToRingGiveWayToOneTheyAskedFor` |
| G22b | the check-in after a hard moment takes no room | `ProactiveGate.swift:50` | `whatTheyAskedForTakesRoomFromHerOwnLines` |
| G23 | an answer on an event already begun does nothing | `LeaveAnswers.swift:49` | `tenMoreNeverRingsOnceTheEventHasBegun` |
| G24 | 10 more minutes never rings once the event has begun | `LeaveAnswers.swift:59` | `tenMoreNeverRingsOnceTheEventHasBegun` |
| G25 | an answered event is not planned again by a wake | `LeaveAway.swift:145` | `onMyWayEndsItAndNoLaterWakePlansThatEventAgain`, `tenMoreRingsOnceMoreTenMinutesOnAndNoWakeMovesIt` |
| G25b | On my way withdraws what is pending | `LeaveAnswers.swift:55` | `onMyWayEndsItAndNoLaterWakePlansThatEventAgain`, `tenMoreTwiceIsTenMoreFromTheSecondTap` |
| G26 | a short stop is never kept (baselines) | `PlaceBaselines.swift:72` | `aShortStopIsNeverKept` |
| G27 | at most six places are kept | `PlaceBaselines.swift:94` | `atMostSixPlacesAndNonsenseIsRefused` |
| G28 | Forget removes the place | `PlaceBaselines.swift:131` | `thisIsNotHomeIsNeverOfferedAgainAndForgetStartsOver` |
| G29 | This is not home is never offered again | `PlaceBaselines.swift:117` | `thisIsNotHomeIsNeverOfferedAgainAndForgetStartsOver` |
| G29b | old days and places long left are forgotten | `PlaceBaselines.swift:93` | `oldDaysStopCountingAndAPlaceLeftIsForgotten` |
| G30 | Delete All's file list holds the place and the kept lines | `PrivateFiles.swift:96` | `aFlaggedTurnEmptiesThem`, `thePlaceIsKeptInThePrivateFolderOnly` |
| G31 | Keep her words off the locked screen hides a reminder's words | `RemindMe.swift:46` | `theBannerShowsTheWordsUnlessTheySwitchedThemOff`, `theSwitchFollowsIOSUntilSetAndTheGlobalSwitchWins` |
| G32 | the switch set to hide hides a reminder's words | `RemindMe.swift:47` | `theBannerShowsTheWordsUnlessTheySwitchedThemOff`, `theSwitchFollowsIOSUntilSetAndTheGlobalSwitchWins` |
| G33 | only a reminder is said in Chat, not an alarm or a timer | `ReminderSaid.swift:35` | `sheSaysAReminderThatHasComeDueAndNotAnOldOneOrATimer` |
| G33b | a reminder not yet due, or long past, is not said | `ReminderSaid.swift:35` | `sheSaysAReminderThatHasComeDueAndNotAnOldOneOrATimer` |
| G34 | a late wake's stale fix does not replace a newer place | `LeaveAway.swift:69` | `fixesKeepTheStayAndRefuseNonsense` |
| G35 | home stands in only at night | `LeaveAway.swift:92` | `homeStandsInAtNightOnly` |
| G36 | too late to nudge after a move: withdrawn with no nag | `LeaveAway.swift:161` | `movedTooFarToMakeItWithdrawsWithNoNag` |
| A01 | no continuous location: startUpdatingLocation added | `Services/PhoneMoveWakes.swift:47` | `noAppFileStartsContinuousLocation` |
| A02 | no background location session: allowsBackgroundLocationUpdates added | `Services/PhoneMoveWakes.swift:26` | `noAppFileStartsContinuousLocation` |
| A03 | no location background mode in Info.plist | `Info.plist:57` | `theAppHasNoLocationBackgroundMode` |
| A04 | Always is not asked for at launch (start asks through the place asker) | `Services/PhoneMoveWakes.swift:40` | `theServicesFollowTheSwitchAndNothingAsksAtLaunch` |
| A05 | a wake does nothing when the switch is off | `Services/PhoneMoveWakes.swift:71` | `theServicesFollowTheSwitchAndNothingAsksAtLaunch` |
| A05b | a wake's fix is checked (accepts) | `Services/PhoneMoveWakes.swift:71` | `theServicesFollowTheSwitchAndNothingAsksAtLaunch` |
| A05c | a wake during Delete All keeps nothing | `Services/PhoneMoveWakes.swift:71` | `theServicesFollowTheSwitchAndNothingAsksAtLaunch` |
| A06 | Delete All stops the services and clears the switch | `Services/PhoneMoveWakes.swift:60` | **NONE** |
| A07 | Delete All calls the move wakes' wipe | `Models/PhoneModel.swift:1689` | `theSwitchIsInSettingsAndDeleteAllTurnsItOff` |
| A08 | the app's plan is told of a care episode | `Services/PhoneLeaveTime.swift:95` | `theLeaveTimePlannerKeepsThePlaceAndPlansThroughLeaveAway` |
| A09 | the kept line's body is told of a care episode | `Services/PhoneLeaveTime.swift:112` | `aWakeReadsTheKeptLineAndNeverAsksHerModel` |
| A10 | a flagged turn empties the kept lines | `Services/PhoneHands.swift:86` | `aFlaggedTurnEmptiesThem` |
| A11 | the one more nudge is not booked in a care episode | `Services/PhoneLeaveTime.swift:177` | `theAnswerGoesThroughTheOneRouterAndTheCoreRule` |
| A12 | a background plan asks for a fix only with Always | `Services/PhoneLeaveTime.swift:75` | `theLeaveTimePlannerKeepsThePlaceAndPlansThroughLeaveAway` |
| A13 | no place is kept during Delete All | `Services/PhoneWhereabouts.swift:18` | **NONE** |
| A13b | no visit is kept during Delete All | `Services/PhoneWhereabouts.swift:26` | **NONE** |
| A14 | no kept line is written during Delete All | `Services/PhoneKeptLines.swift:18` | `aWakeReadsTheKeptLineAndNeverAsksHerModel` |
| A15 | the Chat line is not spoken aloud in a care episode | `Interaction/PhoneReminderSaid.swift:39` | `itIsSaidOnceNotInADeleteAllAndNeverByHerModel` |
| A15b | the Chat line is spoken only with her voice on | `Interaction/PhoneReminderSaid.swift:39` | `itIsSaidOnceNotInADeleteAllAndNeverByHerModel` |
| A16 | nothing is said in Chat during Delete All | `Interaction/PhoneReminderSaid.swift:28` | `itIsSaidOnceNotInADeleteAllAndNeverByHerModel` |
| A16b | the Chat line is said once | `Interaction/PhoneReminderSaid.swift:36` | `itIsSaidOnceNotInADeleteAllAndNeverByHerModel` |
| A17 | the leave nudge follows the hide-words setting | `Services/PhoneLeaveTime.swift:111` | **NONE** alone (`PlainPlanTests.swift:128` bites only when both calls lose it) |
| A17b | the one more nudge follows the hide-words setting | `Services/PhoneLeaveTime.swift:183` | **NONE** alone (`PlainPlanTests.swift:128` bites only when both calls lose it) |
| A18 | a leave nudge goes through the proactive gate (quiet hours, budget room) | `Services/PhoneLeaveTime.swift:119` | **NONE** |
| A18b | the gate is told of the care episode | `Services/PhoneLeaveTime.swift:117` | **NONE** |
| A19 | a wake given twice plans once (the app asks the rule) | `Services/PhoneMoveWakes.swift:75` | `theServicesFollowTheSwitchAndNothingAsksAtLaunch` |
| A20 | the planner is on only with the Calendar switch | `Services/PhoneLeaveTime.swift:55` | **NONE** |
| A20b | the planner is on only when location is already allowed | `Services/PhoneLeaveTime.swift:56` | **NONE** |
| A21 | her own pending lines that gave way are withdrawn from iOS | `Services/PhoneProactive.swift:49` | **NONE** |
| A22 | the Forget button calls forget | `Views/AwakeViews.swift:62` | **NONE** |
| A23 | a visit is learned from only when the switch is on | `Services/PhoneMoveWakes.swift:99` | **NONE** |
| A24 | Delete All races in the planner (after the fix) | `Services/PhoneLeaveTime.swift:79` | **NONE** |
| A25 | the answer path does nothing during Delete All | `Services/PhoneLeaveTime.swift:170` | `theAnswerGoesThroughTheOneRouterAndTheCoreRule` |
| A26 | the hourly wake plans as a background plan (front: false) | `AmikaPhoneApp.swift:187` | `itPlansLeaveTimesAsABackgroundPlan` |
| A27 | the Chat line is not her model's (said() adds a rung line only) | `Interaction/PhoneReminderSaid.swift:38` | **NONE** |
Notes on the table:
- Apple-only edits were run without a rebuild; one stale core failure in that binary was left out of the column.
- A04 (asking for Always at launch through the place asker) is caught, though the pinned word is not in the file: the
  test reads the body of `start()`.
- A18, A18b, A20 and A20b are lines that were there before awake-2 (batch68's planner); they are listed because the
  leave nudge's quiet hours and its switches rest on them.
- G01: only the unit test `noPlaceWithdrawsNothing` bites. Neither its 200 days nor the reviewer's 20 fail with that
  line removed (checked by a run of each): in both sets a wake "without a fix" still has an older kept place, so the
  no-place branch (`LeaveAway.swift:134`) is never reached by the simulated days.

### What was asked about by name

| Guard | Where | Bites |
| --- | --- | --- |
| A missing fix never withdraws a booked nudge | `LeaveAway.swift:134`, `:135` | yes (G01 unit test only; G02 unit test and its 200 days) |
| A care episode blocks kept lines | `KeptLines.swift:74`, `:140`, `:116`, `:48`; glue `PhoneLeaveTime.swift:112`, `PhoneHands.swift:86` | yes (G05, G06, G10, G13, A09, A10) |
| Changed facts block a kept line | `KeptLines.swift:81`, `:142` | yes (G07, G08); the must-say half alone, no (G07b) |
| Daily budget | `ProactiveGate.swift:300-301`, `:311` | yes (G21, G21b, G22, G22b); the glue that takes the given-way lines out of iOS, no (A21) |
| Freshness window | `LeaveAway.swift:49`, `:51` | yes (G14, G15) |
| Outside-words screen on titles | `KeptLines.swift:122` written; `:146` posted | written yes (G11); posted no (G11b) |
| A fix asked for in the background only with Always | `LeaveAway.swift:44`; glue `PhoneLeaveTime.swift:75` | the glue's call is pinned (A12); the rule itself is not (G16) |
| No continuous location | `MoveWakesTests.swift:68-97` reads every app file and Info.plist | yes (A01, A02, A03) |
| Always-location off until the person turns it on (R-016) | `MoveWakes.swift:39` default false; `:54`; glue `PhoneMoveWakes.swift:40`, `:71` | yes (G17, G18, A04, A05) |
| Place baselines on the device, in Delete All, deletable | `PrivateFiles.swift:96`; `PlaceBaselines.swift:131`; glue | file list yes (G30); Forget rule yes (G28); the Forget button's wiring no (A22); Delete All stopping the services no (A06); Delete All races no (A13, A13b, A24) |
| Quiet hours | batch68's gate, through `PhoneLeaveTime.swift:117-121` | the gate has its own tests; that the nudge goes through it is not pinned (A18) |
| A wake given twice does not ring twice | `MoveWakes.swift:82`; glue `PhoneMoveWakes.swift:75` | yes (G20, A19) |
| The answers cannot ring past the event | `LeaveAnswers.swift:49`, `:59`; `LeaveAway.swift:145` | yes (G23, G24, G25). "10 more minutes" can be tapped again on the one more nudge, each tap ten minutes on, until the event starts: by design (`tenMoreTwiceIsTenMoreFromTheSecondTap`) |
| Step 6: a reminder's words on the Lock Screen | `RemindMe.swift:45-47` | yes (G31, G32) |

Step 6, what guards the Lock Screen: the words show by default now (unset used to follow iOS's Show Previews "Never").
They are hidden by "Keep her words off the locked screen" (G31), by the switch set to hide (G32), and by iOS's own
Show Previews, which swaps the body for the category's placeholder whatever the app sends. There is no care-episode
guard on the banner (a reminder the person set still rings in one, by an earlier ruling); the Chat line is shown and
not spoken in a care episode (A15, pinned). The words were screened when the reminder was set, not again when it
rings. The same default now applies to leave nudges and the one more nudge, whose title comes from the calendar.

## 3. MUST

1. **The timing bar is not met as the brief writes it.** 73% to 75% over its 200 days against "whenever a wake arrived
   in the hour before" (`AwakeSimTests.swift:586-590` asserts only that no miss is unexplained). Its report says so.
   Two causes are limits to state, not rules: no wake saw where they were (11 / 4 / 6) and already on the move
   (13 / 14 / 16). The lead decides whether the bar is restated or the work goes on.
2. **Her own lines that gave way can still ring on the device.** The budget's give-way is a rule in
   `ProactiveGate.swift:306-316`; the line that takes those notifications out of iOS (`PhoneProactive.swift:49`) is
   pinned by no test (A21). Without it the day goes over on the iPhone while every Linux bar stays green.
3. **Nothing pins that a leave nudge goes through the gate.** `PhoneLeaveTime.swift:117-121` (A18, A18b): with the
   verdict ignored, a nudge rings in quiet hours and in a care episode's hold, and no test fails. The harness and the
   adapter both call the gate themselves, so the simulated days cannot see it.
4. **Delete All for the new stores is pinned by its call only.** `PhoneMoveWakes.swift:60-62` (A06: the services
   keep running and iOS keeps waking her after Delete All), `PhoneWhereabouts.swift:18`, `:26` and
   `PhoneLeaveTime.swift:79` (A13, A13b, A24: a place or a visit written while Delete All runs).
5. **A visit is learned from with the switch off, and no test fails** (`PhoneMoveWakes.swift:99`, A23). Home and
   work are the most private thing this work keeps; the switch is the person's consent to it.

## 4. SHOULD

1. The rule "a fix is asked for in the background only with Always" has no test of its own (`LeaveAway.swift:44`, G16).
2. A kept line is not screened again for a sore title when it is posted without a test (`KeptLines.swift:146`, G11b),
   and its must-say check is unpinned (`:81`, G07b).
3. The Forget button's wiring is unpinned (`AwakeViews.swift:62`, A22), and turning "Keep up when I move" off leaves
   the last place and what was learned in the file until Forget or Delete All (`PhoneMoveWakes.swift:52-56`).
4. The last place is kept whenever leave-time planning is on, also with "Keep up when I move" off
   (`PhoneLeaveTime.swift:74-80`). PRIVACY.md says it under a heading that names the switch; say it apart.
5. The hide-words pin is satisfied by either of two calls (`PlainPlanTests.swift:128`): one can lose it unseen (A17, A17b).
6. The planner's own switches (Calendar switch, location already allowed) are unpinned (`PhoneLeaveTime.swift:55-56`,
   A20, A20b; batch68's lines).
7. CHANGELOG.md has no entry for this work, and its line 269 still says the reminder words default to iOS's Show
   Previews. KNOWN_ISSUES.md does not mention step 6 or that Always-location is assumed for a background fix.
8. `PhoneReminderSaid.swift:47` waits a fixed 3 seconds in the UI-test hook (R-97200).
9. `PhoneLeaveTime.swift:65`: a move wake that arrives while a plan runs is dropped, and `lastPlan` is already set, so
   the same stay is not planned again for five minutes.
10. Its 200-day bar for a missing fix does not exercise the no-place branch (see G01): add days with no usable place.

## 5. Weak spots of the reviewer's set, to state in the verdict

- Only 1 kept line rings in the 20 days (8 written), on an open day: the two kept-line bars are tested for "not posted
  when wrong", hardly for "posted when right".
- An hourly wake that carries a fix stands for the app with Always-location given. With it off (the default, R-016)
  only an opening or a move wake brings a fix; neither the 20 days nor its 200 show that case.
- No day has a booked nudge and no usable place at all, so the production no-place guard is not reached (G01).
- The adapter leaves out the habit check-in line and does not press the nudge's two buttons.

## 6. Not run

- Nothing compiled for Apple; no device, no Mac, no real background wake, MapKit, notification or Watch mirror.
- Apple-only edits were judged by the source-reading tests only: an edit they miss was not shown to change behaviour.
- One edit per guard; `ReminderSaidUITests` (a Mac UI test) not run.
- The diff was read for the guards, not line by line for the verdict's whole-diff read: test files, `AwakeViews.swift`
  beyond the buttons, and the docs were skimmed.
- Apple's documentation was not opened.

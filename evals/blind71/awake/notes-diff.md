# review-71 step 3: awake-2 at 2540dee, the diff read whole

Read: `git diff 7b971b6 2540dee -- . ':!memory'` (43 files, +3295 −49), every source and glue file in full, the docs,
the tests by their assertions. Nothing was built or run for these notes (another run does that); the Apple-only glue
has never been compiled by the builder either ("NOT COMPILED HERE" heads each file). No blind day's contents are quoted.

## The four answers

1. **No continuous location: holds, by reading, and a pin bites.** The only location calls in the app are
   `requestLocation()` (one shot, `DayContextRelay.swift:84`, batch68's), `CLMonitor` regions (place reminders,
   batch68's), and the two new ones, `startMonitoringSignificantLocationChanges()` and `startMonitoringVisits()`
   (`PhoneMoveWakes.swift:42,46`). No `startUpdatingLocation`, `allowsBackgroundLocationUpdates`, `liveUpdates` or
   `CLBackgroundActivitySession` anywhere; `Info.plist:54-59` has `audio`, `fetch`, `processing`, no `location`.
   Pins: `MoveWakeSourceTests.noAppFileStartsContinuousLocation` (reads every Swift file of six app folders with
   comments stripped), `theReadingFindsThemInCodeOnly` (shows the reading bites), `theAppHasNoLocationBackgroundMode`
   (`MoveWakesTests.swift:68-100`). Not covered by the pin: `AmikaCore/Sources` (SHOULD 9).
2. **Always-location off until the person turns it on: holds, by reading.** The switch "Keep up when I move"
   (`MoveWakes.swift:38-39`, default false) is the only caller of `requestAlways()` in the new code
   (`PhoneMoveWakes.swift:52-56`, pinned by `theServicesFollowTheSwitchAndNothingAsksAtLaunch`); launch only starts
   the services when the switch is on and iOS already gave Always (`:38-48`). Settings says what it is for and what
   is kept (`AwakeViews.swift:26-49`), and what to do when iOS refused (`MoveWakes.swift:58-63`). What she cannot do
   with it off is **not** said anywhere (MUST 2).
3. **Baselines on the device: holds. Deletable: only in part (MUST 1).** `whereabouts.json` is written through
   `PhonePrivateFiles` only (`PhoneWhereabouts.swift:12-15`; pin `thePlaceIsKeptInThePrivateFolderOnly`), is in
   `PrivateFiles.all` so Delete All removes it, is never logged, never sent to the Watch, never in her prompt; the
   kept place goes to Apple Maps as the start of a travel-time request, as PRIVACY says. "Forget", "This is not
   home", "This is not work" exist for the place shown as home and the place shown as work. Places kept but not
   shown cannot be forgotten, and switching the feature off deletes nothing.
4. **Step 6, Lock Screen words:** a reminder's own words are now in the banner unless "Her reminders on the Lock
   Screen" is set to hide or "Keep her words off the locked screen" is on (`RemindMe.swift:45-48`). iOS's own Show
   Previews still replaces the body with the placeholder on the iPhone. The same new default now also governs leave
   nudges (calendar titles) and the how-it-went ask (SHOULD 1). What the Watch's mirror shows when iOS's Show
   Previews is "Never": not verified by the builder or by me. Neither PRIVACY nor KNOWN_ISSUES says any of it
   (MUST 5).

## MUST

1. **Learned places can be kept with no way to see or forget them.** `AwakeViews.swift:50-70` shows only the place
   that is home now and the place that is work now. Up to 6 places are kept with their coordinates
   (`PlaceBaselines.swift:36,73-78`); the other four, a place marked "not home" that is not work, and a home that
   stopped counting (no night in the last 14 days, `:105-119`) are in the file and on no screen. Old days and old
   places are only cleared when a new visit arrives (`tidy` is called from `visited` alone, `:83`), and turning the
   switch off stops visits (`PhoneMoveWakes.swift:46`) and deletes nothing. So a person who turns "Keep up when I
   move" off keeps their home's coordinates on the phone for good, and after two weeks Settings no longer shows it.
   PRIVACY's "which of the last 21 days counted" and "Settings shows what she learned" are then untrue. Only Delete
   All removes it. No test covers ageing without a visit or the switch going off.
2. **What the default gives is not said, and the report's numbers assume the switch is on.** With Always not given
   (the default) a background wake asks for no fix (`LeaveAway.swift:44`, `PhoneLeaveTime.swift:75`) and plans only
   from a place seen in the last 6 hours (`LeaveAway.swift:51,86-90`). After 6 hours without opening the app no new
   leave nudge is planned at all (home at night stands in only once learned, which needs the switch). The 200 days
   give four in five hourly wakes a fix and add move wakes (`AwakeSimTests.swift:259-275`): that is the switch on
   and Always given. Neither `docs/KNOWN_ISSUES.md:1347-1352` nor `docs/briefs/awake-2-report.md` says the 73% to
   76% is for a setting that is off by default, or what happens with it off. The hourly wake's rate (3 of 4 arrive)
   is made up too; the report says wakes are not measured, KNOWN_ISSUES gives "about 3 of 4" without saying the
   wake rate itself is invented.
3. **The timing bar is not met, by its own report: 73% to 76% (135 of 184, 155 of 206, 153 of 204).** The brief's bar
   is "whenever a wake arrived in the hour before". The misses are sorted into causes by the harness's own rules
   (care, quiet hours, calendar, no place, already moving); care and quiet hours are rulings, the other three are
   limits. The test asserts no floor: `AwakeSimTests.swift:589-590` checks only that every miss has a cause and that
   the sum adds up, so the hit rate could halve and the gate stay green. The numbers themselves are printed by the
   run, not asserted; I did not re-run them here.
4. **The day's budget rule was changed for every kind, outside the brief's five steps, and it can starve her own
   lines.** `ProactiveGate.swift:50` (`takesRoom`), `:300-301`, `:306-314`, `PhoneProactive.swift:49`: what the
   person switched on (each habit's check-in, the recap, the wind-down, a note they asked for, a leave nudge) now
   fills the day's 4, and her counted lines pass only under that. A person with four habit check-ins a day never
   gets a birthday line, the Lock Screen visit they chose a time for (`.visit` is counted), or her morning; and a
   leave nudge booked into a full day withdraws her pending counted lines, the latest first, a birthday's included.
   The comment credits the lead (2026-12-23) and the report gives the cost on its days ("about 15% fewer"); the
   starving case is in neither, and KNOWN_ISSUES has nothing. D-27809 could not be opened here ("no entry"), so I
   cannot say whether this is the ruling or wider than it: the lead should confirm, and KNOWN_ISSUES should say it.
5. **PRIVACY and KNOWN_ISSUES miss what this work keeps and shows.**
   - `kept-lines.json` (`PrivateFiles.swift:94`): calendar event titles in her lines, up to 60, for up to 48 hours
     (`KeptLines.swift:32-33,128`). PRIVACY's new paragraph names only `whereabouts.json`.
   - Step 6: the new Lock Screen default, the Chat line, and that it also covers leave nudges and the how-it-went
     ask. Not in PRIVACY, not in KNOWN_ISSUES (step 6's "not measured on a device" is in the report only).
   - The budget: with every line counted, 35 to 39 of 200 days are over 4 and a day can carry 7 (the report's own
     table); and the report's "a fifth counted line can ring" when an unread line is replaced
     (`PhoneProactive.admit`). The bar "the budget holds every day" is true of counted lines only. KNOWN_ISSUES has
     neither.
   - CHANGELOG has no entry for any of awake-2 (the last is batch68's D-27834).

## SHOULD

1. **Step 6's new default reaches further than the ruling's words.** D-27853 as relayed is about a reminder the
   person asked for. `HerReminder.hidesWords` is shared, so leave nudges and the how-it-went ask follow
   (`PhoneLeaveTime.swift:100-102,179-181`), and review-62's fail-safe in `PhoneHands.swift:104-110` (the fallback is at `:107`) ("no answer in
   time counts as words hidden") now decides nothing. The report says the first; the lead should confirm it, and the
   Watch should be looked at once with Show Previews set to Never.
2. **Stale comments say the old default:** `HeartRelay.swift:46,64,158`, `PhoneHands.swift:101`; and
   `ProactiveGate.swift:16` still says 2 a day.
3. **A reminder is spoken aloud without the call and CarPlay check** the gate uses for her other lines
   (`PhoneReminderSaid.swift:39`; compare `ProactiveGate.swift:316`). On a call with the app in front she talks.
4. **A second nudge for one event is not ruled out by a test.** A nudge that has rung leaves the list
   (`LeaveAway.swift:125`, `LeaveAwayTests.aNudgeThatHasRungLeavesTheListAndIsNeverCancelled`); a later wake from
   nearer by computes a later time and books a new one, and leave nudges are now exempt from the repeat rule
   (`ProactiveGate.swift:68`). Only the 4-hour topic cooldown stands in the way (`:294-297`), and a held one-shot is
   booked for the hold's end. Not run; I could not tell the outcome by reading.
5. **A move wake that lands while a plan is running is lost.** `PhoneMoveWakes.swift:76` marks the plan done, then
   `PhoneLeaveTime.swift:65` returns at once (`guard !running`); the same stay does not plan again for 5 minutes.
6. **A visit's accuracy is ignored for home and work** (`PhoneMoveWakes.swift:92,101`; `MoveWakes.accepts` is used
   for fixes only). With Precise Location off, the default, iOS gives rounded places: whether one home reads as one
   place within 400 m (`PlaceBaselines.swift:34`) is not measured.
7. **Coordinates are kept as given** (`LeaveAway.swift:11-21`, `PlaceBaselines.swift:14-17`). With Precise Location
   on, the exact home is in the file. Rounding to what the rule needs (about 100 m) would keep less.
8. **The hourly wake under Always can spend 15 s waiting for a fix** (`LocationOnce.timeout`,
   `DayContextRelay.swift:52`) before the calendar and Maps are asked, inside the time iOS gives a refresh. Not
   measured; the passes before it in `AmikaPhoneApp.swift:183-187` (the leave plan is the last of them) run first.
9. **The continuous-location pin does not read `AmikaCore/Sources`** (`MoveWakesTests.swift:73`); a
   `#if canImport(CoreLocation)` block there would pass unseen. None exists today.
10. **Her lines written ahead are four fixed forms picked by code** (`KeptLines.swift:91-96,126-128`), not written
    by her mind as step 4 of the brief asked. The report says so and leaves it to the lead; speaks-up now owns her
    words. What the facts rule protects today is the difference between a form and the template.
11. **"That's from home."** A wake at night with no place plans from home (`LeaveAway.swift:91-94`) and says so; a
    person who is not home at night is told a wrong leave time, plainly labelled. Worth a line in KNOWN_ISSUES.
12. **Source pins are string checks** (`AwakeWiringTests`, `KeptLinesSourceTests`, `LeaveAnswersSourceTests`,
    `ReminderSaidSourceTests`, `theSwitchIsInSettingsAndDeleteAllTurnsItOff`): they show a call is written, not
    what it does. The only test that runs the glue is `ReminderSaidUITests`, on a Mac.

## Checked and in order, by reading

- **Kept lines and other people's words:** a title enters a kept line only through `OutsideWords.plan`
  (`KeptLines.swift:122,146`); no model is asked at a wake or when writing (`PhoneKeptLines.swift`,
  `PhoneLeaveTime.swift:145-155`; pin `aWakeReadsTheKeptLineAndNeverAsksHerModel`), so an event title cannot reach
  her prompt by this path. Notes and attendees are not read.
- **Care:** nothing is written or posted in a care episode (`KeptLines.swift:74,116,140`), a flagged turn empties
  the file (`PhoneHands.swift:86`), leave nudges are withdrawn (`LeaveAway.swift:128-133`), and "10 more minutes"
  books nothing in one (`PhoneLeaveTime.swift:177`). The person's own reminders still ring, by the earlier ruling.
- **Facts:** a kept line is dropped when the key (start and title), the address or the spoken time changed, when it
  is older than 48 hours, and when the place it was planned from is old or stood in by home
  (`KeptLines.swift:77-85,142-145`).
- **The leave answers:** both run in the background, touch only local notifications and the kept list, and can
  cause no send, call or anything outward (`Notifications.swift:201-202`, `PhoneLeaveTime.swift:170-189`). "10 more
  minutes" can be tapped again on the next ring, each time ten minutes on, never past the event's start
  (`LeaveAnswers.swift:57-65`).
- **Step 6:** the Chat line is the reminder's own text, never her model's; once for each ring
  (`ReminderSaid.swift:20`, `PhoneReminderSaid.swift:36`); banner and Chat line both show with the app open, by
  design; a tap on the banner adds no second line; in a care episode it is shown and not spoken; not during Delete
  All. That a reminder's words were screened when it was set (D-138) is the builder's claim; I did not trace it.
- **Background tasks:** `Info.plist:60-64` is unchanged (`amika-hourly-phone-refresh`, `amika-memory-night`); the
  code registers both; no new identifier is added.
- **Rules:** no test reads the real clock (fixed ISO times and a moved clock; R-024); the one wait in a test polls
  to 600 s (R-97200; the 3 s sleep is in the app's debug hook); they/them throughout; fixtures use made-up titles,
  "1 Made-up St" and coordinates like 1, 2 (D-009).
- **Compile risks looked for, none found by reading:** every helper the new glue calls exists with that shape
  (`requestAlways`, `setAnchor`, `PlaceSpot.init`, `ReminderBooking.request(_:tag:)`, `careEpisode(at:)`,
  `fired(now:)`, `HerReminder.what`); the delegates copy values out before hopping to the main actor. This is
  reading, not a build.

## The report's claims

- Says plainly and correctly: nothing run on an iPhone, Watch or Mac; app files parsed, not built; two Apple
  behaviours not verified against Apple's docs (no `location` mode needed for the two services; a one-time request
  answering in the background under Always); the timing bar not met; kept lines that rang after an unseen change
  (3, 2 and 5 in 200 days); her lines are forms, not her model's.
- Not said, or said only in the report: the numbers assume the switch on and Always given (MUST 2); the starving
  case (MUST 4); the days over 4 and the fifth-line hole are not in KNOWN_ISSUES (MUST 5).
- "Days over the proactive budget: 0" and "most in a day: 4" count her counted lines only; the same report's other
  table has 35 to 39 days over 4 with every line counted.
- "Each guard is shown to bite": three harness switches. Guards in the glue are string pins (SHOULD 12).

## Not read, not run

- Nothing built or run for these notes; the builder's numbers were not reproduced here.
- `AwakeSimTests.swift` (663 lines) read by its assertions and the wake generator, not line by line; the other test
  files by test name and a sample.
- `PhoneProtectedFolders` (that the private folder is out of backups and its protection class): batch68's, taken
  from the comment.
- How `chat` lines feed her model's history (the report says the reminder's Chat line does not): not traced.
- D-27809, D-27853, D-27830: "no entry" in this checkout; read only as the brief and the lead's message put them.
- Apple's documentation.

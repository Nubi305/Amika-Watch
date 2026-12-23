# awake-2: what was measured

The brief is `docs/briefs/awake-2.md`. Everything below was run on Linux in AmikaCore, with the clock moved by the
test. Nothing here was run on an iPhone, a Watch or a Mac: see "Not measured".

## The bars, over 200 made-up days

`AwakeSimTests.theBarsOverTwoHundredDays` (seed 27), and the same on two other sets of days (seeds 3 and 1009,
`theBarsHoldOnOtherDays`). The wakes come late, early, twice and not at all; one in four comes without a fix; the
calendar does not always answer; events move, change address and are cancelled; 12 care episodes.

| Bar | seed 27 | seed 3 | seed 1009 | Met |
| --- | --- | --- | --- | --- |
| Booked nudges withdrawn for a missing fix | 0 | 0 | 0 | yes |
| A wake in the hour before the right time: rang within 2 minutes of it | 135 of 184 | 155 of 206 | 153 of 204 | **no** (73% to 76%) |
| Days over the proactive budget (4) | 0 (most in a day: 4) | 0 | 0 | yes |
| Kept lines posted in a care episode | 0 | 0 | 0 | yes |
| Kept lines posted whose facts had changed | 0 | 0 | 0 | yes |

The second bar is not met as it is written. Every miss has a cause that the rule cannot remove, and none is
unexplained (the test fails if one is):

| Why it did not ring within 2 minutes | seed 27 | seed 3 | seed 1009 |
| --- | --- | --- | --- |
| A care episode (nothing extra rings in one) | 12 | 19 | 15 |
| Quiet hours (the gate holds it) | 8 | 9 | 9 |
| The calendar had not answered, or the event changed after the last wake | 5 | 5 | 5 |
| No wake saw where they were (the wakes in that hour had no fix, or an old one) | 11 | 4 | 6 |
| They were already on the move at the right time | 13 | 14 | 16 |
| Unexplained | 0 | 0 | 0 |

Also counted, and not zero: a kept line that rang after a change no wake saw (3, 2 and 5 in 200 days). A local
notification that is booked rings whether or not the app runs again; when the event changes and no wake comes before
it rings, the line that rings is the one booked. The plain template has the same limit.

Each guard is shown to bite by a run with it taken out: `theOldRuleWithdrawsForAMissingFix`,
`withoutTheCareRuleKeptLinesRingInCare`, `withoutTheFactsRuleStaleLinesArePosted`.

The harness does not press the nudge's two buttons; those are in `LeaveAnswersTests`.

## Not measured

- A real iPhone in the background: whether iOS gives the hourly wake, a significant-change or a visit wake, how
  late, and whether the app is relaunched after iOS ends it. Not measured until someone holds one.
- The notification on a real Watch, and its two buttons there.
- MapKit's travel times, and the battery cost of the wakes.
- Nothing was built on a Mac in this work: the app's files were parsed on Linux (`swiftc -parse`) and their wiring is
  pinned by source-reading tests.
- Two claims about Apple's services were not verified against Apple's docs (the pages read did not say): that
  significant-change and visit monitoring need no `location` background mode on iOS 27 (the app declares none), and
  that a one-time location request answers in the background under Always. Read 2026-12-23: the significant-change,
  visits and `requestAlwaysAuthorization` pages.

## Tests for a Mac probe

1. `AwakeSimTests`
2. `LeaveAwayTests`
3. `MoveWakeSourceTests`
4. `PlaceBaselinesTests`
5. `KeptLinesSourceTests`
6. `LeaveAnswersSourceTests`
7. `AwakeWiringTests`
8. `AlertsTests.oneCatalogHoldsEveryCategoryOnce`

New app files a Mac build must compile: `PhoneWhereabouts.swift`, `PhoneMoveWakes.swift`, `PhoneKeptLines.swift`,
`AwakeViews.swift`; changed: `PhoneLeaveTime.swift`, `Notifications.swift`, `MemoryNightTask.swift`,
`AmikaPhoneApp.swift`, `PhoneHands.swift`, `PhoneModel.swift`, `PlaceRemindViews.swift`, `Info.plist`.

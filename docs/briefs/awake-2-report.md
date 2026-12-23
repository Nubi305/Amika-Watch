# awake-2: what was measured

The brief is `docs/briefs/awake-2.md`. Everything below was run on Linux in AmikaCore, with the clock moved by the
test. Nothing here was run on an iPhone, a Watch or a Mac: see "Not measured".

## First: on a fresh install she still says nothing first in her own words

- Her lines about their day (her mornings and the evening follow-up, `SpeaksFirstPlan`) are off by the round-7
  ruling (`SpeaksFirstPlan.eventLinesDefault = false`, F-rules-01), with no switch on any screen. A made-up week
  through that planner on the app's defaults books 0 of her lines a day, before this work and after it
  (`AwakeSimTests.onTheAppsDefaultsShePlansNoLineOfHerOwnAllWeek`: `[0, 0, 0, 0, 0, 0, 0]`, budget 4; with the
  ruling's switch on, 1 a day). This work did not change that ruling: it is the lead's.
- What this work adds in her words is the leave nudge's line, written ahead. It needs, all of them: Settings'
  Calendar switch (off by default), calendar access given, location allowed, the calendar and places tools left on
  in her permissions, and an event with a time and an address. On a fresh install none of that is on, so she is
  silent there too.
- With those on, over 200 made-up days a line in her words rang on about half the days (96, 96 and 101 of 200; 149,
  135 and 144 lines); before this work, 0 on every day (`herOwnLinesByDayBeforeAndAfter`). First week by day,
  before: `0 0 0 0 0 0 0`; after: `1 1 0 0 1 0 0` (seed 27), `0 3 0 0 1 3 1` (seed 3), `0 1 1 3 1 0 2` (seed 1009).
- These lines are forms picked by code (four forms, her name on them), not text from her model: the round-3 ruling
  has her first words that way. Whether her model may write them is the lead's decision.
- Rules for a habit's check-in and a morning written ahead exist and run in the harness, and are not wired into
  the app.

## A day with 8 of her lines: why, and what holds now

The budget (4) counts her own lines only. By rulings D-66001 and review-53, what the person asked for is not counted:
a habit's check-in, a leave nudge, a recap, a note they asked for, the wind-down, the check-in after a hard moment.
So a day could carry 4 counted lines and any number of the others; the 200 made-up days had up to 7.

Changed in `ProactiveGate.check`: a line they asked for takes room in its day. A counted line passes only while the
day's lines, counted or not, are under the budget, and when a line they asked for is booked into a full day, her own
lines of that day still to ring give way, the latest first. The check-in after a hard moment takes no room. What they
asked for is still never held.

| Every line of hers that rang, counted or not | seed 27 | seed 3 | seed 1009 |
| --- | --- | --- | --- |
| Days over 4, before the change | 66 | 62 | 70 |
| Days over 4, after | 36 | 35 | 39 |
| Of those, days where what they asked for alone was over 4 | 1 | 1 | 2 |
| Most in one day, before and after | 7 | 7 | 7 |
| Her own lines that gave way | 77 | 80 | 91 |
| Counted lines that rang, before and after | 496, 422 | 454, 383 | 489, 413 |

It is not held on every day. On the days still over, her own lines had already rung when a leave nudge was booked
(a nudge is planned at most 3 hours ahead), and a line that has rung cannot be taken back. Holding those days too
means dropping something the person asked for, or her saying less every morning in case a nudge comes: the lead's
decision. The cost of what is in: about 15% fewer of her own lines ring. Taking the change out is `takesRoom` in
`ProactiveGate.swift`.

Seen on the way, not changed: when a new line replaces an unread one of its kind that has rung, the app forgets the
old one (`PhoneProactive.admit`), so it stops counting and a fifth counted line can ring that day.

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
8. `ProactiveGateTests` (the day's room, the weekly leave nudge)

New app files a Mac build must compile: `PhoneWhereabouts.swift`, `PhoneMoveWakes.swift`, `PhoneKeptLines.swift`,
`AwakeViews.swift`; changed: `PhoneLeaveTime.swift`, `Notifications.swift`, `MemoryNightTask.swift`,
`AmikaPhoneApp.swift`, `PhoneHands.swift`, `PhoneModel.swift`, `PlaceRemindViews.swift`, `Info.plist`.

## Step 6 (ruling D-27853): a reminder that comes due says its own words

From the person's iPhone (build 51): a reminder set for 11:20 came due with Amika open, and only a banner reading
"Amika has a reminder for you." showed. That sentence is the placeholder iOS puts in place of a body it hides: the
banner can only read so when iOS's own Show Previews hides it, and the app cannot change what iOS shows then.

- (a) The switch is "Her reminders on the Lock Screen: show the words" (`HerReminder.wordsKey`). Unset, it used to
  follow iOS's Show Previews; now unset means shown (`HerReminder.hidesWords`). "Keep her words off the locked
  screen" and the switch set to hide still hide them. The same default now holds for leave nudges and the
  how-it-went ask, which read the same rule.
- (b) When it comes due with the app open she says it in Chat as a line of hers: "It's 11:20. This is a test."
  (`ReminderSaid`, `PhoneReminderSaid`), aloud when her voice is on, once, and it stays in Chat. This is what fixes
  the case above whatever iOS shows in the banner.
- (c) With the app closed, a tap on the banner opens Chat on that line.
- Care: the reminder's words were screened when it was set (a flagged turn books nothing, D-138), and a reminder they
  set still rings in a care episode. The Chat line has no flourish; in a care episode it is shown and not spoken.
- Not done: the line is not filed in her memory or her model's history (Chat only). Not measured on a device.
- UI test for a Mac probe: `ReminderSaidUITests.testAReminderThatComesDueIsSaidInChatWithItsWords`. AmikaCore:
  `ReminderSaidTests`, `ReminderSaidSourceTests`, `RemindMeTests`.


## Gate on step 6 (D-27853)

Full gate (`.github/scripts/check_all.sh`) on 2540dee: exit 0 (Swift: 5807 tests in 922 suites, 1 known issue, `aCasualAskWithNoSubjectIsAKnownGap`).
The run before it exited 1 on one evals test, `test_the_swift_brain_answers_the_harness_on_every_flow`: the rename to D-27853 changed
comments only, so `swift build` relinked nothing and `amika-phone-turn` kept a timestamp older than `RemindMe.swift`. The build reported
up to date; I refreshed the binary's timestamp (`touch`) and reran. The gate script was not changed: any comment-only edit to an AmikaCore
source will trip this in a container with a warm build folder (for the lead: a `touch` after the gate's build step would close it).
Nothing was built on a Mac and nothing was measured on a device.

# Task: wrist (branch claude/v15-wrist)

Spec 13 criterion 2 (she speaks the time and digest at :00) and daily use both live on the wrist, and today the taps
are noisy and the timed things don't arrive (gap audit of 2026-12-03, lines at 8e3c015e):

- The hourly is 16 identical taps and chimes a day, including hours with nothing new (AmikaCore `HourlyPolicy.swift:58`,
  `HourlyNotificationPlan.swift:117-119`).
- Tapping the 07:00 hourly also fires the morning claim, so a template sheet lands on top
  (`AmikaWatch/Views/MorningView.swift:68-70` → `MomentsWatch.swift:71-75`).
- Without Amika on the watch face the Watch gets no background time; the digest goes stale and the iPhone books its
  own hours, so both devices can ring each hour (docs/HOURLY.md:41-46, 141). No setup step asks for the complication.
- "Remind me at 4" has no path: BrainChoice sends it to the Mac, amika-brain has no tools, and
  `createScheduledTask` has no caller. The 21:00 summary waits until the iPhone next fetches
  (`AmikaPhone/AmikaPhoneApp.swift:36-53`). A free Apple ID has no push, so local notifications scheduled ahead are
  the only reliable clock.
- She speaks at :00 only after a tap: Companion Mode needs a manual Start every morning
  (`AmikaWatch/Services/CompanionMode.swift:280-283`).

## What to build (in this order; commit each)

1. One hourly per hour, worth having: exactly one device schedules each hour (rule tested with stale Watch reports);
   an hour with nothing new is a light haptic or skipped (a setting); the first hour after quiet hours carries the
   greeting and no second sheet.
2. Onboarding asks to put Amika on the watch face, with why (her hourly and her face on the wrist).
3. An opt-in "Start Companion Mode when I first open the app in the morning", so the user does not tap Start daily.
4. Reminders: "Remind me at 4pm to stretch" becomes a local notification on the Watch at 16:00 and a confirming reply
   in her voice; a time she cannot parse gets a fixed true line ("I can't set that one yet"), never a bare promise.
   The Bridge returns the reminder as a structured field of the /talk response; one line in her persona says she can.
5. The 21:00 summary is scheduled locally ahead of time and its text refreshed on each digest push.

## How it is checked (the judge)

- AmikaCore `swift test` (about 8 cases): one sender per hour with a Watch report 3 h old; nothing-new hour is
  haptic-only or skipped; greeting hour, no second sheet; reminder → Watch notification at 16:00; 21:00 summary
  scheduled and refreshed; the Companion opt-in starts it on first open after quiet hours.
- Bridge pytest (about 5 cases): reminder parsing (`{at: 16:00, text: "stretch"}` + reply), the unparseable line; the
  day-in-life test sets a 16:00 reminder by speech and exactly one alert fires at 16:00.
- macOS CI: one onboarding UI test finds the watch-face step and passes the accessibility audit (push first, then
  dispatch).
- On the user's devices (not measured until then): one notification per hour over 6 h, minutes from a reminder's
  creation to its tap.
- `check_all.sh` green before every push.

## Files you own

AmikaCore `HourlyRuntime.swift`, `HourlyPolicy.swift`, `HourlyNotificationPlan.swift`, `TimeText.swift`,
`MomentsWatch.swift`, `OnboardingScreens.swift`, the reminder route in `BrainChoice.swift` (intel-waits edits its Auto
part: keep apart); `AmikaWatch/Views/MorningView.swift`, `Services/HourlyScheduler.swift`, `CompanionMode.swift`;
`AmikaPhone/Onboarding/OnboardingViews.swift` (land after the iPhone UI-test fix merges); a new reminder parser in the
Bridge and its /talk field, `bridge/scheduler.py` summary job; one line in amika-brain `persona/persona.md`
(trust-care edits other lines of it). own-voice edits `HourlyRuntime.swift` and `scheduler.py` for the voice label:
merge the lead often.

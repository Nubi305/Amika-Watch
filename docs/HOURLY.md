# Hourly: what the Watch and iPhone can really do at :00

Spec 13 criteria #2 ("every hour the Watch taps and Amika speaks the time and digest on the Watch speaker") and
#8 ("the Phone speaks when the Watch is off-wrist"). This file holds the feasibility spike (done 2026-12-02,
**before** the Swift side was built), then the design that follows from it, then what is not measured.

Sources were Apple's documentation (read through the `.md` form of developer.apple.com pages, which carries the
availability lists) and Apple Developer Forums answers. support.apple.com could not be reached from the build
container, so no support pages are cited.

## 1. Feasibility spike

### 1a. A custom sound on a local notification scheduled by the watchOS app: **NO**. Confidence: high

- `UNNotificationSound(named:)` is available on iOS 10+, iPadOS, Mac Catalyst, macOS 10.14+ and visionOS. **watchOS is
  not on the list.**
  https://developer.apple.com/documentation/usernotifications/unnotificationsound/init(named:)
- On watchOS only `UNNotificationSound.default` exists (the class itself is watchOS 3.0+).
  https://developer.apple.com/documentation/usernotifications/unnotificationsound/default
- A Frameworks Engineer answered (accepted answer) the question "Is it possible to use a custom notification sound on
  watchOS?" with "It's not currently, no."
  https://developer.apple.com/forums/thread/694549
- The Library/Sounds lookup order and the format limits (Linear PCM, IMA4, µLaw or aLaw in aiff/wav/caf, under 30 s,
  else the default sound plays) apply only where `init(named:)` exists. On the Watch they do not apply.
- Nothing from Apple says watchOS 26 changed this. That is inferred from the current availability list.

**Consequence:** a Watch notification cannot play her voice at delivery. It gives the system tap (and chime, unless
the Watch is on Silent) plus the text. She speaks when the user taps the notification and the app opens.

### 1b. Does an iPhone notification mirrored to the Watch play its custom sound there? **Probably not.** Confidence: medium (inferred)

- A developer reported in 2015 that the iPhone played the custom sound but "Apple Watch always plays the default
  notification sound". The accepted answer, which was not from an Apple engineer, said it is not supported.
  https://developer.apple.com/forums/thread/21793
- A DTS Engineer says an iPhone alert "is mirrored to its paired watch as a standard alert / notification banner".
  https://developer.apple.com/forums/thread/858200
- Combined with 1a, the conclusion is that routing her voice through the iPhone does not reach the Watch speaker
  either.

### 1c. What a background refresh may do. Confidence: high, except for audio (medium)

- **Time:** "a few seconds of background execution time". No exact number is documented, and running past it gets
  the app killed.
  https://developer.apple.com/documentation/watchkit/using-background-tasks
- **Budget:** "approximately four tasks per hour for each app with a complication on the active watch face". Without
  a complication on the active face there is no background time at all.
  https://developer.apple.com/documentation/watchkit/wkapplicationrefreshbackgroundtask
- Only one refresh can be scheduled at a time; scheduling another replaces it.
  https://developer.apple.com/documentation/watchkit/wkapplication/schedulebackgroundrefresh(withpreferreddate:userinfo:scheduledcompletion:)
- **Audio from the background:** background audio needs `.longFormAudio` and "watchOS requires a Bluetooth audio route
  for long-form audio", so it cannot use the Watch speaker.
  https://developer.apple.com/documentation/watchkit/playing-background-audio
  No document allows audio from a refresh task. Treat it as not a supported path (medium confidence).
- **Smart-alarm `WKExtendedRuntimeSession`** is the only public way to run at a chosen future time.
  https://developer.apple.com/documentation/watchkit/using-extended-runtime-sessions
  https://developer.apple.com/forums/thread/794730
  - `start(at:)` must be called while the app is in the foreground, at most 36 h ahead.
  - Only one session can be scheduled at a time.
  - The session must call `notifyUser(hapticType:)`, which shows the system alarm alert when the app is not active.
  - Speaker audio inside such a session is undocumented (low confidence).

  So it cannot chain every hour without the user opening the app each time, and it would put an alarm screen on
  the wrist every hour. **Rejected** for hourly (section 2).

### 1d. Off-wrist detection. Confidence: high

- A DTS Engineer, January 2026: "There is no public API for wrist detection at real time."
  https://developer.apple.com/forums/thread/811405
  The two other options are not usable here:
  - `LAPolicy.deviceOwnerAuthenticationWithWristDetection` is an authentication policy, not a state.
  - SensorKit `SRWristDetection` is iOS only and historical.
- `WKInterfaceDevice.wristLocation` is the left/right setting, not detection.
- `WKInterfaceDevice.current().batteryState` (`.charging`, `.full`, `.unplugged`) **is public** (watchOS 4+). It
  reads `.unknown` unless `isBatteryMonitoringEnabled = true`.
  https://developer.apple.com/documentation/watchkit/wkinterfacedevice/batterystate
  **Charging or full is the usable proxy for off-wrist.**
- The iPhone's `WCSession` has `isPaired`, `isWatchAppInstalled`, `isComplicationEnabled` and `isReachable`. None of
  them says anything about the wrist.
  https://developer.apple.com/documentation/watchconnectivity/wcsession

### 1e. Time Sensitive with a free Apple ID: **NO**. Confidence: high

- `.timeSensitive` exists on watchOS 8+ and iOS 15+, but it needs the Time Sensitive Notifications capability
  (WWDC21-10091).
- Apple's capability tables show the capability **only for paid programs (ADP and ADEP), not for the free "Apple
  Developer" account**, on both iOS and watchOS. Push is likewise paid-only. Background Modes **is** available on the
  free account.
  https://developer.apple.com/help/account/reference/supported-capabilities-watchos
  https://developer.apple.com/help/account/reference/supported-capabilities-ios
- Without the entitlement there is no Apple statement on what happens. A developer report says the notification is
  delivered but does not break through Focus (https://developer.apple.com/forums/thread/683630).
- The app therefore leaves the entitlement out and schedules at the normal `.active` level (`HourlySlot.timeSensitive`
  stays false until the account is paid, D-005). A user Focus will hold the hourly back, which spec 16.3 wants anyway.

### 1f. Routing and haptic. Confidence: high (routing), medium (haptic)

- A local notification made by the watchOS app is **"Apple Watch-only"**. The rule that sends notifications to an
  unlocked iPhone applies only to notifications that can go to either device.
  https://developer.apple.com/documentation/watchos-apps/taking-advantage-of-notification-forwarding
  So the Watch's own hourly is not swallowed by an iPhone in use.
- An iPhone notification goes to the Watch only when the iPhone is locked and the Watch is on the wrist and unlocked.
  So when the Watch is on its charger, the iPhone's notification stays on the iPhone, which is what criterion #8 needs.
- The notification haptic at delivery is how Watch notifications work (WWDC16-211). That `.default` brings the standard
  tap is inferred.

## 2. The design that follows

| At :00 | Watch on the wrist | Watch on its charger, absent, or no on-wrist report for 2 h |
|---|---|---|
| Who notifies | The Watch's own local notification (Watch-only routing, 1f) | The iPhone's local notification |
| Sound | System default: tap + chime (1a: no custom sound on watchOS) | **Her voice clip** as the notification sound (`UNNotificationSound(named:)` from the iPhone's Library/Sounds, WAV under 30 s), **only once a TTS is plugged into the Bridge**; until then the default sound |
| Text | "It's 3pm. You have 2 that need you: Sarah about dinner." | the same |
| Her voice on the Watch | **On tap.** The notification opens the app, which plays that hour's pre-rendered clip in her voice from the Watch's own copy (no round trip). With no voiced clip (no TTS yet: the Bridge sends a chime, which is ignored) the system voice reads the line. | — |
| Actions | Open Digest · Snooze 1h · Mute Today (category `amika.hourly`) | the same; a Snooze/Mute on either device silences both |

**So, plainly: at :00 the Watch taps and shows the line; Amika speaks on the Watch when the user taps it.** She speaks
by herself at :00 only on the iPhone, when the Watch is off the wrist, and only once a TTS is plugged into the Bridge:
no piece provides one yet (`bridge/hourly_voice.py`), so today it is the default sound with the line as text. Criterion #2 as written ("speaks at :00 on the
Watch speaker") is **not achievable** with public watchOS APIs. That gap is the user's to accept, or to trade for the
smart-alarm option below.

Flow, every hour:
1. At each wake booked by M3's `BackgroundRefreshPlanner` (:00/:15/:30/:45, 1 an hour in Low Power; needs Amika
   on the active face, 1c), the Watch's background refresh does the following within its few seconds:
   - reports `watch_state` (charging, battery, Snooze/Mute) to the iPhone; the iPhone answers with a fresh digest;
   - re-plans the next 12 hours of notifications with M3's `HourlyNotificationPlan` (quiet hours, snooze, mute,
     toggles, ids, bodies, actions; a silent hour gets no notification, and the complication still updates);
     `HourlyRuntime` adds only the clip parts and the Watch-vs-iPhone speaker;
   - deletes old clips (`clipsToDelete`);
   - schedules the next refresh before it completes (spec 4.4 step 8).
2. The iPhone, at launch, on each return to the foreground, at its own background refresh (BGAppRefreshTask,
   spec 18.6) and when a Watch report arrives:
   - fetches the digest and notes when the Bridge last answered (a failed fetch keeps the old time, so an old
     digest is never read out as fresh);
   - asks the Bridge `POST /hourly/clip` for the next hour's line in her voice; a chime (`voice: "tone"`) is dropped;
     a `stock` clip (Kokoro, on an Intel Mac) is kept and labelled so, and asked for again while the Bridge says her
     own voice is still making the line (`own_voice_pending`: `HourlyRuntime.shouldAskAgain`, docs/briefs/own-voice.md);
   - `transferFile`s a voiced WAV to the Watch with `hourly_clip` metadata;
   - books its own next 12 hours (`HourlyRuntime.phoneNotifications`): all of them while the Watch is off the
     wrist, absent or silent for 2 h; otherwise only those from 2 h after the Watch's last on-wrist report. Each
     fresh report pushes that start out and the nearer ones are removed. So a Watch that dies or is left at home
     still leaves an hourly on the iPhone. The cost: if the Watch's reports stop reaching the iPhone while it is
     worn, both ring from 2 h on.
3. The Watch stores the clip under its own Library/Caches. The clip is never put in the notification, since watchOS
   cannot play it there. When the user taps the notification or opens the app within the hour, she says it.

Retention: a clip lives until 15 minutes past its hour, or until a newer clip for the same hour replaces it, or until
its hour leaves the plan (snooze, zone change). Then it is deleted on both devices. Clips hold only the spoken summary
(time, count, first names and subjects; the Bridge caps the text at 300 characters), and they are never logged.

Rejected:
- **Smart-alarm extended runtime session.** It must be armed in the foreground, only one can be scheduled at a time,
  it shows an alarm UI, and speaker audio in it is undocumented. It could be offered later as an opt-in "wake me with
  her voice once" alarm.
- **Background audio.** Bluetooth route only, no speaker.
- **Mirrored iPhone notifications.** 1b: the Watch plays the default sound.
- **Time Sensitive.** Paid capability.

## 3. Not measured

Every device behaviour above is from documentation, **not measured**:
- the tap and chime at :00;
- whether a background refresh at :45 actually happens with Amika on the face;
- the iPhone waking for `watch_state` (sendMessage reaches it only while the Watch side is reachable; otherwise
  transferUserInfo, delivered when the iPhone app next runs), and how often its BGAppRefreshTask really runs;
- `transferFile` arriving before :00;
- the iPhone playing the clip as the notification sound while the Watch charges;
- the time from tap to voice.

The Lab session adds a device step for each.

## 4. Reconciled with M3 (lead branch bc3537a)

`HourlyRuntime` keeps only what M3 lacks. Everything else comes from M3:
- `HourlyNotificationPlan`: which hours notify, bodies, ids, category `amika.hourly`, thread, actions and Snooze/Mute.
- `BackgroundRefreshPlanner`: wakes.

`HourlyRuntime` keeps:
- which clip belongs to which hour, and when a clip expires;
- the sound each device may use;
- the hour the iPhone renders;
- `speaker` (Watch or iPhone).

The iPhone's own hourly uses ids `amika-hourly-phone-<UTC instant>`, so it never replaces or removes the Watch's.

Where M3 and the first version of this piece disagreed, M3's rule was kept:

| Rule | First version | M3 (kept) | Why |
|---|---|---|---|
| Stale digest | read out up to 90 min after the fetch; after that, "It's 5pm." | 75 min (`ComplicationTimeline.staleAfter`); after that, "It's 5pm. Tap for your digest." | One staleness rule across the complication and the notification; the tap hint is more useful. |
| Snooze 1h | silent until the snoozed hour + 1 h 1 min | silences the next hourly for sure, also on a fall-back night | M3's covers the 90-minute fall-back hour. |
| Wake | one wake at :45 | :00/:15/:30/:45 with a rolling-hour cap | :45 is among M3's slots. M3 also respects runs that really happened. |
| Identifiers | epoch seconds | UTC ISO instant | Same instant semantics; M3 is already used elsewhere. |

One disagreement goes the other way, and the lead decides it. M3's `HourlyNotificationPlan` header says the
**iPhone** schedules the hourly (spec 4.4 step 1), relying on mirroring. 1f says an iPhone notification goes to the
iPhone, not the Watch, whenever the iPhone is unlocked and in use. A Watch-scheduled one is Watch-only. So the
**Watch** schedules its own hourly, and the iPhone schedules one only when `HourlyRuntime.speaker` says `.phone`.
If the alerts piece's iPhone `HourlyScheduler` schedules every hour, the Watch gets each hour twice whenever the
iPhone is locked. It should either be gated on `speaker == .phone` or not schedule the hourly at all.

## 5. Review of da772f5 (docs/reviews/v15-hourly.md on the lead branch)

Blocking, each fixed with a test that failed before the fix (`AmikaCore/Tests/AmikaCoreTests/HourlyReviewTests.swift`;
the run against the old rules failed 6 of 6 tests with 17 issues):

| # | Finding | Fix |
|---|---|---|
| B1 | A chime clip played instead of her line | `HourlyRuntime.clip(for:)` returns only clips with a voice (`amika`, or `stock` labelled so: own-voice brief); the iPhone drops a tone response; the Watch refuses a tone file. Test `aToneClipIsTreatedAsNoClip`. |
| B2 | The iPhone hourly started only from a Watch report and booked 1 hour | `HourlyRuntime.phoneNotifications` books 12 hours, from 2 h after the last on-wrist report (all of them when off the wrist / absent / stale); run at launch, foreground, BGAppRefreshTask (`amika-hourly-phone-refresh`, Info.plist) and on reports. Test `theIPhonePreBooksHoursTheWatchMayNotCover`. |
| B3 | The iPhone ignored Snooze/Mute | `WatchStateReport.mute` carries the Watch's mute; the Watch reports at once after an action; the iPhone has its own delegate and category actions; the newer mute wins; `hourToRender` gets the mute. Test `theWatchsMuteSilencesTheIPhone`. |
| B4 | The digest was stamped "now" | `HourlyRuntime.digestConfirmedAt`: a failed refresh keeps the old time. Test `aDigestKeptAfterAFailedRefreshIsNotReadAsFresh`. |

Non-blocking:

| # | Status |
|---|---|
| 1 | Fixed: speaking on arrival or tap follows `HourlyRuntime.speaksAt` (VoiceOver, haptics only, voice off; on arrival also Snooze/Mute) and never during a Talk turn, so Talk's audio session is not touched. Test `speakingOnArrivalFollowsThePolicy`. |
| 2 | Not changed: M3's rule (`playsSound` = there is a haptic). watchOS has no haptic-only notification sound; `.default` is the only way to get the tap. The 3-tap NEEDS-REPLY pattern cannot be played by a notification; it is the app's when open. |
| 3 | Fixed: the completion handler is called after the action is applied (Watch and iPhone). |
| 4 | Fixed by M3's `HourlyNotificationPlan.apply` (since 355e311): Snooze counts from the tap, and it keeps an earlier Mute Today. |
| 5 | Fixed: Watch re-plans are chained, one at a time in call order. |
| 6 | Fixed: the request is cut at 300 Unicode scalars on a character boundary. Test `theLineIsCutToThreeHundredScalars`. |
| 7 | Answered: the TTS interface is a proposal, now said so in `hourly_voice.py` and the README; no resampling. With B1 a chime is never mistaken for her voice. |
| 8 | Fixed: the iPhone's delegate presents its hourly with sound while the app is open (other categories unchanged). |
| 9 | Not changed: Open Digest refreshes the digest but does not navigate. Navigation is in WatchViews (not this piece's file). The lead asked for tap-to-hear now, so a default tap speaks. |
| 10 | Not changed: no complication target exists on the lead branch yet; whoever adds it reloads it at the wake. |
| 11 | Fixed: the background `requestDigest` is gone; the iPhone answers `watch_state` with a digest push. |
| 12 | Fixed in part: `HourlyScheduler.wipe()` / `HourlyVoiceClips.wipe()` (Watch) and `HourlyClipRenderer.wipe()` (iPhone) clear clips, lines, mute, report and pending hourlies. No app-side Delete All exists yet to call them. iPhone clips are now cleaned at every run, not only on Watch reports. |
| 13 | Answered: PhoneServices, WatchConnectivityManager and AmikaPhoneApp are edited, a few lines each, because the receive paths and app entry points live there. The Watch's `setNotificationCategories` is the only Watch registration on the lead branch; the iPhone now adds its category to the existing set. The Watch books background refreshes through M3's planner; if watch-interaction owns that, the hourly's work moves into its wake. |
| 14 | Done in 355e311: M3's plan and planner are used; `HourlyRuntime.plan/nextRefresh` are gone. |
| 15 | macOS CI now builds and runs both apps. See the reply to the lead for the run. |

## Wrist part 1 (docs/briefs/wrist.md, 2026-12-03)

- **One device per hour.** The Watch's `watch_state` carries `booked_through`, the last hour it has its own hourly
  for; the iPhone books only hours after it (`HourlyRuntime.phoneHoursStart`), so a report hours old (no Amika on the
  face = no background time) no longer gives both. On its charger the Watch withdraws its own hours and the iPhone
  has every one. An older Watch app (no `booked_through`) keeps the 2-hour rule. Lead review: the Watch books at
  most 2 h ahead, and a report holds the iPhone off at most 2 h whatever its `booked_through`, so a dead Watch
  costs at most about 2 h of silence and a live one that gets no background time is never doubled. The price: past
  those 2 h such a Watch's hours come from the iPhone (mirrored to the wrist while the iPhone is locked), not her
  voice on the Watch, until it next runs; Amika on the face (part 2) gives it the runs.
- **An hour with nothing new** (no new NEEDS REPLY since the previous top of the hour, `HourlyDigestInfo.newsAt`)
  is a light tap: the time as text, no chime (`HourlyRuntime.sound` = silent; her own clip on the iPhone still
  plays), or no notification at all (Settings > Hourly > "Hour with nothing new": Skip the hour).
- **The first hour after quiet hours** opens with "Good morning." and is always the full one. Opening it (tap, or
  arriving with the app open) records the morning: the morning moment's sheet is not laid on top that day
  (`HourlyGreeting`, `MomentsWatch.greetingOpened`).
- Not measured: whether a sound-less notification taps on the wrist at all (the light tap may be no tap).

## Wrist part 2: Amika on the watch face

The iPhone's first run asks for the complication on its last step (Pick your defaults), under the Hourly switches:
"Put Amika on your watch face", why (her hourly comes from the wrist with the latest messages, and her face shows on
each wrist raise; without it the Watch gets no background time, 1c), and the three taps on the Watch. Shown while a
paired Watch has the app and `WCSession.isComplicationEnabled` is false (AmikaCore `WatchFaceSetup`), read again when
the user comes back to the app; Finish works either way. UI test: `OnboardingUITests
testTheWatchFaceStepAsksWithWhyAndPassesTheAudit` (`-AmikaUITestWatchFace` stands in for the paired Watch).

## Wrist part 4: reminders

"Remind me at 4pm to stretch" is read by the Bridge (`bridge/reminders.py`) before her brain sees the turn: her
fixed line ("Okay. I'll remind you at 4pm to stretch.") and a `reminder` field on /talk, /audio and the stream's
`done` (`{id, at, day, fire_at, text}`). A time it cannot read gets "I can't set that one yet. ...", never a promise.
Safety (lead review): nothing is booked on a turn the crisis screening flags. `reminders.vet` first waits for the
turn's screening (the guard's verdict when one is up, within CRISIS_WAIT_MS) and reads the phrase backstop on the
sentence and on what is to be reminded as "I want to <what>"; if any flags, there is no reminder, no confirming line,
and her brain answers the turn with the crisis card, on /talk, /audio and /talk/stream alike.
Today or tomorrow only (48 h). The iPhone hands the reminder to the Watch (`reminder_set`, sent now or queued), and
the Watch books one local notification at `fire_at` (`ReminderBooking`); with no Watch app the iPhone books it
(AmikaCore `ReminderPlan.device`). The id is the notification's, so a second copy replaces the first. Delete All
removes pending reminders on both devices. When the iPhone brain answers and the Mac is away, a reminder gets the
same "I can't set that one yet" line (BrainChoice `MacNeed.reminder`).

Checked: AmikaCore tests (decode, round trip over WatchConnectivity, the 16:00 notification, one device), Bridge
pytest (`tests/test_reminders.py`) and the stub day (`DAY_IN_LIFE=stub`: one alert on the Watch at 16:00). Not
measured: the alert on a real Watch.

## Wrist part 5: the 21:00 summary, booked ahead

A free Apple ID has no push, so a summary the Bridge makes at 21:00 reached the iPhone only at its next fetch. Now
each digest carries `evening` (`{at, fire_at, text}`, bridge/scheduler.py `evening_summary`): the next summary's
time (the summary task's own cron, when it is once a day at a fixed time) and its words, counts only ("Good evening.
2 messages still need you; the rest can wait until tomorrow."). The Watch books one notification from each digest
push and each digest_current (fixed id `amika-evening-summary`, so newer words replace older ones; a time already
past moves on a day); with no Watch app the iPhone books it from its own fetch. Summary off: `evening` is null and
the booked one is removed; in quiet hours nothing is booked. The Bridge still runs her summary at 21:00, kept in
the app as a passive alert, so 21:00 rings once.

Checked: Bridge pytest (`tests/test_wrist_evening.py`), AmikaCore tests (`WristEveningTests`). Not measured: the
notification on a real Watch. The digest ETag carries the evening too, so turning the summary off or moving it
reaches the devices at their next fetch.

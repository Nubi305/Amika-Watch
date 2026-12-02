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

| At :00 | Watch on the wrist | Watch on its charger (or silent for 2 h) |
|---|---|---|
| Who notifies | The Watch's own local notification (Watch-only routing, 1f) | The iPhone's local notification |
| Sound | System default: tap + chime (1a: no custom sound on watchOS) | **Her voice clip** as the notification sound (`UNNotificationSound(named:)` from the iPhone's Library/Sounds, WAV under 30 s) |
| Text | "It's 3pm. You have 2 that need you: Sarah about dinner." | the same |
| Her voice on the Watch | **On tap.** The notification opens the app, which plays that hour's pre-rendered clip at once from the Watch's own copy (no round trip). If there is no clip, it falls back to her live line or the system voice. | — |
| Actions | Open Digest · Snooze 1h · Mute Today (category `amika-hourly`) | the same |

**So, plainly: at :00 the Watch taps and shows the line; Amika speaks on the Watch when the user taps it.** She speaks
by herself at :00 only on the iPhone, when the Watch is off the wrist. Criterion #2 as written ("speaks at :00 on the
Watch speaker") is **not achievable** with public watchOS APIs. That gap is the user's to accept, or to trade for the
smart-alarm option below.

Flow, every hour:
1. At each wake booked by M3's `BackgroundRefreshPlanner` (:00/:15/:30/:45, 1 an hour in Low Power; needs Amika
   on the active face, 1c), the Watch's background refresh does the following within its few seconds:
   - reports `watch_state` (charging, battery) to the iPhone;
   - asks for a fresh digest;
   - re-plans the next 12 hours of notifications with M3's `HourlyNotificationPlan` (quiet hours, snooze, mute,
     toggles, ids, bodies, actions; a silent hour gets no notification, and the complication still updates);
     `HourlyRuntime` adds only the clip parts and the Watch-vs-iPhone speaker;
   - deletes old clips (`clipsToDelete`);
   - schedules the next refresh before it completes (spec 4.4 step 8).
2. The iPhone (woken by the Watch's message):
   - fetches the digest;
   - composes the next hour's line with AmikaCore `TimeText`;
   - asks the Bridge `POST /hourly/clip` for it in her voice;
   - `transferFile`s the WAV to the Watch with `hourly_clip` metadata;
   - if `HourlyRuntime.speaker(...)` says `.phone`, also schedules its own notification for that hour with the clip
     as the sound. Otherwise it removes it.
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
- the iPhone waking for `watch_state`;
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

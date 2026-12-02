# Voice at :00: Amika speaks by herself

User decision D-26 (notes D-015): "why can't she talk". docs/HOURLY.md showed that a Watch notification cannot play
her voice (no custom notification sounds on watchOS). This piece adds every route the evidence allows, each behind
its own switch, with tap-to-hear as the last fallback. **Nothing here has run on a real Watch or iPhone: every device
behaviour is not measured** until the Lab checks below run on the user's devices.

## 1. Spike (2026-12-02, before the code)

Sources were Apple's documentation (read as the JSON behind developer.apple.com pages), Apple Developer Forums
answers by Apple engineers, WWDC session pages, and the raw HTML of the capability tables (the check marks are icons
there). support.apple.com could not be reached from the build container; nothing is cited from it.

| # | Question | Answer | Source |
|---|---|---|---|
| a1 | Can a Watch app with an active `HKWorkoutSession` play audio in the background (wrist down)? | **Yes**, with the **Workout processing** and **Audio** background modes. Confidence: high. | [Running workout sessions](https://developer.apple.com/documentation/healthkit/running-workout-sessions): "If your app plays audio or provides haptic feedback during the workout session, you must also add the Audio background mode." "Workout apps can use the AVFoundation framework to play short audio clips in the background, such as coaching or notifications. In order to play an audio clip, an active workout session must be running." |
| a2 | Through the built-in speaker? Which category? | **Yes on watchOS 11+ on Watches with a speaker**: `.playback` with the default route-sharing policy (not `.longFormAudio`). Confidence: medium-high. | Apple engineer, [forums/thread/764292](https://developer.apple.com/forums/thread/764292): "You can use the speakers on watchOS. To do that, simply don't use the `longFormAudio` policy." [`activate(options:)`](https://developer.apple.com/documentation/avfaudio/avaudiosession/activate(options:completionhandler:)): long-form "can't play through the built-in speaker while the watch is charging". |
| a2' | The system voice (`AVSpeechSynthesizer`) in the background? | **Not measured.** The only thread is from 2016 (watchOS 3) and says it did not work. Her pre-rendered clip (`AVAudioPlayer`) is used first; the system voice only when no clip exists. | [forums/thread/64275](https://developer.apple.com/forums/thread/64275) (old). |
| a4 | Does the app keep running, and can it act at :00? | **Yes, it keeps running** for the whole session. A timer at :00 is not documented (medium); the app may be suspended for using too much CPU. | Running workout sessions: "Your app continues to run throughout the entire workout session, even when the user lowers their wrist." [HKWorkoutSession](https://developer.apple.com/documentation/healthkit/hkworkoutsession): "Apple Watch runs one workout session at a time." |
| a5 | Maximum session length? | **Not documented.** | DTS, [forums/thread/780220](https://developer.apple.com/forums/thread/780220): 12 hours "will consume a lot of energy". |
| a6 | Activity rings, Health? | **The rings move** while any workout session is active. A workout is saved to Health only by `finishWorkout`, which Companion Mode never calls. Confidence: high. | DTS, [forums/thread/810690](https://developer.apple.com/forums/thread/810690): "I don't see any way that can run an active workout session without moving the rings." |
| a7 | Battery? | **Significant, no number published**: heart rate is sampled at high frequency for the whole session. Not measured. | HKWorkoutSession: "all workout sessions generate high-frequency heart rate samples". |
| b | Can a free Apple ID sign HealthKit + the workout-processing background mode? | **Yes** per Apple's tables (free "Apple Developer" column: HealthKit and Background modes checked; Time Sensitive, Communication Notifications, Push and Siri not). Signing itself not tried. | [watchOS capabilities](https://developer.apple.com/help/account/reference/supported-capabilities-watchos), [iOS capabilities](https://developer.apple.com/help/account/reference/supported-capabilities-ios). |
| c1 | Can a smart-alarm session play speech/audio? | **Not documented** (sessions "play sounds or haptics" in general). Experiment. | [Using extended runtime sessions](https://developer.apple.com/documentation/watchkit/using-extended-runtime-sessions). |
| c2 | Can a running smart-alarm session arm the next one? | **No.** Only from the app active in the foreground, one at a time. | [`start(at:)`](https://developer.apple.com/documentation/watchkit/wkextendedruntimesession/start(at:)): "You must call this method while your app is running in the foreground." DTS, [forums/thread/794730](https://developer.apple.com/forums/thread/794730): "a `frontmost` app … is not active." |
| c3 | Must it call `notifyUser`, with an alarm UI? | **Yes, both.** Not calling it makes the system offer to disable future sessions. | [`notifyUser(hapticType:)`](https://developer.apple.com/documentation/watchkit/wkextendedruntimesession/notifyuser(haptictype:repeathandler:)): "If the app isn't active, the system also displays a system alarm alert." |
| d1 | AirPods from the Watch at :00 with no user action? | **Only inside a running workout session** (Companion Mode): the session is active, and the system routes to AirPods connected to the Watch by itself. Otherwise no: the audio session must be activated in the foreground. | DTS, [forums/thread/821905](https://developer.apple.com/forums/thread/821905): "The audio session needs to be activated when your app runs in the foreground." [Playing background audio](https://developer.apple.com/documentation/watchkit/playing-background-audio). |
| d2 | Can the iPhone app start audio at :00 in the background? | **No** (a non-mixable session cannot be activated in the background). | [`cannotInterruptOthers`](https://developer.apple.com/documentation/coreaudiotypes/avaudiosession/errorcode/cannotinterruptothers). |
| d3 | Does an iPhone notification's custom sound play in AirPods? | **Not reliably; the app has no control**, it usually plays on the iPhone. | DTS, [forums/thread/815591](https://developer.apple.com/forums/thread/815591): "Your app has no direct control over how notification audio is routed." |
| d4 | iOS Announce Notifications (Siri reads it in AirPods)? | **Yes for any notification on iOS 15+** with supported AirPods; Time Sensitive is announced by default, but that capability is paid-only. Whether a normal notification needs the user to switch Amika on in Settings: not verified (support page unreachable). | [WWDC21 10091](https://developer.apple.com/videos/play/wwdc2021/10091/): "announce is supported for any notification while connected to a supported audio device." |
| e1 | Shortcuts Time-of-Day automation "run without asking"? | Search snippets of Apple's guide say yes; **not verified** (page unreachable). Not built (it would play from the iPhone, which the hourly already does). | [Shortcuts guide](https://support.apple.com/guide/shortcuts/apd602971e63/ios) (not fetched). |
| e2 | Can an App Intent play audio in the background? | **Partly**: `AudioPlaybackIntent` exists; reports of slow starts and passcode prompts when locked. Not built (see e1). | [AudioPlaybackIntent](https://developer.apple.com/documentation/appintents/audioplaybackintent), Apple staff [forums/thread/759705](https://developer.apple.com/forums/thread/759705). |
| e4 | Now Playing on the Watch? | API exists (`MPNowPlayingInfoCenter`, watchOS 5+); no source on how it helps here. Not built. | — |

## 2. Routes (AmikaCore `VoiceRoute.swift`, tested on Linux)

`HourlyRuntime` stays the planner. `HourlyRuntime.voiceRoute(at:...)` picks, for each hour:

1. **Silent** if the voice rules say so (`HourlyPolicy`: quiet hours, Snooze/Mute, voice off, haptics only,
   VoiceOver, Water Lock, the user's own workout). A silent hour is silent on every route.
2. **iPhone** (`phone`) when the iPhone is the speaker (Watch charging, absent, or silent for 2 h): her clip is the
   iPhone hourly's sound. Switch: *Her voice on the iPhone* (on by default; off = default sound).
3. **Companion Mode** (`companion`) when its switch is on and its session is running.
4. **Smart alarm** (`smart_alarm`, experiment) when its switch is on and a session is armed for this hour.
5. **Tap to hear** (`tap_to_hear`): the Watch taps at :00 (system sound), she speaks when the hourly is tapped.

Companion Mode is never counted as "the user's workout" (`DeviceConditions.workoutActive`), or spec 4.4's
workout rule would silence the very route it enables. The heart/HealthKit piece must keep its own workout state
separate from `CompanionMode.isActive` (Watch target, `@MainActor`; true while Companion Mode's session runs): heart's
Moments treat "workout because Companion Mode" as no workout. No builder, no `finishWorkout`: the app saves no workout to Health
or the Workout app history (the Watch may still record heart rate more often during the session and keep those
samples, as in any workout: not checked, review N11), so no saved workout starts heart's 30-minute after-workout skip.

She says an hour once: `HourVoice` remembers spoken hours, and the hourly arriving with the app open
(`HourlyScheduler.speak(arrived: true)`) does not repeat it. A tap always plays it.

### Companion Mode (`AmikaWatch/Services/CompanionMode.swift`)

- Start: a tap on the Watch (Settings > Amika at :00 > Start Companion Mode). It asks HealthKit to share the workout
  type (needed to start a session), starts an indoor **Mind & Body** `HKWorkoutSession`. No `HKLiveWorkoutBuilder`,
  no `finishWorkout`: no workout is saved to Health.
- While running: wakes every minute and at each :00 (`CompanionGuard.nextCheck`). At :00 (within 2 minutes;
  `CompanionGuard.hourToSpeak`, DST-safe: on a fall-back night both 1am hours are spoken), it plays her clip with
  `AVAudioPlayer` (`.playback`, `.spokenAudio`, default policy: speaker allowed, spike a2), else the system voice.
  Never over a Talk turn.
- Always Listening: if its mic is open, her line plays through its `playAndRecord` session unchanged, so listening
  keeps running. Her line can contain the wake phrase (a sender's subject is quoted in the digest summary, review
  B1), so wake detection is held while it plays and for 1.5 s after (`SelfSpeechGate`, tested): a snippet that ends
  inside the hold is dropped before it is checked or sent. If the end is never reported, the hold lasts 40 s. The
  hourly arriving with the app open holds it for 40 s (its player reports no end).
- Guards (`CompanionGuard.stop`): switch off; on the charger; Low Power Mode; battery below the floor (default 30 %,
  0 = never); bedtime = quiet hours (it ends when they start, cannot start inside them); the user's own workout or
  the system ending the session. A stop never restarts by itself: it needs a Start tap again.
- Said plainly in Settings (iPhone and Watch): the Watch shows a workout in progress, the Activity rings move (DTS;
  how much: not measured), battery (not measured), the app saves no workout (heart-rate samples the Watch records
  during the session: not checked).

### Smart-alarm chain, experiment (`AmikaWatch/Services/SmartAlarmChain.swift`)

Each time the Watch app becomes active, it arms one smart-alarm `WKExtendedRuntimeSession` for the next hour she
speaks (`SmartAlarmPlan.nextHour`: skips quiet hours, mute, voice off; at most 36 h ahead), starting a minute
before :00. At :00 it calls `notifyUser(.notification)` (required; the system alarm screen shows when the app is not
in front) and she speaks. It **cannot chain by itself** (spike c2): between openings the other routes apply. Arm
failures are counted (codes only). It needs `alarm` in `WKBackgroundModes`, and watchOS allows one extended-runtime
session type per app ("Each app can only support one type of extended runtime session", Apple, *Using extended
runtime sessions*). Heart's breathing uses `mindfulness`. **Lead's choice:** as merged, the plist has heart's
`mindfulness`, and the chain reads the plist (`SmartAlarmChain.available`), never arms without `alarm`, and the Watch
screen says "Not in this build". Swapping `mindfulness` for `alarm` in AmikaWatch/Info.plist turns it on.

After the lead's review (docs/reviews/v15-voice.md on the lead branch):

- **B3** The armed hour is re-checked, not trusted from when it was armed: by `revalidate()` when the app comes to the
  front or settings arrive, when a notification action mutes hours, when the session starts a minute before :00,
  and again at :00. An hour that no longer goes to the smart alarm (switch off, muted, quiet hours, VoiceOver,
  Water Lock, Companion Mode running, or the Watch on its charger, where the iPhone is the speaker) is
  disarmed with no alarm tap; the hourly notification still does what it was planned to do. Arming uses the same
  rule as fire time (`CompanionMode.route(for:armedFor:)`) with the real `DeviceConditions` (**N13**). watchOS posts
  no battery-state change, so the charger is read at session start and at :00, not the moment it is plugged in.
- **N1** `AmikaWatchAppDelegate.handle(_ extendedRuntimeSession:)` (`@WKApplicationDelegateAdaptor`) adopts a session
  the system starts while the app is not running, so its delegate calls arrive.
- **N2** A session that ends before its hour clears `armedFor`, so the next opening arms again; every invalidation
  reason other than `.none` counts as a failure ("reason N" plus the error's domain and code).
- **N3** Never over a Talk turn: the hour is counted as lost and the session ends.
- **N4** `HourVoice` deactivates the audio session after each hour it owns (`notifyOthersOnDeactivation`).
- **N9** `HourlyScheduler.wipe()` (Delete All) also clears the spoken hours and Lab samples, the smart alarm's state
  (`amika.voice.smartAlarm`) and stops Companion Mode. No Watch screen calls `wipe()` yet (no Watch Delete All).
- **B2** Every hour Companion Mode was meant to speak counts in "She spoke at :00": an hour slept through or woken past
  the 2-minute window (`CompanionGuard.speakWindow`) is recorded as lost when the app next runs
  (`VoiceLab.unaccountedHours`, tested). A started voice that never reports `didStart` within 5 s is recorded as lost.

### AirPods

- On the Watch: AirPods connected to the Watch get Companion Mode's voice by themselves (the system picks the route).
- On the iPhone: rejected as a route (d3: notification sounds are not routed by the app). The Settings text points to
  iOS **Announce Notifications**, which may read the line in AirPods in Siri's voice. Not checked with Amika.
- AirPods lost (route `.oldDeviceUnavailable`, old route had a headphone port): while she speaks, she pauses and the
  Watch asks "Continue on Watch speaker?" (`SpeechRouteGuard`, the only route observer); while a Talk turn records,
  the turn ends (`SpeechRouteChange.endListening`, tested). Calls, Siri and timers are the watch-interaction piece's
  (`AudioDisruptionPolicy`: pause and resume); agreed with that session 2026-12-02.

### Settings

iPhone Settings > **Amika at :00**: Companion Mode, its battery floor, Smart alarm (experiment), Her voice on the
iPhone. Watch-only sync keys (`companion_mode`, `companion_battery_floor`, `smart_alarm_chain`, `phone_voice`),
sent to the Watch with the other settings, never stored by the Bridge (`AmikaSettings.watchOnlyKeys`). Old saved
settings decode with the defaults. Watch Settings > **Amika at :00**: Start / Stop, status, the smart alarm's state,
the next hour's route and why.

Capabilities added: Watch `com.apple.developer.healthkit`; `WKBackgroundModes` `workout-processing` and `alarm`
(free account per spike b; signing not tried). `NSHealthUpdateUsageDescription` now says why (Companion Mode).

## 2b. Follow-ups from the spec audit (docs/SPEC_STATUS.md 2.1)

- **Her voice for the hourly (12.4, 13.2, 13.8).** `LiveOpenAmika.synthesize` (Bridge, live mode) sends the line to
  her voice server over the path Talk uses (one request per sentence, her neutral voice `casual_neutral`, through
  the voice adapter's map) and returns 24 kHz mono PCM16, all or nothing. `/hourly/clip` finds it as its provider, so
  clips come back `voice: "amika"` (`HourlyRuntime.spokenVoice`): the iPhone hourly plays her clip, the Watch plays
  her clip copied from the iPhone. Mock mode has no `synthesize`: the tone, as before. The hourly is not a turn:
  nothing reaches her brain or memory. Tested against the fake voice server; against a real OpenAmika: not measured.
- **Watch off the wrist / charging (13.8).** The iPhone hourly is her clip (above). Talk: AmikaCore
  `TalkVoice.phoneSpeaks` (the iPhone is the speaker per `HourlyRuntime.speaker`, Voice on, outside quiet hours):
  the iPhone says the reply (`PhoneTalkVoice`, her audio else the system voice) and marks each `talk_reply` chunk
  `spoken_on_phone`, so the Watch shows the text without playing it (`ReplyVoice.spokenOnPhone`). An older Watch
  ignores the key. Whether iOS lets the app, woken in the background by WatchConnectivity, start this audio: not
  measured (the `audio` background mode and a mixable, ducking session are what spike d2 points to).
- **iPhone voice outside Always Listening (22.4-d).** The same `PhoneTalkVoice`: a `.playback` / `.spokenAudio`
  session ducking other audio, or Always Listening's session unchanged while it listens.
- **AirPods lost mid-speech (16.4-e, 22.4-b).** AmikaCore `SpeechRouteChange`: route change with reason
  `oldDeviceUnavailable`, a headphone port in the previous route, and her voice playing -> pause and ask
  "AirPods disconnected. Continue on Watch speaker?" (Continue / Stop; no answer in 30 s = Stop). The Watch's
  `SpeechRouteGuard` does it for her Talk voice and the hour. Apple docs (read 2026-12-02):
  [`routeChangeNotification`](https://developer.apple.com/documentation/avfaudio/avaudiosession/routechangenotification)
  is on watchOS 2+, posted on a secondary thread; `.defaultToSpeaker` is **not available on watchOS**
  ([doc](https://developer.apple.com/documentation/avfaudio/avaudiosession/categoryoptions-swift.struct/defaulttospeaker),
  platforms iOS, iPadOS, Mac Catalyst, visionOS); `.allowBluetoothA2DP` is on watchOS 3+ and documented as what lets
  playAndRecord output go to A2DP devices
  ([doc](https://developer.apple.com/documentation/avfaudio/avaudiosession/categoryoptions-swift.struct/allowbluetootha2dp));
  `.allowBluetoothHFP` is on watchOS 11+ but would also move the mic to the headset. So the Talk session now sets
  `.allowBluetoothA2DP` (her voice to AirPods, the Watch's mic stays). Whether watchOS routes playAndRecord to
  AirPods without it: not documented, not measured.
- **Haptics Only (18.9).** AmikaCore `HourHaptics.pattern` (3 taps when something needs a reply, 1 for all clear;
  none when the hour is silenced). The Watch plays it itself whenever the app runs at :00: Companion Mode's tick, and
  the hourly arriving with the app open. With the app not running, only the notification's system tap: watchOS lets an
  app play haptic patterns only while it runs.
- **The Watch hourly keeps `.sound = .default` (19.2 "no chimes"): decision, not fixed.** Apple's docs do not say
  whether a watchOS notification with no sound still taps the wrist
  ([UNNotificationSound](https://developer.apple.com/documentation/usernotifications/unnotificationsound),
  [`sound`](https://developer.apple.com/documentation/usernotifications/unmutablenotificationcontent/sound); the HIG
  only says an app "can't provide such a vibration programmatically"). The tap is acceptance criterion 2; silent mode
  on the Watch keeps the tap and drops the chime. To check on a device: a notification with `sound = nil`; if it
  still taps, drop `.default`. The iPhone hourly is her clip whenever one exists, `.default` only without one.

## 3. Lab (docs/LAB.md)

| Check | What | Where |
|---|---|---|
| `voice_at_hour` "She spoke at :00" | per hour a Watch route was meant to speak: her audio start minus the top of the hour (ms, may be negative); an hour where nothing started counts as lost; all lost = Fail. No spec budget (Measured). Recorded by itself. | Watch; `VoiceLab.spokeAtHourResult` |
| `battery_companion` "Companion Mode battery" | %/hour of a battery run of kind **Companion Mode on**, with Companion Mode running. Compare with a Baseline run. No spec budget. | Watch; `VoiceLab.companionBatteryResult` |

The Bridge accepts both (`bridge/diagnostics.py`; `voice_at_hour` may be negative).

## 4. Not measured

Everything on a device: that she is heard at :00 wrist-down in Companion Mode; the delay; whether the system voice
works in the background; the battery per hour and over a day; how the rings move; whether a free Apple ID signs
HealthKit + workout-processing + alarm; whether a smart-alarm session may play her voice; whether the Watch app
wakes at :00 inside the session; AirPods routing; Announce Notifications for Amika. The audio start time is taken
when `play()` returns (or the synthesizer's `didStart`); the output latency after that is not measured.

## 5. Not built, and why

- iPhone-to-AirPods route: d3.
- Bark `soundUrl` (docs/REUSE.md §1 item 7): the iPhone route already plays her clip with the app closed, as a local
  notification sound from `Library/Sounds`; Bark would add the Bridge, the network and a third-party app for the same
  result, still not on the Watch, still not routed to AirPods (d3). Whether the App Store Bark has it: not checked.
- Shortcuts / App Intent at :00 (e1, e2): would play from the iPhone, which the iPhone hourly already does; unverified.
- AlarmKit: iOS only; not on watchOS (DTS, forums/thread/858200).
- Restarting Companion Mode each morning by itself: watchOS starts a workout session only from the app (or
  `HKHealthStore.startWatchApp` from the iPhone app running in front); possible later.

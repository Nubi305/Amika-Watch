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
Moments treat "workout because Companion Mode" as no workout. No builder, no `finishWorkout`: nothing is saved to Health
or the Workout app history, so no saved workout starts heart's 30-minute after-workout skip.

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
  keeps running. Her hourly line does not contain the wake phrase, so it does not wake her.
- Guards (`CompanionGuard.stop`): switch off; on the charger; Low Power Mode; battery below the floor (default 30 %,
  0 = never); bedtime = quiet hours (it ends when they start, cannot start inside them); the user's own workout or
  the system ending the session. A stop never restarts by itself: it needs a Start tap again.
- Said plainly in Settings (iPhone and Watch): it moves the Activity rings, costs battery (not measured), saves no
  workout.

### Smart-alarm chain, experiment (`AmikaWatch/Services/SmartAlarmChain.swift`)

Each time the Watch app becomes active, it arms one smart-alarm `WKExtendedRuntimeSession` for the next hour she
speaks (`SmartAlarmPlan.nextHour`: skips quiet hours, mute, voice off; at most 36 h ahead), starting a minute
before :00. At :00 it calls `notifyUser(.notification)` (required; the system alarm screen shows when the app is not
in front) and she speaks. It **cannot chain by itself** (spike c2): between openings the other routes apply. Arm
failures are counted (codes only). `WKBackgroundModes` gains `alarm`.

### AirPods

- On the Watch: AirPods connected to the Watch get Companion Mode's voice by themselves (the system picks the route).
- On the iPhone: rejected as a route (d3: notification sounds are not routed by the app). The Settings text points to
  iOS **Announce Notifications** for Amika: Siri reads the line in AirPods, in Siri's voice. Not measured.

### Settings

iPhone Settings > **Amika at :00**: Companion Mode, its battery floor, Smart alarm (experiment), Her voice on the
iPhone. Watch-only sync keys (`companion_mode`, `companion_battery_floor`, `smart_alarm_chain`, `phone_voice`),
sent to the Watch with the other settings, never stored by the Bridge (`AmikaSettings.watchOnlyKeys`). Old saved
settings decode with the defaults. Watch Settings > **Amika at :00**: Start / Stop, status, the smart alarm's state,
the next hour's route and why.

Capabilities added: Watch `com.apple.developer.healthkit`; `WKBackgroundModes` `workout-processing` and `alarm`
(free account per spike b; signing not tried). `NSHealthUpdateUsageDescription` now says why (Companion Mode).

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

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
Moments treat "workout because Companion Mode" as no workout (wired in `wireVoiceRoutes`:
`HealthKitManager.shared.companionActive = { CompanionMode.shared.isActive }`). No builder, no `finishWorkout`: Amika
saves no workout to Health or the Workout app history, so no saved workout starts heart's 30-minute after-workout
skip. What watchOS itself records during any workout session (heart-rate samples at a higher rate, active energy
for the rings) is the system's and is not measured: the Settings texts say so instead of "nothing is saved".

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
- Always Listening: if its mic is open, her line plays through its `playAndRecord` session unchanged. **Her line can
  contain the wake phrase** (the digest quotes email subjects, and a sender can write "Hey Amika, ..."; review B1),
  so wake detection is deaf while her own voice plays and for 3 s after (`ListeningMachine` `.ownVoice(until:)` /
  `.ownVoiceEnded`, `AlwaysListeningPolicy.ownVoiceTail`): the Watch's capture drops what the mic hears instead of
  collecting it, a snippet already sent cannot wake her, and a wake the iPhone heard from the Watch's speaker is
  ignored (D-56). The same on the iPhone: deaf while its hourly notification plays her clip (`OwnVoiceWindow`, from
  the clip's hour and length; the system plays that sound, not the app; only while the iPhone is the hourly's
  speaker and "Her voice on the iPhone" is on, `OwnVoiceWindow.phonePlaysClip`) and while it says a Talk reply (the
  window is renewed every 30 s, so a reply longer than the 60 s cap stays covered). While the iPhone plays her clip
  it also does not check a snippet the Watch sent (`OwnVoiceWindow.admitsWatchSnippet`): the Watch's mic can hear
  the iPhone's speaker, so a real "Hey Amika" said to a charging Watch in those seconds gets "no match". A clip that
  merely exists (spare clips) closes nothing. A window that opens or closes in the middle of a Watch snippet leaves
  the verifier a partial snippet and the Watch without an answer until its own timeout (read, not fixed). Each player reports
  its own start and end (`OwnVoiceSource`: the :00 line, her clip, the system voice, a reply), and one ending does
  not cut the window of another that still plays. The system voice's length is not known ahead: deaf until it
  reports its end (HourVoice and HourlyScheduler both do), 60 s at most. "Continue" after the AirPods ask reports
  her voice again before it plays. Tested in AmikaCore (`OwnVoiceTests`). Whether the recognizer would in fact wake
  on her speaker: not measured. The windows cover the players listed here; a sound of hers from any other path, or
  a line that runs past its reported end, is not covered.
- After each hour, HourVoice gives back the audio session it activated (`setActive(false,
  .notifyOthersOnDeactivation)`), so the user's podcast or music can resume. Always Listening's session is left
  alone, and so is the session of a Talk turn that started while she spoke.
- The system voice may never start in the background (not measured): no start within 5 s and the synthesizer is
  stopped, the session given back, and the hour stays "missed" in the Lab.
- Closed while running: the workout session goes with the app (whether the system keeps it: not measured, no
  recovery is tried). At the next launch the hours since are recorded as missed and the screen says "Stopped: Amika
  was closed. Tap Start."
- On its charger the Watch's own route is the iPhone's (`VoiceRouteState.speaker == .phone`), as on the iPhone side.
- Guards (`CompanionGuard.stop`): switch off; on the charger; Low Power Mode; battery below the floor (default 30 %,
  0 = never); bedtime = quiet hours (it ends when they start, cannot start inside them); the user's own workout or
  the system ending the session. A stop never restarts by itself: it needs a Start tap again.
- Said plainly in Settings (iPhone and Watch): it moves the Activity rings, costs battery (not measured), saves no
  workout.

### Smart-alarm chain, experiment (`AmikaWatch/Services/SmartAlarmChain.swift`)

Each time the Watch app becomes active, it arms one smart-alarm `WKExtendedRuntimeSession` for the next hour she
speaks (`SmartAlarmPlan.nextHour`: skips quiet hours, mute, voice off; at most 36 h ahead), starting a minute
before :00. At :00 it calls `notifyUser(.notification)` (required; the system alarm screen shows when the app is not
in front) and she speaks. It **cannot chain by itself** (spike c2): between openings the other routes apply.

**Not in this build.** Apple: "Each app can only support one type of extended runtime session." The breathing minute
(heart, merged) uses `mindfulness`; the smart alarm needs `alarm`. The plist keeps `mindfulness`: breathing is a
shipped feature, the smart alarm an experiment that shows a full-screen system alarm every hour and can only be armed
by opening the app (D-55). So `SmartAlarmPlan.inThisBuild` is false, the Watch never arms a session, and neither
Settings screen shows the smart alarm. To ship it instead: swap `mindfulness` for `alarm` in `AmikaWatch/Info.plist` and
flip the flag (`WatchSessionTypeTests` holds the two together and fails on two session types). The code below stays
built and tested for that day.

- **Re-checked, never stale (review B3).** `SmartAlarmPlan.disarmReason` is asked on Mute Today / Snooze, on every
  settings sync, when the app comes to the front, when Companion Mode starts, when the session starts (:59) and again
  at :00 before `notifyUser`: switch off, voice off, quiet hours, mute or snooze, VoiceOver, Water Lock, the Watch on
  its charger (the iPhone speaks), or Companion Mode running (it speaks the hour) cancel the session, so no alarm
  shows in a silent hour. A session ended after it started without its alarm may make watchOS warn the user
  (Apple's note on smart alarms that play no haptic): not measured.
- Hours are armed with the device's real conditions (`DeviceState.conditions()`), not an empty set.
- Relaunch: `AmikaWatchDelegate.handle(_:)` (`@WKApplicationDelegateAdaptor`) hands a scheduled session back to the
  chain, which sets its delegate there, as Apple requires.
- Any end before the hour was spoken that the chain did not ask for (suppressed by the system, another session in
  progress, resigned frontmost, expired, error) is counted as an arm failure (codes only), the hour is forgotten and
  the next one is armed when the app is in front. An armed hour that passed in silence is recorded as missed.
- Never over a Talk turn: the tap is given, the line is not said, the hour is recorded as missed.

### AirPods

- On the Watch: AirPods connected to the Watch get Companion Mode's voice by themselves (the system picks the route).
- On the iPhone: rejected as a route (d3: notification sounds are not routed by the app). The Settings text points to
  iOS **Announce Notifications**, which may read the line in AirPods in Siri's voice. Not checked with Amika.
- AirPods lost (route `.oldDeviceUnavailable`, old route had a headphone port): while she speaks, she pauses and the
  Watch asks "Continue on Watch speaker?" (`SpeechRouteGuard`, the only route observer); while a Talk turn records,
  the turn ends (`SpeechRouteChange.endListening`, tested). Calls, Siri and timers are the watch-interaction piece's
  (`AudioDisruptionPolicy`: pause and resume); agreed with that session 2026-12-02.

### Settings

iPhone Settings > **Amika at :00**: Companion Mode, its battery floor, Her voice on the iPhone (and Smart alarm
(experiment), shown only in a build that has it). Watch-only sync keys (`companion_mode`, `companion_battery_floor`, `smart_alarm_chain`, `phone_voice`),
sent to the Watch with the other settings, never stored by the Bridge (`AmikaSettings.watchOnlyKeys`). Old saved
settings decode with the defaults. Watch Settings > **Amika at :00**: Start / Stop, status, the next hour's route and why (and
the smart alarm's state in a build that has it).

Capabilities added: Watch `com.apple.developer.healthkit` (the entitlements file is the lead's, with heart's
`healthkit.access` and `background-delivery`); `WKBackgroundModes` `workout-processing` (and `mindfulness` from
heart; `alarm` is left out, see the smart alarm above). Free account per spike b; signing not tried. `NSHealthUpdateUsageDescription` now says why (Companion Mode).

## 2b. Follow-ups from the spec audit (docs/SPEC_STATUS.md 2.1)

- **Her voice for the hourly (12.4, 13.2, 13.8).** `LiveOpenAmika.synthesize` (Bridge, live mode) sends the line to
  her voice server over the path Talk uses (one request per sentence, her neutral voice `casual_neutral`, through
  the voice adapter's map) and returns 24 kHz mono PCM16, all or nothing. `/hourly/clip` finds it as its provider, so
  clips come back `voice: "amika"` (`HourlyRuntime.spokenVoice`) when her voice server is hers, `voice: "stock"` when
  it is amika-brain's Kokoro (its voice map says `engine: kokoro`; on B-lite an unread map counts as Kokoro): the
  iPhone hourly plays the clip, the Watch plays it copied from the iPhone, and the Watch's Lab line "She spoke at
  :00" counts which voice was heard (`own`, `stock`, `system`; docs/briefs/own-voice.md). Mock mode has no `synthesize`: the tone, as before. The hourly is not a turn:
  nothing reaches her brain or memory. Tested against the fake voice server; against a real OpenAmika: not measured.
- **Watch off the wrist / charging (13.8).** The iPhone hourly is her clip (above). Talk (D-57): a turn made on the
  Watch is spoken on the Watch. The iPhone says the reply only when the Watch is on its charger: the turn says so
  itself (`WatchContext.charging`, optional key `charging` on every chunk), else the Watch's last state report does.
  A report that is merely old (the hourly's 2 h rule) never moves her voice. AmikaCore `TalkVoice.phoneSpeaks`
  (charging, Voice on, outside quiet hours; tested with the review's case): the iPhone says the reply (`PhoneTalkVoice`, her audio else the system voice; Stop on the Watch stops it, by turn:
  only that turn's replies are dropped and her voice is cut only if that turn is being said, `PhoneReplyQueue`,
  tested; a Stop that cannot reach the iPhone, or one that arrives before the reply does, stops nothing there; "Her voice on the iPhone" is for the hourly only and is not consulted here) and marks each `talk_reply` chunk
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

## 2c. The PC is a laptop and it sleeps (D-52)

What speaks the hour when the Bridge cannot be reached:

| Device, route | Bridge awake at :45 | Bridge asleep |
|---|---|---|
| Watch, Companion Mode / tap / app open | her clip with the digest | her **spare clip** ("It's 4pm.", her voice) if one was made while the Bridge was awake; else the system voice reads the line (on-device, no network) |
| iPhone hourly (Watch off the wrist) | her clip as the notification sound | her spare clip as the sound; with no spare, the default sound and the text (a notification cannot run speech) |

Spare clips (`HourlyRuntime.spareClipsToRender`, `timeOnlyDigestId`): each time the iPhone prepares the next hour
and the Bridge answers, it also asks for her voice saying only the time for the planned speaking hours ahead (12 h
at most, 3 per pass, none in quiet hours or with voice off), keeps them like any clip and sends them to the Watch.
At :45 the line with the digest replaces the spare (`hourToRender` treats a spare as "no clip yet"); if the laptop is
asleep by then the spare stays and plays. The notification text keeps the plan's line; she never reads a stale
digest. Spares hold no names and are deleted with their hour. Limits, said plainly: spares exist only for hours
within 12 h of the last time the iPhone app ran with the Bridge awake (iOS decides how often the app's background
refresh runs: not measured), so after a long sleep the Watch falls back to the system voice and the iPhone to the
default sound. Tested in AmikaCore (`SpareClipTests`); on devices: not measured.

Where her voice is made: `LiveOpenAmika.synthesize` is an HTTP call to OpenAmika's own voice server; the Bridge
runs no model. On the user's Mac (D-52) that server is OpenAmika's GPT-SoVITS build, which has an Apple Silicon path
(read in its code, see `docs/OPENAMIKA_ON_MAC.md`): device "auto" picks cuda, then mps, then cpu; start it with
`--device cpu`, then try mps; OpenAmika's `scripts/setup_tts.py` installs it alone; about 3-4 GB at fp32 (an
estimate). Not measured: that it runs on macOS at all, MPS correctness, and its speed on a Mac, so whether a clip
is ready before :00 is not known. While the voice server is not running, `/hourly/clip` answers with the tone, no
clip is kept, and every hour takes the "Bridge asleep, no spare" column above.

## 2d. Her tone on Kokoro and Genie (her-tone)

The Bridge tags each sentence with her emotion (`【tag】`, openamika_live.py `_voice_payload`). OpenAmika's GPT-SoVITS
voices the tag; amika-brain's Kokoro (B-lite, the Intel Mac's live voice) and Genie used to drop it: the gateway's map
was empty, so every sentence went out as `【neutral1】`, and the voice server cut the tag off before `speak`. Now:

- **The tag reaches the voice.** amika-brain's gateway answers the 69 -> 67 tag map for Kokoro and Genie too
  (`voice.kokoro_state`, `genie_state`), and the voice server (`openamika_protocol/voice.py`) hands the tag to a
  voice that says it takes one (`takes_tag`); other voices are called as before.
- **Tones.** The 67 tags fall into 8 tones (`emotion.TONES`, `TONE_OF_TAG`): neutral, happy, excited, tender, calm,
  sad, worried, firm. Every one of the 69 emotion keys reaches one; anything unknown is neutral.
- **Kokoro** (`onnx_voice.PROSODY`): per tone a blend of stock Kokoro voices into her style vector (af_heart at
  least 60%; af_sarah, af_nicole, af_bella, af_sky, af_aoede, pinned by SHA-256), Kokoro's speed, pitch by
  resampling after the model, loudness and a pause after the sentence. Neutral is her stock voice, unchanged.
  The PyTorch Kokoro (Apple Silicon) gets the pitch, loudness and pause only (`voice.TonedVoice`).
- **Her first sound.** No tone makes the model produce more audio than her stock voice: a blend that makes Kokoro
  speak longer (af_nicole: +9%) gets a speed above 1 to cancel it, and the slower feel of sad, tender and calm
  comes from resampling (free) and the pause (after the sentence, so never before her first sound).
- **Genie** (`genie_voice.py`): a reference clip per tone when her private voice folder has one
  (`tones/<tone>.wav` with its line in `tones/<tone>.txt`, or a `tones` entry in `voice.json`); else `neutral1`, as
  before. The studio's worker clones from the named clip for that line (`studio/genie_worker.py`, only a file inside
  the voice folder); each clip is used once at start, so none is first encoded mid-Talk, and a clip the worker
  refuses leaves that tone on neutral1. Plus the tone's pause. Her real clips never enter git, CI or tests.

Measured (`amika-brain/tools/tone_measure.py`: the same 10 made-up sentences in each tone; speech rate, F0 median and
range by librosa's pyin, energy; Cohen's d between tones; synthesis time and RTF against the stock voice):

| where | happy vs sad, d (rate, F0 median, F0 range, energy) | calm vs excited, d | extra synthesis vs stock, worst tone | RTF vs stock, worst |
|---|---|---|---|---|
| this container (Linux x86_64, not the judge), 2026-12-04 | 2.75, 5.79, 2.68, 7.97 | -1.93, -3.07, -2.60, -5.01 | +0.04 s (happy, noise level) | +7.6% (happy) |
| Intel runner (macos-15-intel, i7-8700B, 4 cores), the judge: run 47283129574, 2026-12-04 | 2.75, 5.64, 2.64, 7.69 | -1.93, -3.02, -2.58, -5.03 | +0.15 s (tender); the others -0.12 to +0.06 s around a stock 1.75 s | +3.6% (excited); sad -12.4% |

The bars: |d| >= 0.8 on at least two features for both pairs; extra synthesis within 0.2 s; RTF within 10%. All met
on the Intel runner (run 47283129574, pitch by librosa pyin 1.0.1, 3 timings per clip). The per-tone extra time there
is runner noise around zero (calm -0.12 s, tender +0.15 s; the model makes no more audio for any tone); one run. Not
measured: Genie with her real clips (on his Mac only), the PyTorch Kokoro's tones (Apple Silicon), whether the user
hears the tones as her feelings. To hear one pair: `docs/samples/her-tone/` (the same sentence, happy and sad).
Run the Intel judge: dispatch `intel-mac.yml` with `her_tone: true` (the her-tone job alone, no Ollama).

## 2e. No gaps between her sentences

The Watch plays her sentences one after another as they arrive; a sentence that is not made when the one before has
played leaves silence. Her brain gives the Bridge her first segment early (`surface_done`) and the rest only
once her whole reply is written (one `deep_done`), so when her first sentence was short the Watch went quiet until
the model finished, and then waited again while her voice made the next sentence. Making the later sentences early in
her voice alone (tried first) cannot help: the Bridge only learns them at `deep_done` (tests/test_voice_gaps.py, fakes:
old worst gap 0.60 s, voice-ahead 0.57 s).

Tried (not shipped): on a turn no gate holds, each segment after her first went to the Bridge as its own `deep_done`
as soon as it was written, so the Bridge asked her voice for it at once (a turn held for a gate went out only once
whole, as before). Brain.py is back to one `deep_done` per turn. Kept from the try: every `deep_done` reader (the
Bridge, the eval adapter, the character harness) has a test that several `deep_done` in a row are taken in order; a
test fails if a gate that changes her words after writing is added without holding the turn
(tests/test_early_segments.py); `tools/voice_gaps.py` and the Intel job `voice_gaps: true` stay to measure it again.

Measured with `tools/voice_gaps.py` on the Intel runner, run 47347853827 (head f142a40, 2026-12-04, i7-8700B, 4 cores
given; gemma3:4b, Kokoro ONNX, 24 Talks each way, old and new in turn; medians):

| way | Talks with a gap over 0.1 s | worst gap (s) | gaps per Talk (s) | first token (s) | model tokens/s | written (s) | first sound (s) | dead time (s) | one sentence made (s) |
|---|---|---|---|---|---|---|---|---|---|
| old (shipped) | 13 of 24 | 2.06 | 0.33 | 11.9 | 3.23 | 16.6 | 16.5 | 16.5 | 1.73 |
| new (not shipped) | 16 of 24 | 2.36 | 0.84 | 12.5 | 2.71 | 18.5 | 17.0 | 17.9 | 2.06 |

**Not shipped: the new way fails every bar and is worse than the old.** On this 4-core Intel her model writes about
as fast as she speaks (3.2 tokens/s), so a later sentence's text cannot come much before the one before it has played,
whichever way it is sent; making her voice work beside the model costs the model 16% of its speed (3.23 -> 2.71
tokens/s) and her voice 19% (1.73 -> 2.06 s a sentence), so everything comes later: first sound +0.49 s, dead time
+1.35 s. Every other lever here (a lead buffer before her first sound) costs first sound, already 16.5 s on this CPU,
so none is taken (the lead's decision). The tool reads no ahead (first token 12 s is her whole prompt read; her brain
reads ahead in the quiet, first-word), which shifts both ways alike. Not measured: his ears, the hops, the Watch's
playback, his 6-core Mac.

## 2f. Listen-ahead: her ears and mind start at his short pause (docs/briefs/listen-ahead.md)

The Watch ends his turn after 1.5 s of quiet and a 0.3 s tail (`VoiceActivity.silenceToEnd`, `MicStop.tail`), so
everything after waited 1.8 s past his last word. Listen-ahead keeps that confirmed end and adds a provisional one:

- **Where**: on the iPhone, from the Watch's 0.2 s chunks as they arrive (`SpeculativeTurn`, AmikaCore
  `VoiceCapture.swift`), so the Watch app is unchanged and the guess costs no extra hop. `VoiceActivity.pauseToGuess`
  (0.5 s of quiet after voice) fires once per pause; a voiced slice after it means "he went on".
- **The provisional turn**: the clip so far goes to `POST /audio/stream` with `provisional: true` (left out of the
  JSON otherwise, so older apps and Bridges are unchanged). The Bridge transcribes, screens it for crisis care at once,
  and starts her brain (`message` with `provisional: true`); everything it would send or write (the transcript, her
  sentences, `protect`, his line in the chat history, a reminder) is held (`streaming.Hold`).
- **Confirmed**: at the Watch's final chunk the iPhone posts `POST /talk/confirm`; the held stream flows on as an
  ordinary turn, and the crisis card rides on its `done` as on any flagged turn.
- **He went on**: the iPhone closes the held stream; the Bridge's hang-up path (the one `/talk/stop` uses) sends her
  brain `interrupt` with nothing heard, and her brain drops the unprotected turn: no memory written, no follow-up
  marked (`recall(mark=False)` until `protect`), its cut note and history window put back, nothing in her history, and
  her reading ahead queued again for the next quiet. A newer clip, `/talk/stream` or `/talk/stop` releases a held turn
  too; one not confirmed in `HOLD_S` (15 s) ends with nothing sent. His next provisional end carries his whole clip.
- **Confirm sooner** (brief item 5) is not built: the confirmed end stays 1.5 s + 0.3 s.

Tests at every layer: AmikaCore `SpeculativeTurnTests`, `PauseSetReplayTests`, `ContractAndClientTests`; the Bridge's
tests/test_listen_ahead.py and test_contract.py; amika-brain tests/test_listen_ahead.py. App file changed:
`AmikaPhone/Models/PhoneModel.swift` (the Talk upload only; checked by `swiftc -parse`, compiled only in the lead's
deciding run). Numbers: docs/PERF.md, "Listen-ahead".

## 3. Lab (docs/LAB.md)

| Check | What | Where |
|---|---|---|
| `voice_at_hour` "She spoke at :00" | per hour a Watch route was meant to speak: her audio start minus the top of the hour (ms, may be negative); an hour where nothing started counts as lost; all lost = Fail. The label counts them: "5 spoken, 1 late, 2 missed" (late = more than 10 s after :00). No spec budget (Measured). Recorded by itself. | Watch; `VoiceLab.spokeAtHourResult`, `VoiceLab.unaccounted` |
| `battery_companion` "Companion Mode battery" | %/hour of a battery run of kind **Companion Mode on**, with Companion Mode running. Compare with a Baseline run. No spec budget. | Watch; `VoiceLab.companionBatteryResult` |

The Bridge accepts both (`bridge/diagnostics.py`; `voice_at_hour` may be negative).

**Every planned hour gets a line (review B2).** The Watch keeps a small ledger (`VoiceHourLedger`: the last hour
accounted for, and since when Companion Mode runs; times only). Whenever the app runs (launch, coming to the front,
each Companion Mode check, Companion Mode ending) `VoiceLab.unaccounted` records as missed every top of the hour
since the last check during which Companion Mode was on the books and the voice rules let her speak, and the smart
alarm's armed hour, once they are more than 2 minutes past. So an hour the app slept through, or was closed for, is
a miss, not a gap, and a day of nothing but misses is a Fail instead of "not measured". An hour she is about to
speak is recorded as missed first and replaced when the audio starts (`play()` returned, or the synthesizer's
`didStart`): a synthesizer that never starts leaves the miss. An hour spoken because the hourly arrived with the app
open is recorded too. The voice rules used for past hours are the settings and mute as they are when the check runs,
not as they were at that hour.

## 4. Not measured

Everything on a device: that she is heard at :00 wrist-down in Companion Mode; the delay; whether the system voice
works in the background; the battery per hour and over a day; how the rings move; whether a free Apple ID signs
HealthKit + workout-processing; whether a smart-alarm session may play her voice (and it is not in this build);
whether the Watch app wakes at :00 inside the session; whether a workout session survives the app being closed;
what Health records during the session; AirPods routing; Announce Notifications for Amika (the Settings text says
"try", not "turn on"). The audio start time is taken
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

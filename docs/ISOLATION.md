# Framework callbacks and the main actor (Swift 6)

The apps build in Swift 6 language mode (`project.yml`, `SWIFT_VERSION: "6.0"`). This page is the rule for every
callback handed to an Apple framework, the audit of the app code against it (2026-12-02, branch
`claude/v15-isolation`), and how the rule is kept.

## The trap

A closure literal written in `@MainActor` code and passed **directly** to a function of a module built without strict
concurrency (every Apple framework parameter that is not `@Sendable`) is inferred `@MainActor`. Swift 6 then checks
the executor when the closure is entered (SE-0423, dynamic actor isolation). The framework calls it on its own queue
and the process traps. The compiler says nothing; a simulator run only finds it if that callback fires.

```swift
@MainActor final class Player {
    func tap() {
        input.installTap(onBus: 0, bufferSize: 1_024, format: format) { [weak self] buffer, _ in   // traps on the audio thread
            Task { @MainActor in self?.consume(...) }                                              // never reached
        }
    }
}
```

## The rule

1. A callback literal handed to a framework from `@MainActor` code is written `{ @Sendable ... in`. It is then not
   isolated: it reads what it needs from its non-Sendable arguments on the calling thread and hops with
   `Task { @MainActor in ... }` carrying Sendable values only.
2. `MainActor.assumeIsolated` only where the framework documents the main queue.
3. A non-Sendable capture is moved out (carry the typed value, rebuild the dictionary inside), or the call is made in
   a `nonisolated` helper. `nonisolated(unsafe)` only with a one-line reason.
4. Delegate methods the framework calls on its own queue are `nonisolated` and hop. Never `@preconcurrency` on the
   conformance: it compiles, and its isolated methods are checked (and trap) at run time.
5. Our own wrappers that forward a callback to a framework take it as `@escaping @Sendable`
   (`WatchConnectivityManager.send(_:onError:)`, `HealthReader.observe`, `VadMic.start(onChunk:)`).

Whether a given SDK parameter is already `@Sendable` cannot be read on Linux, so the rule is on the shape and not on
a guess about the header. Where the SDK does mark it, `@Sendable` on the literal changes nothing.

## What was measured (Linux, Swift 6.2.4)

`testkit/IsolationHarness`: `FrameworkStandIn` is a Swift 5 module whose callbacks are plain closures called on a
background queue; `IsolationProbe` is Swift 6 code in the apps' shapes; the tests run each shape in its own process.
`cd testkit/IsolationHarness && swift test` (CI: the `latency` job, Linux).

| Shape | Result |
|---|---|
| Literal in `@MainActor` code passed to the stand-in: tap block, reply handler, error handler, an empty `{ _ in }`, a queue-nil observer, a literal inside `withCheckedContinuation`, a literal inside `Task { @MainActor in }` | **traps** (SIGILL), callback body never runs |
| The same literals with `@Sendable` | run |
| The call made in a `nonisolated` helper | runs |
| `@MainActor` class with `@preconcurrency` conformance, delegate method called off-main | **traps** |
| `nonisolated` delegate method that hops | runs |
| Literal in a class that is not actor-isolated (`MicRecorder`, `WakeCapture`, `VadMic`, `HealthReader`) | runs |
| Parameter already `@Sendable` (the stand-in's, our own wrapper's, `DispatchQueue.async`) | runs |
| Synchronous block (`AVAudioConverter` input block shape); callback delivered on the main queue | runs |
| Handler assigned to a property (`x.updateHandler = { ... }`) without `@Sendable` | runs: **no check is inserted**, so main-actor code would run on the framework's queue unchecked. Fixed all the same. |
| Literal passed through a Swift 6 wrapper whose parameter is not `@Sendable`, then forwarded | runs, unchecked in the same way. None in the apps (rule 5). |

Not measured: anything on macOS, a simulator or a device. The macOS CI compile is the judge for whether the edits
compile against the 26.2 SDKs; whether each site trapped before the fix on a real device was not measured.

## Audit

Context = isolation of the code the literal is written in. Queue = where Apple's documentation says the callback
arrives, **as recalled, not re-read in this session**, so treat that column as unverified. "Unknown" means the trap
depends on whether the SDK parameter is `@Sendable`, which could not be read here. Line numbers are after the fix.

### Fixed (verdict before the fix: unknown, the shape that traps when the SDK parameter is not `@Sendable`)

| File:line | API | Context | Queue (recalled) | Fix |
|---|---|---|---|---|
| AmikaWatch/Services/AudioManager.swift:159 | `AVAudioPlayerNode.scheduleBuffer` completion | `@MainActor VoicePlayer` | a player/render-side thread, not main | `@Sendable`; already hopped |
| AmikaWatch/Services/WatchConnectivityManager.swift:70 | `WCSession.sendMessage` replyHandler (Lab ping) | `@MainActor` | WCSession's background queue | `@Sendable`; already hopped |
| AmikaWatch/Services/WatchConnectivityManager.swift:74 | same, errorHandler | `@MainActor` | background | `@Sendable` |
| AmikaWatch/Services/WatchConnectivityManager.swift:80 | `sendMessage` errorHandler, empty | `@MainActor` | background | `@Sendable` (an empty literal is checked too) |
| AmikaWatch/Services/HourlyScheduler.swift:56 | `NotificationCenter.addObserver(queue: .main)` | `@MainActor` | main (the queue passed) | `@Sendable` (was safe; kept to one shape) |
| AmikaWatch/Services/HourlyScheduler.swift:131 | `WKApplication.scheduleBackgroundRefresh` completion | `@MainActor` | unknown | `@Sendable` |
| AmikaWatch/Services/HourlyScheduler.swift:151-160 | `sendMessage` errorHandler (Watch state report) | `@MainActor` | background | `@Sendable`; captures the Sendable `WatchStateReport` and rebuilds the dictionary inside (a `[String: Any]` capture would not compile) |
| AmikaWatch/Services/AlwaysListeningEngine.swift:297-298 | `addObserver(queue: nil)` interruption | `@MainActor` | the posting thread, not main | `@Sendable` |
| AmikaWatch/Services/AlwaysListeningEngine.swift:303 | `addObserver(queue: nil)` engine configuration change | `@MainActor` | the posting thread | `@Sendable` |
| AmikaWatch/Services/AlwaysListeningEngine.swift:496 | `UNUserNotificationCenter.requestAuthorization` completion | `@MainActor` | background | `@Sendable` |
| AmikaWatch/Services/AlwaysListeningEngine.swift:507 | `UNUserNotificationCenter.add` completion | `@MainActor` | background | `@Sendable` |
| AmikaWatch/Services/SpeechRouteGuard.swift:29 | `addObserver(queue: nil)` route change | `@MainActor` | a secondary thread | `@Sendable` |
| AmikaWatch/ViewModels/WatchViewModel.swift:799 | `addObserver(queue: nil)` interruption | `@MainActor` | the posting thread | `@Sendable` |
| AmikaPhone/Services/PhoneAlwaysListening.swift:276 | `SFSpeechRecognizer.requestAuthorization` | `@MainActor PhoneListening`, inside `withCheckedContinuation` | "may not be called on the main thread" | `@Sendable` (as `LiteListener.authorize` already had) |
| AmikaPhone/Services/PhoneAlwaysListening.swift:333 | `addObserver(queue: nil)` interruption | `@MainActor` | the posting thread | `@Sendable` |
| AmikaPhone/Services/PhoneAlwaysListening.swift:428 | `UNUserNotificationCenter.add` completion | `@MainActor` | background | `@Sendable` |
| AmikaPhone/Services/PhoneServices.swift:32, 68, 79 | `WCSession.sendMessage` errorHandler | `@MainActor PhoneConnectivityManager` | background | `@Sendable` |
| AmikaPhone/Services/BridgeBrowser.swift:29, 44 | `NWBrowser.stateUpdateHandler`, `browseResultsChangedHandler` | `@MainActor` | the queue given to `start(queue:)`: `.main` | `@Sendable` (safe before: main queue, and a property assignment is not checked) |

### Safe as written (no change)

| Where | API | Why |
|---|---|---|
| AmikaWatch/Services/AudioManager.swift:37; AlwaysListeningEngine.swift:73; AmikaPhone/Services/PhoneAlwaysListening.swift:71; LiteVoice.swift:266 | `installTap` | In `MicRecorder`, `WakeCapture`, `PhoneWakeCapture`, `VadMic`: not actor-isolated, so the literal carries no check (measured shape). `BargeInListener` (`@MainActor`) only passes a literal to `VadMic.start(onChunk:)`, whose parameter is `@Sendable`. |
| AudioManager.swift:62; AlwaysListeningEngine.swift:147; PhoneAlwaysListening.swift:102; LiteVoice.swift:272; AnalyzerSpeech.swift:118 | `AVAudioConverter.convert` input block | Synchronous, on the caller's thread, in non-isolated code. |
| AmikaWatch/Services/HealthKitManager.swift:174-183 | `HKObserverQuery`, `enableBackgroundDelivery` | In `HealthReader` (not isolated). The `@MainActor` manager passes literals to `observe(onHeartRate:onWorkout:)`, both `@Sendable`. Other HealthKit reads are `async`. |
| WatchConnectivityManager.swift:36 and every `connectivity.send(...) { }` caller (WatchViewModel, ApprovalCard, MomentsWatch) | `sendMessage` errorHandler | The literal is written against our own `@Sendable` parameter and forwarded as a value (measured shape). |
| AmikaPhone/Services/LiteAmika.swift:112, 146; WakeVerifier.swift:54 | `SFSpeechRecognizer.requestAuthorization`, `recognitionTask` | Non-isolated code; LiteAmika's literals were `@Sendable` already. |
| `Timer.scheduledTimer` blocks (WatchViewModel:100, ApprovalCard:166, Watch LabView:72, HealthKitManager:85, AlwaysListeningEngine:306, PhoneModel:74 and 80, Phone LabView:44, PhoneAlwaysListening:338, LiteVoice:218) | Timer | Scheduled from the main thread, so they fire on the main run loop: the check passes whichever way the SDK types the block. Each hops with `Task { @MainActor in }`. |
| AmikaPhone/Services/PairingScanner.swift:65, 110; PhoneServices.swift:230-244; AlwaysListeningEngine.swift:160; WakeVerifier.swift:63 | `DispatchQueue.async` / `asyncAfter` | Dispatch takes a `@Sendable` block (measured on Linux with the real Dispatch). |
| Delegates: `WCSessionDelegate` (both apps), `UNUserNotificationCenterDelegate` (HourlyScheduler, AmikaNotifications, HourlyClipRenderer), `HKWorkoutSessionDelegate`, `WKExtendedRuntimeSessionDelegate` (SmartAlarmChain, BreathingRunner), `AVSpeechSynthesizerDelegate`, `AVAudioPlayerDelegate`, `AVCaptureMetadataOutputObjectsDelegate` (queue `.main`) | delegate methods | All `nonisolated`, hopping with Sendable values. No `@preconcurrency` conformance anywhere, so an isolated witness would not compile. `CameraManager` (photo delegate) is not isolated. `AmikaWatchDelegate.handle(_:)` is a `WKApplicationDelegate` method (main thread). |
| `AVAudioApplication.requestRecordPermission`, `AVCaptureDevice.requestAccess`, `UNUserNotificationCenter.requestAuthorization`/`add` (async forms), `HKHealthStore.requestAuthorization`, `LAContext.evaluatePolicy`, `Activity` updates, `BridgeClient`/`URLSessionTransport` | async APIs | `await`, no callback literal. |
| AmikaCore, AmikaVoiceKit, AmikaComplication, AmikaWidgets, App Intents | | No `@MainActor` code that hands a callback to a framework. AmikaCore has no `@MainActor` at all; widget providers are plain structs; intents' `perform()` is `async`. |
| Not present in the code | `NWPathMonitor`, `CLLocationManager`, EventKit, HomeKit, `DispatchSource`, `URLSession` completion handlers, AmikaMac | Nothing to audit. |

## How it is kept

- `.github/scripts/lint_isolation.py` (tests: `test_lint_isolation.py`), run in CI's `bridge` job: fails on a closure
  literal passed to the listed framework calls or handler properties from `@MainActor` code unless it is `@Sendable`
  or the line carries `// isolation: <reason>`, and on any `@preconcurrency` conformance. On the code before this
  change it reports exactly the 21 literals in the first table. It is a text scan: its limits are in its docstring.
  A new framework callback API goes into its `CALLS` / `HANDLERS` lists.
- The same lint, from the side that keeps the closure (crash-hunt, F-crash-27800: build 28 trapped when they texted
  her, in `BrainMindModel.stream` calling `makeRequest`, a plain literal made in `PhoneHerMind.prepareIfReady`): a
  function-typed stored property of an `@unchecked Sendable` type, or a `nonisolated(unsafe)` variable holding a
  closure, must be `@Sendable` or `@MainActor`, or carry `// isolation: <reason>`. The compiler checks neither. On the
  build-28 code it reports `makeRequest`; on the merged lead (26b92e056) it reported 12 more, each fixed or reviewed.
  Our own closure-taking APIs called on her turn's thread (`BrainMindModel`, `BrainOnIPhone.turn`, `onPrefixSaved`)
  are in `CALLS` / `HANDLERS` too, with `PhoneMindFiles.register` as hardening (both Delete All callers are
  @MainActor today), and a notification `.add(` chained onto
  the next line is checked (crash-audit item 1, WatchViewModel).
- Not covered: a closure handed to a third-party package. VRMKit 0.12.0's `setUpdateHandler` was read by hand: it is
  typed `@MainActor` and called under `MainActor.assumeIsolated` (Live3DStage carries the reviewed comment).
- `testkit/IsolationHarness` keeps the claim about the shape honest across toolchains.

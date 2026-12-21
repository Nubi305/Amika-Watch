// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI. Device behaviour is not measured.
import Foundation
import HealthKit
import WatchKit
import AmikaCore

/// HealthKit on the Watch (spec 4.8, 17.8): exactly the spec's read types (heart rate, steps, active energy, workouts,
/// optional sleep), nothing written. Health data stays on the user's devices and Bridge (spec 2.7): a health_update
/// goes to the iPhone, and on to the Bridge's /health-context, only with Health Context on (AmikaCore
/// HealthSamplingPolicy decides when). The stress check-in reads heart rate, steps and energy here and never sends
/// them anywhere: only "a moment, please" goes to the iPhone.
///
/// Authorization is asked once (never again: spec 17.8). HealthKit does not tell an app whether reading was denied
/// (Apple hides it); a denied type just returns no samples, so "denied" looks like "no data" and nothing crashes.
/// Background delivery: heart rate and workouts at most hourly (spec 4.8; it shares the background refresh budget).
///
/// Workouts: no public API shows another app's workout while it runs, so `workoutActive` stays false (its start is
/// not seen: not measured whether any other signal exists). The end of a workout (a new HKWorkout sample) is seen
/// through an observer query and sent at once. So the stress rule does not rely on it: it also refuses while moving
/// (steps, active energy) and for 30 minutes after a workout ends.
@MainActor
final class HealthKitManager {
    static let shared = HealthKitManager()

    private enum Keys {
        static let asked = "amika.health.asked"
    }

    let reader = HealthReader()
    private(set) var asked = UserDefaults.standard.bool(forKey: Keys.asked)
    private(set) var workoutActive = false
    private(set) var lastWorkoutEnded: Date?
    private var policy = HealthSamplingPolicy()
    private var ticker: Timer?
    private var lastStressCheck = Date.distantPast
    private var observing = false
    private let uiTest = ProcessInfo.processInfo.arguments.contains("-AmikaUITest")

    /// Set by the Watch view model: the current settings, and whether the user's have arrived from the iPhone yet.
    var settings: () -> AmikaSettings = { AmikaSettings() }
    var settingsKnown: () -> Bool = { false }
    /// The stress check-in pattern matched (MomentsWatch asks the Bridge's cap).
    var onStressPattern: () -> Void = {}
    /// Easy setup: Health is about to be asked; the Watch shows WatchFirstRun.healthReason before the system prompt.
    var onWillAsk: () -> Void = {}
    /// Amika's own Companion Mode is running (voice at :00 sets it: `{ CompanionMode.shared.isActive }`). Its
    /// HKWorkoutSession only keeps the Watch awake: not exercise (AmikaCore ExerciseSignal).
    var companionActive: () -> Bool = { false }

    /// A workout the user is doing. Never Companion Mode's session.
    var exercising: Bool { ExerciseSignal.exercising(workoutSessionActive: workoutActive, companionModeActive: companionActive()) }

    var available: Bool { HKHealthStore.isHealthDataAvailable() }
    /// Asked and available. Reading may still have been denied: that shows as no data.
    var authorized: Bool { available && asked }
    var statusLine: String {
        if !available { return "Health not available" }
        return asked ? "Health asked (denied types show no data)" : "Health not asked yet"
    }

    private var needed: Bool { settings().healthContext || settings().momentStress }
    /// requestAuthorizationIfNeeded would show the system prompt now.
    private var willAsk: Bool { available && needed && !asked }

    /// At app launch (AmikaWatchApp.init), before any view: when Health was asked on an earlier run, the observer
    /// queries are set up at once, so a background launch by HealthKit's delivery finds them. Never prompts.
    func launch() {
        guard !uiTest, authorized, needed else { return }  // both Health toggles off: no background delivery
        beginObserving()
    }

    /// From the home view's task and on every settings sync: asks for Health once the user's settings are known
    /// (never with the defaults before they arrive) and a Health toggle is on; then observes. Turning a toggle on later
    /// starts it without a relaunch. No-op once observing. Nothing in UI-test mode (no prompt on CI).
    func start() {
        guard !uiTest, !observing, settingsKnown(), needed || asked else { return }
        Task {
            if willAsk {  // easy setup: her one-line reason on the Watch first, then watchOS's prompt
                onWillAsk()
                try? await Task.sleep(for: .seconds(WatchFirstRun.healthReasonSeconds))
            }
            await requestAuthorizationIfNeeded()
            if authorized { beginObserving() }
        }
    }

    private func beginObserving() {
        guard !observing else { return }
        observing = true
        // completion() only once the work is done, so background delivery keeps the app awake for it.
        reader.observe(onHeartRate: { [weak self] done in Task { @MainActor in await self?.wake(); done.call() } },
                       onWorkout: { [weak self] done in Task { @MainActor in await self?.workoutSaved(); done.call() } })
        ticker = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.wake() }
        }
        ticker?.tolerance = 6  // 10% (swiftui-pro round 2): the system may batch this wake with others
        Task { await wake() }
    }

    /// Asks once; never again, whatever the answer (spec 17.8).
    func requestAuthorizationIfNeeded() async {
        guard willAsk else { return }
        await reader.requestAuthorization()
        asked = true
        UserDefaults.standard.set(true, forKey: Keys.asked)
    }

    /// The minute tick, a background delivery, or the app coming to the front.
    func wake(now: Date = Date()) async {
        guard authorized else { return }
        let s = settings()
        let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        if let trigger = policy.check(now: now, workoutActive: exercising, settings: s, authorized: authorized, lowPower: lowPower) {
            await sendHealthUpdate(now: now, trigger: trigger)
        }
        // The stress rule every 5 minutes at most; never in Low Power (spec 16.3: no health polling).
        guard s.momentStress, !lowPower, now.timeIntervalSince(lastStressCheck) >= 300 || now < lastStressCheck else { return }
        lastStressCheck = now
        let rule = StressRule.standard
        let start = now.addingTimeInterval(-rule.window - rule.coverSlack)
        let samples = await reader.heartSamples(from: start, to: now)
        guard samples.contains(where: { $0.bpm >= rule.thresholdBPM }) else { return }
        let steps = await reader.sum(.stepCount, unit: .count(), from: now.addingTimeInterval(-rule.window), to: now)
        let kcal = await reader.sum(.activeEnergyBurned, unit: .kilocalorie(), from: now.addingTimeInterval(-rule.window), to: now)
        // No step samples in the window is how sitting still looks (HealthKit gives no sum), so nil counts as 0.
        if rule.matches(samples: samples, stepsInWindow: steps ?? 0, workoutActive: exercising, now: now, activeKcalInWindow: kcal) {
            onStressPattern()
        }
    }

    /// A workout was saved: it just ended. Tell the iPhone at once (spec 4.8) when Health Context is on.
    private func workoutSaved() async {
        guard let latest = await reader.latestWorkoutEnd(),
              let ended = ExerciseSignal.workoutEnd(latest.end, savedByAmika: latest.savedByAmika) else { return }
        // Always: delivery is hourly, so a workout seen late still blocks check-ins for its 30 minutes.
        let saved = ExerciseSignal.saved(ended, previous: lastWorkoutEnded, now: Date())
        lastWorkoutEnded = saved.lastEnded
        workoutActive = false
        if saved.tellPhone, settings().healthContext { await sendHealthUpdate(now: Date(), trigger: .workoutEnded) }
    }

    private func sendHealthUpdate(now: Date, trigger: HealthTrigger) async {
        guard settings().healthContext else { return }
        let heart = await reader.latestHeartRate(since: now.addingTimeInterval(-15 * 60))
        let steps = await reader.sum(.stepCount, unit: .count(), from: Calendar.current.startOfDay(for: now), to: now)
        let reading = HealthReading(heartRate: heart, stepsToday: steps, workoutActive: exercising, workoutType: nil)
        WatchConnectivityManager.shared.sendOrQueue(HealthSamplingPolicy.message(reading, id: UUID().uuidString, at: now))
    }

    /// Last night's sleep, for the morning brief (only asked with Health Context on).
    func sleepLastNight(now: Date = Date()) async -> Int? {
        guard authorized, settings().healthContext else { return nil }
        return await reader.sleepMinutes(from: now.addingTimeInterval(-18 * 3600), to: now)
    }
}

/// The HealthKit reads, off the main actor. Returns plain values (Sendable); every failure is "no data".
final class HealthReader: @unchecked Sendable {
    private let store = HKHealthStore()

    /// Spec 17.8, exactly. No blood pressure, ECG, oxygen.
    static var readTypes: Set<HKObjectType> {
        [HKQuantityType(.heartRate), HKQuantityType(.stepCount), HKQuantityType(.activeEnergyBurned),
         HKObjectType.workoutType(), HKCategoryType(.sleepAnalysis)]
    }

    private static let bpm = HKUnit.count().unitDivided(by: .minute())

    func requestAuthorization() async {
        do {
            try await store.requestAuthorization(toShare: [], read: Self.readTypes)
        } catch {
            // No crash, no retry: the features that need Health stay quiet.
        }
    }

    /// Observer queries with hourly background delivery (never .immediate: spec 4.8, 17.8).
    /// Each handler gets HealthKit's completion and calls it when its work is done (not before: background
    /// delivery may stop waking an app that answers at once).
    func observe(onHeartRate: @escaping @Sendable (ObserverDone) -> Void, onWorkout: @escaping @Sendable (ObserverDone) -> Void) {
        let heart = HKQuantityType(.heartRate)
        let workout = HKObjectType.workoutType()
        store.execute(HKObserverQuery(sampleType: heart, predicate: nil) { _, completion, error in
            guard error == nil else { completion(); return }
            onHeartRate(ObserverDone(call: completion))
        })
        store.execute(HKObserverQuery(sampleType: workout, predicate: nil) { _, completion, error in
            guard error == nil else { completion(); return }
            onWorkout(ObserverDone(call: completion))
        })
        store.enableBackgroundDelivery(for: heart, frequency: .hourly) { _, _ in }
        store.enableBackgroundDelivery(for: workout, frequency: .hourly) { _, _ in }
    }

    func heartSamples(from start: Date, to end: Date) async -> [HeartSample] {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictEndDate)
        let descriptor = HKSampleQueryDescriptor(predicates: [.quantitySample(type: HKQuantityType(.heartRate), predicate: predicate)],
                                                 sortDescriptors: [SortDescriptor(\.endDate, order: .forward)], limit: 200)
        guard let samples = try? await descriptor.result(for: store) else { return [] }
        return samples.map { HeartSample(at: $0.endDate, bpm: $0.quantity.doubleValue(for: Self.bpm)) }
    }

    func latestHeartRate(since start: Date) async -> Double? {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictEndDate)
        let descriptor = HKSampleQueryDescriptor(predicates: [.quantitySample(type: HKQuantityType(.heartRate), predicate: predicate)],
                                                 sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)], limit: 1)
        return (try? await descriptor.result(for: store))?.first?.quantity.doubleValue(for: Self.bpm)
    }

    func sum(_ id: HKQuantityTypeIdentifier, unit: HKUnit, from start: Date, to end: Date) async -> Double? {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: [])
        let descriptor = HKStatisticsQueryDescriptor(predicate: .quantitySample(type: HKQuantityType(id), predicate: predicate),
                                                     options: .cumulativeSum)
        return (try? await descriptor.result(for: store))?.sumQuantity()?.doubleValue(for: unit)
    }

    /// The latest saved workout's end, and whether this app saved it (Companion Mode saves none today).
    func latestWorkoutEnd() async -> (end: Date, savedByAmika: Bool)? {
        let descriptor = HKSampleQueryDescriptor(predicates: [.workout()], sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
                                                 limit: 1)
        guard let workout = (try? await descriptor.result(for: store))?.first else { return nil }
        return (workout.endDate, workout.sourceRevision.source.bundleIdentifier == HKSource.default().bundleIdentifier)
    }

    func sleepMinutes(from start: Date, to end: Date) async -> Int? {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: [])
        let descriptor = HKSampleQueryDescriptor(predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: predicate)],
                                                 sortDescriptors: [SortDescriptor(\.startDate, order: .forward)])
        guard let samples = try? await descriptor.result(for: store) else { return nil }
        let asleep = samples.filter { sample in
            HKCategoryValueSleepAnalysis(rawValue: sample.value).map { HKCategoryValueSleepAnalysis.allAsleepValues.contains($0) } ?? false
        }
        return SleepTotal.minutes(asleep.map { (start: $0.startDate, end: $0.endDate) })
    }
}

/// HealthKit's observer completion, carried to the main actor and called once the work is done. HealthKit allows it
/// from any thread; it is not marked Sendable, hence unchecked.
struct ObserverDone: @unchecked Sendable {
    // isolation: holds the framework's own completion handler as given, never a literal from @MainActor code
    let call: () -> Void
}

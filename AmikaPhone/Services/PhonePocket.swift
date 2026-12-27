// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
import Foundation
import Darwin
import UIKit
import AmikaCore

/// phone-pocket (docs/briefs/phone-pocket.md): the iPhone answering a Watch Talk while it is locked in a pocket.
///
/// - The wake: a background task from a turn's first sign (talk_start, a chunk, a typed turn) to its last reply chunk,
///   by AmikaCore PocketWake's rule, ticked every second, ended in the expiration handler. Never one left open.
/// - The engine by state: AmikaCore PocketPolicy, from the readings here (app state, heat, os_proc_available_memory,
///   the entitlements in this build's own provisioning profile, battery), through AmikaCore PocketTurn. With phone-mind's
///   PhoneMind attached (`attachMind`), its engines and her measured size reach the policy and the chosen engine is
///   loaded before the turn (PocketReload); with none attached (`mind` nil, today), lite is the only engine, nothing
///   is loaded, and today's paths answer the turn.
/// - The Lab's pocket day (PocketLabView): one record of numbers per Talk, while it is switched on.
///
/// PhoneConnectivityManager calls `received` for every Watch message and `sent` for every message to the Watch.
@MainActor
final class PhonePocket {
    static let shared = PhonePocket()

    private var wake = PocketWake()
    private var task: UIBackgroundTaskIdentifier = .invalid
    private var ticker: Task<Void, Never>?
    /// The app was launched in the background (by a Watch message): the first Talk counts as a relaunch.
    private let launchedInBackground: Bool
    private var relaunchCounted = false

    /// The Lab's pocket day: nil while it is off. Kept in UserDefaults, numbers only.
    private(set) var day: PocketDay?
    private var open: [String: Turn] = [:]
    /// The last plan, for the Lab screen and the log.
    private(set) var lastPlan: PocketPlan?
    /// UI tests: how many background tasks ended, and how (the simulator test reads it on the Lab screen).
    private(set) var endedTasks: [PocketWake.EndReason] = []
    /// phone-mind's governor seen through the adapter: nil until PhoneMind exists (her model downloaded).
    private(set) var mind: PocketMindAdapter?
    /// The same governor, for the Lab's Device day scripted run (PhoneDeviceDay): nil until PhoneMind exists.
    private(set) var governor: MindGovernor?
    /// Apple's lite model as a fallback: today's builds always offer it (PhoneModel.answerOnIPhone).
    private let liteAvailable = true

    private struct Turn {
        var startedAt: TimeInterval
        var locked: Bool
        var background: Bool
        var relaunched: Bool
        var plan: PocketPlan
        /// The engine made ready for this turn; nil without a mind (or while it is still loading).
        var ready: PocketReady?
        var lastWordAt: TimeInterval?
        var firstVoiceAt: TimeInterval?
        var here = false
        var screenMs: Double?
        var screenLate: Bool?
    }

    private init() {
        launchedInBackground = UIApplication.shared.applicationState == .background
        if let data = UserDefaults.standard.data(forKey: PocketDay.storageKey),
           let saved = try? JSONDecoder().decode(PocketDay.self, from: data) {
            day = saved
            recordLimit()  // a launch while the day runs: the limit iOS gave this one
        }
        UIDevice.current.isBatteryMonitoringEnabled = true
        _ = NotificationCenter.default.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil,
                                                   queue: .main) { @Sendable _ in
            MainActor.assumeIsolated { PhonePocket.shared.memoryWarning() }
        }
    }

    // MARK: - The wake

    func received(_ message: WCMessage) {
        guard let event = PocketWake.event(for: message) else { return }
        switch event {
        case .activity(let id):
            if open[id] == nil, case .talkStart = message { startTurn(id) }
            if open[id] == nil, case .talkRequest = message { startTurn(id) }
            if open[id] == nil, case .textRequest = message {
                startTurn(id)
                open[id]?.lastWordAt = now  // a typed turn: their last word is the message itself
            }
            if case .talkRequest(let chunk) = message, chunk.isFinal, open[id]?.lastWordAt == nil { open[id]?.lastWordAt = now }
            apply(wake.activity(turn: id, at: now))
        case .finished(let id):
            // talk_interrupted or talk_timeout from the Watch: the user stopped, or the Watch gave up waiting.
            var miss: PocketMiss = .noReply
            if case .talkInterrupted = message { miss = .interrupted }
            if case .talkTimeout = message { miss = .watchGaveUp }
            finishTurn(id, answered: false, miss: miss)
            apply(wake.finished(turn: id, at: now))
        }
    }

    func sent(_ message: WCMessage) {
        if case .speechEnded(let id, _) = message { open[id]?.lastWordAt = now }  // the iPhone heard them stop
        guard case .talkReply(let chunk) = message, let event = PocketWake.event(for: message) else { return }
        if chunk.audioChunk != nil, open[chunk.id]?.firstVoiceAt == nil { open[chunk.id]?.firstVoiceAt = now }
        switch event {
        case .activity(let id): apply(wake.activity(turn: id, at: now))
        case .finished(let id):
            lastReply = "replied background=\(UIApplication.shared.applicationState != .active) error=\(!chunk.error.isEmpty)"
            // A stop phrase's end (StopEnding, error "interrupted") is the person stopping, not a failed reply.
            finishTurn(id, answered: chunk.error.isEmpty,
                       miss: chunk.error.isEmpty ? nil : chunk.error == "interrupted" ? .interrupted : .error)
            apply(wake.finished(turn: id, at: now))
        }
    }

    /// A message to the Watch that WatchConnectivity did not take (`PocketDelivery`), or whose send failed later. A
    /// reply's last chunk closes its turn as not delivered; a failure after the turn was recorded as answered turns
    /// that record into a miss (`not_delivered`).
    func dropped(_ message: WCMessage, _ reason: PocketDrop) {
        day?.dropped(reason)
        if case .talkReply(let chunk) = message, PocketWake.isLast(chunk) {
            // UI tests: the simulator has no Watch, so its reply is dropped here as not_reachable; the line says so.
            lastReply = "replied background=\(UIApplication.shared.applicationState != .active) error=\(!chunk.error.isEmpty) dropped=\(reason.rawValue)"
            if open[chunk.id] != nil {
                finishTurn(chunk.id, answered: false, miss: .notDelivered)
                apply(wake.finished(turn: chunk.id, at: now))
            } else if let serial = recorded[chunk.id] {
                day?.undelivered(serial)
            }
        }
        save()
    }

    /// The serial of each recent turn's record (PocketDay.add), so a send failure that comes later finds it.
    private var recorded: [String: Int] = [:]

    /// UI tests: the last turn's closing reply chunk, as codes ("replied background=true error=false").
    private(set) var lastReply = "no reply"


    /// A sign the turn is still being answered (her mind loaded, a snapshot of her reply, a sentence's voice): it keeps
    /// the turn's background task (PocketWake.progress). Never opens one.
    func progress(_ id: String) { wake.progress(turn: id, at: now) }

    /// Her mind dropped this Watch turn because Delete All came while it waited (PhoneModel.answerOnIPhone): the Watch is
    /// told no reply is coming now (talk_timeout), as for an idle turn, not after PocketWake.idleLimit.
    func dropped(_ id: String) { apply(wake.dropped(turn: id, at: now)) }

    /// watch-alone: a turn the Watch did by itself is screened and filed. No reply comes, so its background task ends here
    /// (never told to the Watch as a timeout), and it is no Talk to count in the pocket day.
    func filed(_ id: String) {
        open[id] = nil
        apply(wake.finished(turn: id, at: now))
    }

    /// phone-turn: the phone's own crisis screen on this Talk took `ms`, and its verdict came after the 2 s the turn
    /// waits (`late`). Into the pocket day's record of the Talk (Device day: pocket.screen.*).
    func screened(_ id: String, ms: Double?, late: Bool) {
        open[id]?.screenMs = ms
        open[id]?.screenLate = late
    }

    /// The iPhone's own mind answered this turn (PhoneModel.answerOnIPhone), not the Mac.
    func answeredHere(_ id: String) { open[id]?.here = true }

    /// A Watch turn whose answer has not ended yet (PhoneConnectivityManager.replyLink).
    func isOpen(_ id: String) -> Bool { open[id] != nil }

    private func apply(_ actions: [PocketWake.Action]) {
        // The reason the task ends, if it does in this batch: a turn told before it closes with that reason.
        let ending: PocketWake.EndReason? = actions.lazy.compactMap { if case .end(let r) = $0 { r } else { nil } }.first
        for action in actions {
            switch action {
            case .tellWatch(let turn):
                // An honest end at once (fable-app review item 6): the Watch shows the timeout and stops waiting,
                // instead of waiting out its own 40 s. Sent before the task ends, while the app still runs.
                PhoneConnectivityManager.shared.send(.talkTimeout(id: turn, timestamp: Date().timeIntervalSince1970))
                AmikaLog.link.info("pocket: told the Watch no reply is coming (\((ending ?? .idle).rawValue, privacy: .public))")
                if ending == nil { finishTurn(turn, answered: false, taskEnd: nil, miss: .idle) }  // another turn keeps the task
            case .begin(let turn):
                guard task == .invalid else { continue }
                task = UIApplication.shared.beginBackgroundTask(withName: "amika.pocket.talk") { @Sendable [weak self] in
                    // iOS calls the expiration handler on the main thread, and the task must end before it returns
                    // (a Task hop could be too late): assumeIsolated checks that thread and ends it synchronously.
                    MainActor.assumeIsolated { self?.apply(self?.wake.expired() ?? []) }
                }
                AmikaLog.link.info("pocket: background task for \(turn, privacy: .private) remaining=\(UIApplication.shared.backgroundTimeRemaining, privacy: .public)")
                startTicking()
            case .end(let reason):
                endedTasks.append(reason)
                if endedTasks.count > 32 { endedTasks.removeFirst() }
                for id in open.keys { finishTurn(id, answered: false, taskEnd: reason, miss: Self.miss(reason)) }
                if task != .invalid {
                    UIApplication.shared.endBackgroundTask(task)
                    task = .invalid
                }
                ticker?.cancel()
                ticker = nil
                AmikaLog.link.info("pocket: background task ended (\(reason.rawValue, privacy: .public))")
            }
        }
    }

    private func startTicking() {
        ticker?.cancel()
        ticker = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self, !Task.isCancelled else { return }
                self.apply(self.wake.tick(at: self.now, remaining: UIApplication.shared.backgroundTimeRemaining))
                if !self.wake.isHolding { return }
            }
        }
    }

    // MARK: - The engine by state

    /// Attaches phone-mind's governor (PhoneMind.governor, through its PocketGovernorPort conformance), or detaches it.
    func attachMind(_ governor: PocketGovernorPort?) {
        mind = governor.map { PocketMindAdapter(governor: $0) }
        self.governor = governor as? MindGovernor
    }

    /// iOS warned the app about memory: counted in the pocket day (Device day report, "memory.warnings").
    func memoryWarning() {
        guard var current = day else { return }
        current.memoryWarning()
        day = current
        save()
    }

    /// The plan a Talk would get now, with what the mind knows (the Lab screen).
    func planNow() async -> PocketPlan {
        PocketPolicy.plan(await PocketTurn.conditions(conditions(), mind: mind, liteAvailable: liteAvailable))
    }

    /// The phone's own readings. Engines: lite only here; PocketTurn adds the mind's, and what it has loaded.
    func conditions() -> PocketConditions {
        let device = UIDevice.current
        let level = device.batteryLevel  // -1 when unknown (the simulator)
        return PocketConditions(
            app: UIApplication.shared.applicationState == .active ? .foreground : .background,
            thermal: PocketThermal(rawValue: ProcessInfo.processInfo.thermalState.rawValue) ?? .nominal,
            availableMemory: Self.availableMemory(),
            entitlements: Self.entitlements,
            backends: liteAvailable ? [.foundationLite] : [],
            loaded: nil,
            battery: level < 0 ? nil : Double(level),
            charging: device.batteryState == .charging || device.batteryState == .full,
            lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
            cores: ProcessInfo.processInfo.activeProcessorCount)
    }

    /// os_proc_available_memory: what the app may still allocate before its limit. 0 means "not an app or already
    /// over" (Apple's page), which on a simulator is read as unknown.
    static func availableMemory() -> UInt64? {
        let bytes = UInt64(os_proc_available_memory())
        return bytes == 0 ? nil : bytes
    }

    /// The app's footprint now and its peak (task_vm_info phys_footprint, ledger_phys_footprint_peak), MB.
    nonisolated static func footprintMB() -> (now: Double, peak: Double)? {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
        }
        guard result == KERN_SUCCESS else { return nil }
        return (Double(info.phys_footprint) / 1_048_576, Double(info.ledger_phys_footprint_peak) / 1_048_576)
    }

    /// The pocket entitlements signed into this build, read from its embedded provisioning profile (a sideloaded or
    /// development build has one; the App Store's does not, and then none is assumed).
    static let entitlements: PocketEntitlements = {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url),
              let start = data.range(of: Data("<?xml".utf8)), let end = data.range(of: Data("</plist>".utf8)),
              start.lowerBound < end.upperBound,
              let plist = try? PropertyListSerialization.propertyList(from: data[start.lowerBound..<end.upperBound], format: nil) as? [String: Any],
              let granted = plist["Entitlements"] as? [String: Any] else { return [] }
        var found: PocketEntitlements = []
        for (key, flag) in PocketEntitlements.keys where (granted[key] as? Bool) == true { found.insert(flag) }
        return found
    }()

    // MARK: - The Lab's pocket day

    var dayRunning: Bool { day != nil }

    func startDay() {
        day = PocketDay(startedAt: Date().timeIntervalSince1970)
        recordLimit()
        sampleIfDue()
        save()
    }

    /// The memory limit now: os_proc_available_memory plus the footprint (numbers only), so their phone shows whether
    /// increased-memory-limit took effect, whatever the docs say.
    private func recordLimit() {
        guard var current = day else { return }
        current.launched(t: Date().timeIntervalSince1970 - current.startedAt, availableBytes: Self.availableMemory(),
                         footprintMB: Self.footprintMB()?.now)
        day = current
        save()
    }

    func stopDay() {
        day = nil
        UserDefaults.standard.removeObject(forKey: PocketDay.storageKey)
    }

    /// Delete All (PhoneModel.wipeThisPhone): the pocket day stops at once and nothing of it stays in memory, so no
    /// Talk after the wipe saves it again. A background task held for a turn in flight is left to end by its rule.
    func deleteAll() {
        stopDay()
        open = [:]
        lastPlan = nil
        endedTasks = []
        lastReply = "no reply"
        PhoneDeviceDay.shared.deleteAll()  // the Device day's scripted run (numbers only) goes too
    }

    func exportJSON() -> Data? { try? day?.exportJSON(now: Date().timeIntervalSince1970) }

    /// A battery and heat reading every 10 minutes while the day runs (called from turns and the Lab screen; iOS
    /// gives a suspended app no timer, so a quiet hour has no reading).
    func sampleIfDue() {
        guard var current = day, current.sampleDue(now: Date().timeIntervalSince1970) else { return }
        let c = conditions()
        current.sample(PocketSample(t: Date().timeIntervalSince1970 - current.startedAt, battery: c.battery, charging: c.charging,
                                    thermal: c.thermal))
        day = current
        save()
    }

    private func startTurn(_ id: String) {
        let relaunched = launchedInBackground && !relaunchCounted
        relaunchCounted = true
        let plan = PocketPolicy.plan(conditions())  // today's plan at once; replaced below with the mind's view
        lastPlan = plan
        if open.count >= 16, let oldest = open.min(by: { $0.value.startedAt < $1.value.startedAt })?.key {
            open[oldest] = nil  // a late resend of a turn that already ended opened this one: never let them pile up
        }
        open[id] = Turn(startedAt: now, locked: !UIApplication.shared.isProtectedDataAvailable,
                        background: UIApplication.shared.applicationState != .active, relaunched: relaunched, plan: plan)
        let mind = mind, lite = liteAvailable
        let started = open[id]?.startedAt
        Task { @MainActor [weak self] in
            guard let self else { return }
            // The crisis screen's file is read before her model is touched (free once it is loaded): a Talk inside
            // the launch read must not start a ~3 GB load beside it. It never blocks the turn if it fails.
            let start = await PocketTurn.start(conditions(), mind: mind, liteAvailable: lite,
                                              ready: PocketTurn.screenReady(PhoneCrisisScreen.shared),
                                              mindWhenReady: PhonePocket.herMindWhenReady,
                                              now: { ProcessInfo.processInfo.systemUptime })
            lastPlan = start.plan
            let p = start.plan
            AmikaLog.link.info("pocket: plan \(p.engine.rawValue, privacy: .public) threads=\(p.threads, privacy: .public) why=\(p.why.joined(separator: ","), privacy: .public) ready=\(start.ready?.engine.rawValue ?? "-", privacy: .public) loadMs=\(start.ready?.loadMs ?? -1, privacy: .public)")
            guard open[id]?.startedAt == started else { return }  // the turn ended (or another took its id) meanwhile
            open[id]?.plan = start.plan
            open[id]?.ready = start.ready
            progress(id)  // her engine is ready (or the plan said lite): the load's silence is over
        }
    }

    /// The lead, D-27832: her model is loaded as the app comes to the front and when her download ends, so the first
    /// message does not begin with the load (her GPU model is freed at every resign-active). Only where the plan for
    /// this moment answers with her model and not in Low Power Mode (MindAhead.wanted); the governor loads nothing
    /// once the app has left the front again, and gives way to a reply (MindGovernor.loadAhead). How long the load
    /// takes on an iPhone: not measured.
    func readyAhead() async {
        guard await Self.makeHerMind() != nil, let governor else { return }
        guard UIApplication.shared.applicationState == .active else { return }
        let plan = await planNow()
        guard MindAhead.wanted(plan: plan, lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled) else { return }
        // D-27836: once her model is in, her fixed prefix is read ahead too (only on a model that has read nothing
        // since its load: MindGovernor.prime), so the first message after install reads only its own words.
        let prime = PhoneHerMind.shared.primeRequest
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            Thread.detachNewThread {
                _ = try? governor.loadAhead()  // a refused or failed load: the first reply finds out as it did before
                if let prime { _ = try? governor.prime(prime) }
                done.resume()
            }
        }
    }

    /// fable-app review item 4: a Talk that came before her mind was made (a background relaunch: talk_start first)
    /// waits for the launch's check of her file, makes her mind if the file passed, and gets it. Free once it exists.
    static let herMindWhenReady: PocketTurn.MindSource = { await makeHerMind() }

    private static func makeHerMind() async -> PocketMindAdapter? {
        await MindDownload.shared.readyChecked()
        PhoneHerMind.shared.prepareIfReady()  // attaches her governor here (attachMind) when it makes her mind
        return PhonePocket.shared.mind
    }

    /// A turn still open when the background task ended: why it got no reply.
    private static func miss(_ reason: PocketWake.EndReason) -> PocketMiss {
        switch reason {
        case .finished: .noReply
        case .idle: .idle
        case .outOfTime: .outOfTime
        case .expired: .expired
        }
    }

    private func finishTurn(_ id: String, answered: Bool, taskEnd: PocketWake.EndReason? = nil, miss: PocketMiss? = nil) {
        guard let turn = open.removeValue(forKey: id) else { return }
        guard var current = day else { return }
        let c = conditions()
        var firstVoice: Double?
        if let word = turn.lastWordAt, let voice = turn.firstVoiceAt { firstVoice = max(0, (voice - word) * 1000) }
        // The engine made ready for the turn; without a mind, the iPhone's Foundation Models (answeredHere) or the Mac,
        // a Mac turn recorded as `none` (no engine on this phone answered it).
        let engine = PocketTurnStart(plan: turn.plan, ready: turn.ready).engine(answeredHere: turn.here)
        let serial = current.add(PocketTalkRecord(
            t: Date().timeIntervalSince1970 - current.startedAt, firstVoiceMs: firstVoice,
            locked: turn.locked, background: turn.background, relaunched: turn.relaunched, engine: engine,
            answered: answered, taskEnd: taskEnd ?? (turn.background ? .finished : nil), tokensPerSecond: nil,
            thermal: c.thermal, battery: c.battery, charging: c.charging, peakFootprintMB: Self.footprintMB()?.peak,
            miss: miss).with(screenMs: turn.screenMs, screenLate: turn.screenLate))
        recorded[id] = serial
        if recorded.count > 32, let oldest = recorded.min(by: { $0.value < $1.value })?.key { recorded[oldest] = nil }
        day = current
        sampleIfDue()
        save()
    }

    private func save() {
        guard let day, let data = try? JSONEncoder().encode(day) else { return }
        UserDefaults.standard.set(data, forKey: PocketDay.storageKey)
    }

    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    // MARK: - UI test seam (DEBUG, simulator only)

    /// `-AmikaUITestPocketTalk <seconds>`: that long after launch, a typed Watch turn is handed to the app the way
    /// PhoneConnectivityManager hands one over (paired-simulator WatchConnectivity does not work on the runner,
    /// F-ci-64). The test sends the app to the background first; the reply's chunks go through `sent` as usual.
    func injectTalkForUITest() {
        #if DEBUG && targetEnvironment(simulator)
        let arguments = ProcessInfo.processInfo.arguments
        guard let i = arguments.firstIndex(of: "-AmikaUITestPocketTalk"), i + 1 < arguments.count,
              let delay = Double(arguments[i + 1]) else { return }
        if day == nil { startDay() }
        // Stands in for iOS waking the app for a Watch message: without it the simulator suspends the app before the
        // turn arrives. It ends as soon as the turn is handed over; from then on only PocketWake's task holds the app.
        uiTestWake = UIApplication.shared.beginBackgroundTask(withName: "amika.pocket.uitest-wake") { @Sendable [weak self] in
            MainActor.assumeIsolated { self?.endUITestWake() }
        }
        Task { @MainActor in
            defer { self.endUITestWake() }
            try? await Task.sleep(for: .seconds(delay))
            let request = TextRequest(id: "pocket-ui-test", sessionId: "pocket-ui-test", text: "Made-up test turn.",
                                      timestamp: Date().timeIntervalSince1970, context: WatchContext())
            let message = WCMessage.textRequest(request)
            self.received(message)
            PhoneConnectivityManager.shared.onMessage?(message)
        }
        #endif
    }

    private var uiTestWake: UIBackgroundTaskIdentifier = .invalid

    private func endUITestWake() {
        guard uiTestWake != .invalid else { return }
        UIApplication.shared.endBackgroundTask(uiTestWake)
        uiTestWake = .invalid
    }

    /// The Lab screen's line for the UI test: tasks ended and how, and the last turn's record (no words).
    var uiTestLine: String {
        let ends = endedTasks.map(\.rawValue).joined(separator: ",")
        let last = day?.talks.last.map { "answered=\($0.answered) background=\($0.background)" } ?? "no talk"
        return "tasks ended: \(ends.isEmpty ? "none" : ends); open: \(task == .invalid ? 0 : 1); \(lastReply); \(last)"
    }
}

/// An expiring activity (ProcessInfo.performExpiringActivity) held from the moment a Watch Talk's message arrives,
/// off the main actor, until PhonePocket has begun the Talk's own background task (`end`). If iOS wants the time back
/// first, it is given back at once. At most 5 s either way.
final class PocketHandover: @unchecked Sendable {
    private let done = DispatchSemaphore(value: 0)

    init(reason: String) {
        ProcessInfo.processInfo.performExpiringActivity(withReason: reason) { @Sendable [done] expired in
            if expired {
                done.signal()  // iOS is about to suspend: let the waiting call below return now
                return
            }
            _ = done.wait(timeout: .now() + 5)
        }
    }

    func end() { done.signal() }
}

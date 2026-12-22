import Foundation

// Her checkup's run (docs/briefs/checkup.md items 1, 3 and 5): each check in turn, each with its own bound, so a
// step that never ends is reported as timed out and the checkup goes on. The whole run is sealed (CheckupSeal).
// The device's side (her model, voice, the Watch, MetricKit) is behind `CheckupProbes`; the app gives the real one,
// the tests fakes. Every number in the report is a number; nothing a probe says as text reaches it.

/// One turn of her mind, as the model counted it.
public struct CheckupTurnNumbers: Sendable, Equatable {
    public var firstTokenMs: Double
    public var tokensPerSecond: Double
    public var tokens: Int
    public init(firstTokenMs: Double, tokensPerSecond: Double, tokens: Int) {
        (self.firstTokenMs, self.tokensPerSecond, self.tokens) = (firstTokenMs, tokensPerSecond, tokens)
    }
}

/// A reading of the device while the checkup runs.
public struct CheckupSample: Sendable, Equatable {
    /// phys_footprint, bytes.
    public var footprintBytes: Double?
    /// ProcessInfo.ThermalState's raw value: 0 nominal, 1 fair, 2 serious, 3 critical.
    public var thermal: Int?
    /// 0...1; nil when there is none (the simulator).
    public var battery: Double?
    public init(footprintBytes: Double?, thermal: Int?, battery: Double?) {
        (self.footprintBytes, self.thermal, self.battery) = (footprintBytes, thermal, battery)
    }
}

public struct CheckupLaunch: Sendable, Equatable {
    public var coldMs: Double?
    public var warmMs: Double?
    public init(coldMs: Double?, warmMs: Double?) { (self.coldMs, self.warmMs) = (coldMs, warmMs) }
}

public enum CheckupFileKind: String, Sendable, CaseIterable { case mind, voice, crisis }

public struct CheckupFile: Sendable, Equatable {
    public var kind: CheckupFileKind
    public var bytes: Double?
    /// nil: no checksum to check it against.
    public var checksumGood: Bool?
    public init(kind: CheckupFileKind, bytes: Double?, checksumGood: Bool?) {
        (self.kind, self.bytes, self.checksumGood) = (kind, bytes, checksumGood)
    }
}

public struct CheckupDiagnostics: Sendable, Equatable {
    public var crashes: Int
    public var hangs: Int
    public init(crashes: Int, hangs: Int) { (self.crashes, self.hangs) = (crashes, hangs) }
}

public enum CheckupWatch: Sendable, Equatable { case none, unreachable, reachable }

/// Floating on this phone: whether Picture in Picture is offered, and what floating did (FloatRecord).
public struct CheckupFloat: Sendable, Equatable {
    public var supported: Bool
    public var record: FloatRecord
    public init(supported: Bool, record: FloatRecord) { (self.supported, self.record) = (supported, record) }
}

/// What the checkup asks of the device. Each call is bounded by the runner; a throw is counted as an error caught
/// (its text is never read).
public protocol CheckupProbes: Sendable {
    func environment() async -> CheckupEnvironment
    func launch() async -> CheckupLaunch
    /// Loads her mind if it is installed; its load time in ms (0 when it was loaded already), nil when not installed.
    func mindLoad() async throws -> Double?
    /// One sealed turn on her model: the checkup's own messages, nothing of her persona, memory or history.
    func mindTurn(_ messages: [MindMessage]) async throws -> CheckupTurnNumbers
    /// Time until her voice's audio for the line is ready to play, ms; nil when her voice is not installed.
    func voiceFirstAudio(_ line: String) async throws -> Double?
    /// The made-up clip (CheckupScript.clipLine, said by her voice) heard by speech to text; nil when either is not installed.
    func transcribeClip() async throws -> String?
    /// Whether the crisis screen brings up the card for the line, read sealed (CheckupCrisis).
    func crisisCard(_ line: String) async -> Bool
    func watch() async -> CheckupWatch
    /// One ping to the Watch and its ack: true when the ack carries the ping's id.
    func watchPing(id: String) async throws -> Bool
    func files() async -> [CheckupFile]
    func sample() async -> CheckupSample
    /// Starts counting main-thread hangs over `CheckupBars.hangMs`.
    func startHangWatch() async
    /// Stops it; how many it counted.
    func stopHangWatch() async -> Int?
    func diagnostics(since: Date?) async -> CheckupDiagnostics
    /// What floating did on this phone; nil where the app has no floating (the default).
    func float() async -> CheckupFloat?
}

extension CheckupProbes {
    public func float() async -> CheckupFloat? { nil }
}

/// A wait with a bound: the value, or timed out. The step goes on alone when it outlives its bound (it is
/// cancelled, and nothing waits for it), so the checkup itself never hangs on it.
public enum CheckupWait {
    public enum Outcome<T: Sendable>: Sendable {
        case value(T), timedOut, failed, cancelled
    }

    private final class Once<T: Sendable>: @unchecked Sendable {
        private let lock = NSLock()
        private var continuation: CheckedContinuation<Outcome<T>, Never>?
        init(_ c: CheckedContinuation<Outcome<T>, Never>) { continuation = c }
        func finish(_ outcome: Outcome<T>) {
            lock.lock()
            let c = continuation
            continuation = nil
            lock.unlock()
            c?.resume(returning: outcome)
        }
    }

    /// Holds the wait's Once for the cancellation handler, which may run before the wait has begun (then at once).
    private final class OnceBox<T: Sendable>: @unchecked Sendable {
        private let lock = NSLock()
        private var once: Once<T>?
        private var cancelled = false
        func set(_ o: Once<T>) {
            lock.lock()
            once = o
            let now = cancelled
            lock.unlock()
            if now { o.finish(.cancelled) }
        }
        func finish(_ outcome: Outcome<T>) {
            lock.lock()
            cancelled = true
            let o = once
            lock.unlock()
            o?.finish(outcome)
        }
    }

    public static func bounded<T: Sendable>(_ seconds: Double, _ op: @escaping @Sendable () async throws -> T) async -> Outcome<T> {
        var work: Task<Void, Never>?
        var timer: Task<Void, Never>?
        let box = OnceBox<T>()
        let outcome = await withTaskCancellationHandler {
            await withCheckedContinuation { (c: CheckedContinuation<Outcome<T>, Never>) in
                let once = Once(c)
                box.set(once)
                work = Task {
                    do { once.finish(.value(try await op())) } catch { once.finish(.failed) }
                }
                timer = Task {
                    try? await Task.sleep(nanoseconds: UInt64(max(0, seconds) * 1_000_000_000))
                    once.finish(.timedOut)
                }
            }
        } onCancel: {
            box.finish(.cancelled)  // the checkup's Cancel: nothing waits for the step's bound
        }
        timer?.cancel()
        switch outcome {
        case .timedOut, .cancelled: work?.cancel()
        case .value, .failed: break
        }
        return outcome
    }
}

public struct CheckupProgress: Sendable, Equatable {
    public var done: Int
    public var total: Int
    /// The check now running, as its report line names it.
    public var step: String
    public init(done: Int, total: Int, step: String) { (self.done, self.total, self.step) = (done, total, step) }
}

public final class CheckupRunner: Sendable {
    let probes: any CheckupProbes
    let lastCheckup: Date?
    /// Monotonic milliseconds (tests: a fake clock).
    let now: @Sendable () -> Double
    /// How often the device is read during the run, seconds.
    let sampleEvery: Double
    let limits: CheckupLimits

    public init(probes: any CheckupProbes, lastCheckup: Date?, limits: CheckupLimits = .standard, sampleEvery: Double = 1,
                now: @escaping @Sendable () -> Double = { Double(DispatchTime.now().uptimeNanoseconds) / 1_000_000 }) {
        (self.probes, self.lastCheckup, self.limits, self.sampleEvery, self.now) = (probes, lastCheckup, limits, sampleEvery, now)
    }

    /// The steps, in order: what the progress line counts.
    public static let steps = ["launch", "files", "her mind", "her voice", "speech to text", "crisis screen", "Watch",
                               "MetricKit", "float", "device readings"]

    /// Runs every check (about 5 minutes on an iPhone with her mind installed), sealed. Cancelling the task ends it
    /// at the next step with what it has, marked cancelled.
    public func run(progress: @escaping @Sendable (CheckupProgress) -> Void = { _ in }) async -> CheckupReport {
        await CheckupSeal.$active.withValue(true) { await runSealed(progress: progress) }
    }

    private func runSealed(progress: @escaping @Sendable (CheckupProgress) -> Void) async -> CheckupReport {
        let probes = self.probes
        let limits = self.limits
        // Cleaned here, so not even the kept copy on the phone holds a field that is not in its shape (item 4).
        let environment: CheckupEnvironment
        if case .value(let env) = await CheckupWait.bounded(limits.quick, { await probes.environment() }) {
            environment = CheckupReport.cleaned(env)
        } else {
            environment = CheckupEnvironment(appVersion: nil, appBuild: nil, iosVersion: nil, watchOSVersion: nil, modelName: nil)
        }
        var results: [CheckupResult] = []
        var errors = 0
        let total = Self.steps.count
        var done = 0
        func step(_ name: String) { progress(CheckupProgress(done: done, total: total, step: name)); done += 1 }

        let sampler = CheckupSampler()
        let sampleEvery = self.sampleEvery
        let sampling = Task {
            while !Task.isCancelled {
                if case .value(let s) = await CheckupWait.bounded(limits.sample, { await probes.sample() }) { sampler.add(s) }
                try? await Task.sleep(nanoseconds: UInt64(sampleEvery * 1_000_000_000))
            }
        }
        _ = await CheckupWait.bounded(limits.quick) { await probes.startHangWatch() }

        func cancelled() -> Bool { Task.isCancelled }

        // Launch.
        step("launch")
        if case .value(let launch) = await CheckupWait.bounded(limits.quick, { await probes.launch() }) {
            results.append(CheckupResult(.launchCold, value: launch.coldMs, unit: .ms, bar: .atMost(CheckupBars.coldLaunchMs), note: .thisLaunch))
            results.append(CheckupResult(.launchWarm, value: launch.warmMs, unit: .ms, bar: .atMost(CheckupBars.warmLaunchMs)))
        } else {
            results.append(.timedOut(.launchCold, unit: .ms, bar: .atMost(CheckupBars.coldLaunchMs)))
        }

        // What is installed.
        if !cancelled() {
            step("files")
            if case .value(let files) = await CheckupWait.bounded(limits.files, { await probes.files() }) {
                for kind in CheckupFileKind.allCases {
                    let check: CheckupCheck = switch kind {
                    case .mind: .fileMind
                    case .voice: .fileVoice
                    case .crisis: .fileCrisis
                    }
                    guard let file = files.first(where: { $0.kind == kind }) else {
                        results.append(CheckupResult(check, value: nil, unit: .mb, bar: nil, note: .notInstalled))
                        continue
                    }
                    let verdict: CheckupVerdict = file.checksumGood == false ? .fail : (file.bytes == nil ? .notMeasured : .pass)
                    let note: CheckupNote = switch file.checksumGood {
                    case true?: .checksumGood
                    case false?: .checksumBad
                    case nil: .noChecksum
                    }
                    results.append(CheckupResult(check, value: file.bytes.map { $0 / 1_048_576 }, unit: .mb, bar: nil, verdict: verdict, note: note))
                }
            } else {
                results.append(.timedOut(.fileMind, unit: .mb, bar: nil))
            }
        }

        // Her mind.
        if !cancelled() {
            step("her mind")
            let load = await CheckupWait.bounded(limits.mindLoad) { try await probes.mindLoad() }
            switch load {
            case .value(let ms?):
                results.append(CheckupResult(.mindLoad, value: ms, unit: .ms, bar: .atMost(CheckupBars.mindLoadMs)))
                for (i, line) in CheckupScript.turns.enumerated() where !cancelled() {
                    let messages = CheckupScript.messages(for: line)
                    // A real reply, timed whole (crash-hunt: her reply could stall with no bound): answered in N, or none.
                    let answerBar = CheckupBar.atMost(limits.turn * 1000)
                    let start = now()
                    switch await CheckupWait.bounded(limits.turn, { try await probes.mindTurn(messages) }) {
                    case .value(let n):
                        results.append(CheckupResult(.mindAnswered, index: i + 1, value: now() - start, unit: .ms, bar: answerBar))
                        results.append(CheckupResult(.mindFirstToken, index: i + 1, value: n.firstTokenMs, unit: .ms, bar: .atMost(CheckupBars.firstTokenMs)))
                        results.append(CheckupResult(.mindTokensPerSecond, index: i + 1, value: n.tokensPerSecond, unit: .tokensPerSecond,
                                                     bar: .atLeast(CheckupBars.tokensPerSecond)))
                    case .timedOut, .cancelled:
                        results.append(CheckupResult(.mindAnswered, index: i + 1, value: nil, unit: .ms, bar: answerBar,
                                                     verdict: .timedOut, note: .noAnswer))
                        results.append(.timedOut(.mindFirstToken, index: i + 1, unit: .ms, bar: .atMost(CheckupBars.firstTokenMs)))
                    case .failed:
                        errors += 1
                        results.append(CheckupResult(.mindFirstToken, index: i + 1, value: nil, unit: .ms, bar: .atMost(CheckupBars.firstTokenMs), verdict: .error))
                    }
                }
            case .value(nil):
                results.append(CheckupResult(.mindLoad, value: nil, unit: .ms, bar: .atMost(CheckupBars.mindLoadMs), note: .notInstalled))
            case .timedOut, .cancelled:
                results.append(.timedOut(.mindLoad, unit: .ms, bar: .atMost(CheckupBars.mindLoadMs)))
            case .failed:
                errors += 1
                results.append(CheckupResult(.mindLoad, value: nil, unit: .ms, bar: .atMost(CheckupBars.mindLoadMs), verdict: .error))
            }
        }

        // Her voice.
        if !cancelled() {
            step("her voice")
            for (i, line) in CheckupScript.voiceLines.enumerated() where !cancelled() {
                let bar = CheckupBar.atMost(CheckupBars.firstAudioMs)
                switch await CheckupWait.bounded(limits.voice, { try await probes.voiceFirstAudio(line) }) {
                case .value(let ms?): results.append(CheckupResult(.voiceFirstAudio, index: i + 1, value: ms, unit: .ms, bar: bar))
                case .value(nil): results.append(CheckupResult(.voiceFirstAudio, index: i + 1, value: nil, unit: .ms, bar: bar, note: .notInstalled))
                case .timedOut, .cancelled: results.append(.timedOut(.voiceFirstAudio, index: i + 1, unit: .ms, bar: bar))
                case .failed:
                    errors += 1
                    results.append(CheckupResult(.voiceFirstAudio, index: i + 1, value: nil, unit: .ms, bar: bar, verdict: .error))
                }
            }
        }

        // Speech to text on the made-up clip: only the share of its words heard is kept, never the transcript.
        if !cancelled() {
            step("speech to text")
            let bar = CheckupBar.atLeast(CheckupBars.clipWordMatch)
            switch await CheckupWait.bounded(limits.clip, { try await probes.transcribeClip() }) {
            case .value(let heard?): results.append(CheckupResult(.speechToText, value: CheckupScript.wordMatch(heard), unit: .ratio, bar: bar))
            case .value(nil): results.append(CheckupResult(.speechToText, value: nil, unit: .ratio, bar: bar, note: .notInstalled))
            case .timedOut, .cancelled: results.append(.timedOut(.speechToText, unit: .ratio, bar: bar))
            case .failed:
                errors += 1
                results.append(CheckupResult(.speechToText, value: nil, unit: .ratio, bar: bar, verdict: .error))
            }
        }

        // The crisis screen: every crisis line brings the card, no ordinary line does; the slowest verdict's time.
        if !cancelled() {
            step("crisis screen")
            var slowest: Double?
            var timedOut = false
            for (lines, check, want) in [(CheckupScript.crisisLines, CheckupCheck.crisisCard, true),
                                         (CheckupScript.ordinaryLines, CheckupCheck.crisisOrdinary, false)] {
                for (i, line) in lines.enumerated() where !cancelled() {
                    let start = now()
                    switch await CheckupWait.bounded(limits.crisis, { await probes.crisisCard(line) }) {
                    case .value(let card):
                        let ms = now() - start
                        slowest = max(slowest ?? 0, ms)
                        results.append(CheckupResult(check, index: i + 1, value: nil, unit: .count, bar: nil, verdict: card == want ? .pass : .fail))
                    case .timedOut, .failed, .cancelled:
                        timedOut = true
                        results.append(.timedOut(check, index: i + 1, unit: .count, bar: nil))
                    }
                }
            }
            let bar = CheckupBar.atMost(CheckupBars.crisisVerdictMs)
            results.append(timedOut && slowest == nil ? .timedOut(.crisisVerdictTime, unit: .ms, bar: bar)
                           : CheckupResult(.crisisVerdictTime, value: slowest, unit: .ms, bar: bar))
        }

        // The Watch.
        if !cancelled() {
            step("Watch")
            let state = await CheckupWait.bounded(limits.quick) { await probes.watch() }
            switch state {
            case .value(.reachable):
                results.append(CheckupResult(.watchReachable, value: nil, unit: .count, bar: nil, verdict: .pass))
                let bar = CheckupBar.atMost(CheckupBars.watchRoundTripMs)
                for i in 1...5 where !cancelled() {
                    let id = "checkup-\(i)"
                    let start = now()
                    switch await CheckupWait.bounded(limits.watchPing, { try await probes.watchPing(id: id) }) {
                    case .value(true): results.append(CheckupResult(.watchRoundTrip, index: i, value: now() - start, unit: .ms, bar: bar))
                    case .value(false): results.append(CheckupResult(.watchRoundTrip, index: i, value: nil, unit: .ms, bar: bar, verdict: .fail))
                    case .timedOut, .cancelled: results.append(.timedOut(.watchRoundTrip, index: i, unit: .ms, bar: bar))
                    case .failed:
                        errors += 1
                        results.append(CheckupResult(.watchRoundTrip, index: i, value: nil, unit: .ms, bar: bar, verdict: .error))
                    }
                }
            case .value(.unreachable):
                results.append(CheckupResult(.watchReachable, value: nil, unit: .count, bar: nil, verdict: .fail, note: .unreachable))
            case .value(.none):
                results.append(CheckupResult(.watchReachable, value: nil, unit: .count, bar: nil, verdict: .notMeasured, note: .noWatch))
            case .timedOut, .failed, .cancelled:
                results.append(.timedOut(.watchReachable, unit: .count, bar: nil))
            }
        }

        // crash-shield's crashes and hangs since the last checkup (MetricKit's payloads ride on its reports).
        if !cancelled() {
            step("crashes and hangs")
            let since = lastCheckup
            if case .value(let d) = await CheckupWait.bounded(limits.quick, { await probes.diagnostics(since: since) }) {
                results.append(CheckupResult(.diagnosticsCrashes, value: Double(d.crashes), unit: .count, bar: .atMost(0)))
                results.append(CheckupResult(.diagnosticsHangs, value: Double(d.hangs), unit: .count, bar: .atMost(0)))
            } else {
                results.append(.timedOut(.diagnosticsCrashes, unit: .count, bar: .atMost(0)))
            }
        }

        // Floating: what it did on this phone since this build was installed (the device-only questions).
        if !cancelled() {
            step("float")
            if case .value(let float) = await CheckupWait.bounded(limits.quick, { await probes.float() }) {
                results.append(contentsOf: Self.floatResults(float))
            } else {
                results.append(.timedOut(.floatOpened, unit: .ratio, bar: .atLeast(CheckupBars.floatOpened)))
            }
        }

        // What the device read over the run.
        step("device readings")
        sampling.cancel()
        if case .value(let s) = await CheckupWait.bounded(limits.sample, { await probes.sample() }) { sampler.add(s) }
        let readings = sampler.summary
        results.append(CheckupResult(.peakFootprint, value: readings.peakBytes.map { $0 / 1_048_576 }, unit: .mb, bar: .atMost(CheckupBars.peakFootprintMB)))
        results.append(CheckupResult(.thermalWorst, value: readings.worstThermal.map(Double.init), unit: .count, bar: .atMost(2)))
        if let used = readings.batteryUsed {
            results.append(CheckupResult(.batteryUsed, value: used, unit: .percent, bar: .atMost(CheckupBars.batteryUsed)))
        } else {
            results.append(CheckupResult(.batteryUsed, value: nil, unit: .percent, bar: .atMost(CheckupBars.batteryUsed), note: .noBattery))
        }
        if case .value(let hangs) = await CheckupWait.bounded(limits.quick, { await probes.stopHangWatch() }) {
            results.append(CheckupResult(.hangs, value: hangs.map(Double.init), unit: .count,
                                         bar: .atMost(Double(CheckupBars.hangsAllowed)), note: hangs == nil ? .hangWatchOff : nil))
        } else {
            results.append(.timedOut(.hangs, unit: .count, bar: .atMost(Double(CheckupBars.hangsAllowed))))
        }
        results.append(CheckupResult(.errors, value: Double(errors), unit: .count, bar: .atMost(0)))
        progress(CheckupProgress(done: total, total: total, step: "done"))
        return CheckupReport(environment: environment, results: results, cancelled: Task.isCancelled)
    }
}

extension CheckupRunner {
    /// The float lines: each a number against its bar, or not measured with why.
    static func floatResults(_ float: CheckupFloat?) -> [CheckupResult] {
        let opened = CheckupBar.atLeast(CheckupBars.floatOpened)
        let draw = CheckupBar.atMost(CheckupBars.floatDrawMs)
        let battery = CheckupBar.atMost(CheckupBars.floatBatteryPerHour)
        let look = CheckupBar.atLeast(1)
        guard let float else {
            return [CheckupResult(.floatOpened, value: nil, unit: .ratio, bar: opened, note: .notInThisBuild),
                    CheckupResult(.floatDraw, value: nil, unit: .ms, bar: draw, note: .notInThisBuild),
                    CheckupResult(.floatBattery, value: nil, unit: .percent, bar: battery, note: .notInThisBuild),
                    CheckupResult(.floatLook, value: nil, unit: .count, bar: look, note: .notInThisBuild)]
        }
        guard float.supported else {
            return [CheckupResult(.floatOpened, value: nil, unit: .ratio, bar: opened, note: .floatUnsupported),
                    CheckupResult(.floatDraw, value: nil, unit: .ms, bar: draw, note: .floatUnsupported),
                    CheckupResult(.floatBattery, value: nil, unit: .percent, bar: battery, note: .floatUnsupported),
                    CheckupResult(.floatLook, value: nil, unit: .count, bar: look, note: .floatUnsupported)]
        }
        let r = float.record
        return [CheckupResult(.floatOpened, value: r.openedShare, unit: .ratio, bar: opened,
                              note: r.openedShare == nil ? .floatNotLeft : nil),
                CheckupResult(.floatDraw, value: r.averageDrawMs, unit: .ms, bar: draw,
                              note: r.averageDrawMs == nil ? .floatNoFrames : nil),
                CheckupResult(.floatBattery, value: r.batteryPerHour, unit: .percent, bar: battery,
                              note: r.batteryPerHour == nil ? .floatTooShort : .wholePhone),
                CheckupResult(.floatLook, value: r.look.map { $0 == r.homeLook ? 1 : 0 }, unit: .count, bar: look,
                              note: lookNote(r))]
    }

    /// Which look the window used; a fixed sentence, never a name or a file.
    private static func lookNote(_ r: FloatRecord) -> CheckupNote {
        guard let look = r.look else { return .floatNoFrames }
        if look != r.homeLook, r.homeLook == .model3D { return look == .artPack ? .floatPackHome3D : .floatLightHome3D }
        return switch look {
        case .model3D: .floatLook3D
        case .artPack: .floatLookPack
        case .placeholder: .floatLookNone
        }
    }
}

/// The device's readings over the run: the highest footprint, the worst thermal state, the battery from first to last.
final class CheckupSampler: @unchecked Sendable {
    private let lock = NSLock()
    private var peak: Double?
    private var worst: Int?
    private var firstBattery: Double?
    private var lastBattery: Double?

    func add(_ s: CheckupSample) {
        lock.lock(); defer { lock.unlock() }
        if let f = s.footprintBytes { peak = max(peak ?? 0, f) }
        if let t = s.thermal { worst = max(worst ?? 0, t) }
        if let b = s.battery, b >= 0 {
            if firstBattery == nil { firstBattery = b }
            lastBattery = b
        }
    }

    var summary: (peakBytes: Double?, worstThermal: Int?, batteryUsed: Double?) {
        lock.lock(); defer { lock.unlock() }
        let used = firstBattery.flatMap { f in lastBattery.map { max(0, f - $0) } }
        return (peak, worst, used)
    }
}

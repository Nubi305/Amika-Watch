// crash-hunt (docs/briefs/crash-hunt.md): the Release probe's switches, on the iOS Simulator only. A device build (every
// TestFlight and App Store build) compiles none of it: `active` is false there and `mind` is nil, whatever is passed.
// - `-AmikaProbeRealTurn` (with -AmikaUITest): a typed turn goes through the real path (her own mind, Lite, the Mac's
//   path, her voice), not the UI tests' seeded stream, so ReleaseProbeUITests runs what the person's iPhone runs.
// - `-AmikaProbeMind <path> <sha256>`: a real GGUF on the runner placed where her downloaded mind goes, checked
//   against the SHA-256 given, and then ready as a finished download is.
// Written on Linux; compiled and run by Compile's release-probe job (macOS).
import AmikaCore
import CryptoKit
import Darwin
import Foundation
import os

enum ReleaseProbe {
    #if targetEnvironment(simulator)
    static let active: Bool = ProcessInfo.processInfo.arguments.contains("-AmikaProbeRealTurn")

    /// The probe's mind file and its SHA-256, when the launch names them.
    static let mind: (path: String, sha256: String)? = {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-AmikaProbeMind"), i + 2 < args.count else { return nil }
        return (args[i + 1], args[i + 2].lowercased())
    }()

    /// The lead's freeze-root proof D, one per run of case `mind`: her pet is never published (`-AmikaProbeNoPet`), or
    /// she never speaks (`-AmikaProbeNoVoice`). (`-AmikaProbeNoPoll` is the UI test's own: it looks at the app rarely.)
    static let noPet: Bool = active && ProcessInfo.processInfo.arguments.contains("-AmikaProbeNoPet")
    static let noVoice: Bool = active && ProcessInfo.processInfo.arguments.contains("-AmikaProbeNoVoice")
    #else
    static let active = false
    static let mind: (path: String, sha256: String)? = nil
    static let noPet = false
    static let noVoice = false
    #endif

    /// Proof C: ChatView's body counts itself here (each main-gap window logs how many times it ran). One read on a
    /// device build.
    static func chatBody() {
        #if targetEnvironment(simulator)
        guard active else { return }
        bodies.add()
        #endif
    }

    /// crash-hunt stall step 1: with the probe on, her turn's stages (TurnStages: a stage, seconds, a count; never
    /// words) go to the unified log under amika.phone / stage, which Compile's release-probe job prints. A device build
    /// compiles none of it.
    static func startStageLog() {
        #if targetEnvironment(simulator)
        guard active else { return }
        let log = Logger(subsystem: "amika.phone", category: "stage")
        TurnStages.sink = { line in log.notice("\(line, privacy: .public)") }
        let args = ProcessInfo.processInfo.arguments
        let name = args.firstIndex(of: "-AmikaProbeCase").flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil } ?? "?"
        log.notice("STAGE launch case=\(name, privacy: .public) mind=\(mind != nil) nopet=\(noPet) novoice=\(noVoice)")
        mainPort = mach_thread_self()  // startStageLog runs on the main thread, at launch
        mainBeat(log)
        mainGap(log)
        mainLate(log)
        #endif
    }

    #if targetEnvironment(simulator)
    /// Slow or stalled (the lead's step 1): every 2 s a timer off the main thread asks the main thread to answer and
    /// logs how long it took when that is over 0.25 s, and a beat every 20 s. A main thread starved by her body's
    /// animation shows as lag; a reply waiting on her engine shows as no lag and no tokens.
    private static func mainBeat(_ log: Logger) {
        // The highest priority, as `mainLate`: at the default one, on a runner whose processors her engine holds, the
        // probe's own thread could be parked halfway through handing its block to the main queue.
        let queue = DispatchQueue(label: "amika.probe.beat", qos: .userInteractive)
        let timer = DispatchSource.makeTimerSource(queue: queue)
        let beats = Counter()
        timer.schedule(deadline: .now() + 2, repeating: 2)
        timer.setEventHandler {
            let asked = ProcessInfo.processInfo.systemUptime
            let n = beats.next()
            DispatchQueue.main.async {
                let lag = ProcessInfo.processInfo.systemUptime - asked
                if lag > 0.25 || n % 10 == 0 {
                    log.notice("STAGE main-beat n=\(n) lag=\(String(format: "%.3f", lag), privacy: .public)")
                }
            }
        }
        timer.resume()
        beatTimer = timer
    }

    /// The lead's bar for the thread cap (crash-hunt): a 100 ms heartbeat on the main thread itself. Each beat notes
    /// the time since the last; every 5 s it logs the window's longest gap ("STAGE main-gap max=... beats=..."), so the
    /// gaps while her mind runs are read against the mind-request and mind-done stages. Bar: under 1 s.
    private static func mainGap(_ log: Logger) {
        let timer = DispatchSource.makeTimerSource(queue: .main)
        let gaps = Gaps(now: ProcessInfo.processInfo.systemUptime)
        timer.schedule(deadline: .now() + 0.1, repeating: 0.1, leeway: .milliseconds(5))
        timer.setEventHandler {
            let now = ProcessInfo.processInfo.systemUptime
            let cpu = threadStat(mainPort)?.cpu ?? 0
            lastBeat.set(now: now, cpu: cpu)
            if let window = gaps.beat(now: now, cpu: cpu) {
                log.notice("STAGE main-gap max=\(String(format: "%.3f", window.max), privacy: .public) beats=\(window.beats) cpu=\(String(format: "%.3f", window.cpu), privacy: .public) body=\(bodies.take())")
            }
        }
        timer.resume()
        gapTimer = timer
    }

    nonisolated(unsafe) private static var gapTimer: DispatchSourceTimer?

    /// The heartbeat's window, read and moved on the main queue only.
    private final class Gaps: @unchecked Sendable {
        private var last: Double
        private var windowStart: Double
        private var windowCPU: Double?
        private var max = 0.0
        private var beats = 0
        init(now: Double) { (last, windowStart) = (now, now) }
        /// Notes one beat; every 5 s, the window that ended (its longest gap, beats, and the main thread's CPU
        /// seconds in it), and a new one begins.
        func beat(now: Double, cpu: Double) -> (max: Double, beats: Int, cpu: Double)? {
            if windowCPU == nil { windowCPU = cpu }
            max = Swift.max(max, now - last)
            last = now
            beats += 1
            guard now - windowStart >= 5 else { return nil }
            let used = cpu - (windowCPU ?? cpu)
            defer { (windowStart, max, beats, windowCPU) = (now, 0, 0, cpu) }
            return (max, beats, used)
        }
    }

    // MARK: - the lead's freeze-root proofs A and B

    /// The main thread's Mach port, taken on it at launch; read off main by `mainLate`.
    nonisolated(unsafe) private static var mainPort: thread_act_t = 0
    private static let lastBeat = Beat()
    private static let bodies = Tally()

    /// A: while the main thread has not beaten for 1, 2, 4, 8, 16, 32 s, a thread of its own logs
    /// `STAGE main-late age=<n> cpu=<s> state=<s> loop=<s> mode=<s>` (compile.yml samples the app on `age=1`). B: every 250 ms of a stall
    /// it reads the main thread's run state; when the main thread beats again it logs
    /// `STAGE main-stall s=<s> cpu=<s> running=<n> waiting=<n> other=<n>`: CPU used and mostly running is starved or
    /// busy; little CPU and mostly waiting is blocked (a lock, a semaphore, a synchronous call).
    private static func mainLate(_ log: Logger) {
        let timer = DispatchSource.makeTimerSource(queue: DispatchQueue(label: "amika.probe.late", qos: .userInteractive))
        let stall = Stall()
        timer.schedule(deadline: .now() + 1, repeating: 0.25, leeway: .milliseconds(20))
        timer.setEventHandler {
            let (beatAt, beatCPU) = lastBeat.read()
            let age = ProcessInfo.processInfo.systemUptime - beatAt
            let stat = threadStat(mainPort)
            if let ended = stall.tick(beatAt: beatAt, age: age, state: stat?.state) {
                let cpu = (stat?.cpu ?? beatCPU) - ended.cpuAtStart
                log.notice("STAGE main-stall s=\(String(format: "%.2f", ended.seconds), privacy: .public) cpu=\(String(format: "%.2f", cpu), privacy: .public) running=\(ended.running) waiting=\(ended.waiting) other=\(ended.other)")
            }
            if let level = stall.crossed(age: age, cpu: beatCPU) {
                let used = (stat?.cpu ?? beatCPU) - beatCPU
                log.notice("STAGE main-late age=\(level) cpu=\(String(format: "%.2f", used), privacy: .public) state=\(stateName(stat?.state), privacy: .public) \(mainLoop(), privacy: .public)")
                if level == askLoopAt { askLoop(log) }
            }
        }
        timer.resume()
        lateTimer = timer
    }

    nonisolated(unsafe) private static var lateTimer: DispatchSourceTimer?

    /// Seconds late at which the main run loop is asked directly: past the 3 s bar, so the ask, which wakes the main
    /// thread, can never turn a window's FAIL into a PASS.
    private static let askLoopAt = 4

    /// Compile 50960220952: in its stalls main was asleep in its run loop while blocks for the main queue piled up, then
    /// all ran in one millisecond. This asks the loop itself, past the main queue: `STAGE main-loop-answered s=<s>`
    /// soon after `main-late age=4` with the beats still missing says main was free and its queue was never handed over
    /// (nothing of the app's held it); an answer only with the beats says main itself could not run.
    private static func askLoop(_ log: Logger) {
        let main: CFRunLoop = CFRunLoopGetMain()
        let asked = ProcessInfo.processInfo.systemUptime
        CFRunLoopPerformBlock(main, CFRunLoopMode.commonModes.rawValue) { @Sendable in
            let took = ProcessInfo.processInfo.systemUptime - asked
            log.notice("STAGE main-loop-answered s=\(String(format: "%.3f", took), privacy: .public)")
        }
        CFRunLoopWakeUp(main)
    }

    /// What a waiting main thread waits in: `loop=asleep` is its run loop with nothing it was woken for (a beat that
    /// did not reach it, not code that holds it), `loop=awake` is a wait inside a call made on it (a lock, another
    /// process). `mode` is the run loop's mode, whose sources and timers are the only ones served.
    private static func mainLoop() -> String {
        let main: CFRunLoop = CFRunLoopGetMain()
        let current: CFRunLoopMode? = CFRunLoopCopyCurrentMode(main)
        var mode = "none"
        if let current { mode = current.rawValue as String }
        return "loop=\(CFRunLoopIsWaiting(main) ? "asleep" : "awake") mode=\(mode)"
    }

    /// The main thread's CPU seconds so far and its run state (TH_STATE_*), or nil.
    private static func threadStat(_ port: thread_act_t) -> (cpu: Double, state: Int32)? {
        guard port != 0 else { return nil }
        var info = thread_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<thread_basic_info_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { thread_info(port, thread_flavor_t(THREAD_BASIC_INFO), $0, &count) }
        }
        guard result == KERN_SUCCESS else { return nil }
        let cpu = Double(info.user_time.seconds) + Double(info.user_time.microseconds) / 1e6
            + Double(info.system_time.seconds) + Double(info.system_time.microseconds) / 1e6
        return (cpu, info.run_state)
    }

    private static func stateName(_ state: Int32?) -> String {
        switch state {
        case .some(TH_STATE_RUNNING): "running"
        case .some(TH_STATE_WAITING): "waiting"
        case .some(TH_STATE_UNINTERRUPTIBLE): "uninterruptible"
        case .some(TH_STATE_STOPPED): "stopped"
        case .some(TH_STATE_HALTED): "halted"
        default: "unknown"
        }
    }

    /// The main thread's last beat: its time and its CPU seconds then (written on main, read by `mainLate`).
    private final class Beat: @unchecked Sendable {
        private let lock = NSLock()
        private var at = ProcessInfo.processInfo.systemUptime
        private var cpu = 0.0
        func set(now: Double, cpu: Double) { lock.withLock { (at, self.cpu) = (now, cpu) } }
        func read() -> (at: Double, cpu: Double) { lock.withLock { (at, cpu) } }
    }

    /// One stall at a time, on `mainLate`'s queue only: the levels logged and the run states seen.
    private final class Stall: @unchecked Sendable {
        private var beatAt = -1.0
        private var level = 0
        private var startCPU = 0.0
        private var seen = (running: 0, waiting: 0, other: 0)
        private static let levels = [1, 2, 4, 8, 16, 32]

        /// The stall that ended (the main thread beat again after one of 1 s or more), if any; counts `state` while late.
        func tick(beatAt now: Double, age: Double, state: Int32?) -> (seconds: Double, cpuAtStart: Double, running: Int, waiting: Int, other: Int)? {
            var ended: (Double, Double, Int, Int, Int)?
            if now != beatAt {
                if level > 0 { ended = (now - beatAt, startCPU, seen.running, seen.waiting, seen.other) }
                (beatAt, level, seen) = (now, 0, (0, 0, 0))
            }
            if age >= 1 {
                switch state {
                case .some(TH_STATE_RUNNING): seen.running += 1
                case .some(TH_STATE_WAITING): seen.waiting += 1
                default: seen.other += 1
                }
            }
            return ended.map { (seconds: $0.0, cpuAtStart: $0.1, running: $0.2, waiting: $0.3, other: $0.4) }
        }

        /// The next level this stall crossed, once each.
        func crossed(age: Double, cpu: Double) -> Int? {
            guard level < Self.levels.count, age >= Double(Self.levels[level]) else { return nil }
            if level == 0 { startCPU = cpu }
            level += 1
            return Self.levels[level - 1]
        }
    }

    /// ChatView's bodies since the last main-gap window (proof C).
    private final class Tally: @unchecked Sendable {
        private let lock = NSLock()
        private var n = 0
        func add() { lock.withLock { n += 1 } }
        func take() -> Int { lock.withLock { defer { n = 0 }; return n } }
    }

    /// Kept for the life of the app (a released timer source stops).
    nonisolated(unsafe) private static var beatTimer: DispatchSourceTimer?

    /// The beat's count, read and moved on the beat's own queue only.
    private final class Counter: @unchecked Sendable {
        private var n = 0
        func next() -> Int { n += 1; return n }
    }
    #endif

    /// The seeded UI-test shortcuts are skipped when the probe asks for the real path.
    static func seededTurn(_ arguments: [String] = ProcessInfo.processInfo.arguments) -> Bool {
        arguments.contains("-AmikaUITest") && !active
    }

    /// Where the probe's mind goes, beside a real download's file.
    static let mindLocal = "mind/probe.gguf"

    /// Copies the probe's file where her mind goes and checks it. True when it is there with the SHA-256 given.
    static func placeMind(in directory: URL) -> PhoneModelEntry? {
        guard let mind else { return nil }
        let fm = FileManager.default
        let target = directory.appendingPathComponent(mindLocal)
        do {
            try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            if fm.fileExists(atPath: target.path) { try fm.removeItem(at: target) }
            try fm.copyItem(at: URL(fileURLWithPath: mind.path), to: target)
            let data = try Data(contentsOf: target, options: .mappedIfSafe)
            let sha = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            guard sha == mind.sha256 else { return nil }
            return PhoneModelEntry(
                id: PhoneModelEntry.mindID, name: "Probe mind", role: "mind", version: "probe", licence: "MIT",
                licenceURL: "https://huggingface.co/ggml-org/models", delivery: .downloaded,
                files: [PhoneModelFile(local: mindLocal, url: "https://huggingface.co/ggml-org/models/probe.gguf",
                                       sha256: sha, size: data.count)])
        } catch {
            return nil
        }
    }
}

// crash-hunt (docs/briefs/crash-hunt.md): the Release probe's switches, on the iOS Simulator only. A device build (every
// TestFlight and App Store build) compiles none of it: `active` is false there and `mind` is nil, whatever is passed.
// - `-AmikaProbeRealTurn` (with -AmikaUITest): a typed turn goes through the real path (her own mind, Lite, the Mac's
//   path, her voice), not the UI tests' seeded stream, so ReleaseProbeUITests runs what the person's iPhone runs.
// - `-AmikaProbeMind <path> <sha256>`: a real GGUF on the runner placed where her downloaded mind goes, checked
//   against the SHA-256 given, and then ready as a finished download is.
// Written on Linux; compiled and run by Compile's release-probe job (macOS).
import AmikaCore
import CryptoKit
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
    #else
    static let active = false
    static let mind: (path: String, sha256: String)? = nil
    #endif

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
        log.notice("STAGE launch case=\(name, privacy: .public) mind=\(mind != nil)")
        mainBeat(log)
        mainGap(log)
        #endif
    }

    #if targetEnvironment(simulator)
    /// Slow or stalled (the lead's step 1): every 2 s a timer off the main thread asks the main thread to answer and
    /// logs how long it took when that is over 0.25 s, and a beat every 20 s. A main thread starved by her body's
    /// animation shows as lag; a reply waiting on her engine shows as no lag and no tokens.
    private static func mainBeat(_ log: Logger) {
        let queue = DispatchQueue(label: "amika.probe.beat")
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
            if let window = gaps.beat(now: ProcessInfo.processInfo.systemUptime) {
                log.notice("STAGE main-gap max=\(String(format: "%.3f", window.max), privacy: .public) beats=\(window.beats)")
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
        private var max = 0.0
        private var beats = 0
        init(now: Double) { (last, windowStart) = (now, now) }
        /// Notes one beat; every 5 s, the window that ended (its longest gap and beats), and a new one begins.
        func beat(now: Double) -> (max: Double, beats: Int)? {
            max = Swift.max(max, now - last)
            last = now
            beats += 1
            guard now - windowStart >= 5 else { return nil }
            defer { (windowStart, max, beats) = (now, 0, 0) }
            return (max, beats)
        }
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

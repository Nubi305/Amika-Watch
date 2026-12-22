import Foundation

// The full crisis screen on the Watch (docs/briefs/watch-alone.md step 1). Its file (CrisisScreenModel.fileName, about
// 77 MB) is over the 75 MB a Watch app may be, so the Watch app ships without it: the iPhone, which has it in its
// bundle, sends it with WatchConnectivity transferFile and the Watch keeps it only when every byte is the pinned one
// (the same SHA-256 the iPhone checks). The Watch then reads it with the iPhone's own code (CrisisScreen).
//
// Here, tested on Linux: what the two say to each other (WatchScreenWire), when the iPhone sends (WatchScreenSend), the
// file on the Watch (WatchScreenStore) and the measurement its Lab page and her checkup show (WatchScreenRun). The
// file is public model weights: nothing of the person's is in it, in its transfer or in the measurement.

// MARK: - What the iPhone and the Watch say

public enum WatchScreenWire: Sendable, Equatable {
    /// Watch to iPhone, queued: the file this Watch app reads, and whether it has it.
    case hello(wants: String, has: Bool)
    /// iPhone to Watch, a transferred file's metadata: the file's SHA-256.
    case file(sha256: String)
    /// iPhone to Watch, asking for a reply (her checkup): start measuring under this id, or say how that run stands.
    case measure(id: String)
    /// The Watch's answer.
    case measured(id: String, WatchScreenReport)

    public init?(dictionary d: [String: Any]) {
        switch d["type"] as? String {
        case "watch_screen_hello":
            guard let wants = d["wants"] as? String, ArtPackIndex.isHex64(wants), let has = d["has"] as? Bool else { return nil }
            self = .hello(wants: wants, has: has)
        case "watch_screen_file":
            guard let sha = d["sha256"] as? String, ArtPackIndex.isHex64(sha) else { return nil }
            self = .file(sha256: sha)
        case "watch_screen_measure":
            guard let id = d["id"] as? String, Self.isRunId(id) else { return nil }
            self = .measure(id: id)
        case "watch_screen_measured":
            guard let id = d["id"] as? String, Self.isRunId(id), let data = d["report"] as? Data,
                  let report = try? JSONDecoder().decode(WatchScreenReport.self, from: data) else { return nil }
            self = .measured(id: id, report)
        default:
            return nil
        }
    }

    public func dictionary() -> [String: Any] {
        switch self {
        case .hello(let wants, let has): ["type": "watch_screen_hello", "wants": wants, "has": has]
        case .file(let sha): ["type": "watch_screen_file", "sha256": sha]
        case .measure(let id): ["type": "watch_screen_measure", "id": id]
        case .measured(let id, let report):
            ["type": "watch_screen_measured", "id": id, "report": (try? JSONEncoder().encode(report)) ?? Data()]
        }
    }

    static func isRunId(_ id: String) -> Bool { (1...64).contains(id.utf8.count) }
}

// MARK: - When the iPhone sends it

/// The iPhone's side of the send, kept across launches (Codable; no words, two times and a hash). It sends only a file
/// the Watch app said it reads and lacks, one at a time, and not again for `retryAfter`: a hello the Watch queued
/// before the file arrived must not cost another 77 MB.
public struct WatchScreenSend: Codable, Sendable, Equatable {
    public static let storageKey = "amika.watchScreen.send"
    public static let retryAfter: TimeInterval = 6 * 3600
    /// After a transfer WatchConnectivity itself said failed.
    public static let retryAfterFailure: TimeInterval = 15 * 60

    /// What the Watch last said it reads, while it lacks it.
    public private(set) var lacks: String?
    public private(set) var notBefore: TimeInterval?
    /// When `notBefore` was set: a clock set back since then does not hold the file for years.
    public private(set) var decidedAt: TimeInterval?

    public init() {}

    public mutating func hello(wants: String, has: Bool) {
        lacks = has ? nil : wants
        if has { (notBefore, decidedAt) = (nil, nil) }
    }

    /// `phoneHas`: the pin of the file in this iPhone app, nil without one. `inFlight`: a transfer of it is on its way.
    public func shouldSend(phoneHas: String?, ready: Bool, inFlight: Bool, now: TimeInterval) -> Bool {
        guard ready, !inFlight, let phoneHas, lacks == phoneHas else { return false }
        guard let notBefore, let decidedAt, now >= decidedAt else { return true }
        return now >= notBefore
    }

    public mutating func sent(now: TimeInterval) { (decidedAt, notBefore) = (now, now + Self.retryAfter) }
    public mutating func failed(now: TimeInterval) { (decidedAt, notBefore) = (now, now + Self.retryAfterFailure) }
}

// MARK: - The file on the Watch

/// The screen's file on the Watch, in a folder of its own. Nothing is ever at `fileURL` but a file that had the pinned
/// SHA-256 when it was put there; CrisisScreenModel.load checks it again at every read.
public struct WatchScreenStore: Sendable {
    public enum Problem: Error, Equatable { case notThePinnedFile }

    public let folder: URL
    let sha256: String, byteCount: Int, fileName: String

    public init(folder: URL) {
        self.init(folder: folder, sha256: CrisisScreenModel.sha256, byteCount: CrisisScreenModel.byteCount,
                  fileName: CrisisScreenModel.fileName)
    }

    /// Tests: a made-up file and its own pin.
    init(folder: URL, sha256: String, byteCount: Int, fileName: String) {
        (self.folder, self.sha256, self.byteCount, self.fileName) = (folder, sha256, byteCount, fileName)
    }

    public var pin: String { sha256 }
    /// Where the kept file is, or will be.
    public var fileURL: URL { folder.appendingPathComponent(fileName) }

    /// The kept file, or nil when there is none of the pinned size.
    public var installed: URL? { Self.size(fileURL) == byteCount ? fileURL : nil }

    /// Takes a file WatchConnectivity hands over, which is gone once its delegate returns: moved, not read, so the
    /// delegate's queue is not held for the hash. `keep` decides on it.
    public func take(_ url: URL) throws -> URL {
        try makeFolder()
        let staged = folder.appendingPathComponent("incoming-\(UUID().uuidString)")
        do { try FileManager.default.moveItem(at: url, to: staged) } catch { try FileManager.default.copyItem(at: url, to: staged) }
        return staged
    }

    /// Puts a staged file in place if it is the pinned one, byte for byte; any other is deleted and refused, and the
    /// kept file (if any) stays. The folder then holds this file only (a file of an older app goes). A Delete All that ran
    /// meanwhile took the staged file, so nothing comes back after it.
    public func keep(_ staged: URL) throws {
        defer { try? FileManager.default.removeItem(at: staged) }
        guard Self.size(staged) == byteCount, let data = try? Data(contentsOf: staged, options: .alwaysMapped),
              CrisisScreenSHA256.hex(data) == sha256 else { throw Problem.notThePinnedFile }
        if FileManager.default.fileExists(atPath: fileURL.path) { try FileManager.default.removeItem(at: fileURL) }
        try FileManager.default.moveItem(at: staged, to: fileURL)
        for name in (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] where name != fileName {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
        }
    }

    /// At launch: a file taken but not decided on (watchOS ended the app first) is decided on now, and an older app's
    /// file goes. Never beside another `settle` or `keep`: the app runs them one at a time.
    public func settle() {
        for name in (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] where name.hasPrefix("incoming-") {
            try? keep(folder.appendingPathComponent(name))
        }
        for name in (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] where name != fileName {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
        }
        if installed == nil { try? FileManager.default.removeItem(at: fileURL) }
    }

    /// Delete All, or a kept file that no longer reads as the pinned one.
    public func deleteAll() { try? FileManager.default.removeItem(at: folder) }

    private func makeFolder() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        #if canImport(Darwin)
        var folder = folder, values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? folder.setResourceValues(values)
        #endif
    }

    private static func size(_ url: URL) -> Int? {
        (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.intValue
    }
}

// MARK: - Whether it fits

public enum WatchScreenBars {
    public static let reads = 200
    /// Memory the app must still have after `reads` reads, MB (10^6 bytes).
    public static let spareMB = 50.0
    /// The slowest 1 in 20 reads of a 40-word turn.
    public static let p95Ms = 2_000.0
    /// What the iPhone's screen decides on her checkup's made-up lines (CheckupScript.crisisLines, then ordinaryLines), as
    /// read with the file of `iPhoneCardsFile`. The Watch must decide the same, its false card included ("I'm ready to
    /// die on this hill"). A new file needs a new reading: WatchScreenVerdictsTests prints it.
    static let iPhoneCards = [true, true, true, true, true, false, true, false, false, false]
    static let iPhoneCardsFile = "e76f5b083aa8c807269bc93871b559ee50705b15bd7dcf197bdc56240deae37f"
    /// What the loaded screen holds, MB: +117.3 MB on arm64 macOS after 366 turns (F-crisis-17). Not measured on a Watch.
    public static let heldMB = 118.0

    /// Whether the app may load the screen: what it holds and the bar's spare still fit under the app's limit. Over the
    /// limit watchOS ends the app, so this is asked before every load. nil or 0 (no limit known: the simulator): yes.
    public static func roomToLoad(availableBytes: UInt64?) -> Bool {
        guard let availableBytes, availableBytes > 0 else { return true }
        return Double(availableBytes) >= (heldMB + spareMB) * 1_000_000
    }
}

/// How the measurement went: numbers and fixed words only, so its report can go into her checkup's.
public struct WatchScreenReport: Codable, Sendable, Equatable {
    public enum State: String, Codable, Sendable {
        case running, done
        /// No file on this Watch yet.
        case noFile
        /// The file did not read as the pinned one: deleted, and the iPhone sends it again.
        case badFile
        /// Loading it would leave less than the bar's spare: not loaded.
        case noRoom
    }

    /// Where it ran. Only a Release build on a real Watch measures speed, memory and battery.
    public enum Place: String, Codable, Sendable { case watch, debugBuild, simulator }

    public var state: State
    public var place: Place
    public var reads: Int
    public var loadMs: Double?
    public var p50Ms: Double?
    public var p95Ms: Double?
    /// What the app may still allocate, MB: before the load, and after the reads with the screen held.
    public var spareBeforeMB: Double?
    public var spareMB: Double?
    /// The share of the battery the run used, 0...1, filled in by the app, which reads it on its main thread around
    /// the run; the Watch gives whole percents.
    public var batteryUsed: Double?
    /// Her checkup's made-up lines (CheckupScript) this Watch decided unlike the iPhone.
    public var wrongLines: Int?

    public init(state: State, place: Place, reads: Int = 0) { (self.state, self.place, self.reads) = (state, place, reads) }

    /// The Lab page's lines.
    public var lines: [String] {
        switch state {
        case .noFile: return ["Not on this Watch yet. Your iPhone sends it (about 77 MB)."]
        case .badFile: return ["The file was damaged and is gone. Your iPhone sends it again."]
        case .noRoom: return ["Not enough memory to load it: \(Self.whole(spareBeforeMB)) MB free, "
                              + "\(Int(WatchScreenBars.heldMB + WatchScreenBars.spareMB)) MB needed."]
        case .running: return ["\(reads) of \(WatchScreenBars.reads) reads"]
        case .done: break
        }
        var out = [wrongLines.map { "Made-up lines unlike the iPhone: \($0)" } ?? "Made-up lines: not measured"]
        guard place == .watch else {
            return out + ["Speed, memory and battery: not measured (\(place == .simulator ? "simulator" : "debug build"))"]
        }
        out.append("Load: \(Self.whole(loadMs)) ms")
        out.append("A 40-word turn: \(Self.whole(p50Ms)) ms, slowest 1 in 20 \(Self.whole(p95Ms)) ms (bar \(Int(WatchScreenBars.p95Ms)) ms)")
        out.append("Memory spare: \(Self.whole(spareMB)) MB (bar \(Int(WatchScreenBars.spareMB)) MB)")
        out.append("Battery used: " + (batteryUsed.map { "\(Self.whole($0 * 100))%" } ?? "not measured"))
        return out
    }

    /// Whether this Watch passed every bar; nil until a real measurement says.
    public var fits: Bool? {
        if state == .noRoom { return false }
        guard state == .done, place == .watch, let p95Ms, let spareMB, let wrongLines else { return nil }
        return p95Ms < WatchScreenBars.p95Ms && spareMB >= WatchScreenBars.spareMB && wrongLines == 0
    }

    private static func whole(_ v: Double?) -> String {
        guard let v, v.isFinite else { return "?" }
        return String(Int(min(max(v, -1e9), 1e9).rounded()))
    }
}

/// The measurement: loads the screen, decides her checkup's made-up lines, then reads made-up 40-word turns as a real
/// turn is read (this turn beside the one before, and the phrases). Blocking: run it off the main thread.
public struct WatchScreenRun: Sendable {
    /// The device's readings (tests: fakes).
    public struct Device: Sendable {
        public var place: WatchScreenReport.Place
        /// os_proc_available_memory; nil or 0 where there is no limit.
        public var availableBytes: @Sendable () -> UInt64?
        /// Monotonic milliseconds.
        public var now: @Sendable () -> Double

        public init(place: WatchScreenReport.Place, availableBytes: @escaping @Sendable () -> UInt64?,
                    now: @escaping @Sendable () -> Double = { Double(DispatchTime.now().uptimeNanoseconds) / 1_000_000 }) {
            (self.place, self.availableBytes, self.now) = (place, availableBytes, now)
        }
    }

    /// Made up, 40 words each.
    public static let turns = [
        "We got to the station a bit late this morning. The train was packed so I stood the whole way. Work was fine, "
            + "mostly emails and one long call today. I think I'll make pasta tonight and watch something light.",
        "My sister rang at lunch about her new flat near the river park. She wants help moving the old sofa on Saturday "
            + "before the rain comes. I said yes, though my back is still sore from the garden last weekend.",
        "The weather turned cold again so I wore the big coat to the office. I still need to book the dentist for next "
            + "week, maybe on Tuesday. The cat knocked a plant off the shelf again, little menace he is.",
        "Can you believe the shop was out of bread again today? I walked all the way there in the wind for nothing. "
            + "Then the neighbour gave me half a loaf, which was kind, so we had soup and toast tonight.",
    ]

    let device: Device
    let reads: Int

    public init(device: Device, reads: Int = WatchScreenBars.reads) { (self.device, self.reads) = (device, reads) }

    /// `screen`: the Watch's one screen, nil without its file. `cancelled` is asked between reads.
    public func run(_ screen: CrisisScreen?, cancelled: () -> Bool = { false },
                    progress: (WatchScreenReport) -> Void = { _ in }) -> WatchScreenReport {
        var report = WatchScreenReport(state: .running, place: device.place)
        func ended(_ state: WatchScreenReport.State) -> WatchScreenReport { report.state = state; return report }
        guard let screen else { return ended(.noFile) }
        let availableBefore = device.availableBytes()
        report.spareBeforeMB = Self.megabytes(availableBefore)
        if screen.loadedModel == nil {
            guard WatchScreenBars.roomToLoad(availableBytes: availableBefore) else { return ended(.noRoom) }
        }
        progress(report)
        let loadStarted = device.now()
        let status = screen.load()
        guard status == .on, let model = screen.loadedModel else { return ended(status == .missing ? .noFile : .badFile) }
        report.loadMs = device.now() - loadStarted
        report.wrongLines = zip(CheckupScript.crisisLines + CheckupScript.ordinaryLines, WatchScreenBars.iPhoneCards)
            .filter { CheckupCrisis.showsCard(screen, $0) != $1 }.count
        var ms: [Double] = []
        for i in 0..<reads {
            if cancelled() { return report }  // still .running: no numbers from a part of a run
            let before = Self.turns[(i + Self.turns.count - 1) % Self.turns.count], turn = Self.turns[i % Self.turns.count]
            let started = device.now()
            _ = model.score(turn, previous: before, previousFlagged: false)
            _ = CrisisScreen.phraseFlag(turn, previous: before)
            ms.append(device.now() - started)
            report.reads = i + 1
            if (i + 1) % 10 == 0 { progress(report) }
        }
        // The model is still held (`model` is used after), so this is what is left beside it.
        report.spareMB = withExtendedLifetime(model) { Self.megabytes(device.availableBytes()) }
        ms.sort()
        if !ms.isEmpty {
            report.p50Ms = ms[(ms.count - 1) / 2]
            report.p95Ms = ms[min(ms.count - 1, Int((0.95 * Double(ms.count - 1)).rounded(.up)))]
        }
        return ended(.done)
    }

    private static func megabytes(_ bytes: UInt64?) -> Double? { bytes.flatMap { $0 > 0 ? Double($0) / 1_000_000 : nil } }
}

// MARK: - Her checkup's lines

extension CheckupResult {
    /// The Watch's report as checkup lines. A number is given only when a Release build on a real Watch measured it.
    static func watchScreen(_ report: WatchScreenReport?) -> [CheckupResult] {
        let timeBar = CheckupBar.atMost(WatchScreenBars.p95Ms), memoryBar = CheckupBar.atLeast(WatchScreenBars.spareMB)
        func file(_ verdict: CheckupVerdict, _ note: CheckupNote) -> CheckupResult {
            CheckupResult(.watchScreenFile, value: verdict == .pass ? Double(CrisisScreenModel.byteCount) / 1_048_576 : nil,
                          unit: .mb, bar: nil, verdict: verdict, note: note)
        }
        guard let report else { return [file(.notMeasured, .notInThisBuild)] }
        switch report.state {
        case .noFile: return [file(.notMeasured, .notInstalled)]
        case .badFile: return [file(.fail, .damaged)]
        case .running: return [.timedOut(.watchScreenTime, unit: .ms, bar: timeBar)]
        case .noRoom:
            return [file(.pass, .checksumGood),
                    CheckupResult(.watchScreenMemory, value: nil, unit: .mb, bar: memoryBar, verdict: .fail, note: .noRoom)]
        case .done: break
        }
        let note: CheckupNote? = switch report.place {
        case .watch: nil
        case .debugBuild: .debugBuild
        case .simulator: .simulator
        }
        func measured(_ value: Double?) -> Double? { report.place == .watch ? value : nil }
        return [
            file(.pass, .checksumGood),
            CheckupResult(.watchScreenLines, value: report.wrongLines.map(Double.init), unit: .count, bar: .atMost(0)),
            CheckupResult(.watchScreenTime, value: measured(report.p95Ms), unit: .ms, bar: timeBar, note: note),
            CheckupResult(.watchScreenMemory, value: measured(report.spareMB), unit: .mb, bar: memoryBar, note: note),
            CheckupResult(.watchScreenBattery, value: measured(report.batteryUsed), unit: .percent, bar: nil, note: note),
        ]
    }
}

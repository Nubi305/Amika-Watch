import Foundation

// phone-pocket: the Lab's "pocket day" (docs/LAB.md, "Pocket day"). On the user's iPhone, through a normal day, each Watch
// Talk adds one record of numbers: how long until her voice, whether the phone was locked, which engine answered,
// whether iOS had relaunched the app, whether the Talk was answered at all, tokens per second, heat, battery and peak
// memory. The day gives docs/PHONE_FIRST.md's B7-B10. The export is numbers and fixed codes only: never the user's words,
// her replies, a turn id or anything else of theirs (PocketLabTests checks every string in it).

/// Why a Watch Talk got no reply (Device day, B8): fixed codes only.
public enum PocketMiss: String, Codable, Sendable, CaseIterable {
    /// Her reply's last chunk carried an error.
    case error
    /// The Watch said it gave up waiting (talk_timeout) or the user stopped the Talk (talk_interrupted).
    case watchGaveUp = "watch_gave_up"
    case interrupted
    /// The background task ended first: by PocketWake's rules or iOS's expiration.
    case outOfTime = "out_of_time"
    case expired
    case idle
    /// The turn closed with no reply and no reason seen (a later turn took its place).
    case noReply = "no_reply"
    /// Her reply's last chunk was made but WatchConnectivity did not take it, or reported it failed (PocketDrop).
    case notDelivered = "not_delivered"
}

/// Why a message to the Watch did not go (fable-app review: B8 counts only what WatchConnectivity accepted).
public enum PocketDrop: String, Codable, Sendable, CaseIterable {
    /// The WatchConnectivity session was not activated.
    case notActivated = "not_activated"
    /// The Watch was not reachable: sendMessage was not called.
    case notReachable = "not_reachable"
    /// sendMessage was called and its error handler said it failed.
    case sendFailed = "send_failed"
}

/// The iPhone's send path, as a rule the tests drive: a reply goes to the Watch only through an activated, reachable
/// session; anything else is a drop with its reason, never counted as sent.
public enum PocketDelivery {
    public static func drop(activated: Bool, reachable: Bool) -> PocketDrop? {
        if !activated { return .notActivated }
        if !reachable { return .notReachable }
        return nil
    }
}

public struct PocketTalkRecord: Codable, Sendable, Equatable {
    /// Seconds since the pocket day started (not a wall-clock time).
    public var t: Double
    /// From the user's last word (the iPhone heard the end of their speech, or the turn's last chunk) to her first voice chunk
    /// leaving the iPhone. The Watch's own playback start is not in it. nil: she never spoke.
    public var firstVoiceMs: Double?
    /// The phone was locked (protected data unavailable) when the Talk arrived.
    public var locked: Bool
    /// The app was not in front when the Talk arrived.
    public var background: Bool
    /// iOS had launched the app for this Talk (it was not running: evicted or never opened since the boot).
    public var relaunched: Bool
    public var engine: PocketEngine
    /// The planned engine failed or was too slow to load, and `engine` answered instead.
    public var fellBack: Bool
    public var loadMs: Double?
    /// Her reply's last chunk was sent to the Watch.
    public var answered: Bool
    /// How the background task ended for this Talk (nil: none was held, e.g. in front with the task not needed).
    public var taskEnd: PocketWake.EndReason?
    public var tokensPerSecond: Double?
    public var thermal: PocketThermal
    public var battery: Double?
    public var charging: Bool
    /// The app's peak memory footprint so far (task_vm_info phys_footprint), MB.
    public var peakFootprintMB: Double?
    /// Not answered: why (nil when answered, and in days saved before this field).
    public var miss: PocketMiss?
    /// The phone's own crisis screen on the user's words for this Talk, in ms (phone-turn's turn path; nil: not timed).
    public var screenMs: Double?
    /// The turn's crisis verdict came after the 2 s it waits (PhoneCare, PhoneHands.screenWait): the reply went on without it.
    public var screenLate: Bool?
    /// The Lab's side-context switch was on for this turn (phone-mind: a learn call in the second sequence, beside her
    /// conversation's KV, MindLlamaConfig.sideSequence).
    public var sideContext: Bool?
    /// A learn call ran between her previous turn and this one.
    public var afterLearn: Bool?
    /// Prompt tokens her reply read this turn (MindTurnRecord.readTokens): what the learn call cost her next turn.
    public var readTokens: Int?
    /// The app's peak memory footprint during the learn call before this turn, MB (phone-mind measures it).
    public var learnPeakMB: Double?

    public init(t: Double, firstVoiceMs: Double?, locked: Bool, background: Bool, relaunched: Bool, engine: PocketEngine,
                fellBack: Bool = false, loadMs: Double? = nil, answered: Bool, taskEnd: PocketWake.EndReason? = nil,
                tokensPerSecond: Double? = nil, thermal: PocketThermal = .nominal, battery: Double? = nil,
                charging: Bool = false, peakFootprintMB: Double? = nil, miss: PocketMiss? = nil) {
        self.t = t
        self.firstVoiceMs = firstVoiceMs
        self.locked = locked
        self.background = background
        self.relaunched = relaunched
        self.engine = engine
        self.fellBack = fellBack
        self.loadMs = loadMs
        self.answered = answered
        self.taskEnd = taskEnd
        self.tokensPerSecond = tokensPerSecond
        self.thermal = thermal
        self.battery = battery
        self.charging = charging
        self.peakFootprintMB = peakFootprintMB
        self.miss = answered ? nil : (miss ?? .noReply)
    }

    /// The crisis screen's time and lateness, and the side-context numbers (all nil when not measured).
    public func with(screenMs: Double?, screenLate: Bool?, sideContext: Bool?, afterLearn: Bool?, readTokens: Int?,
                     learnPeakMB: Double?) -> PocketTalkRecord {
        var r = self
        (r.screenMs, r.screenLate, r.sideContext, r.afterLearn, r.readTokens, r.learnPeakMB) =
            (screenMs, screenLate, sideContext, afterLearn, readTokens, learnPeakMB)
        return r
    }
}

/// The app's memory limit at one launch.
public struct PocketLimit: Codable, Sendable, Equatable {
    public var t: Double
    public var limitMB: Double
}

/// A battery and heat reading, taken every 10 minutes while the pocket day runs.
public struct PocketSample: Codable, Sendable, Equatable {
    public var t: Double
    public var battery: Double?
    public var charging: Bool
    public var thermal: PocketThermal

    public init(t: Double, battery: Double?, charging: Bool, thermal: PocketThermal) {
        self.t = t
        self.battery = battery
        self.charging = charging
        self.thermal = thermal
    }
}

/// B7-B10 from one day. Each value is nil when the day holds nothing to measure it from: "not measured".
public struct PocketSummary: Codable, Sendable, Equatable {
    public var talks: Int
    /// B7: median first voice, ms, unlocked and locked.
    public var firstVoiceMedianUnlockedMs: Double?
    public var firstVoiceMedianLockedMs: Double?
    /// B8: Talks answered with the app not in front, of how many; and of those, after a relaunch.
    public var backgroundAnswered: Int
    public var backgroundTalks: Int
    public var relaunchAnswered: Int
    public var relaunchTalks: Int
    /// B9: battery used while unplugged, in percentage points, and that rate scaled to 60 Talks.
    public var batteryUsedPoints: Double?
    public var batteryPer60TalksPoints: Double?
    /// B9: Talks or samples at `.serious` or worse, and the hottest state seen.
    public var seriousOrWorse: Int
    public var hottest: PocketThermal?
    /// B10: the peak memory footprint of the day, MB.
    public var peakFootprintMB: Double?
    public var tokensPerSecondMedian: Double?
    /// The memory limit the app got at its launches (os_proc_available_memory + the footprint then), MB: the lowest
    /// and highest seen. Above the default, increased-memory-limit took effect on their phone.
    public var memoryLimitLowMB: Double?
    public var memoryLimitHighMB: Double?
    /// Talks per engine (raw value -> count).
    public var engines: [String: Int]
}

public struct PocketDay: Codable, Sendable, Equatable {
    public static let storageKey = "amika.lab.pocketDay"
    public static let sampleEvery: TimeInterval = 600
    public static let maxRecords = 400

    /// Wall-clock start, kept on the phone only: the export holds `t` offsets from it, never the time itself.
    public var startedAt: TimeInterval
    public private(set) var talks: [PocketTalkRecord] = []
    public private(set) var samples: [PocketSample] = []
    /// The memory limit at each app launch while the day runs (and at its start), MB.
    public private(set) var limits: [PocketLimit] = []
    /// iOS memory warnings seen while the day ran (nil in days saved before this field).
    public private(set) var memoryWarnings: Int?

    /// Messages to the Watch that did not go, by PocketDrop code (nil in days saved before this field).
    public private(set) var drops: [String: Int]?
    /// Records ever added (nil in older days): the serial `add` returns, so a late send failure finds its record.
    private var added: Int?

    public init(startedAt: TimeInterval) { self.startedAt = startedAt }

    /// Adds the Talk's record and returns its serial (for `undelivered`).
    @discardableResult
    public mutating func add(_ record: PocketTalkRecord) -> Int {
        talks.append(record)
        if talks.count > Self.maxRecords { talks.removeFirst(talks.count - Self.maxRecords) }
        let serial = (added ?? talks.count - 1) + 1
        added = serial
        return serial
    }

    /// A message to the Watch did not go.
    public mutating func dropped(_ reason: PocketDrop) {
        var all = drops ?? [:]
        all[reason.rawValue, default: 0] += 1
        drops = all
    }

    /// The Talk recorded as answered (serial from `add`) turned out not delivered: its last chunk's send failed later.
    public mutating func undelivered(_ serial: Int) {
        guard let added else { return }
        let index = talks.count - 1 - (added - serial)
        guard talks.indices.contains(index), talks[index].answered else { return }
        talks[index].answered = false
        talks[index].miss = .notDelivered
    }

    /// UIApplication.didReceiveMemoryWarningNotification while the day runs.
    public mutating func memoryWarning() { memoryWarnings = (memoryWarnings ?? 0) + 1 }

    /// iOS launched the app again for a Talk this many times (an eviction before each: the jetsam reload path).
    public var relaunches: Int { talks.filter(\.relaunched).count }

    public func sampleDue(now: TimeInterval) -> Bool {
        guard let last = samples.last else { return true }
        return now - startedAt - last.t >= Self.sampleEvery
    }

    public mutating func sample(_ sample: PocketSample) {
        samples.append(sample)
        if samples.count > Self.maxRecords { samples.removeFirst(samples.count - Self.maxRecords) }
    }

    /// os_proc_available_memory() plus the footprint at that moment: the app's limit, in MB. Readings that are not
    /// there (0 on a simulator) are not recorded.
    public mutating func launched(t: Double, availableBytes: UInt64?, footprintMB: Double?) {
        guard let availableBytes, availableBytes > 0, let footprintMB else { return }
        limits.append(PocketLimit(t: t, limitMB: Double(availableBytes) / 1_048_576 + footprintMB))
        if limits.count > Self.maxRecords { limits.removeFirst(limits.count - Self.maxRecords) }
    }

    public func summary() -> PocketSummary {
        let unlocked = talks.filter { !$0.locked }.compactMap(\.firstVoiceMs)
        let locked = talks.filter(\.locked).compactMap(\.firstVoiceMs)
        let background = talks.filter(\.background)
        let relaunch = talks.filter(\.relaunched)
        let thermals = talks.map(\.thermal) + samples.map(\.thermal)
        let used = batteryUsed()
        var engines: [String: Int] = [:]
        for talk in talks { engines[talk.engine.rawValue, default: 0] += 1 }
        return PocketSummary(
            talks: talks.count,
            firstVoiceMedianUnlockedMs: LabStats.percentile(unlocked, 50),
            firstVoiceMedianLockedMs: LabStats.percentile(locked, 50),
            backgroundAnswered: background.filter(\.answered).count, backgroundTalks: background.count,
            relaunchAnswered: relaunch.filter(\.answered).count, relaunchTalks: relaunch.count,
            batteryUsedPoints: used,
            batteryPer60TalksPoints: used.flatMap { talks.isEmpty ? nil : $0 * 60 / Double(talks.count) },
            seriousOrWorse: thermals.filter { $0 >= .serious }.count,
            hottest: thermals.max(),
            peakFootprintMB: talks.compactMap(\.peakFootprintMB).max(),
            tokensPerSecondMedian: LabStats.percentile(talks.compactMap(\.tokensPerSecond), 50),
            memoryLimitLowMB: limits.map(\.limitMB).min(), memoryLimitHighMB: limits.map(\.limitMB).max(),
            engines: engines)
    }

    /// Percentage points the battery fell while unplugged: the sum of the falls between consecutive unplugged
    /// readings (talks and samples, in time order), so a charge in the middle of the day is not counted against it.
    func batteryUsed() -> Double? {
        let readings = (talks.map { ($0.t, $0.battery, $0.charging) } + samples.map { ($0.t, $0.battery, $0.charging) })
            .sorted { $0.0 < $1.0 }
            .compactMap { reading in reading.1.map { (level: $0, charging: reading.2) } }
        guard readings.count >= 2 else { return nil }
        var used = 0.0
        for (a, b) in zip(readings, readings.dropFirst()) where !a.charging && !b.charging && b.level < a.level {
            used += (a.level - b.level) * 100
        }
        return used
    }

    /// What the Lab exports: numbers and fixed codes only.
    public struct Export: Codable, Sendable, Equatable {
        public var kind = "amika_pocket_day"
        public var version = 1
        public var durationS: Double
        public var summary: PocketSummary
        public var talks: [PocketTalkRecord]
        public var samples: [PocketSample]
        public var limits: [PocketLimit]
    }

    public func export(now: TimeInterval) -> Export {
        Export(durationS: max(0, now - startedAt), summary: summary(), talks: talks, samples: samples, limits: limits)
    }

    public func exportJSON(now: TimeInterval) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        return try encoder.encode(export(now: now))
    }

    /// Every string value the export may hold (its kind, and the codes of engines, task ends and heat). The tests
    /// hold the export to it, so a field that carried text of theirs would fail them.
    public static var allowedStrings: Set<String> {
        Set(["amika_pocket_day"] + PocketEngine.allCases.map(\.rawValue) + PocketThermal.allCases.map(\.name)
            + PocketWake.EndReason.allCases.map(\.rawValue) + PocketMiss.allCases.map(\.rawValue)
            + PocketDrop.allCases.map(\.rawValue))
    }
}

/// The Lab's lines for the pocket day, for the screen.
public enum PocketDayText {
    public static func lines(_ s: PocketSummary) -> [(id: String, text: String)] {
        func ms(_ v: Double?) -> String { v.map { "\(Int($0.rounded())) ms" } ?? "not measured" }
        func of(_ a: Int, _ b: Int) -> String { b == 0 ? "not measured" : "\(a) of \(b)" }
        func points(_ v: Double?) -> String { v.map { String(format: "%.1f%%", $0) } ?? "not measured" }
        return [
            ("pocket.talks", "Talks: \(s.talks)"),
            ("pocket.b7.unlocked", "First voice, unlocked (median): \(ms(s.firstVoiceMedianUnlockedMs))"),
            ("pocket.b7.locked", "First voice, locked (median): \(ms(s.firstVoiceMedianLockedMs))"),
            ("pocket.b8.background", "Answered, app not in front: \(of(s.backgroundAnswered, s.backgroundTalks))"),
            ("pocket.b8.relaunch", "Answered after a relaunch: \(of(s.relaunchAnswered, s.relaunchTalks))"),
            ("pocket.b9.battery", "Battery used unplugged: \(points(s.batteryUsedPoints)); per 60 Talks: \(points(s.batteryPer60TalksPoints))"),
            ("pocket.b9.thermal", "Serious or worse: \(s.talks == 0 ? "not measured" : "\(s.seriousOrWorse)"); hottest: \(s.hottest?.name ?? "not measured")"),
            ("pocket.b10.peak", "Peak memory: \(s.peakFootprintMB.map { "\(Int($0.rounded())) MB" } ?? "not measured")"),
            ("pocket.limit", "Memory limit at launch: \(s.memoryLimitLowMB.map { low in "\(Int(low.rounded()))-\(Int((s.memoryLimitHighMB ?? low).rounded())) MB" } ?? "not measured")"),
            ("pocket.tps", "Tokens per second (median): \(s.tokensPerSecondMedian.map { String(format: "%.1f", $0) } ?? "not measured")"),
        ]
    }
}

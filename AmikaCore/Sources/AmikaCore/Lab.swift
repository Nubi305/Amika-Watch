import Foundation

// Amika Lab: the on-device test kit that turns "not measured" into measured (docs/LAB.md).
// Plain math only (percentiles, histograms, battery drain, clock offset, pass/fail against the spec budgets of
// 8.2, 16.11, 23.2 and 23.3), so all of it is tested on Linux. The Watch and iPhone Lab screens feed it real samples.
// Nothing here estimates: a result with no samples is `.notMeasured`, and the report says "not measured".

// MARK: - statistics

public struct LabStats: Sendable, Equatable, Codable {
    public var count: Int
    public var min: Double
    public var max: Double
    public var mean: Double
    public var p50: Double
    public var p95: Double

    /// nil for no samples: there is nothing to summarise, and nothing is made up.
    public init?(_ samples: [Double]) {
        let clean = samples.filter(\.isFinite)
        guard !clean.isEmpty else { return nil }
        let sorted = clean.sorted()
        count = sorted.count
        min = sorted.first!
        max = sorted.last!
        mean = sorted.reduce(0, +) / Double(sorted.count)
        p50 = Self.percentile(sorted: sorted, 50)
        p95 = Self.percentile(sorted: sorted, 95)
    }

    /// Linear interpolation between closest ranks (the "R-7" method most tools use). `p` is 0...100.
    public static func percentile(_ samples: [Double], _ p: Double) -> Double? {
        let sorted = samples.filter(\.isFinite).sorted()
        return sorted.isEmpty ? nil : percentile(sorted: sorted, p)
    }

    static func percentile(sorted: [Double], _ p: Double) -> Double {
        if sorted.count == 1 { return sorted[0] }
        let clamped = Swift.min(100, Swift.max(0, p))
        let rank = clamped / 100 * Double(sorted.count - 1)
        let lower = Int(rank.rounded(.down))
        let upper = Swift.min(lower + 1, sorted.count - 1)
        let fraction = rank - Double(lower)
        return sorted[lower] + (sorted[upper] - sorted[lower]) * fraction
    }
}

/// Fixed-width bins, for a small bar chart of timings on the Lab screens.
public struct LabHistogram: Sendable, Equatable {
    public struct Bin: Sendable, Equatable {
        public var lower: Double
        public var upper: Double
        public var count: Int
    }

    public var bins: [Bin]

    /// `binCount` equal bins from the smallest to the largest sample; every sample lands in exactly one bin.
    public init(_ samples: [Double], binCount: Int = 10) {
        let clean = samples.filter(\.isFinite)
        guard let lo = clean.min(), let hi = clean.max(), binCount > 0 else { bins = []; return }
        let width = hi > lo ? (hi - lo) / Double(binCount) : 1
        var counts = Array(repeating: 0, count: binCount)
        for value in clean {
            let index = Swift.min(binCount - 1, Int((value - lo) / width))
            counts[index] += 1
        }
        bins = counts.enumerated().map { i, c in Bin(lower: lo + Double(i) * width, upper: lo + Double(i + 1) * width, count: c) }
    }
}

// MARK: - the checks

public enum LabDevice: String, Codable, Sendable, CaseIterable {
    case watch, phone, bridge
}

public enum LabUnit: String, Codable, Sendable {
    case ms
    case pctPerHour = "pct_per_hour"
    case pct
    case dbfs
    case count
    /// Events per hour of use (the speech gate's snippets per hour).
    case perHour = "per_hour"
}

/// Every number the Lab can produce. Raw values are the Bridge's `check` field (bridge/diagnostics.py CHECKS).
public enum LabCheck: String, Codable, Sendable, CaseIterable {
    case speaker
    case micLevel = "mic_level"
    case haptics
    case wcRoundTrip = "wc_round_trip"
    case talkWatchToPhone = "talk_watch_to_phone"
    case talkPhoneWait = "talk_phone_wait"
    case talkBridge = "talk_bridge"
    /// The Bridge's own stage timings for a Talk turn, read from its `Server-Timing` header (bridge/timing.py).
    case talkSTT = "talk_stt"
    case talkBrain = "talk_brain"
    case talkTTS = "talk_tts"
    case talkPhoneToWatch = "talk_phone_to_watch"
    case talkPlaybackStart = "talk_playback_start"
    case talkTotal = "talk_total"
    case digestFetch = "digest_fetch"
    case lookEndToEnd = "look_end_to_end"
    case batteryWatch = "battery_watch"
    case batteryPhone = "battery_phone"
    case batteryWatchExtra4h = "battery_watch_extra_4h"
    case batteryPhoneExtra4h = "battery_phone_extra_4h"
    case batteryWatch8h = "battery_watch_8h"
    case wakeWordTest = "wake_word_test"
    case wakeFalse = "wake_false"
    /// A read-only tool question ("What's my PC doing?"): the user marks her answer real or invented.
    case mcpRead = "mcp_read"
    /// Crisis care (D-31, docs/CRISIS.md): the Bridge's guard screens 3 made-up lines; each judgement is timed
    /// and the guard's VRAM is read from Ollama. Measured on the user's PC; no spec budget.
    case crisisGuard = "crisis_guard"
    /// Voice at :00 (docs/VOICE.md): her audio start minus the top of the hour, per hour a Watch route was meant to speak.
    case voiceAtHour = "voice_at_hour"
    /// Voice at :00: Companion Mode's battery drain per hour (a Companion Mode battery run).
    case batteryCompanion = "battery_companion"
    // Alive Amika (D-27, AliveLab.swift): 10 s of her talking with lip-sync on each device.
    case aliveFrameWatch = "alive_frame_watch"
    case aliveCPUWatch = "alive_cpu_watch"
    case aliveFramePhone = "alive_frame_phone"
    case aliveCPUPhone = "alive_cpu_phone"
    // Speech gate (Silero VAD before a wake snippet leaves the Watch, docs/ALWAYS_LISTENING.md)
    case snippetsPerHourUngated = "snippets_per_hour_ungated"
    case snippetsPerHourGated = "snippets_per_hour_gated"
    case speechGateChunkMs = "speech_gate_chunk_ms"
    case speechGateCpuMs = "speech_gate_cpu_ms"
    /// Lite Amika (docs/LITE.md): the same snippets checked by SpeechAnalyzer and by SFSpeechRecognizer; each one's
    /// wakes while the user never says the wake word, i.e. its false wakes.
    case wakeFalseAnalyzer = "wake_false_analyzer"
    case wakeFalseSFSpeech = "wake_false_sfspeech"
    /// Lite Amika's Kokoro voice on the iPhone: one answer's synthesis, which is also her time to first audio (the
    /// whole answer is made before any of it is sent).
    case kokoroSynthesisMs = "kokoro_synthesis_ms"
    /// watch-link step 5 (WatchTurnLog): every Watch Talk turn, Lab on or off. Time from the end of the user's
    /// recording to her first sound, per answered turn; a turn with no answer counts as lost.
    case talkFirstSound = "talk_first_sound"
    /// watch-link step 5: how many Watch Talk turns were answered, of those asked. Any turn without an answer is a fail.
    case talkAnswered = "talk_answered"

    public var title: String {
        switch self {
        case .speaker: "Speaker test"
        case .micLevel: "Mic loopback level"
        case .haptics: "Haptic patterns"
        case .wcRoundTrip: "Watch-iPhone round trip"
        case .talkWatchToPhone: "Talk: Watch to iPhone"
        case .talkPhoneWait: "Talk: iPhone assembling audio"
        case .talkBridge: "Talk: Bridge reply"
        case .talkSTT: "Talk: Bridge speech to text"
        case .talkBrain: "Talk: Bridge, Amika thinking"
        case .talkTTS: "Talk: Bridge, her voice"
        case .talkPhoneToWatch: "Talk: iPhone to Watch first audio"
        case .talkPlaybackStart: "Talk: first audio to playback"
        case .talkTotal: "Talk: record end to her voice"
        case .digestFetch: "Digest fetch"
        case .lookEndToEnd: "Look end to end"
        case .batteryWatch: "Watch battery drain"
        case .batteryPhone: "iPhone battery drain"
        case .batteryWatchExtra4h: "Watch extra drain over 4 h"
        case .batteryPhoneExtra4h: "iPhone extra drain over 4 h"
        case .batteryWatch8h: "Watch after 8 h"
        case .wakeWordTest: "Wake word: 20 tries"
        case .wakeFalse: "Wake word: false wakes"
        case .mcpRead: "Ask her: What's my Mac doing?"
        case .crisisGuard: "Crisis guard: screening time"
        case .voiceAtHour: "She spoke at :00"
        case .batteryCompanion: "Companion Mode battery"
        case .aliveFrameWatch, .aliveFramePhone: "Alive Amika: frame interval"
        case .aliveCPUWatch, .aliveCPUPhone: "Alive Amika: CPU"
        case .snippetsPerHourUngated: "Wake snippets per hour, no gate"
        case .snippetsPerHourGated: "Wake snippets per hour, speech gate"
        case .speechGateChunkMs: "Speech gate: ms per 32 ms chunk"
        case .speechGateCpuMs: "Speech gate: CPU ms per chunk"
        case .wakeFalseAnalyzer: "Wake word: false wakes, SpeechAnalyzer"
        case .wakeFalseSFSpeech: "Wake word: false wakes, SFSpeechRecognizer"
        case .kokoroSynthesisMs: "Lite voice: Kokoro time to first audio"
        case .talkFirstSound: "Talk: time to first sound, every turn"
        case .talkAnswered: "Talk: turns answered"
        }
    }

    /// Where the check is run (where its numbers are taken).
    public var device: LabDevice {
        switch self {
        case .digestFetch, .batteryPhone, .batteryPhoneExtra4h, .mcpRead, .crisisGuard, .aliveFramePhone, .aliveCPUPhone,
             .wakeFalseAnalyzer, .wakeFalseSFSpeech, .kokoroSynthesisMs: .phone
        default: .watch
        }
    }

    public var unit: LabUnit {
        switch self {
        case .speaker, .haptics, .wakeWordTest, .wakeFalse, .mcpRead, .wakeFalseAnalyzer, .wakeFalseSFSpeech, .talkAnswered: .count
        case .micLevel: .dbfs
        case .snippetsPerHourUngated, .snippetsPerHourGated: .perHour
        case .batteryWatch, .batteryPhone, .batteryCompanion: .pctPerHour
        case .batteryWatchExtra4h, .batteryPhoneExtra4h, .batteryWatch8h, .aliveCPUWatch, .aliveCPUPhone: .pct
        default: .ms
        }
    }

    /// The on-screen instruction (docs/LAB.md has the long form).
    public var instruction: String {
        switch self {
        case .speaker: "Raise your wrist. Amika plays a tone and says a test line on the Watch speaker. Tap I heard it or I didn't."
        case .micLevel: "Tap Start and say \"Hello Amika\" at normal volume. The Watch records 3 s, shows the level and plays it back."
        case .haptics: "The Watch plays each haptic pattern of spec 19.2 in turn. Mark each one Felt or Not felt."
        case .wcRoundTrip: "Keep the iPhone app open and near. The Watch sends 100 pings and times each pong."
        case .talkWatchToPhone, .talkPhoneWait, .talkBridge, .talkSTT, .talkBrain, .talkTTS, .talkPhoneToWatch,
             .talkPlaybackStart, .talkTotal:
            "Tap Start Talk timing, then talk to Amika 10 times. Each turn is timed from the end of your recording to her voice."
        case .digestFetch: "On the iPhone, tap Run. The digest is fetched 5 times (forced refresh) and timed."
        case .lookEndToEnd: "Open the iPhone app, then tap Look on the Watch 5 times. Timed from the tap to her answer."
        case .batteryWatch, .batteryWatchExtra4h, .batteryWatch8h:
            "Start a battery run with a label. The Watch samples its battery every 10 minutes while the Lab is open."
        case .batteryPhone, .batteryPhoneExtra4h:
            "Start a battery run on the iPhone with a label. It samples every 10 minutes while the Lab is open."
        case .wakeWordTest: "Say the wake word when asked, 20 times. Each try waits 5 s for her to wake."
        case .wakeFalse: "Tap She woke by mistake whenever she wakes without the wake word."
        case .wakeFalseAnalyzer, .wakeFalseSFSpeech:
            "Turn on Always Listening on the iPhone, tap Start comparing and don't say the wake word for an hour (TV or talk nearby is fine). Every snippet is checked by both engines; each wake counts as false."
        case .mcpRead:
            "Ask her \"What's my Mac doing?\" (a read-only tool question). Read her answer, then mark it Real if it matches your Mac, Invented if not."
        case .crisisGuard:
            "Tap Run to see what screens a turn: the guard model with the phrase list, or the phrase list alone (the model is optional). With the model, the Bridge screens 3 made-up lines, times each and reads the guard's VRAM."
        case .voiceAtHour:
            "Turn on Companion Mode (or the smart alarm) and wear the Watch. Each hour she speaks, the delay from :00 to her voice is recorded."
        case .batteryCompanion:
            "Start a battery run of kind Companion Mode with Companion Mode running. The Watch samples its battery every 10 minutes."
        case .aliveFrameWatch, .aliveCPUWatch, .aliveFramePhone, .aliveCPUPhone:
            "Tap Run. Amika talks for 10 s with lip-sync on a test sound (muted). Timed: the gap between frames, and the app's CPU."
        case .snippetsPerHourUngated, .snippetsPerHourGated:
            "Turn on Always Listening on the Watch and leave it in a normal room (fan, music, TV) for an hour or more. Both rates come from the same listening: every snippet the energy VAD cut, and those the speech gate let through. Tap Save."
        case .kokoroSynthesisMs:
            "Download the Kokoro voice (Settings > Lite Amika), turn the Mac off, and talk to her from the Watch 5 times. Each lite answer's Kokoro synthesis on the iPhone is timed."
        case .talkFirstSound, .talkAnswered:
            "Nothing to start: every Talk turn on the Watch is logged, the time from the end of your recording to her first sound and whether she answered. Numbers only."
        case .speechGateChunkMs, .speechGateCpuMs:
            "Timed on the Watch while Always Listening runs: each 32 ms chunk the speech gate checks, wall clock and the app's CPU time. Tap Save."
        }
    }

    /// The spec budget, if the spec sets one. Checks without one are reported as measured ("info"), never pass/fail.
    public var budget: LabBudget? {
        switch self {
        case .talkTotal: LabBudget(limit: 3_000, source: "23.2", statistic: .mean, what: "Tap Talk -> Amika speaks < 3 s on Wi-Fi")
        case .talkBridge: LabBudget(limit: 2_000, source: "23.2", statistic: .mean, what: "Bridge talk request -> response < 2 s")
        case .digestFetch: LabBudget(limit: 2_000, source: "23.2", statistic: .mean, what: "Pull to refresh -> new digest < 2 s on Wi-Fi")
        case .lookEndToEnd: LabBudget(limit: 8_000, source: "23.2", statistic: .mean, what: "Tap Look -> description spoken < 8 s")
        case .batteryWatch: LabBudget(limit: 5, source: "23.2", statistic: .value, what: "Watch, Amika idle < 5% per hour")
        case .batteryPhone: LabBudget(limit: 3, source: "23.2", statistic: .value, what: "iPhone, Amika in background < 3% per hour")
        case .batteryWatchExtra4h: LabBudget(limit: 15, source: "8.2", statistic: .value, what: "Watch < 15% extra drain over 4 h")
        case .batteryPhoneExtra4h: LabBudget(limit: 10, source: "16.11", statistic: .value, what: "iPhone < 10% extra drain over 4 h")
        case .batteryWatch8h: LabBudget(limit: 20, source: "23.3", statistic: .value, what: "Watch >= 20% left after 8 h", atLeast: true)
        default: nil
        }
    }

    /// Checks where a try that never came back is a real attempt that failed (a lost ping, a Look or digest
    /// fetch with no answer). With every try lost the check fails rather than reading "not measured".
    public var failsWhenAllLost: Bool {
        switch self {
        case .wcRoundTrip, .lookEndToEnd, .digestFetch, .crisisGuard, .voiceAtHour, .talkFirstSound: true
        default: false
        }
    }

    /// The Talk legs that subtract two devices' clocks. Within the clock offset's error (RTT/2) a short leg can
    /// come out negative; it is kept as measured, not clamped, and the Bridge accepts signed values for these.
    public var crossesClocks: Bool { self == .talkWatchToPhone || self == .talkPhoneToWatch }

    /// Timings that may be negative: the cross-clock Talk legs, and her voice starting just before :00.
    public var allowsNegativeMs: Bool { crossesClocks || self == .voiceAtHour }

    /// The checks a device's Lab screen runs itself.
    public static func runOn(_ device: LabDevice) -> [LabCheck] { allCases.filter { $0.device == device } }
}

public struct LabBudget: Sendable, Equatable {
    public enum Statistic: String, Sendable { case mean, p95, value }

    public var limit: Double
    /// The spec section the number comes from.
    public var source: String
    /// Spec 23.2 says "10 trials, average", so timings are judged on the mean; p95 is shown next to it.
    public var statistic: Statistic
    public var what: String
    /// true when the value must be at least the limit (battery left), false when it must stay under it.
    public var atLeast = false
}

public enum LabStatus: String, Codable, Sendable {
    case pass, fail
    /// Measured, but the spec sets no budget for it (or it is a manual check with no failures).
    case info
    case notMeasured = "not_measured"

    public var label: String {
        switch self {
        case .pass: "Pass"
        case .fail: "Fail"
        case .info: "Measured"
        case .notMeasured: "not measured"
        }
    }
}

// MARK: - one result

/// One measured line of the report. Counts and timings only: never audio, text or a photo (the Bridge refuses more).
public struct LabResult: Codable, Sendable, Equatable, Identifiable {
    public var id: String { check.rawValue }
    public var check: LabCheck
    public var device: LabDevice
    public var status: LabStatus
    public var samples: Int
    public var lost: Int
    public var minMs: Double?
    public var p50Ms: Double?
    public var p95Ms: Double?
    public var maxMs: Double?
    public var meanMs: Double?
    public var value: Double?
    public var unit: LabUnit
    public var budget: Double?
    public var budgetSource: String?
    /// A short label the user gave a battery run ("Always Listening on"). The Bridge sanitizes it.
    public var label: String?
    public var measuredAt: TimeInterval

    enum CodingKeys: String, CodingKey {
        case check, device, status, samples, lost, value, unit, budget, label
        case minMs = "min_ms", p50Ms = "p50_ms", p95Ms = "p95_ms", maxMs = "max_ms", meanMs = "mean_ms"
        case budgetSource = "budget_source", measuredAt = "measured_at"
    }

    public init(check: LabCheck, device: LabDevice? = nil, status: LabStatus, samples: Int, lost: Int = 0, stats: LabStats? = nil,
                value: Double? = nil, label: String? = nil, measuredAt: TimeInterval) {
        self.check = check
        self.device = device ?? check.device
        self.status = status
        self.samples = samples
        self.lost = lost
        minMs = stats?.min
        p50Ms = stats?.p50
        p95Ms = stats?.p95
        maxMs = stats?.max
        meanMs = stats?.mean
        self.value = value
        unit = check.unit
        budget = check.budget?.limit
        budgetSource = check.budget?.source
        self.label = label
        self.measuredAt = measuredAt
    }

    /// A result with no numbers: what every check shows until a run produces one.
    public static func notMeasured(_ check: LabCheck) -> LabResult {
        LabResult(check: check, status: .notMeasured, samples: 0, measuredAt: 0)
    }

    /// Timings in milliseconds, judged against the check's budget. `lost` counts tries that never came back.
    public static func timings(_ check: LabCheck, _ ms: [Double], lost: Int = 0, at now: TimeInterval) -> LabResult {
        guard let stats = LabStats(ms) else {
            // Every try was made and none came back: that is a failure, not a check that was never run (spec 23.2:
            // "Do NOT hide slow performance"). Only for checks whose tries are all real attempts; a Talk stage the
            // Bridge did not report is still not measured.
            let status: LabStatus = lost > 0 && check.failsWhenAllLost ? .fail : .notMeasured
            return LabResult(check: check, status: status, samples: 0, lost: lost, measuredAt: now)
        }
        let status: LabStatus
        if let budget = check.budget {
            let judged = budget.statistic == .p95 ? stats.p95 : stats.mean
            status = judged < budget.limit ? .pass : .fail
        } else {
            status = .info
        }
        return LabResult(check: check, status: status, samples: stats.count, lost: lost, stats: stats, measuredAt: now)
    }

    /// A single number (battery %/hour, extra drain %, dBFS), judged against the check's budget if it has one.
    public static func number(_ check: LabCheck, _ value: Double?, samples: Int, label: String? = nil, at now: TimeInterval) -> LabResult {
        guard let value, value.isFinite else {
            return LabResult(check: check, status: .notMeasured, samples: samples, label: label, measuredAt: now)
        }
        let status: LabStatus
        if let budget = check.budget {
            status = (budget.atLeast ? value >= budget.limit : value < budget.limit) ? .pass : .fail
        } else {
            status = .info
        }
        return LabResult(check: check, status: status, samples: samples, value: value, label: label, measuredAt: now)
    }

    /// A manual check (speaker, haptics): `passed` of `tries` confirmed by the user. Any miss is a fail.
    public static func manual(_ check: LabCheck, passed: Int, tries: Int, at now: TimeInterval) -> LabResult {
        guard tries > 0 else { return LabResult(check: check, status: .notMeasured, samples: 0, measuredAt: now) }
        return LabResult(check: check, status: passed == tries ? .pass : .fail, samples: tries, lost: tries - passed,
                         value: Double(passed), measuredAt: now)
    }

    /// Does the result miss its budget by more than 50%? Spec 23.2: then it must be documented as a Known Issue.
    public var missesBudgetByHalf: Bool {
        guard status == .fail, let budget, let budgetDef = check.budget else { return false }
        let judged = budgetDef.statistic == .value ? value : meanMs
        guard let judged else { return false }
        return budgetDef.atLeast ? judged < budget * 0.5 : judged > budget * 1.5
    }

    /// One line for the Lab screens and the markdown report.
    public var summary: String {
        guard status != .notMeasured else { return "not measured" }
        switch unit {
        case .ms where samples == 0:
            return "all \(lost) lost"
        case .ms:
            let base = "p50 \(Self.ms(p50Ms)) · p95 \(Self.ms(p95Ms)) · max \(Self.ms(maxMs)) · n=\(samples)"
            return lost > 0 ? base + " · \(lost) lost" : base
        case .pctPerHour: return "\(Self.fixed(value, 2)) %/h over \(samples) samples"
        case .pct: return "\(Self.fixed(value, 1)) %"
        case .dbfs: return "\(Self.fixed(value, 1)) dBFS peak"
        case .perHour: return "\(Self.fixed(value, 1)) per hour · n=\(samples)" + (label.map { " · \($0)" } ?? "")
        case .count:
            if check == .wakeFalse { return "\(Int(value ?? 0)) false wakes" }
            if check == .wakeFalseAnalyzer || check == .wakeFalseSFSpeech {
                return "\(Int(value ?? 0)) false wakes in \(samples) snippets"
            }
            return "\(Int(value ?? 0)) of \(samples)"
        }
    }

    static func ms(_ v: Double?) -> String { v.map { "\(Int($0.rounded())) ms" } ?? "-" }

    static func fixed(_ v: Double?, _ digits: Int) -> String {
        guard let v else { return "-" }
        return String(format: "%.\(digits)f", v)
    }
}

// MARK: - clocks across devices

/// One WatchConnectivity ping: sent and received on the Watch clock, answered on the iPhone clock.
public struct LabPingSample: Sendable, Equatable, Codable {
    public var sentAt: TimeInterval
    public var phoneAt: TimeInterval
    public var receivedAt: TimeInterval

    public init(sentAt: TimeInterval, phoneAt: TimeInterval, receivedAt: TimeInterval) {
        self.sentAt = sentAt
        self.phoneAt = phoneAt
        self.receivedAt = receivedAt
    }

    public var roundTripMs: Double { (receivedAt - sentAt) * 1_000 }
    /// iPhone clock minus Watch clock, NTP-style: assumes the two legs take equal time. Error at most half the round trip.
    public var offset: TimeInterval { phoneAt - (sentAt + receivedAt) / 2 }
}

public enum LabClock {
    /// The offset from the ping with the shortest round trip (the tightest bound). nil without pings.
    public static func phoneMinusWatch(_ pings: [LabPingSample]) -> (offset: TimeInterval, uncertaintyMs: Double)? {
        guard let best = pings.min(by: { $0.roundTripMs < $1.roundTripMs }) else { return nil }
        return (best.offset, best.roundTripMs / 2)
    }
}

// MARK: - Talk turn timing (record end -> iPhone -> Bridge -> first audio chunk -> playback)

/// Marks the iPhone takes for one Talk turn, on the iPhone clock. Sent to the Watch as `lab_talk_marks`.
public struct LabTalkPhoneMarks: Sendable, Equatable, Codable {
    public var talkId: String
    public var received: TimeInterval
    public var bridgeSent: TimeInterval
    public var bridgeReplied: TimeInterval
    public var replySent: TimeInterval
    /// The Bridge's stage timings in ms from its `Server-Timing` header (stt, brain, tts); nil when it sent none.
    public var stt: Double?
    public var brain: Double?
    public var tts: Double?

    public init(talkId: String, received: TimeInterval, bridgeSent: TimeInterval, bridgeReplied: TimeInterval, replySent: TimeInterval,
                serverTiming: [String: Double] = [:]) {
        self.talkId = talkId
        self.received = received
        self.bridgeSent = bridgeSent
        self.bridgeReplied = bridgeReplied
        self.replySent = replySent
        stt = serverTiming["stt"]
        brain = serverTiming["brain"]
        tts = serverTiming["tts"]
    }

    /// The stage timings again as a dictionary (only the ones present).
    public var serverTiming: [String: Double] {
        var d: [String: Double] = [:]
        d["stt"] = stt
        d["brain"] = brain
        d["tts"] = tts
        return d
    }
}

/// Marks the Watch takes for one Talk turn, on the Watch clock.
public struct LabTalkWatchMarks: Sendable, Equatable, Codable {
    public var talkId: String
    public var recordEnd: TimeInterval?
    public var firstAudio: TimeInterval?
    public var playbackStart: TimeInterval?

    public init(talkId: String, recordEnd: TimeInterval? = nil, firstAudio: TimeInterval? = nil, playbackStart: TimeInterval? = nil) {
        self.talkId = talkId
        self.recordEnd = recordEnd
        self.firstAudio = firstAudio
        self.playbackStart = playbackStart
    }
}

/// One Talk turn split into its legs, in milliseconds. A leg is nil when a mark is missing; never guessed.
public struct LabTalkTurn: Sendable, Equatable {
    public var watchToPhone: Double?
    public var phoneWait: Double?
    public var bridge: Double?
    /// Inside `bridge`: the Bridge's own stages (its Server-Timing header). `bridge` minus their sum is network + the rest.
    public var stt: Double?
    public var brain: Double?
    public var tts: Double?
    public var phoneToWatch: Double?
    public var playbackStart: Double?
    public var total: Double?

    /// `offset` is iPhone clock minus Watch clock (LabClock). Without it the cross-device legs are nil.
    public init(watch: LabTalkWatchMarks, phone: LabTalkPhoneMarks?, offset: TimeInterval?) {
        func ms(_ a: TimeInterval?, _ b: TimeInterval?) -> Double? {
            guard let a, let b else { return nil }
            return (b - a) * 1_000
        }
        if let phone {
            phoneWait = ms(phone.received, phone.bridgeSent)
            bridge = ms(phone.bridgeSent, phone.bridgeReplied)
            stt = phone.stt
            brain = phone.brain
            tts = phone.tts
            if let offset {
                watchToPhone = ms(watch.recordEnd, phone.received - offset)
                phoneToWatch = ms(phone.replySent - offset, watch.firstAudio)
            }
        }
        playbackStart = ms(watch.firstAudio, watch.playbackStart)
        total = ms(watch.recordEnd, watch.playbackStart)
    }

    /// The report lines for a set of turns: one per leg.
    public static func results(_ turns: [LabTalkTurn], at now: TimeInterval) -> [LabResult] {
        let legs: [(LabCheck, KeyPath<LabTalkTurn, Double?>)] = [
            (.talkWatchToPhone, \.watchToPhone), (.talkPhoneWait, \.phoneWait), (.talkBridge, \.bridge),
            (.talkSTT, \.stt), (.talkBrain, \.brain), (.talkTTS, \.tts),
            (.talkPhoneToWatch, \.phoneToWatch), (.talkPlaybackStart, \.playbackStart), (.talkTotal, \.total),
        ]
        return legs.map { check, path in
            let values = turns.compactMap { $0[keyPath: path] }
            // Measured on the Watch (it combines the iPhone's marks), whatever leg it is.
            return LabResult.timings(check, values, lost: turns.count - values.count, at: now)
        }
    }
}

// MARK: - Server-Timing (the Bridge's stage timings)

/// Parses a `Server-Timing` header (`stt;dur=812.4, brain;dur=2301.0, tts;dur=640.2`) into ms per stage.
/// Only the Bridge's stages (bridge/timing.py STAGES) with a finite, non-negative `dur` are kept; anything else is ignored.
public enum ServerTiming {
    public static let stages: Set<String> = ["stt", "brain", "tts"]

    public static func parse(_ header: String?) -> [String: Double] {
        guard let header else { return [:] }
        var out: [String: Double] = [:]
        for entry in header.split(separator: ",") {
            let parts = entry.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }
            guard let name = parts.first?.lowercased(), stages.contains(name) else { continue }
            for param in parts.dropFirst() {
                let kv = param.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
                if kv.count == 2, kv[0].lowercased() == "dur", let ms = Double(kv[1].trimmingCharacters(in: CharacterSet(charactersIn: "\""))),
                   ms.isFinite, ms >= 0 {
                    out[name] = ms
                }
            }
        }
        return out
    }
}

// MARK: - round trip

public enum LabRoundTrip {
    public static let pingCount = 100
    public static let timeout: TimeInterval = 2

    public static func result(_ pings: [LabPingSample], sent: Int, at now: TimeInterval) -> LabResult {
        LabResult.timings(.wcRoundTrip, pings.map(\.roundTripMs), lost: max(0, sent - pings.count), at: now)
    }
}

// MARK: - audio level (mic loopback)

public enum LabAudioLevel {
    /// Peak level of 16-bit little-endian PCM in dBFS (0 = full scale). nil for no samples; -inf is reported as -120.
    public static func peakDBFS(_ pcm: Data) -> Double? {
        let count = pcm.count / 2
        guard count > 0 else { return nil }
        var peak = 0
        pcm.withUnsafeBytes { raw in
            for i in 0..<count {
                let sample = Int(Int16(littleEndian: raw.loadUnaligned(fromByteOffset: i * 2, as: Int16.self)))
                peak = max(peak, abs(sample))
            }
        }
        return dbfs(Double(peak) / 32_768)
    }

    /// RMS level in dBFS.
    public static func rmsDBFS(_ pcm: Data) -> Double? {
        let count = pcm.count / 2
        guard count > 0 else { return nil }
        var sum = 0.0
        pcm.withUnsafeBytes { raw in
            for i in 0..<count {
                let s = Double(Int16(littleEndian: raw.loadUnaligned(fromByteOffset: i * 2, as: Int16.self))) / 32_768
                sum += s * s
            }
        }
        return dbfs((sum / Double(count)).squareRoot())
    }

    static func dbfs(_ amplitude: Double) -> Double {
        amplitude > 0 ? max(-120, 20 * log10(amplitude)) : -120
    }

    /// The level a spoken "Hello Amika" at arm's length must reach for the mic check to pass. A chosen threshold
    /// (docs/LAB.md), not a spec number: silence on a working mic sits far below it.
    public static let voiceThreshold = -30.0

    public static func result(_ pcm: Data, at now: TimeInterval) -> LabResult {
        guard let peak = peakDBFS(pcm) else { return .notMeasured(.micLevel) }
        return LabResult(check: .micLevel, status: peak >= voiceThreshold ? .pass : .fail, samples: pcm.count / 2,
                         value: peak, measuredAt: now)
    }

    /// The test tone for the speaker check: 440 Hz with 10 ms fades, 24 kHz mono PCM16 (the format of her voice).
    public static func tone(hz: Double = 440, seconds: Double = 0.6, volume: Double = 0.4) -> Data {
        let rate = Double(AudioFormat.replySampleRate)
        let count = Int(rate * seconds)
        let fade = max(1, Int(rate * 0.01))
        var data = Data(capacity: count * 2)
        for i in 0..<count {
            let gain = min(1, Double(i) / Double(fade), Double(count - 1 - i) / Double(fade))
            let value = Int16(32_767 * volume * gain * sin(2 * .pi * hz * Double(i) / rate))
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }
        return data
    }
}

// MARK: - haptics (spec 19.2)

public enum LabHaptics {
    /// Every pattern of spec 19.2, in the order the check plays them.
    public static let patterns: [(name: String, kind: HapticKind)] = [
        ("Hourly (notification, 2 taps)", .notification),
        ("NEEDS REPLY (alert, 3 strong taps)", .alert),
        ("Sent (success)", .success),
        ("Error (buzz)", .failure),
        ("Talk start (click)", .click),
        ("Look success (success)", .success),
    ]
}

// MARK: - battery

public struct BatterySample: Codable, Sendable, Equatable {
    public enum Source: String, Codable, Sendable { case automatic, manual }

    public var at: TimeInterval
    /// 0...1, as UIDevice / WKInterfaceDevice report it.
    public var level: Double
    public var charging: Bool
    public var source: Source

    public init(at: TimeInterval, level: Double, charging: Bool = false, source: Source = .automatic) {
        self.at = at
        self.level = level
        self.charging = charging
        self.source = source
    }
}

public enum BatteryRunKind: String, Codable, Sendable, CaseIterable {
    /// Amika not running (removed from the face, app closed): the reference.
    case baseline
    /// Amika on the face, hourly on, no Talk (spec 23.2 "Amika idle").
    case amikaIdle = "amika_idle"
    /// Anything else the user wants to compare, named by its label ("Always Listening on").
    case custom
    /// Voice at :00 (docs/VOICE.md): Companion Mode running (a workout session keeps the app awake).
    case companionMode = "companion_mode"

    public var title: String {
        switch self {
        case .baseline: "Baseline (no Amika)"
        case .amikaIdle: "Amika idle (on face, no Talk)"
        case .custom: "Custom"
        case .companionMode: "Companion Mode on"
        }
    }
}

/// A battery run: samples every 10 minutes for N hours, with a label.
public struct BatteryRun: Codable, Sendable, Equatable, Identifiable {
    public static let sampleInterval: TimeInterval = 600
    /// The Bridge keeps 60 characters of a label (bridge/diagnostics.py LABEL_MAX) and refuses more than 500.
    public static let labelMax = 60

    public var id: String
    public var device: LabDevice
    public var kind: BatteryRunKind
    public var label: String
    public var hours: Double
    public var startedAt: TimeInterval
    public var samples: [BatterySample]

    public init(id: String = UUID().uuidString, device: LabDevice, kind: BatteryRunKind, label: String, hours: Double,
                startedAt: TimeInterval, samples: [BatterySample] = []) {
        self.id = id
        self.device = device
        self.kind = kind
        self.label = Self.cut(label)
        self.hours = hours
        self.startedAt = startedAt
        self.samples = samples
    }

    /// A label of at most `labelMax` Unicode scalars, cut on whole characters: the Bridge counts code points, so a
    /// character built from many combining marks counts for all of them.
    public static func cut(_ label: String) -> String {
        var out = ""
        var scalars = 0
        for character in label {
            scalars += character.unicodeScalars.count
            if scalars > labelMax { break }
            out.append(character)
        }
        return out
    }

    private enum CodingKeys: String, CodingKey { case id, device, kind, label, hours, startedAt, samples }

    /// Runs saved before the cut existed are cut when read back.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(id: try c.decode(String.self, forKey: .id), device: try c.decode(LabDevice.self, forKey: .device),
                  kind: try c.decode(BatteryRunKind.self, forKey: .kind), label: try c.decode(String.self, forKey: .label),
                  hours: try c.decode(Double.self, forKey: .hours), startedAt: try c.decode(TimeInterval.self, forKey: .startedAt),
                  samples: try c.decode([BatterySample].self, forKey: .samples))
    }

    public var endsAt: TimeInterval { startedAt + hours * 3_600 }

    public func isFinished(now: TimeInterval) -> Bool { now >= endsAt }

    /// True when a new automatic sample is due (10 minutes since the last one, or none yet) and the run is not over.
    public func sampleDue(now: TimeInterval) -> Bool {
        guard !isFinished(now: now) else { return false }
        guard let last = samples.last else { return true }
        return now - last.at >= Self.sampleInterval
    }

    /// What one step of the sampling loop did.
    public enum Step: Equatable, Sendable { case waiting, sampled, finished }

    /// One step of the app's sampling loop (the Watch Lab calls it every second). It samples when a sample is due, and
    /// at the first step at or after `endsAt` it takes one final sample before reporting `.finished`, so an 8-hour run
    /// covers 8 hours: with samples 600 s apart, the last scheduled one would land near 7 h 50 min.
    /// `reading` is asked only when a sample is taken; nil (no reading available) skips that sample.
    public mutating func step(now: TimeInterval, reading: () -> (level: Double, charging: Bool)?) -> Step {
        if isFinished(now: now) {
            if let last = samples.last, last.at < endsAt, let r = reading() {
                add(BatterySample(at: now, level: r.level, charging: r.charging))
            }
            return .finished
        }
        guard sampleDue(now: now), let r = reading() else { return .waiting }
        add(BatterySample(at: now, level: r.level, charging: r.charging))
        return .sampled
    }

    public mutating func add(_ sample: BatterySample) {
        samples.append(sample)
        samples.sort { $0.at < $1.at }
    }

    /// Samples taken on the charger make the run unusable: the drain cannot be read through them.
    public var chargedDuringRun: Bool {
        samples.contains(where: \.charging) || zip(samples, samples.dropFirst()).contains { $1.level > $0.level + 0.005 }
    }

    /// Drain in % per hour: the least-squares slope through every sample (positive = draining). nil with fewer than
    /// two samples, less than 30 minutes of span, or a charge during the run.
    public var drainPerHour: Double? {
        guard samples.count >= 2, !chargedDuringRun, let first = samples.first, let last = samples.last,
              last.at - first.at >= 1_800 else { return nil }
        let xs = samples.map { ($0.at - first.at) / 3_600 }
        let ys = samples.map { $0.level * 100 }
        let mx = xs.reduce(0, +) / Double(xs.count)
        let my = ys.reduce(0, +) / Double(ys.count)
        let sxx = zip(xs, xs).map { ($0 - mx) * ($1 - mx) }.reduce(0, +)
        guard sxx > 0 else { return nil }
        let sxy = zip(xs, ys).map { ($0 - mx) * ($1 - my) }.reduce(0, +)
        return -(sxy / sxx)
    }

    /// The span actually covered, in hours.
    public var coveredHours: Double {
        guard let first = samples.first, let last = samples.last else { return 0 }
        return (last.at - first.at) / 3_600
    }

    /// The report line for this run on its own. Only an "Amika idle" run is judged against the 23.2 budget.
    public func result(at now: TimeInterval) -> LabResult {
        let check: LabCheck = device == .phone ? .batteryPhone : .batteryWatch
        var result = LabResult.number(check, drainPerHour, samples: samples.count, label: label, at: now)
        if kind != .amikaIdle, result.status != .notMeasured {
            result.status = .info
            result.budget = nil
            result.budgetSource = nil
        }
        return result
    }

    /// Every battery line for one device from all its runs, whatever order they ran in:
    /// - drain: the latest "Amika idle" run with a drain (judged), else the latest run with one (measured only);
    /// - extra over 4 h: the latest Amika run (idle, else custom) against the latest baseline, either one first;
    /// - after 8 h (Watch): the latest Amika idle run that qualifies.
    /// Lines that cannot be worked out are "not measured".
    public static func results(_ runs: [BatteryRun], device: LabDevice, at now: TimeInterval) -> [LabResult] {
        let mine = runs.filter { $0.device == device }
        let drainCheck: LabCheck = device == .phone ? .batteryPhone : .batteryWatch
        let extraCheck: LabCheck = device == .phone ? .batteryPhoneExtra4h : .batteryWatchExtra4h
        let measured = mine.filter { $0.drainPerHour != nil }
        let drainRun = measured.last { $0.kind == .amikaIdle } ?? measured.last
        var out = [drainRun?.result(at: now) ?? .notMeasured(drainCheck)]
        let amika = measured.last { $0.kind == .amikaIdle } ?? measured.last { $0.kind == .custom }
        if let amika, let baseline = measured.last(where: { $0.kind == .baseline }) {
            out.append(extraOver4h(run: amika, baseline: baseline, at: now))
        } else {
            out.append(.notMeasured(extraCheck))
        }
        if device == .watch {
            out.append(mine.reversed().lazy.map { $0.eightHourResult(at: now) }.first { $0.status != .notMeasured }
                       ?? .notMeasured(.batteryWatch8h))
        }
        return out
    }

    /// Spec 8.2 / 16.11: extra drain over 4 hours compared to a baseline run on the same device.
    public static func extraOver4h(run: BatteryRun, baseline: BatteryRun, at now: TimeInterval) -> LabResult {
        let check: LabCheck = run.device == .phone ? .batteryPhoneExtra4h : .batteryWatchExtra4h
        guard run.device == baseline.device, baseline.kind == .baseline, let a = run.drainPerHour, let b = baseline.drainPerHour else {
            return .notMeasured(check)
        }
        return LabResult.number(check, (a - b) * 4, samples: run.samples.count + baseline.samples.count, label: run.label, at: now)
    }

    /// The 8-hour check starts from a full battery: below this first reading the level left at 8 h says nothing.
    public static let eightHourStartLevel = 0.95

    /// Spec 23.3: "Run Amika for 8h with hourly ON, no Talk", the Watch must still have at least 20%. Judged only
    /// on an "Amika idle" run (Baseline has no Amika, Custom may include Talk) that really covered 8 hours and
    /// started at 95% or more.
    public func eightHourResult(at now: TimeInterval) -> LabResult {
        guard device == .watch, kind == .amikaIdle, coveredHours >= 8, !chargedDuringRun, let first = samples.first,
              first.level >= Self.eightHourStartLevel else {
            return .notMeasured(.batteryWatch8h)
        }
        let atEight = samples.last(where: { $0.at - first.at <= 8 * 3_600 + Self.sampleInterval }) ?? samples.last!
        return LabResult.number(.batteryWatch8h, atEight.level * 100, samples: samples.count, label: label, at: now)
    }
}

// MARK: - wake word (Always Listening, D-007)

/// The 20-try guided test plus the false-wake counter. The detector itself belongs to Always Listening; the Lab
/// only counts. Without a detector in the build, the test is not offered and stays "not measured".
public struct WakeWordTally: Codable, Sendable, Equatable {
    public static let tries = 20
    public static let window: TimeInterval = 5

    public var wakes = 0
    public var falseWakes = 0
    public var trial = 0
    public var hits = 0
    public var misses = 0
    /// When the current try's window opened, nil between tries.
    public var windowOpenedAt: TimeInterval?

    public init() {}

    public var testFinished: Bool { trial >= Self.tries && windowOpenedAt == nil }

    /// Opens the window for the next try ("Say the wake word now"). Returns false when all 20 are done.
    public mutating func startTry(now: TimeInterval) -> Bool {
        guard trial < Self.tries, windowOpenedAt == nil else { return false }
        trial += 1
        windowOpenedAt = now
        return true
    }

    /// The detector fired. Inside a try's window it is a hit; outside one it only counts as a wake.
    public mutating func wake(now: TimeInterval) {
        wakes += 1
        if let opened = windowOpenedAt, now - opened <= Self.window {
            hits += 1
            windowOpenedAt = nil
        }
    }

    /// Call on a timer: a try whose window passed with no wake is a miss.
    public mutating func tick(now: TimeInterval) {
        if let opened = windowOpenedAt, now - opened > Self.window {
            misses += 1
            windowOpenedAt = nil
        }
    }

    /// The user marks a wake that happened without the wake word.
    public mutating func markFalseWake() { falseWakes += 1 }

    public func results(at now: TimeInterval) -> [LabResult] {
        let done = hits + misses
        var test = done == 0 ? LabResult.notMeasured(.wakeWordTest) : LabResult.manual(.wakeWordTest, passed: hits, tries: done, at: now)
        // Pass needs all 20 tries heard (docs/LAB.md); a perfect run cut short is measured, not passed.
        if test.status == .pass && done < Self.tries { test.status = .info }
        // False wakes are a count the user keeps; reported (info) once any wake happened or one was marked.
        let falseResult = (wakes == 0 && falseWakes == 0) ? LabResult.notMeasured(.wakeFalse)
            : LabResult(check: .wakeFalse, status: .info, samples: wakes, value: Double(falseWakes), measuredAt: now)
        return [test, falseResult]
    }
}

// MARK: - the report

/// Everything the Lab measured, for the iPhone summary, POST /diagnostics and the markdown export.
public struct LabReport: Codable, Sendable, Equatable {
    public var runId: String
    public var createdAt: String
    public var appVersion: String
    public var phoneOS: String?
    public var watchOS: String?
    public var results: [LabResult]

    enum CodingKeys: String, CodingKey {
        case results
        case runId = "run_id", createdAt = "created_at", appVersion = "app_version", phoneOS = "phone_os", watchOS = "watch_os"
    }

    public init(runId: String = UUID().uuidString, createdAt: String, appVersion: String, phoneOS: String? = nil,
                watchOS: String? = nil, results: [LabResult]) {
        self.runId = runId
        self.createdAt = createdAt
        self.appVersion = appVersion
        self.phoneOS = phoneOS
        self.watchOS = watchOS
        self.results = results
    }

    /// Every check in catalogue order: the newest result for it, or "not measured".
    public static func merged(_ results: [LabResult]) -> [LabResult] {
        LabCheck.allCases.map { check in
            results.filter { $0.check == check && $0.status != .notMeasured }.max { $0.measuredAt < $1.measuredAt }
                ?? .notMeasured(check)
        }
    }

    public var measuredCount: Int { results.filter { $0.status != .notMeasured }.count }
    public var failCount: Int { results.filter { $0.status == .fail }.count }

    public var headline: String {
        "\(measuredCount) of \(results.count) measured · \(results.filter { $0.status == .pass }.count) pass · \(failCount) fail"
    }

    public func markdown() -> String {
        var lines = [
            "# Amika Lab report", "",
            "- Run: `\(runId)`", "- Created: \(createdAt)", "- App: \(appVersion)",
            "- iPhone: \(phoneOS ?? "unknown") · Watch: \(watchOS ?? "unknown")",
            "- \(headline)", "",
            "| Check | Device | Result | Status | Budget |", "|---|---|---|---|---|",
        ]
        for r in results {
            let budget = r.check.budget.map { "\($0.what) (spec \($0.source))" } ?? "none in spec"
            let label = r.label.map { " — \(LabReport.escape($0))" } ?? ""
            lines.append("| \(r.check.title)\(label) | \(r.device.rawValue) | \(r.summary) | \(r.status.label) | \(budget) |")
        }
        let known = results.filter(\.missesBudgetByHalf)
        if !known.isEmpty {
            lines += ["", "## Known issues (miss the budget by more than 50%, spec 23.2)", ""]
            lines += known.map { "- \($0.check.title): \($0.summary)" }
        }
        lines += ["", "Everything marked \"not measured\" has no number yet: run its check (docs/LAB.md). Nothing here is estimated.", ""]
        return lines.joined(separator: "\n")
    }

    static func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "|", with: "/").replacingOccurrences(of: "\n", with: " ")
    }

    /// JSON for POST /diagnostics (snake_case, as the Bridge's schema).
    public func json() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(self)
    }
}

/// GET /diagnostics: the stored runs, newest first.
public struct DiagnosticsList: Codable, Sendable, Equatable {
    public var runs: [LabReport]
}

/// POST /diagnostics answer.
public struct DiagnosticsStored: Codable, Sendable, Equatable {
    public var ok: Bool
    public var runId: String
    public var stored: Int

    enum CodingKeys: String, CodingKey {
        case ok, stored
        case runId = "run_id"
    }
}

// MARK: - wake engines compared (Lite Amika, docs/LITE.md)

/// Counts, per speech engine, the wakes on snippets the user marked as a no-wake-word run. Only counts: never text.
public struct WakeEngineTally: Codable, Sendable, Equatable {
    public private(set) var running = false
    public private(set) var snippets = 0
    public private(set) var analyzerWakes = 0
    public private(set) var sfSpeechWakes = 0
    /// Snippets where SpeechAnalyzer could not run (not available, model not installed): not counted for it.
    public private(set) var analyzerMissing = 0
    public private(set) var sfSpeechMissing = 0

    public init() {}

    public mutating func start() { self = WakeEngineTally(); running = true }
    public mutating func stop() { running = false }

    /// One snippet: whether each engine would have woken (nil: that engine gave no answer).
    public mutating func record(analyzer: Bool?, sfSpeech: Bool?) {
        guard running else { return }
        snippets += 1
        if let analyzer { if analyzer { analyzerWakes += 1 } } else { analyzerMissing += 1 }
        if let sfSpeech { if sfSpeech { sfSpeechWakes += 1 } } else { sfSpeechMissing += 1 }
    }

    /// The two Lab rows. An engine that answered no snippet is "not measured".
    public func results(at now: TimeInterval) -> [LabResult] {
        [row(.wakeFalseAnalyzer, wakes: analyzerWakes, answered: snippets - analyzerMissing, at: now),
         row(.wakeFalseSFSpeech, wakes: sfSpeechWakes, answered: snippets - sfSpeechMissing, at: now)]
    }

    private func row(_ check: LabCheck, wakes: Int, answered: Int, at now: TimeInterval) -> LabResult {
        guard answered > 0 else { return LabResult(check: check, status: .notMeasured, samples: 0, measuredAt: now) }
        return LabResult(check: check, status: .info, samples: answered, value: Double(wakes), measuredAt: now)
    }
}

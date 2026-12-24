import Foundation

// Her checkup's report (docs/briefs/checkup.md items 2 and 4): plain text, one line per check with its number and
// its verdict against the bar. Nothing personal leaves in it: every line is made here from a fixed label, a number
// and a fixed note, and the header holds only the app's build, the iOS and watchOS versions and her model's name,
// each let through only when it has the shape it must have. No free text a probe returns ever reaches the text.

public enum CheckupVerdict: String, Codable, Sendable, Equatable {
    case pass = "PASS", fail = "FAIL", timedOut = "TIMED OUT", notMeasured = "NOT MEASURED", error = "ERROR"
    /// Her hands: a permission or a switch is off, so it was not tried. The row names it.
    case blocked = "BLOCKED"
}

/// A note beside a number: always one of these, never text from a probe.
public enum CheckupNote: String, Codable, Sendable, Equatable {
    case notInstalled = "not installed"
    case unreachable = "not reachable"
    case noWatch = "no Watch paired"
    case thisLaunch = "this launch"
    case noBattery = "no battery reading"
    case checksumBad = "checksum bad"
    case checksumGood = "checksum good"
    case noChecksum = "no checksum to check"
    case cancelled = "cancelled"
    case simulator = "simulator"
    case notInThisBuild = "not in this build"
    case hangWatchOff = "hang watch off"
    case noAnswer = "no answer within the bar"
    case neverRan = "has not run yet"
    case debugBuild = "debug build"
    case damaged = "damaged, being sent again"
    case noRoom = "not enough memory to load it"
    case noAppGroup = "no App Group in this build"
    case notAsHome = "not as Home"
    /// Her look is imported and set aside after a crash (Safe Mode, or its own guard): one still picture, or the glow.
    case lookResting = "resting after a crash"
    /// Her art pack is kept and cannot be read.
    case lookDamaged = "art pack damaged, import it again"
    /// A number no device gives (a planted or broken reading): it is left out, not printed.
    case outOfRange = "out of range"
    /// The process was started by iOS (prewarm, a background relaunch), not by a tap: its start-to-active time is
    /// not a cold launch.
    case notForegroundLaunch = "not a foreground cold launch"
}

public enum CheckupUnit: String, Codable, Sendable, Equatable {
    case ms, tokensPerSecond = "tok/s", mb = "MB", percent = "%", count = "", ratio = "of 1", hours = "h"

    /// What a reading in this unit can be on an iPhone and its Watch. A value outside it is a broken or planted
    /// reading (review-63: an epoch printed as `launch cold: 1797870240000 ms`): the line says "out of range".
    public var plausible: ClosedRange<Double> {
        switch self {
        case .ms: 0...3_600_000  // an hour: every check is bounded well under it
        case .tokensPerSecond: 0...100_000
        case .mb: 0...1_048_576  // 1 TB
        case .percent, .ratio: 0...1
        case .count: 0...1_000_000
        case .hours: 0...87_600  // ten years
        }
    }
}

public enum CheckupCheck: String, Codable, Sendable, Equatable, CaseIterable {
    case launchCold = "launch cold"
    case launchWarm = "launch warm"
    case mindLoad = "mind load"
    case mindAnswered = "mind answered in"
    case mindFirstToken = "mind first token"
    case mindTokensPerSecond = "mind tokens per second"
    case herFirstWord = "her turn, Send to first word"
    case herLoad = "her turn, model load"
    case herPrefix = "her turn, her prefix built or restored"
    case herPromptRead = "her turn, prompt tokens read"
    case herReadSpeed = "her turn, prompt read speed"
    case herWriteSpeed = "her turn, write speed"
    case herGap = "her turn, longest wait between tokens"
    case herOnToken = "her turn, the app's own time in her tokens"
    case herThreads = "her turn, threads"
    case herCores = "her turn, cores"
    case peakFootprint = "peak memory (phys_footprint)"
    case thermalWorst = "thermal state, worst"
    case batteryUsed = "battery used"
    case voiceFirstAudio = "voice first audio"
    case speechToText = "speech to text, words heard"
    case crisisCard = "crisis line brings the card"
    case crisisOrdinary = "ordinary line brings no card"
    case crisisVerdictTime = "crisis verdict time, slowest"
    case watchReachable = "Watch reachable"
    case watchRoundTrip = "Watch ping round trip"
    case watchScreenFile = "file: crisis screen on the Watch"
    case watchScreenLines = "Watch crisis screen, made-up lines unlike the iPhone"
    case watchScreenTime = "Watch crisis screen, 40-word turn, slowest 1 in 20"
    case watchScreenMemory = "Watch memory spare after 200 reads"
    case watchScreenBattery = "Watch battery used by 200 reads"
    case herLook = "her look"
    case fileMind = "file: her mind"
    case fileVoice = "file: her voice"
    case fileCrisis = "file: crisis screen"
    case hangs = "main-thread hangs over 250 ms"
    case freezeProbeCost = "freeze probe's processor time in a minute"
    case errors = "errors caught"
    case diagnosticsCrashes = "crashes since last checkup"
    case diagnosticsHangs = "hangs over 8 s since last checkup"
    case nightPass = "since iOS last ran her nightly pass"
    case nightAny = "since her memory was last tidied, by iOS or an automation"
    case lockVisit = "since she last came to the Lock Screen at their time"
    /// One thing her hands do, done with a made-up item and read back from the system's store (HandsCheck).
    case herHands = "her hands"
    case handsLeft = "her hands, made-up items left behind"
}

public struct CheckupBar: Codable, Sendable, Equatable {
    public enum Direction: String, Codable, Sendable { case atMost = "<=", atLeast = ">=" }
    public var direction: Direction
    public var limit: Double
    public init(_ direction: Direction, _ limit: Double) { (self.direction, self.limit) = (direction, limit) }
    public static func atMost(_ limit: Double) -> CheckupBar { CheckupBar(.atMost, limit) }
    public static func atLeast(_ limit: Double) -> CheckupBar { CheckupBar(.atLeast, limit) }
    public func passes(_ value: Double) -> Bool { direction == .atMost ? value <= limit : value >= limit }
}

/// What one surface shows of her (docs/briefs/one-look.md): never a name or a path, only which look and the start of
/// the art pack's version hash.
public struct CheckupLook: Codable, Sendable, Equatable {
    public var surface: HerSurface
    /// nil: not known here (no Watch paired).
    public var look: HerLook?
    public var packVersion: String?
    public var note: CheckupNote?

    public init(_ surface: HerSurface, look: HerLook?, packVersion: String? = nil, note: CheckupNote? = nil) {
        (self.surface, self.look, self.packVersion, self.note) = (surface, look, Self.hash(packVersion), note)
    }

    /// A widget, Live Activity or complication: `look` is what it would show, `shared` whether it can read the art at
    /// all (HerLook.extensionsShare).
    public static func inExtension(_ surface: HerSurface, look: HerLook, packVersion: String?, shared: Bool) -> CheckupLook {
        guard shared else { return CheckupLook(surface, look: .placeholder, note: .noAppGroup) }
        return CheckupLook(surface, look: look, packVersion: packVersion)
    }

    /// The version's first eight characters when it is a hash, else nothing.
    static func hash(_ s: String?) -> String? {
        guard let s, s.count >= 8, s.allSatisfy({ $0.isASCII && $0.isHexDigit }) else { return nil }
        return String(s.prefix(8))
    }

    /// Her art shows: pass. Nothing is imported at all: not measured. Home has her and this surface has only the
    /// glow (a 3D model with no art pack, or no App Group): fail.
    func verdict(home: HerLook?) -> CheckupVerdict {
        guard let look else { return .notMeasured }
        if look != .placeholder { return .pass }
        return (home ?? .placeholder) == .placeholder ? .notMeasured : .fail
    }
}

/// One line of the report.
public struct CheckupResult: Codable, Sendable, Equatable {
    public var check: CheckupCheck
    /// Which one of several (turn 3, ping 2), counted from 1; nil for a single check.
    public var index: Int?
    public var value: Double?
    public var unit: CheckupUnit
    public var bar: CheckupBar?
    public var verdict: CheckupVerdict
    public var note: CheckupNote?
    /// The `herLook` lines: the surface and what it shows.
    public var look: CheckupLook?
    /// The `her turn` lines: which way the turn was run (CheckupHerStage); nil on every other line.
    public var stage: CheckupHerStage?
    /// The `her hands` lines: which ability, and what became of it.
    public var hand: HandsProof?

    public init(_ look: CheckupLook, home: HerLook?) {
        let verdict = look.verdict(home: home)
        self.init(.herLook, value: nil, unit: .count, bar: nil, verdict: verdict, note: look.note ?? (verdict == .fail ? .notAsHome : nil))
        self.look = look
    }

    public init(_ check: CheckupCheck, index: Int? = nil, value: Double?, unit: CheckupUnit, bar: CheckupBar?,
                verdict: CheckupVerdict? = nil, note: CheckupNote? = nil) {
        (self.check, self.index, self.value, self.unit, self.bar, self.note) = (check, index, value, unit, bar, note)
        if let value, value.isFinite, !unit.plausible.contains(value) {
            (self.value, self.verdict, self.note) = (nil, .notMeasured, .outOfRange)
        } else if let verdict {
            self.verdict = verdict
        } else if let value, value.isFinite {
            self.verdict = bar.map { $0.passes(value) ? .pass : .fail } ?? .pass
        } else {
            self.verdict = .notMeasured
        }
    }

    /// A step that did not end in time.
    public static func timedOut(_ check: CheckupCheck, index: Int? = nil, unit: CheckupUnit, bar: CheckupBar?) -> CheckupResult {
        CheckupResult(check, index: index, value: nil, unit: unit, bar: bar, verdict: .timedOut)
    }

    public var line: String {
        if let look {
            // Without the App Group nothing is known of an import there, and a resting or damaged look is imported.
            let glow = look.look == .placeholder && (note == .lookResting || note == .lookDamaged)
            let shown = note == .noAppGroup || glow ? "Soft glow"
                : look.look?.line(packVersion: CheckupLook.hash(look.packVersion)) ?? "-"
            return "\(check.rawValue), \(look.surface.title): \(shown) \(verdict.rawValue)" + (note.map { " [\($0.rawValue)]" } ?? "")
        }
        if let hand { return "\(check.rawValue), \(hand.ability.title): \(hand.words) \(verdict.rawValue)" }
        var out = check.rawValue
        if let index { out += " #\(index)" }
        if let stage { out += " (\(stage.rawValue))" }
        out += ": "
        if let value, value.isFinite {
            out += CheckupReport.number(value, unit)
        } else {
            out += "-"
        }
        if let bar { out += " (bar \(bar.direction.rawValue) \(CheckupReport.number(bar.limit, unit)))" }
        out += " \(verdict.rawValue)"
        if let note { out += " [\(note.rawValue)]" }
        return out
    }
}

/// What the header may say about where the checkup ran. Each field is checked for its shape when the report is
/// written; one that fails it reads "unknown".
public struct CheckupEnvironment: Codable, Sendable, Equatable {
    public var appVersion: String?
    public var appBuild: String?
    public var iosVersion: String?
    public var watchOSVersion: String?
    public var modelName: String?
    public var simulator: Bool

    public init(appVersion: String?, appBuild: String?, iosVersion: String?, watchOSVersion: String?, modelName: String?,
                simulator: Bool = false) {
        (self.appVersion, self.appBuild, self.iosVersion, self.watchOSVersion, self.modelName, self.simulator) =
            (appVersion, appBuild, iosVersion, watchOSVersion, modelName, simulator)
    }
}

public struct CheckupReport: Codable, Sendable, Equatable {
    public var environment: CheckupEnvironment
    public var results: [CheckupResult]
    public var cancelled: Bool
    /// Only her hands were tried (Test Her Hands): not a whole checkup.
    public var handsOnly: Bool?

    public init(environment: CheckupEnvironment, results: [CheckupResult], cancelled: Bool = false, handsOnly: Bool = false) {
        (self.environment, self.results, self.cancelled, self.handsOnly) = (environment, results, cancelled, handsOnly ? true : nil)
    }

    /// Her hands' rows, one for each ability tried.
    public var hands: [HandsProof] { results.compactMap(\.hand) }

    public static let title = "Amika checkup"

    /// What a run leaves on the iPhone, said in every report (review-63 item 2). Everything else it touches is made
    /// side-effect free: no speech assets are asked for, her voice's Lab timings and the 3D mouth plan skip its lines,
    /// and nothing reaches her memory, learning, chat, recaps or notifications (CheckupSeal).
    public static let leavesBehind = "leaves behind: her mind's loads and replies in the Lab's mind counts; "
        + "crash-shield's marks while her voice and mind run"

    /// The report as it is shown and shared: no date, no name, no place, no identifier.
    public var text: String { render(environment: Self.cleaned(environment)) }

    /// The text from an environment as given (tests only: the leak test shows its check bites on this).
    func render(environment env: CheckupEnvironment) -> String {
        var lines = [Self.title]
        let os = "iOS \(env.iosVersion ?? "unknown")" + (env.simulator ? " (simulator)" : "")
        lines.append("app \(env.appVersion ?? "unknown") (\(env.appBuild ?? "unknown")) | \(os) | watchOS \(env.watchOSVersion ?? "none") | mind \(env.modelName ?? "none")")
        lines.append(contentsOf: results.map(\.line))
        let count = { (v: CheckupVerdict) in results.filter { $0.verdict == v }.count }
        var summary = "summary: \(count(.pass)) pass, \(count(.fail)) fail, \(count(.timedOut)) timed out, "
            + "\(count(.error)) error, \(count(.notMeasured)) not measured"
        if count(.blocked) > 0 { summary += ", \(count(.blocked)) blocked" }
        if cancelled { summary += " (cancelled before the end)" }
        lines.append(summary)
        if handsOnly != true { lines.append(Self.leavesBehind) }
        return lines.joined(separator: "\n")
    }

    /// Each header field kept only in the shape it must have: versions "27.2.1", a build "35", a model name that
    /// starts with a known open model family. Anything else is "unknown": a version or build as nil, a mind that is
    /// there but not named as one of hers as the word itself (the Release probe's small test model reads so).
    public static func cleaned(_ env: CheckupEnvironment) -> CheckupEnvironment {
        CheckupEnvironment(appVersion: version(env.appVersion), appBuild: build(env.appBuild), iosVersion: version(env.iosVersion),
                           watchOSVersion: version(env.watchOSVersion), modelName: env.modelName.map { model($0) ?? "unknown" }, simulator: env.simulator)
    }

    static func version(_ s: String?) -> String? { dotted(s, parts: 1...4, digits: 3) }

    static func build(_ s: String?) -> String? { dotted(s, parts: 1...3, digits: 6) }

    /// "27.2.1": `parts` groups of 1 to `digits` ASCII digits joined by dots, and nothing else.
    static func dotted(_ s: String?, parts: ClosedRange<Int>, digits: Int) -> String? {
        guard let s else { return nil }
        let groups = s.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.contains(groups.count),
              groups.allSatisfy({ (1...digits).contains($0.count) && $0.allSatisfy(\.isASCIIDigitChar) }) else { return nil }
        return s
    }

    /// The open model families her mind can be (phone_models.json, phone-bakeoff's candidates).
    public static let modelFamilies = ["gemma", "qwen", "llama", "phi", "smollm", "mistral", "granite", "ministral"]
    /// What may follow the family: version and size marks only.
    /// "qat": quantization-aware trained (her new mind, gemma-4-12b-it-qat-q4_0; mind-up).
    static let modelMarks: Set<String> = ["it", "instruct", "chat", "gguf", "k", "m", "s", "l", "xl", "f16", "bf16", "mlx", "qat"]

    static func model(_ s: String?) -> String? {
        guard let s, (1...64).contains(s.count),
              s.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || "._-".contains($0)) }) else { return nil }
        let lower = s.lowercased()
        guard let family = modelFamilies.first(where: { lower.hasPrefix($0) }) else { return nil }
        for part in lower.dropFirst(family.count).split(whereSeparator: { "._-".contains($0) }).map(String.init) {
            if modelMarks.contains(part) || sizeMark(part) { continue }
            return nil
        }
        return s
    }

    /// "3", "4b", "270m", "q4", "iq3", "3n", "e4b": digits with at most one letter before and one after.
    static func sizeMark(_ p: String) -> Bool {
        var chars = Array(p)
        if let first = chars.first, first.isLetter { chars.removeFirst(); if p.hasPrefix("iq") { chars.removeFirst() } }
        if let last = chars.last, last.isLetter { chars.removeLast() }
        return !chars.isEmpty && chars.count <= 4 && chars.allSatisfy(\.isASCIIDigitChar)
    }

    static func number(_ value: Double, _ unit: CheckupUnit) -> String {
        let n: String
        switch unit {
        case .ms, .mb, .count: n = String(Int(min(max(value, -1e15), 1e15).rounded()))  // clamped: Int() traps past Int.max
        case .tokensPerSecond, .hours: n = String(format: "%.1f", value)
        case .percent: n = String(format: "%.1f", value * 100)
        case .ratio: n = String(format: "%.2f", value)
        }
        switch unit {
        case .count: return n
        case .percent: return n + "%"
        default: return n + " " + unit.rawValue
        }
    }
}

extension Character {
    /// 0 to 9 and nothing else (Character.isNumber also takes other scripts' digits and fractions).
    var isASCIIDigitChar: Bool { isASCII && isNumber }
}

import Foundation

// speed-root (the lead, 2026-12-23): the checkup's mind rows ask her model a two-message prompt with no prefix, so
// they say how quick her engine is and nothing about her turn: reading her fixed prefix (about 2,500 tokens), restoring
// it, the load a return to the app pays, and how long a person waits from Send to her first word. These rows run her
// real prompt (her persona's prefix, her sampling) on a made-up line, with no memory of the person and no history,
// through her governor, four ways. The stage marks a Mac probe prints are compiled for the simulator only; these rows
// carry the same split on a real phone, in the report itself.

/// The four ways her turn is run.
public enum CheckupHerStage: String, Codable, Sendable, Equatable, CaseIterable {
    /// Her model unloaded first: the turn pays the load and restores her prefix (or reads all of it when no state
    /// file of it is there).
    case cold
    /// Unloaded, then loaded ahead and her prefix read ahead as the app does on a return (D-27832, D-27836): the turn
    /// reads only its own words.
    case primed
    /// The turn after that: her engine holds her prefix and the turn before.
    case warm
    /// Off the GPU for five seconds as when they switch apps, then back and sent at once, before any load ahead.
    case back = "after 5 s away"

    /// The made-up line each stage sends (nobody's words).
    public var line: String {
        switch self {
        case .cold: "What is a good name for a paper boat?"
        case .primed: "Say one kind thing about rainy mornings."
        case .warm: "And one about sunny ones?"
        case .back: "What colour is a ripe lemon?"
        }
    }

    /// Seconds off the GPU before `back`'s turn.
    public static let awaySeconds = 5.0
}

/// What the device gives back for one of her turns.
public struct CheckupHerTurnNumbers: Sendable, Equatable {
    /// From the ask to her first word: the wait for her engine, the load and the reading are in it.
    public var firstWordMs: Double
    /// Her engine's record of the reply (MindGovernor.lastTurn).
    public var record: MindTurnRecord
    /// ProcessInfo.activeProcessorCount.
    public var cores: Int

    public init(firstWordMs: Double, record: MindTurnRecord, cores: Int) {
        (self.firstWordMs, self.record, self.cores) = (firstWordMs, record, cores)
    }
}

/// When her first word came, noted once from her engine's thread.
public final class CheckupFirstWord: @unchecked Sendable {
    private let lock = NSLock()
    private var at: Double?
    private let clock: @Sendable () -> Double

    /// `clock`: seconds that only go forward (the system's uptime).
    public init(clock: @escaping @Sendable () -> Double = { ProcessInfo.processInfo.systemUptime }) { self.clock = clock }

    /// The time now, for the start of the wait.
    public func now() -> Double { clock() }

    /// A word came: only the first is kept.
    public func note() { lock.withLock { if at == nil { at = clock() } } }

    /// Milliseconds from `start` to the first word; nil when none came.
    public func ms(since start: Double) -> Double? { lock.withLock { at.map { max(0, $0 - start) * 1000 } } }
}

public enum CheckupHerTurn {
    /// Tokens her reply may write here: enough for two sentences, so the write speed is read over real text.
    public static let replyTokens = 96

    /// Her turn's request: her fixed prefix as the app's prime lays it out (BrainPersona.primeRequest) and `line` as
    /// the one message after it, with her own sampling. Nothing of the person, her memory or her history.
    public static func request(prime: MindRequest, line: String, seed: UInt32 = 1) -> MindRequest {
        var sampling = MindSampling.her(seed: seed)
        sampling.maxTokens = replyTokens
        return MindRequest(messages: prime.prefix + [MindMessage(role: "user", content: line)], prefixCount: prime.prefixCount,
                           sampling: sampling)
    }

    /// Puts her engine where `stage` starts, with the governor's own calls; blocks while it loads and reads, so not
    /// for the main thread. `back`'s five seconds off the GPU are the device's to make (it knows whether the app is
    /// still in front): nothing here.
    public static func prepare(_ stage: CheckupHerStage, governor: MindGovernor, prime: MindRequest) throws {
        switch stage {
        case .cold:
            governor.release()
        case .primed:
            governor.release()
            _ = try governor.loadAhead()
            _ = try governor.prime(prime)
        case .warm, .back:
            break
        }
    }

    /// Her turn itself: blocks until her reply ends. Throws `NoWord` when she wrote nothing or the record is not this
    /// reply's.
    public static func ask(_ stage: CheckupHerStage, governor: MindGovernor, prime: MindRequest, ticket: MindTicket?,
                           cores: Int = ProcessInfo.processInfo.activeProcessorCount) throws -> CheckupHerTurnNumbers {
        let request = request(prime: prime, line: stage.line)
        let first = CheckupFirstWord()
        let start = first.now()
        _ = try governor.reply(request, ticket: ticket) { _ in first.note(); return true }
        guard let record = governor.lastTurn, record.prefixCount == request.prefixCount, record.generatedTokens > 0,
              let ms = first.ms(since: start) else { throw NoWord() }
        return CheckupHerTurnNumbers(firstWordMs: ms, record: record, cores: cores)
    }

    public struct NoWord: Error { public init() {} }

    /// Prompt tokens read a second, by llama.cpp's own clock for every token it read (a built prefix included); nil
    /// when nothing was read or timed.
    public static func readSpeed(_ r: MindTurnRecord) -> Double? {
        guard r.readTokens > 0, r.llamaPrefillMs > 0 else { return nil }
        return Double(r.readTokens) / (r.llamaPrefillMs / 1000)
    }

    /// Her prefix's own time in the reply: built (read, saved, read back), restored from its file, or none (reused).
    public static func prefixMs(_ r: MindTurnRecord) -> Double {
        switch r.prefixUse {
        case .built: (r.prefixBuildMs ?? 0) + (r.prefixSaveMs ?? r.restoreMs)
        case .restored: r.restoreMs
        default: 0
        }
    }

    /// The first-word bar of a stage, ms; nil: read, not judged. Provisional until an iPhone has run these rows: the
    /// only numbers behind them are a Linux machine's and the checkup's own short turns on one iPhone 17 Pro Max
    /// (load 1.2 s, first token under 0.3 s). Primed and warm are held to the bar the checkup already holds a first
    /// token to; a return adds a load and her prefix's restore; a cold turn may have to read her whole prefix, which
    /// no phone has been timed at.
    public static func firstWordBar(_ stage: CheckupHerStage) -> CheckupBar? {
        switch stage {
        case .cold: nil
        case .primed, .warm: .atMost(CheckupBars.firstTokenMs)
        case .back: .atMost(CheckupBars.herBackFirstWordMs)
        }
    }

    /// The report's lines for one of her turns.
    public static func rows(_ stage: CheckupHerStage, _ n: CheckupHerTurnNumbers) -> [CheckupResult] {
        let r = n.record
        func row(_ check: CheckupCheck, _ value: Double?, _ unit: CheckupUnit, _ bar: CheckupBar? = nil) -> CheckupResult {
            var result = CheckupResult(check, value: value, unit: unit, bar: bar)
            result.stage = stage
            return result
        }
        return [
            row(.herFirstWord, n.firstWordMs, .ms, firstWordBar(stage)),
            row(.herLoad, r.loadMs ?? 0, .ms),
            row(.herPrefix, prefixMs(r), .ms),
            row(.herPromptRead, Double(r.readTokens), .count),
            row(.herReadSpeed, readSpeed(r), .tokensPerSecond),
            row(.herWriteSpeed, r.generatedTokens > 1 ? r.decodeTokensPerSecond : nil, .tokensPerSecond,
                .atLeast(CheckupBars.tokensPerSecond)),
            row(.herGap, r.maxGapMs, .ms),
            row(.herOnToken, r.onTokenMs, .ms),
            row(.herThreads, r.threads.map(Double.init), .count),
            row(.herCores, Double(n.cores), .count),
        ]
    }

    /// A stage that gave no numbers: one line saying so.
    public static func missing(_ stage: CheckupHerStage, verdict: CheckupVerdict?, note: CheckupNote? = nil) -> CheckupResult {
        var result = CheckupResult(.herFirstWord, value: nil, unit: .ms, bar: firstWordBar(stage), verdict: verdict, note: note)
        result.stage = stage
        return result
    }
}

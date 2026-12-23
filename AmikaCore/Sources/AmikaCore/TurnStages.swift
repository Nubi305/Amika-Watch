import Foundation

// crash-hunt stall step 1 (the lead's R-27801 task): where her on-device reply spends its time. Her mind's reply passes
// marks here (the request built, waiting for the engine, the load, the first token, every 10th token, the end); with
// no sink set (every device build: only the iPhone's Release probe on the simulator sets one) a mark costs one read.
// A mark says a stage, seconds since the turn's first mark and a count: never her words or theirs.

public enum TurnStages {
    /// Where marks go (the probe's log). Set once at launch, before any turn.
    nonisolated(unsafe) public static var sink: (@Sendable (String) -> Void)?

    private static let lock = NSLock()
    nonisolated(unsafe) private static var startedAt: Double?
    nonisolated(unsafe) private static var marked: Set<String> = []
    /// Seconds since boot (a steady clock; tests never read it: they read the lines a sink gets).
    nonisolated(unsafe) static var now: @Sendable () -> Double = { ProcessInfo.processInfo.systemUptime }

    /// A new turn: later marks count from here.
    public static func begin(_ what: String) {
        guard let sink else { return }
        let t = now()
        lock.lock(); startedAt = t; marked = []; lock.unlock()
        sink("STAGE \(what) t=0.000")
    }

    /// A stage of the current turn, with an optional count (tokens, milliseconds).
    public static func mark(_ stage: String, _ detail: String = "") {
        guard let sink else { return }
        let t = now()
        lock.lock(); let start = startedAt; lock.unlock()
        let since = start.map { String(format: "%.3f", t - $0) } ?? "?"
        sink("STAGE \(stage) t=\(since)" + (detail.isEmpty ? "" : " \(detail)"))
    }

    /// The stage log's clock, for `markSlow` (nil with no sink: nothing is timed then).
    public static func started() -> Double? { sink == nil ? nil : now() }

    /// The lead's freeze-root proof C: a step on the main thread (her pet's publish, the voice's start, one stream
    /// event) marked with its milliseconds when it took over `over` seconds, from `started()`.
    public static func markSlow(_ stage: String, from start: Double?, over limit: Double = 0.05, _ detail: String = "") {
        guard let start, sink != nil else { return }
        let took = now() - start
        guard took > limit else { return }
        mark(stage, "ms=\(Int((took * 1000).rounded()))" + (detail.isEmpty ? "" : " \(detail)"))
    }

    /// A stage marked only the first time in a turn (the first chunk shown, of many).
    public static func markOnce(_ stage: String, _ detail: String = "") {
        guard sink != nil else { return }
        lock.lock(); let first = marked.insert(stage).inserted; lock.unlock()
        if first { mark(stage, detail) }
    }
}

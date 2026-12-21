import Foundation

/// watch-link step 5: one Watch Talk turn in Amika Lab. Numbers only: its place in the log, the time from the end of the
/// user's recording to her first sound, and whether she answered. No words, no ids, no audio.
public struct WatchTurnRecord: Sendable, Equatable, Codable {
    /// 1 for the first turn logged since launch.
    public var turn: Int
    /// Whole milliseconds; nil when she did not answer, or answered without sound (a quiet-hours turn is text only).
    public var firstSoundMs: Double?
    public var answered: Bool

    public init(turn: Int, firstSoundMs: Double?, answered: Bool) {
        self.turn = turn
        self.firstSoundMs = firstSoundMs
        self.answered = answered
    }

    /// The Lab's line for the turn.
    public var line: String {
        guard answered else { return "Turn \(turn): not answered" }
        guard let ms = firstSoundMs else { return "Turn \(turn): answered, no sound" }
        return "Turn \(turn): \(Int(ms.rounded())) ms"
    }
}

/// watch-link step 5: every Watch Talk turn, Lab on or off (Talk timing's legs need it armed; this does not). A turn
/// opens when the recording ends and closes once: at her first sound, at a reply with no sound, when the turn fails, or
/// when nothing came for `unansweredAfter`. A second call for a closed turn (a duplicated last chunk, a late failure)
/// changes nothing, so a turn is never counted twice.
public struct WatchTurnLog: Sendable, Equatable {
    /// The most recent turns kept (this launch only; the Lab's two results carry the totals to the iPhone).
    public static let capacity = 50
    /// A turn with no answer after this long is not answered. Two minutes: a slow answer that still comes is rare
    /// past it, and a turn that failed is closed sooner by `unanswered`.
    public static let unansweredAfter: TimeInterval = 120

    private struct Open: Sendable, Equatable {
        var turn: Int
        var recordEnd: TimeInterval
    }

    private var open: [String: Open] = [:]
    /// Ids of closed turns, oldest first, bounded, so a late event for one is recognised and ignored.
    private var closed: [String] = []
    private var count = 0
    public private(set) var turns: [WatchTurnRecord] = []

    public init() {}

    /// The recording of turn `id` ended. Only the first call per id counts.
    public mutating func started(_ id: String, at now: TimeInterval) {
        guard !id.isEmpty, open[id] == nil, !closed.contains(id) else { return }
        count += 1
        open[id] = Open(turn: count, recordEnd: now)
    }

    /// Her first sound for turn `id` started playing. Returns true when this closed the turn.
    @discardableResult
    public mutating func sounded(_ id: String, at now: TimeInterval) -> Bool {
        guard let o = open[id] else { return false }
        return close(id, WatchTurnRecord(turn: o.turn, firstSoundMs: max(0, ((now - o.recordEnd) * 1_000).rounded()), answered: true))
    }

    /// Her reply for turn `id` ended with no sound played (text only). Returns true when this closed the turn.
    @discardableResult
    public mutating func answeredSilently(_ id: String) -> Bool {
        guard let o = open[id] else { return false }
        return close(id, WatchTurnRecord(turn: o.turn, firstSoundMs: nil, answered: true))
    }

    /// Turn `id` failed (no reply). Returns true when this closed the turn.
    @discardableResult
    public mutating func unanswered(_ id: String) -> Bool {
        guard let o = open[id] else { return false }
        return close(id, WatchTurnRecord(turn: o.turn, firstSoundMs: nil, answered: false))
    }

    /// The Watch heard nothing in the recording: no question was asked, so the turn is not logged at all.
    public mutating func withdrawn(_ id: String) {
        guard open.removeValue(forKey: id) != nil else { return }
        remember(id)
    }

    /// Closes as not answered every open turn older than `unansweredAfter`. Returns true when any closed.
    @discardableResult
    public mutating func expire(now: TimeInterval) -> Bool {
        let due = open.filter { now - $0.value.recordEnd >= Self.unansweredAfter }.sorted { $0.value.turn < $1.value.turn }
        for (id, _) in due { unanswered(id) }
        return !due.isEmpty
    }

    /// The Lab's lines, newest first.
    public var lines: [String] { turns.reversed().map(\.line) }

    /// talk_first_sound (answered turns with sound; unanswered ones are lost) and talk_answered (answered of asked).
    public func results(at now: TimeInterval) -> [LabResult] {
        let unanswered = turns.filter { !$0.answered }.count
        return [
            LabResult.timings(.talkFirstSound, turns.compactMap(\.firstSoundMs), lost: unanswered, at: now),
            LabResult.manual(.talkAnswered, passed: turns.count - unanswered, tries: turns.count, at: now),
        ]
    }

    private mutating func close(_ id: String, _ record: WatchTurnRecord) -> Bool {
        open[id] = nil
        remember(id)
        turns.append(record)
        if turns.count > Self.capacity { turns.removeFirst(turns.count - Self.capacity) }
        return true
    }

    private mutating func remember(_ id: String) {
        closed.append(id)
        if closed.count > Self.capacity * 2 { closed.removeFirst(closed.count - Self.capacity * 2) }
    }
}

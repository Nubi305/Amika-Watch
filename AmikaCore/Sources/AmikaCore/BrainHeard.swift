import Foundation

/// What BrainSession.heard did to a stopped reply (brain.py `_barge`'s answers).
public enum BrainHeard: String, Sendable, Equatable {
    case none, whole, cut, dropped

    /// Her segments cut to their first `words` words (barge.py `cut`, by word count): a segment he heard part of keeps
    /// that part, in its tone.
    public static func cut(_ segments: [BrainSegment], words: Int) -> [BrainSegment] {
        var left = words
        var kept: [BrainSegment] = []
        for segment in segments where left > 0 {
            let parts = segment.text.split(whereSeparator: \.isWhitespace)
            if parts.count <= left {
                kept.append(segment)
                left -= parts.count
            } else {
                kept.append(BrainSegment(parts.prefix(left).joined(separator: " "), segment.tone, joined: segment.joined))
                left = 0
            }
        }
        return kept
    }

    /// Words in `text`, as `cut` counts them.
    public static func words(_ text: String) -> Int { text.split(whereSeparator: \.isWhitespace).count }
}

/// Her turns on one BrainSession, one after another (fable-review-core B-4): the session is not thread-safe, and a
/// stopped turn still runs its gates and keeps its words after its stream ended. The next turn starts when it is done.
final class BrainTurnChain: @unchecked Sendable {
    private let lock = NSLock()
    private var tail: Task<Void, Never>?

    /// `work` after everything queued before it.
    @discardableResult
    func then(_ work: @escaping @Sendable () async -> Void) -> Task<Void, Never> {
        lock.lock(); defer { lock.unlock() }
        let before = tail
        let task = Task {
            await before?.value
            await work()
        }
        tail = task
        return task
    }

    /// speaks-first: her line written ahead, queued as any turn but given way to: the next turn of theirs cancels it
    /// (`yieldAside`), whether it is running or still waiting its place, so they never wait behind it.
    private var aside: Task<Void, Never>?

    @discardableResult
    func thenAside(_ work: @escaping @Sendable () async -> Void) -> Task<Void, Never> {
        lock.lock(); defer { lock.unlock() }
        let before = tail
        let task = Task {
            await before?.value
            await work()
        }
        tail = task
        aside = task
        return task
    }

    /// Their turn begins: her line written ahead (if one runs or waits) stops now; its model reply is cancelled.
    func yieldAside() {
        let running = lock.withLock { () -> Task<Void, Never>? in defer { aside = nil }; return aside }
        running?.cancel()
    }

    /// For tests and Delete All: everything queued so far has run.
    func settled() async {
        let last = lock.withLock { tail }
        await last?.value
    }
}

import Foundation

// Crash-hunt: Stop while her hands work. A turn's steps before her words (the crisis screen, her hands, Apple's model)
// have no stream to end, so Stop had nothing to stop and Chat waited for the calendar or the web. Now the turn's
// caller waits here: Stop lets it go at once, the turn's own work runs on to its next check and shows nothing more.
//
// Where this meets the mind's side: once her words stream, Stop is StreamingRelay.markStopped's, unchanged.

/// Which turn the running task belongs to, for a step that has no turn id of its own (a sheet about to open).
public enum TurnAtWork {
    @TaskLocal public static var id: String?
}

@MainActor
public final class TurnsAtWork {
    /// Stopped turns remembered (their late answers are dropped); chosen, more than can be under way.
    public static let kept = 64

    /// The turn whose caller waits, nil when none does.
    public private(set) var current: String?
    private var running: Set<String> = []
    private var stopped: [String] = []
    private var waiting: [String: CheckedContinuation<Void, Never>] = [:]

    public init() {}

    /// Runs turn `id` on a task of its own and returns when it has ended or was stopped, whichever is first.
    public func run(_ id: String, _ work: @escaping @MainActor () async -> Void) async {
        guard !running.contains(id) else { return }
        running.insert(id)
        current = id
        Task { @MainActor in
            await TurnAtWork.$id.withValue(id) { await work() }
            self.ended(id)
        }
        // The task above starts only once this waits: both are on the main actor.
        await withCheckedContinuation { waiting[id] = $0 }
    }

    private func ended(_ id: String) {
        running.remove(id)
        release(id)
    }

    /// Stop: the caller goes on now; the work sees `isStopped` at its next check.
    public func stop(_ id: String) {
        guard !isStopped(id) else { return }
        stopped = Array((stopped + [id]).suffix(Self.kept))
        release(id)
    }

    private func release(_ id: String) {
        if current == id { current = nil }
        waiting.removeValue(forKey: id)?.resume()
    }

    public func isStopped(_ id: String) -> Bool { stopped.contains(id) }
    /// Its work has not ended yet (stopped or not).
    public func isRunning(_ id: String) -> Bool { running.contains(id) }

    /// Waits until no stopped turn before `id` is still at work, `seconds` at most: her hands keep what waits for a
    /// yes in one place, so the next turn starts there once the one before has let go. False when one still runs.
    @discardableResult
    public func olderEnded(than id: String, within seconds: TimeInterval) async -> Bool {
        let end = ContinuousClock.now + .seconds(seconds)
        while running.contains(where: { $0 != id && isStopped($0) }) {
            guard ContinuousClock.now < end, !Task.isCancelled else { return false }
            try? await Task.sleep(for: .milliseconds(50))
        }
        return true
    }
}

/// What her hands had already done when Stop came: said as it is, never hidden and never "stopped".
public struct HandsDone: Sendable, Equatable {
    public static let lead = "I'd already done that when you pressed Stop. "
    private var lines: [(turn: String, line: String, plain: Bool)] = []

    public init() {}

    public static func == (a: HandsDone, b: HandsDone) -> Bool {
        a.lines.map(\.turn) == b.lines.map(\.turn) && a.lines.map(\.line) == b.lines.map(\.line)
    }

    /// `plain`: her line is said without the lead (it may say that something failed, or ask).
    public mutating func record(_ turn: String?, _ line: String, plain: Bool = false) {
        guard let turn else { return }
        lines = Array((lines.filter { $0.turn != turn } + [(turn, line, plain)]).suffix(HandsHistory.kept))
    }

    /// Her line for a stopped turn that had done something, once; nil when it had done nothing.
    public mutating func take(_ turn: String) -> (line: String, said: String)? {
        guard let i = lines.firstIndex(where: { $0.turn == turn }) else { return nil }
        let found = lines.remove(at: i)
        return (found.line, found.plain ? found.line : Self.lead + found.line)
    }

    /// Whether what `reply` asks changes something (a booking, their calendar, a list, the player, another app opened),
    /// not only a read. `answered`: a "which one?" back (filed without the names) changed nothing.
    public static func changes(_ reply: HandsReply, answered: HandsErrandResult?) -> Bool {
        reply.actions.contains { action in
            switch action {
            case .book, .cancel, .addEvent, .listAdd, .listRemove, .listClear, .music, .shortcut, .placeRemind, .changeEvent: true
            case .compose: answered?.history == nil
            case .askCalendar, .weather, .places, .facts, .health, .placeLookup, .contact: false
            }
        }
    }
}

/// A read of the system's that blocks the thread it runs on (EventKit, Contacts), done off the main thread and waited
/// for at most `seconds`; nil past that. It runs on a queue of its own, not on the few threads that all async work shares,
/// nor on the queue that times its limit.
public enum OffMain {
    private static let queue = DispatchQueue(label: "amika.off-main-read", qos: .userInitiated, attributes: .concurrent)

    public static func read<T: Sendable>(within seconds: TimeInterval, isolation: isolated (any Actor)? = #isolation,
                                         _ work: @escaping @Sendable () -> T) async -> T? {
        await Deadline.value(within: seconds) {
            await withCheckedContinuation { done in
                queue.async { done.resume(returning: work()) }
            }
        }
    }
}

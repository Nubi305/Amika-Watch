import Foundation

// Crash-hunt freeze-root cause 1 (the lead's ranking): her pet's publish (the widgets' snapshot in the app group's
// defaults, the widget reload) ran on the main thread at each turn step, "still thinking" included. It now runs here:
// one serial queue off main, where only the newest of the jobs waiting runs (each job writes the whole snapshot, so an
// older one waiting is worth nothing once a newer one came).

/// Something still owed when the job that would do it is replaced: raised for the job that needs it, taken once by that
/// job or a newer one (the pet's widget reload, which a newer publish would otherwise lose). Never by an older job still
/// running: it has only the older snapshot to show, and the newer one would then come with no reload (review-62's nit).
public final class OwedOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var last = 0
    private var owed: Int?
    public init() {}
    /// The number of a new job, asked in the order the jobs are submitted.
    public func job(owes: Bool) -> Int {
        lock.withLock {
            last += 1
            if owes { owed = last }
            return last
        }
    }
    /// True once, for the job that owes it or one after it.
    public func take(_ job: Int) -> Bool {
        lock.withLock {
            guard let owes = owed, owes <= job else { return false }
            owed = nil
            return true
        }
    }
}

/// The one session a model answers in, let go only by the reply that used it: a hung reply that ends during a later
/// turn never drops that turn's session.
public struct HeldSession<Session: AnyObject> {
    public private(set) var current: Session?
    public init() {}
    public mutating func hold(_ session: Session?) { current = session }
    public mutating func letGo(_ used: ObjectIdentifier) {
        if let current, ObjectIdentifier(current) == used { self.current = nil }
    }
}

/// Which of the things shown are new since the last look (Chat's lines with a card, written at once when one comes).
public struct NewOnes<ID: Hashable & Sendable>: Sendable {
    private var seen: Set<ID> = []
    public init() {}
    /// Whether `ids` holds one the last call did not.
    public mutating func isNew(_ ids: [ID]) -> Bool {
        let now = Set(ids)
        defer { seen = now }
        return !now.isSubset(of: seen)
    }
}

/// A serial worker where the newest job waiting replaces any older one. `submit` returns at once.
public final class LatestWins: @unchecked Sendable {
    private let lock = NSLock()
    private let queue: DispatchQueue
    private var waiting: (@Sendable () -> Void)?
    private var scheduled = false
    private var _ran = 0
    private var _dropped = 0

    public init(label: String, qos: DispatchQoS = .utility) {
        queue = DispatchQueue(label: label, qos: qos)
    }

    /// Jobs run so far and jobs replaced before they ran (for tests and the probe's log).
    public var ran: Int { lock.withLock { _ran } }
    public var dropped: Int { lock.withLock { _dropped } }

    public func submit(_ job: @escaping @Sendable () -> Void) {
        lock.lock()
        if waiting != nil { _dropped += 1 }
        waiting = job
        let start = !scheduled
        scheduled = true
        lock.unlock()
        if start { queue.async { self.drain() } }
    }

    /// Returns once every job submitted before it has run or been replaced. Called on main only where it must read
    /// what the jobs wrote (one file write at most).
    public func flush() { queue.sync {} }

    /// Delete All: the job waiting is dropped, never run, and this returns once the one running (if any) is done, so
    /// nothing written before the wipe lands after it.
    public func discardAndWait() {
        lock.withLock { if waiting != nil { waiting = nil; _dropped += 1 } }
        queue.sync {}
    }

    private func drain() {
        while true {
            lock.lock()
            guard let job = waiting else { scheduled = false; lock.unlock(); return }
            waiting = nil
            lock.unlock()
            job()
            lock.withLock { _ran += 1 }
        }
    }
}

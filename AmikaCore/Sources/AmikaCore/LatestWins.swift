import Foundation

// Crash-hunt freeze-root cause 1 (the lead's ranking): her pet's publish (the widgets' snapshot in the app group's
// defaults, the widget reload) ran on the main thread at each turn step, "still thinking" included. It now runs here:
// one serial queue off main, where only the newest of the jobs waiting runs (each job writes the whole snapshot, so an
// older one waiting is worth nothing once a newer one came).

/// Something still owed when the job that would do it is replaced: raised with each job that needs it, taken once by
/// whichever job runs (the pet's widget reload, which a newer publish would otherwise lose).
public final class OwedOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var owed = false
    public init() {}
    public func raise() { lock.withLock { owed = true } }
    /// True once after a raise.
    public func take() -> Bool { lock.withLock { defer { owed = false }; return owed } }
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

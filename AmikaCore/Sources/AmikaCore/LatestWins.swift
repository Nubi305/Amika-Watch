import Foundation

// Crash-hunt freeze-root cause 1 (the lead's ranking): her pet's publish (the widgets' snapshot in the app group's
// defaults, the widget reload) ran on the main thread at each turn step, "still thinking" included. It now runs here:
// one serial queue off main, where only the newest of the jobs waiting runs (each job writes the whole snapshot, so an
// older one waiting is worth nothing once a newer one came).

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

    /// Runs after every job submitted before it has run or been replaced (tests; never on the main thread in the app).
    public func flush() { queue.sync {} }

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

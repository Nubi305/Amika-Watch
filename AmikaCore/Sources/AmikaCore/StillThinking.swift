import Foundation

// Crash-hunt (the lead, after stall step 1): she never looks frozen. Her mind on the iPhone can take minutes before
// her first words show (release probe 50778812266: first token 122 s after the request, first words on screen 227 s,
// on the simulator's CPU). When nothing of hers has shown for `after` seconds, Chat says she is still thinking and her
// face shows her thinking look: no cut and no new message (her reply's hard bound is MindBound's). Her first words on
// screen, or the turn's end, take it away.

public enum StillThinking {
    /// Seconds with no words of hers on screen before she shows she is still thinking.
    public static let after: Double = 12

    /// She thinks as soon as she has something to think about: her face shows it after this long with no words (an
    /// answer that comes at once needs no thinking look). It was `after`, so she stood idle while she thought.
    public static let faceAfter: Double = 0.6

    /// Set once her first words are on screen. Read from the waiting task, set from the main actor.
    public final class Words: @unchecked Sendable {
        private let lock = NSLock()
        private var _came = false
        public init() {}
        public func set() { lock.lock(); _came = true; lock.unlock() }
        public var came: Bool { lock.lock(); defer { lock.unlock() }; return _came }
    }

    /// Waits until `after` seconds pass with `settled` still false: true then. False when `settled` came first or the
    /// task was cancelled (the turn ended). `now` and `pause` are the tests' fake clock.
    public static func wait(after: Double = after,
                            now: @escaping @Sendable () -> Double = { ProcessInfo.processInfo.systemUptime },
                            pause: @escaping @Sendable (Double) async -> Void = { try? await Task.sleep(for: .seconds($0)) },
                            settled: @escaping @Sendable () -> Bool) async -> Bool {
        let start = now()
        while !Task.isCancelled {
            if settled() { return false }
            let left = after - (now() - start)
            if left <= 0 { return true }
            await pause(min(left, 0.5))
        }
        return false
    }
}

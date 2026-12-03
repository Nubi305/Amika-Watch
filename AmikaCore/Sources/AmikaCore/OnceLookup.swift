// A value that is slow to make, made once on its own queue and never on the caller's thread (watch-ui-green).
// The Watch's system voice is the case: `AVSpeechSynthesisVoice(language:)` blocked the Watch's main thread for 34 s
// on CI when her text-only reply came to be read aloud (lead run 47172303568; macOS `sample` of the app: main in
// VoicePlayer.speak -> AVSpeechSynthesisVoice.init -> TextToSpeech -> AXCoreUtilities -> dispatch_semaphore_wait).
// While main waits, the screen and the UI tests' accessibility queries wait too ("main thread busy for 30.0s").
import Dispatch
import Foundation

public final class OnceLookup<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private let queue: DispatchQueue
    private let make: @Sendable () -> Value
    private var value: Value?
    private var started = false
    private var waiting: [@Sendable (Value) -> Void] = []
    private var makes = 0
    /// How many times `make` ran (once at most; the tests read it).
    public var made: Int { lock.withLock { makes } }

    public init(label: String, make: @escaping @Sendable () -> Value) {
        self.queue = DispatchQueue(label: label, qos: .userInitiated)
        self.make = make
    }

    /// The value, if it has been made; never waits.
    public var ready: Value? { lock.withLock { value } }

    /// Starts making the value on its queue (at launch, so it is ready before it is needed). Returns at once.
    public func warmUp() { startIfNeeded() }

    /// Hands the value to `deliver`: at once on the caller's thread when it is ready, else on the lookup's queue once
    /// it is made. Never waits for the making. Each `deliver` is called exactly once.
    public func get(_ deliver: @escaping @Sendable (Value) -> Void) {
        let now: Value? = lock.withLock {
            if let value { return value }
            waiting.append(deliver)
            return nil
        }
        if let now { deliver(now); return }
        startIfNeeded()
    }

    private func startIfNeeded() {
        let start: Bool = lock.withLock {
            if started || value != nil { return false }
            started = true
            return true
        }
        guard start else { return }
        queue.async { [self] in
            let made = make()
            let callbacks: [@Sendable (Value) -> Void] = lock.withLock {
                value = made
                makes += 1
                defer { waiting = [] }
                return waiting
            }
            for deliver in callbacks { deliver(made) }
        }
    }
}

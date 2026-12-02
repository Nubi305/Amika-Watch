// A stand-in for an Apple framework built without strict concurrency (Swift 5 mode): callbacks are plain escaping
// closures (not @Sendable) and are called on a background queue, like AVAudioEngine's tap block, WCSession's
// handlers, HealthKit's query handlers and NotificationCenter observers registered with queue nil.
import Dispatch
import Foundation

public final class Buffer {  // not Sendable, like AVAudioPCMBuffer
    public var frames: Int
    public init(frames: Int) { self.frames = frames }
}

public final class Session {  // not Sendable, like WCSession / AVAudioNode
    private let queue = DispatchQueue(label: "standin.background")
    public init() {}

    /// Like `installTap(onBus:bufferSize:format:block:)`: a non-Sendable block, called off the main thread.
    public func installTap(_ block: @escaping (Buffer, Int) -> Void) {
        queue.async { block(Buffer(frames: 1_024), 0) }
    }

    /// Like `sendMessage(_:replyHandler:errorHandler:)`.
    public func sendMessage(_ message: [String: Any], replyHandler: (([String: Any]) -> Void)?,
                            errorHandler: ((Error) -> Void)?) {
        queue.async {
            if let replyHandler { replyHandler(["type": "pong"]) } else { errorHandler?(StandInError.notReachable) }
        }
    }

    /// Like a completion handler the SDK does mark `@Sendable`.
    public func sendableCompletion(_ done: @escaping @Sendable () -> Void) {
        queue.async { done() }
    }

    /// Like `NWPathMonitor.pathUpdateHandler` / `NWBrowser.stateUpdateHandler`: a stored handler property.
    public var updateHandler: ((Int) -> Void)?
    public func start() {
        let handler = updateHandler
        queue.async { handler?(1) }
    }

    /// Like `NotificationCenter.addObserver(forName:object:queue:using:)` with queue nil: called on the posting thread.
    public func addObserver(using block: @escaping (String) -> Void) {
        queue.async { block("note") }
    }

    /// Like `AVAudioConverter.convert(to:error:withInputFrom:)`: the block is called synchronously, on the caller's thread.
    public func convert(withInputFrom block: (Int) -> Buffer?) -> Int {
        block(0)?.frames ?? 0
    }

    /// A callback the framework documents as delivered on the main queue (Timer on the main run loop).
    public func onMainQueue(_ block: @escaping () -> Void) {
        DispatchQueue.main.async { block() }
    }
}

public enum StandInError: Error { case notReachable }

/// A delegate protocol whose methods the framework calls on its own queue (WCSessionDelegate, HKWorkoutSessionDelegate).
public protocol SessionDelegate: AnyObject {
    func sessionDidChange(_ value: Int)
}

public final class DelegatingSession {
    public weak var delegate: SessionDelegate?
    private let queue = DispatchQueue(label: "standin.delegate")
    public init() {}
    public func fire() {
        let delegate = self.delegate
        queue.async { delegate?.sessionDidChange(7) }
    }
}

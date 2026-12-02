import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// One server-sent event and when its last byte reached this process (seconds after the request was sent).
public struct TimedEvent: Sendable {
    public var at: Double
    public var name: String
    public var data: Data
    public var bytes: Int
}

/// Splits a growing `text/event-stream` buffer into complete events ("event:" + "data:" lines, blank-line separated).
public struct SSEParser: Sendable {
    private var buffer = Data()
    public init() {}

    public mutating func feed(_ data: Data) -> [(name: String, data: Data, bytes: Int)] {
        buffer.append(data)
        var out: [(String, Data, Int)] = []
        let separator = Data("\n\n".utf8)
        while let range = buffer.range(of: separator) {
            let block = buffer.subdata(in: buffer.startIndex..<range.lowerBound)
            buffer.removeSubrange(buffer.startIndex..<range.upperBound)
            var name = "message", payload = Data()
            for line in String(decoding: block, as: UTF8.self).split(separator: "\n", omittingEmptySubsequences: true) {
                if line.hasPrefix("event:") { name = line.dropFirst(6).trimmingCharacters(in: .whitespaces) }
                if line.hasPrefix("data:") { payload.append(Data(line.dropFirst(5).trimmingCharacters(in: .whitespaces).utf8)) }
            }
            out.append((name, payload, block.count + 2))
        }
        return out
    }
}

/// Reads an event stream with a URLSession delegate, timestamping each event as it arrives (lab only).
final class SSEProbe: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var parser = SSEParser()
    private var events: [TimedEvent] = []
    private var continuation: CheckedContinuation<(Int, [TimedEvent]), Error>?
    private let clock = ContinuousClock()
    private var started: ContinuousClock.Instant

    override init() {
        started = clock.now
    }

    func run(_ request: URLRequest) async throws -> (Int, [TimedEvent]) {
        let session = URLSession(configuration: .ephemeral, delegate: self, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        return try await withCheckedThrowingContinuation { continuation in
            lock.withLock {
                self.continuation = continuation
                started = clock.now
            }
            session.dataTask(with: request).resume()
        }
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        lock.withLock {
            let elapsed = clock.now - started
            let at = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
            for e in parser.feed(data) { events.append(TimedEvent(at: at, name: e.name, data: e.data, bytes: e.bytes)) }
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        let code = (task.response as? HTTPURLResponse)?.statusCode ?? 0
        let (c, result) = lock.withLock { () -> (CheckedContinuation<(Int, [TimedEvent]), Error>?, (Int, [TimedEvent])) in
            defer { continuation = nil }
            return (continuation, (code, events))
        }
        if let error { c?.resume(throwing: error) } else { c?.resume(returning: result) }
    }
}

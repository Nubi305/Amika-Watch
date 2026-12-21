import Foundation

// PC clock drift (spec 18.7). The Bridge puts its time in every response (`X-Server-Time` header) and in /health's
// `server_time`. If it is more than 5 minutes off the iPhone's clock, Phone Settings warns: "PC clock is off by
// 12 min - Fix PC clock for correct hourly". Never auto-correct: hourly runs on the Watch/iPhone clock anyway.

public struct ClockDrift: Sendable, Equatable {
    public static let header = "X-Server-Time"
    /// Spec 18.7: warn above 5 minutes.
    public static let threshold: TimeInterval = 5 * 60

    /// Server time minus local time, in seconds: positive when the PC's clock is ahead.
    public var offset: TimeInterval
    public var measuredAt: Date

    public init(offset: TimeInterval, measuredAt: Date) {
        self.offset = offset
        self.measuredAt = measuredAt
    }

    /// One measurement. The server stamped its time somewhere between sending and receiving, so it is compared with
    /// the midpoint of the round trip; the error is then at most half the round trip (seconds, against 5 minutes).
    /// `serverTime` must carry its UTC offset (as the Bridge's `isoformat()` does); without one it is not guessed.
    public static func measure(serverTime: String, sentAt: Date, receivedAt: Date) -> ClockDrift? {
        guard let server = ISO8601.parse(serverTime.trimmingCharacters(in: .whitespaces)) else { return nil }
        let midpoint = Date(timeIntervalSince1970: (sentAt.timeIntervalSince1970 + receivedAt.timeIntervalSince1970) / 2)
        return ClockDrift(offset: server.timeIntervalSince(midpoint), measuredAt: receivedAt)
    }

    /// One reading taken at `now` (no round trip known): the Phone Settings warning, or nil within 5 minutes or for an
    /// unreadable time.
    public static func warning(serverTime: String, now: Date) -> String? {
        measure(serverTime: serverTime, sentAt: now, receivedAt: now)?.warning
    }

    /// From any Bridge response's `X-Server-Time` header.
    public static func measure(response: HTTPResponse, sentAt: Date, receivedAt: Date) -> ClockDrift? {
        response.header(header).flatMap { measure(serverTime: $0, sentAt: sentAt, receivedAt: receivedAt) }
    }

    public var isOff: Bool { abs(offset) > Self.threshold }
    public var isAhead: Bool { offset > 0 }

    /// The Phone Settings warning, or nil within 5 minutes.
    public var warning: String? {
        isOff ? "Mac clock is off by \(Self.amount(abs(offset))) - Fix Mac clock for correct hourly" : nil
    }

    /// "12 min", "2 h", "2 h 5 min", "3 days".
    static func amount(_ seconds: TimeInterval) -> String {
        let minutes = WholeNumber.of(seconds / 60)  // the Mac's clock, read off the wire
        if minutes < 60 { return "\(minutes) min" }
        if minutes < 48 * 60 {
            let hours = minutes / 60
            let rest = minutes % 60
            return rest == 0 ? "\(hours) h" : "\(hours) h \(rest) min"
        }
        return "\(Int((Double(minutes) / 1440).rounded())) days"
    }
}

extension BridgeClient {
    /// GET /health, timed, for the drift check (Phone Settings / Debug). `now` is injectable for tests.
    public func clockDrift(now: @Sendable () -> Date = { Date() }) async throws -> ClockDrift? {
        let sentAt = now()
        let health = try await health()
        return ClockDrift.measure(serverTime: health.serverTime, sentAt: sentAt, receivedAt: now())
    }
}

/// An HTTP transport that passes every request through and records the drift from each response's `X-Server-Time`,
/// so the iPhone notices a drifting PC clock without extra requests. Wrap the real transport with it.
public final class ClockDriftObserver: HTTPTransport, @unchecked Sendable {
    private let inner: HTTPTransport
    private let now: @Sendable () -> Date
    private let lock = NSLock()
    private var _latest: ClockDrift?

    public init(wrapping inner: HTTPTransport, now: @escaping @Sendable () -> Date = { Date() }) {
        self.inner = inner
        self.now = now
    }

    /// The most recent measurement, if any response carried the header.
    public var latest: ClockDrift? {
        lock.lock()
        defer { lock.unlock() }
        return _latest
    }

    public func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        let sentAt = now()
        let response = try await inner.send(request)
        if let drift = ClockDrift.measure(response: response, sentAt: sentAt, receivedAt: now()) { record(drift) }
        return response
    }

    // Synchronous, so the lock is never held across an await.
    private func record(_ drift: ClockDrift) {
        lock.lock()
        defer { lock.unlock() }
        _latest = drift
    }
}

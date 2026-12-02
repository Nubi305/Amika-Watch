import Foundation

// The Watch's queue of requests waiting for the iPhone (spec 17.6 "Queue", 22.5 "auto-retry once"), and the wire
// messages of the resilience piece. The queue is small, bounded and safe to keep on disk: it never holds audio (a
// Talk turn is not queued: no audio is ever stored, so the user is asked to say it again), and a Look only lives for
// two minutes, so the iPhone's camera is never asked for a photo long after the user wanted one.

public struct QueuedRequest: Sendable, Equatable {
    public var message: WCMessage
    public var queuedAt: TimeInterval
    /// Sends already tried.
    public var attempts: Int

    public init(message: WCMessage, queuedAt: TimeInterval, attempts: Int = 0) {
        self.message = message
        self.queuedAt = queuedAt
        self.attempts = attempts
    }
}

public struct RetryQueue: Sendable, Equatable {
    /// Spec 17.6: "Queue max 5 items, oldest dropped."
    public static let capacity = 5
    /// Spec 22.5: "auto-retry once": the first send and one more.
    public static let maxAttempts = 2
    /// UserDefaults key on the Watch (removed by Delete All like every other key).
    public static let storageKey = "amika.retryQueue"

    public private(set) var items: [QueuedRequest] = []

    public init() {}

    /// Never queued: audio (spec 2.7: no audio stored), and everything that only makes sense in the moment.
    public static func canQueue(_ message: WCMessage) -> Bool {
        switch message {
        case .talkRequest, .talkReply, .talkInterrupted, .chunkMissing, .talkTimeout, .listening, .unknown: false
        default: true
        }
    }

    /// How long a queued request stays worth sending.
    public static func lifetime(of message: WCMessage) -> TimeInterval {
        switch message {
        case .lookRequest: 120
        case .replyRequest, .sendToPhone, .quickIdea: 24 * 3600
        default: 3600
        }
    }

    /// Adds one. A second digest (or approvals) request replaces the first, and a newer Look replaces an older one:
    /// one answer is all the user wants. Returns what was dropped to keep the queue at `capacity`.
    @discardableResult
    public mutating func enqueue(_ message: WCMessage, now: TimeInterval, attempts: Int = 0) -> [QueuedRequest] {
        guard Self.canQueue(message) else { return [] }
        if let kind = Self.singleKind(message) { items.removeAll { Self.singleKind($0.message) == kind } }
        items.append(QueuedRequest(message: message, queuedAt: now, attempts: attempts))
        var dropped: [QueuedRequest] = []
        while items.count > Self.capacity { dropped.append(items.removeFirst()) }
        return dropped
    }

    /// The iPhone is back: everything still worth sending (oldest first, each counted as one more attempt) and what
    /// got too old meanwhile. The queue is empty afterwards; a send that fails comes back through `sendFailed`.
    public mutating func takeDue(now: TimeInterval) -> (send: [QueuedRequest], expired: [QueuedRequest]) {
        var send: [QueuedRequest] = []
        var expired: [QueuedRequest] = []
        for var item in items {
            if now - item.queuedAt > Self.lifetime(of: item.message) {
                expired.append(item)
            } else {
                item.attempts += 1
                send.append(item)
            }
        }
        items = []
        return (send, expired)
    }

    /// A send from the queue (or a first, direct send: `attempts` 1) failed. Queued again for its one retry and true,
    /// or false when it has had it: the caller says "Not sent".
    public mutating func sendFailed(_ request: QueuedRequest, now: TimeInterval) -> Bool {
        guard Self.canQueue(request.message), request.attempts < Self.maxAttempts else { return false }
        if let kind = Self.singleKind(request.message), items.contains(where: { Self.singleKind($0.message) == kind }) {
            return true  // a newer one of the same kind is already waiting
        }
        items.insert(request, at: 0)
        if items.count > Self.capacity { items.removeFirst() }
        return true
    }

    public mutating func removeAll() {
        items = []
    }

    public var isEmpty: Bool { items.isEmpty }

    private static func singleKind(_ message: WCMessage) -> String? {
        switch message {
        case .digestRequest: "digest_request"
        case .approvalsRequest: "approvals_request"
        case .lookRequest: "look_request"
        default: nil
        }
    }

    // MARK: on disk (property-list values only)

    public func plist() -> [[String: Any]] {
        items.map { ["m": $0.message.dictionary(), "at": $0.queuedAt, "n": $0.attempts] }
    }

    /// Anything unreadable (an older build's entry, a message kind this build does not know) is left out.
    public init(plist: [[String: Any]]) {
        for entry in plist.suffix(Self.capacity) {
            guard let d = entry["m"] as? [String: Any], let message = WCMessage(dictionary: d), Self.canQueue(message),
                  let at = (entry["at"] as? NSNumber)?.doubleValue ?? (entry["at"] as? Double)
            else { continue }
            let attempts = (entry["n"] as? NSNumber)?.intValue ?? (entry["n"] as? Int) ?? 0
            items.append(QueuedRequest(message: message, queuedAt: at, attempts: attempts))
        }
    }
}

/// A Talk turn that failed because the iPhone was away: not replayed (its audio was never kept), but when the iPhone
/// comes back soon the Watch says so once (spec 22.5 "when reachability changes").
public struct TalkRetryNote: Sendable, Equatable {
    public static let window: TimeInterval = 300

    public private(set) var failedAt: TimeInterval?

    public init() {}

    public mutating func talkFailed(at now: TimeInterval) {
        failedAt = now
    }

    /// A turn got through: nothing to say any more.
    public mutating func talkWorked() {
        failedAt = nil
    }

    /// The text to show (once), or nil.
    public mutating func iPhoneCameBack(at now: TimeInterval) -> String? {
        guard let failedAt else { return nil }
        self.failedAt = nil
        return now - failedAt <= Self.window ? WatchLinkText.talkAgain : nil
    }
}

extension TalkChunk {
    /// One piece of a Talk upload (spec 22.2, 22.3): `total_chunks` is -1 while recording, and the real count only on
    /// the final piece. A piece sent again for `chunk_missing` is never final.
    public static func upload(id: String, sessionId: String, data: Data, index: Int, isFinal: Bool, timestamp: TimeInterval,
                              context: WatchContext = WatchContext()) -> TalkChunk {
        TalkChunk(id: id, sessionId: sessionId, audioData: data, chunkIndex: index, totalChunks: isFinal ? index + 1 : -1,
                  isFinal: isFinal, timestamp: timestamp, context: context)
    }
}

// MARK: - wire (WatchConnectivity; decoded before WCMessage, like WatchStateReport)

public enum ResilienceWire: Sendable, Equatable {
    /// iPhone -> Watch: the iPhone's network and why the Bridge is out.
    case phoneLink(PhoneLinkReport)
    /// Watch -> iPhone: "Send report" after a crash; the iPhone posts it to the Bridge's /feedback.
    case crashReport(CrashReport)
    /// iPhone -> Watch: the Bridge answered "not modified": the digest with this id is still the current one.
    case digestCurrent(DigestCurrent)

    public static let digestCurrentType = "digest_current"
    public static let phoneLinkType = "phone_link"
    public static let crashReportType = "crash_report"

    public func dictionary() -> [String: Any] {
        switch self {
        case .phoneLink(let r):
            var d: [String: Any] = ["type": Self.phoneLinkType, "protocol_version": wcProtocolVersion, "timestamp": r.timestamp,
                                    "network": r.network.rawValue, "low_power": r.lowPower]
            if let cause = r.bridgeDown { d["bridge_down"] = cause.rawValue }
            return d
        case .crashReport(let r):
            return ["type": Self.crashReportType, "protocol_version": wcProtocolVersion, "timestamp": r.at, "app": r.app,
                    "version": r.version, "build": r.build, "os": r.os]
        case .digestCurrent(let c):
            return ["type": Self.digestCurrentType, "protocol_version": wcProtocolVersion, "timestamp": c.timestamp,
                    "digest_id": c.digestId]
        }
    }

    public init?(dictionary d: [String: Any]) {
        let r = Reader(d)
        switch r.string("type") {
        case Self.phoneLinkType:
            // A state this build does not know (a newer iPhone app) reads as "unknown" / "offline", never a crash.
            let network = NetworkState(rawValue: r.string("network") ?? "") ?? .unknown
            let cause = r.string("bridge_down").map { BridgeDownCause(rawValue: $0) ?? .offline }
            self = .phoneLink(PhoneLinkReport(network: network, bridgeDown: cause, lowPower: r.bool("low_power") ?? false,
                                              timestamp: r.double("timestamp") ?? 0))
        case Self.crashReportType:
            self = .crashReport(CrashReport(app: r.string("app") ?? "", version: r.string("version") ?? "",
                                            build: r.string("build") ?? "", os: r.string("os") ?? "",
                                            at: r.double("timestamp") ?? 0))
        case Self.digestCurrentType:
            guard let id = r.string("digest_id"), !id.isEmpty else { return nil }
            self = .digestCurrent(DigestCurrent(digestId: id, timestamp: r.double("timestamp") ?? 0))
        default:
            return nil
        }
    }
}

/// The iPhone's refresh found the inbox unchanged (HTTP 304): nothing new to push, but the Watch must know its digest
/// is still current, or its hourly line stops naming who waits once the last push is 75 minutes old
/// (ComplicationTimeline.staleAfter) although nothing changed. About 100 bytes instead of the whole digest again.
public struct DigestCurrent: Sendable, Equatable {
    public var digestId: String
    public var timestamp: TimeInterval

    public init(digestId: String, timestamp: TimeInterval) {
        self.digestId = digestId
        self.timestamp = timestamp
    }
}

/// What the Watch does with a `digest_current`.
public enum DigestConfirmation: Sendable, Equatable {
    /// It holds that digest: its age starts again from now.
    case confirmed
    /// It holds another digest or none (a push was lost, Delete All, a new install): ask for the digest, once per id.
    case ask
    /// Already asked for this id: wait for the answer.
    case wait

    public static func decide(confirmedId: String, heldId: String?, askedFor: String?) -> DigestConfirmation {
        if heldId == confirmedId { return .confirmed }
        return askedFor == confirmedId ? .wait : .ask
    }
}

/// Spec 22.2: a newer `protocol_version` is read (its new fields ignored) and logged, once per version, not once per
/// message. Safe to call from WatchConnectivity's delegate queue.
public final class NewerProtocolLog: @unchecked Sendable {
    private let lock = NSLock()
    private var seen: Set<Int> = []

    public init() {}

    /// The version to log, the first time a dictionary declares one newer than this build's; else nil.
    public func versionToLog(_ dictionary: [String: Any]) -> Int? {
        let version = WCMessage.protocolVersion(of: dictionary)
        guard version > wcProtocolVersion else { return nil }
        return lock.withLock { seen.insert(version).inserted ? version : nil }
    }
}

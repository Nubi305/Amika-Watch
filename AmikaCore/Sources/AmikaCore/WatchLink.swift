import Foundation

// watch-link step 1 (docs/briefs/watch-link.md): the Watch and the iPhone never lose, double or fake a message.
// Ideas from WatchLink (MIT, tareksabry1337): every message acked by the receiver, retried until confirmed, a repeat
// caught by its id. No code of it is used (R-017). The managers on both sides only carry out what these types decide,
// so every case (dropped, delayed, duplicated, reordered) is tested on Linux with a fake session (WatchLinkTests).
//
// The link id is the message's own: its wire type and its `id` (every action already carries a UUID made when the user
// acted), or its timestamp for the few that have no id. So a retry, a copy kept in RetryQueue across a relaunch and a
// copy the iPhone's WatchOutbox sends again all carry the same link id, with no new field on the wire, and an older
// app on the other side still works (it answers with an empty reply, which counts as the ack).

public enum LinkWire {
    /// The reply that acks a message: `["link_ack": <link id>]`. Any reply counts (an older app answers `[:]`): the
    /// receiver replies only once it has taken the message.
    public static let ackKey = "link_ack"

    /// "approval_decision:<id>"; nil for a dictionary with no type.
    public static func linkId(of dictionary: [String: Any]) -> String? {
        guard let type = dictionary["type"] as? String, !type.isEmpty else { return nil }
        if let id = dictionary["id"] as? String, !id.isEmpty { return "\(type):\(id)" }
        if let at = (dictionary["timestamp"] as? NSNumber)?.doubleValue ?? (dictionary["timestamp"] as? Double) {
            return "\(type)@\(at)"
        }
        return nil
    }

    public static func linkId(of message: WCMessage) -> String? { linkId(of: message.dictionary()) }

    public static func ack(_ linkId: String) -> [String: Any] { [ackKey: linkId] }
}

/// Which messages go through the acked link, and for how long the sender keeps trying.
public enum LinkPolicy {
    /// The user's actions, Watch -> iPhone, and their answers, iPhone -> Watch. Not Talk audio (its chunks have their
    /// own resend and door, WatchTurnDoor) and not the pushes that a newer one replaces (digest, settings, status).
    public static func isAcked(_ message: WCMessage) -> Bool { isAcked(type: message.type) }

    public static func isAcked(type: String) -> Bool { ackedTypes.contains(type) }

    /// Which acked types the link gate dedupes by id. Not a Quick Idea (watch-link step 9): its resend after an
    /// unread crisis screen must be screened, so the iPhone dedupes it after screening (QuickIdeaArrivals).
    public static func dedupedAtGate(type: String) -> Bool { isAcked(type: type) && type != "quick_idea" }

    static let ackedTypes: Set<String> = [
        "approval_decision", "job_stop", "thread_action", "reply_request", "send_to_phone", "quick_idea", "look_request",
        "moment_request", "text_request",
        "action_result", "reply_result", "thread_action_result", "quick_idea_ack",
    ]

    /// How long the sender retries before it gives up and says so. A decision must not land long after the user moved
    /// on; a Look is for now (RetryQueue's two minutes); the rest may wait longer, then RetryQueue keeps them.
    public static func retryWindow(of message: WCMessage) -> TimeInterval {
        switch message {
        case .approvalDecision, .jobStop, .threadAction: 60
        case .lookRequest: 30
        case .textRequest: 45
        default: 90
        }
    }

    /// One attempt with no reply and no error for this long counts as failed, and may have arrived (WCSession always
    /// calls one of its handlers; this is the guard for when it does not).
    public static let attemptTimeout: TimeInterval = 30
}

/// Waits between attempts: 1, 2, 4, 8, then every 15 s. With no clock: the caller passes `now` in.
public enum LinkBackoff {
    public static let cap: TimeInterval = 15

    /// The wait after attempt number `attempts` (1-based) failed.
    public static func delay(afterAttempt attempts: Int) -> TimeInterval {
        let n = max(1, attempts)
        return min(cap, pow(2, Double(min(n, 10) - 1)))
    }
}

/// Why the sender stopped trying (the honest outcome, watch-link step 3's `not sent` and `unknown`).
public enum LinkGiveUp: String, Sendable, Equatable {
    /// No attempt can have reached the other side (each one failed before it left: not reachable, not activated).
    case notSent = "not sent"
    /// At least one attempt may have arrived (no reply in time): never claimed done, and the receiver drops a repeat.
    case unknown
}

/// The sender's side: one entry per message until it is acked or given up. The manager sends what `.send` says,
/// reports each reply (`acked`) and each error (`failed`), and calls `tick` from a timer at `nextWake`.
public struct LinkSender: Sendable, Equatable {
    public struct Entry: Sendable, Equatable {
        public var linkId: String
        public var message: WCMessage
        public var firstAt: TimeInterval
        public var deadline: TimeInterval
        /// Attempts sent so far.
        public var attempts: Int
        public var nextAt: TimeInterval
        /// Sent, no reply and no error yet.
        public var inFlightSince: TimeInterval?
        /// Some attempt got no answer, so it may have arrived: a give-up is `unknown`, never `not sent`.
        public var mayHaveArrived: Bool
    }

    public enum Action: Sendable, Equatable {
        case send(linkId: String, message: WCMessage)
        case gaveUp(linkId: String, message: WCMessage, LinkGiveUp)
    }

    public private(set) var entries: [Entry] = []

    public init() {}

    /// A new message from the user. Sent now when the other side is reachable; else it waits for `tick` with
    /// reachability back, until its window ends. A message already waiting (the same link id) is not sent twice.
    public mutating func submit(_ message: WCMessage, now: TimeInterval, reachable: Bool) -> [Action] {
        guard let id = LinkWire.linkId(of: message) else { return [] }
        guard !entries.contains(where: { $0.linkId == id }) else { return [] }
        var entry = Entry(linkId: id, message: message, firstAt: now, deadline: now + LinkPolicy.retryWindow(of: message),
                          attempts: 0, nextAt: now, inFlightSince: nil, mayHaveArrived: false)
        var actions: [Action] = []
        if reachable {
            entry.attempts = 1
            entry.inFlightSince = now
            actions.append(.send(linkId: id, message: message))
        }
        entries.append(entry)
        return actions
    }

    /// The receiver's reply came: the message is done. Returns it once; a second ack (a reply to a retry that
    /// crossed the first one) returns nil.
    @discardableResult
    public mutating func acked(_ linkId: String) -> WCMessage? {
        guard let i = entries.firstIndex(where: { $0.linkId == linkId }) else { return nil }
        return entries.remove(at: i).message
    }

    /// An attempt failed. `mayHaveArrived`: the error came after the message could have left (a reply timeout), so
    /// the receiver may have it.
    public mutating func failed(_ linkId: String, now: TimeInterval, mayHaveArrived: Bool) {
        guard let i = entries.firstIndex(where: { $0.linkId == linkId }) else { return }
        entries[i].inFlightSince = nil
        entries[i].mayHaveArrived = entries[i].mayHaveArrived || mayHaveArrived
        entries[i].nextAt = now + LinkBackoff.delay(afterAttempt: entries[i].attempts)
    }

    /// What to do now: attempts that timed out count as failed (may have arrived); what is past its window is given
    /// up (oldest first); what is due is sent again while the other side is reachable.
    public mutating func tick(now: TimeInterval, reachable: Bool) -> [Action] {
        var actions: [Action] = []
        var kept: [Entry] = []
        for var entry in entries {
            if let since = entry.inFlightSince, now - since >= LinkPolicy.attemptTimeout {
                entry.inFlightSince = nil
                entry.mayHaveArrived = true
                entry.nextAt = now
            }
            if entry.inFlightSince == nil, now >= entry.deadline {
                actions.append(.gaveUp(linkId: entry.linkId, message: entry.message, entry.mayHaveArrived ? .unknown : .notSent))
                continue
            }
            if reachable, entry.inFlightSince == nil, now >= entry.nextAt {
                entry.attempts += 1
                entry.inFlightSince = now
                actions.append(.send(linkId: entry.linkId, message: entry.message))
            }
            kept.append(entry)
        }
        entries = kept
        return actions
    }

    /// When `tick` next has something to do, or nil when nothing waits.
    public func nextWake(now: TimeInterval) -> TimeInterval? {
        entries.map { e -> TimeInterval in
            if let since = e.inFlightSince { return min(since + LinkPolicy.attemptTimeout, max(e.deadline, now)) }
            return min(e.nextAt, e.deadline)
        }.min()
    }

    /// Delete All: nothing waits.
    public mutating func removeAll() { entries = [] }

    public var isEmpty: Bool { entries.isEmpty }
}

/// The receiver's side: a message whose link id it has taken already is a repeat. It is acked again (so the sender
/// stops) and not handed on. Ids are kept for a day and a bit (RetryQueue keeps a request for a day), at most
/// `capacity`, oldest out first; ids only, no content, so they may be kept on disk.
public struct LinkReceiver: Sendable, Equatable {
    public static let keepFor: TimeInterval = 26 * 3600
    public static let capacity = 2_000
    public static let storageKey = "amika.linkSeen"

    public enum Verdict: Sendable, Equatable {
        /// New: hand it on, then ack.
        case deliver
        /// Taken before: ack again, hand nothing on.
        case repeated
    }

    public private(set) var seen: [String: TimeInterval] = [:]

    public init() {}

    public mutating func receive(_ linkId: String, now: TimeInterval) -> Verdict {
        prune(now: now)
        if seen[linkId] != nil { return .repeated }
        seen[linkId] = now
        return .deliver
    }

    /// The decision for a whole wire dictionary: messages outside the acked link are always delivered.
    public mutating func receive(dictionary: [String: Any], now: TimeInterval) -> Verdict {
        guard let type = dictionary["type"] as? String, LinkPolicy.dedupedAtGate(type: type),
              let id = LinkWire.linkId(of: dictionary) else { return .deliver }
        return receive(id, now: now)
    }

    public mutating func removeAll() { seen = [:] }

    private mutating func prune(now: TimeInterval) {
        seen = seen.filter { now - $0.value <= Self.keepFor }
        if seen.count >= Self.capacity {
            for (id, _) in seen.sorted(by: { $0.value < $1.value }).prefix(seen.count - Self.capacity + 1) {
                seen[id] = nil
            }
        }
    }

    // MARK: on disk (ids and times only)

    public func plist() -> [String: Double] { seen }

    public init(plist: [String: Any]) {
        for (id, value) in plist {
            if let at = (value as? NSNumber)?.doubleValue ?? (value as? Double) { seen[id] = at }
        }
    }
}

/// The receiver as WatchConnectivity's delegate queue uses it: one lock, saved after every new id. Both managers hold
/// one; tests use `LinkReceiver` itself.
public final class LinkReceiverGate: @unchecked Sendable {
    private let lock = NSLock()
    private var receiver: LinkReceiver
    private let save: @Sendable ([String: Double]) -> Void

    public init(_ receiver: LinkReceiver, save: @escaping @Sendable ([String: Double]) -> Void) {
        self.receiver = receiver
        self.save = save
    }

    public func receive(dictionary: [String: Any], now: TimeInterval) -> LinkReceiver.Verdict {
        let (verdict, plist): (LinkReceiver.Verdict, [String: Double]?) = lock.withLock {
            let before = receiver.seen.count
            let v = receiver.receive(dictionary: dictionary, now: now)
            return (v, v == .deliver && receiver.seen.count != before ? receiver.plist() : nil)
        }
        if let plist { save(plist) }
        return verdict
    }

    public func removeAll() {
        lock.withLock { receiver.removeAll() }
        save([:])
    }
}

/// An approval (or a job's stop) runs once, whatever arrives: two taps make two requests with two ids, and a request
/// may arrive twice. The iPhone holds this: a second decision on an approval while the first is on its way waits for
/// the first one's result; after the first landed it is answered "already decided"; after the first failed without
/// landing (ActionResult.decisionLanded false) the user may decide again.
public struct ActionOnce: Sendable, Equatable {
    public enum Begin: Sendable, Equatable {
        case run
        case inFlight
        case alreadyLanded
    }

    public private(set) var inFlight: Set<String> = []
    public private(set) var landed: Set<String> = []
    /// watch-link step 8 (review-60 SHOULD): requests that came while the first was on its way, by key. Each is
    /// answered with the first one's result, so a second tap is never left waiting.
    public private(set) var waiting: [String: [String]] = [:]

    public init() {}

    /// "approval:<approval id>", "job:<server>/<job>"; nil for anything else.
    public static func key(for message: WCMessage) -> String? {
        switch message {
        case .approvalDecision(let ask): "approval:\(ask.approvalId)"
        case .jobStop(let ask): "job:\(ask.server)/\(ask.job)"
        default: nil
        }
    }

    public mutating func begin(_ key: String) -> Begin {
        if landed.contains(key) { return .alreadyLanded }
        if inFlight.contains(key) { return .inFlight }
        inFlight.insert(key)
        return .run
    }

    /// A request that got `.inFlight`: it is answered when the first one finishes.
    public mutating func wait(_ key: String, requestId: String) {
        guard inFlight.contains(key), !(waiting[key] ?? []).contains(requestId) else { return }
        waiting[key, default: []].append(requestId)
    }

    /// The first request finished. Returns the request ids that waited on it, to be answered with its result.
    @discardableResult
    public mutating func finish(_ key: String, landed didLand: Bool) -> [String] {
        inFlight.remove(key)
        if didLand { landed.insert(key) }
        return waiting.removeValue(forKey: key) ?? []
    }

    public mutating func removeAll() {
        inFlight = []
        landed = []
        waiting = [:]
    }
}

/// The link status the Watch shows ages out: the iPhone's last report, or its last bridge_status, is believed for
/// `maxAge` by the Watch's own clock (the iPhone checks the Bridge at least hourly, PhoneResilience). Older than that,
/// the Watch says how long ago it last heard instead of "connected" (review v15-resilience: kept forever).
public struct LinkFreshness: Sendable, Equatable {
    public static let maxAge: TimeInterval = 75 * 60

    /// When the Watch last heard the iPhone's link report or bridge status (its own clock).
    public private(set) var heardAt: TimeInterval?

    public init(heardAt: TimeInterval? = nil) {
        self.heardAt = heardAt
    }

    public mutating func heard(at now: TimeInterval) {
        heardAt = max(heardAt ?? now, now)
    }

    public func isFresh(now: TimeInterval) -> Bool {
        guard let heardAt else { return false }
        return now - heardAt <= Self.maxAge
    }

    /// "2h" when the status is too old to show; nil while it is fresh or was never heard.
    public func staleAge(now: TimeInterval) -> String? {
        guard let heardAt, !isFresh(now: now) else { return nil }
        return TimeText.ago(Date(timeIntervalSince1970: heardAt), now: Date(timeIntervalSince1970: now))
    }

    public mutating func removeAll() { heardAt = nil }
}

/// The iPhone's dedupe of Quick Ideas (watch-link step 9, review-60 re-check MUST 3). A Quick Idea is not deduped at
/// the link gate (`LinkPolicy.dedupedAtGate`): an idea the crisis screen could not read in time is left unacked on
/// purpose (idea-care), so the Watch sends it again, and that copy must be screened, not dropped. Here an id counts as
/// taken only once it was acked (screened and kept, screened and flagged, or dropped by Delete All); a repeat of one is
/// acked again (its first ack may be lost) and not handled again. An idea being screened, or held while Delete All
/// runs, is in flight: a copy that comes meanwhile is ignored (the first one acks it, or not). Ids only, in memory.
public struct QuickIdeaArrivals: Sendable, Equatable {
    public static let keepFor: TimeInterval = LinkReceiver.keepFor
    public static let capacity = LinkReceiver.capacity

    public enum Arrival: Sendable, Equatable {
        /// New (or screened before without a reading): screen it now.
        case screen
        /// Acked before: ack it again, do not handle it again.
        case ackAgain
        /// Being screened (or held) now: nothing.
        case ignore
    }

    public private(set) var acked: [String: TimeInterval] = [:]
    public private(set) var inFlight: Set<String> = []

    public init() {}

    public mutating func arrive(_ id: String, now: TimeInterval) -> Arrival {
        prune(now: now)
        if acked[id] != nil { return .ackAgain }
        if inFlight.contains(id) { return .ignore }
        inFlight.insert(id)
        return .screen
    }

    /// Its ack went to the Watch: taken.
    public mutating func acked(_ id: String, now: TimeInterval) {
        inFlight.remove(id)
        prune(now: now)
        acked[id] = now
    }

    /// The screen could not read it in time: not taken, so the Watch's next copy is screened.
    public mutating func unread(_ id: String) {
        inFlight.remove(id)
    }

    private mutating func prune(now: TimeInterval) {
        acked = acked.filter { now - $0.value <= Self.keepFor }
        while acked.count >= Self.capacity, let oldest = acked.min(by: { $0.value < $1.value })?.key { acked[oldest] = nil }
    }
}

/// The Watch's decisions on their way (watch-link step 8, review-60 SHOULD): request id -> target. One the link gave
/// up on is kept a while, so a result that comes late still settles the card instead of being ignored.
public struct ActionRequests: Sendable, Equatable {
    public static let keepLateFor: TimeInterval = 10 * 60
    public static let maxLate = 50

    public struct Late: Sendable, Equatable {
        public var target: String
        public var at: TimeInterval
    }

    public private(set) var open: [String: String] = [:]
    public private(set) var gaveUp: [String: Late] = [:]

    public init() {}

    public mutating func sent(_ id: String, target: String) { open[id] = target }

    /// The link gave up: the target, once (nil when its result already came). Kept for a late result.
    public mutating func gaveUp(_ id: String, now: TimeInterval) -> String? {
        guard let target = open.removeValue(forKey: id) else { return nil }
        prune(now: now)
        gaveUp[id] = Late(target: target, at: now)
        return target
    }

    /// The iPhone's result: its target, and whether it came after the Watch gave up on it. Nil when not from here.
    public mutating func answered(_ id: String, now: TimeInterval) -> (target: String, late: Bool)? {
        if let target = open.removeValue(forKey: id) { return (target, false) }
        prune(now: now)
        if let late = gaveUp.removeValue(forKey: id) { return (late.target, true) }
        return nil
    }

    public mutating func removeAll() {
        open = [:]
        gaveUp = [:]
    }

    private mutating func prune(now: TimeInterval) {
        gaveUp = gaveUp.filter { now - $0.value.at <= Self.keepLateFor }
        while gaveUp.count >= Self.maxLate, let oldest = gaveUp.min(by: { $0.value.at < $1.value.at })?.key {
            gaveUp[oldest] = nil
        }
    }
}

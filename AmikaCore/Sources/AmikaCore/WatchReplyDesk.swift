import Foundation

// The iPhone's side of a reply dictated on the Watch (spec 4.9, 13 "a reply dictated on the Watch sends", 18.3):
// `reply_request` in, the Bridge's POST /reply, `reply_result` back to the Watch. AmikaPhone's PhoneModel only
// carries messages in and out; every decision is here, where Linux tests reach it (WatchReplyDeskTests).
//
// - Unconfirmed (no Yes on the Watch): refused here, nothing goes to the Bridge (the Bridge would refuse it too).
// - Demo Mode thread: nothing goes to the Bridge.
// - The same request twice (the Watch's RetryQueue sends again when it never heard back, spec 17.6, for up to 24 h):
//   the first answer is sent again and the Bridge is not asked a second time, so one dictation is one email. A copy
//   that arrives while the first is still on its way gets no answer of its own: the first one's answer covers it.
// - The `error` the Watch gets is the reason alone: the Watch writes "Not sent - <error>" itself (ReplyTracker).

public struct WatchReplyDesk: Sendable, Equatable, Codable {
    /// UserDefaults key on the iPhone (Delete All's domain sweep removes it like every other key).
    public static let storageKey = "amika.watchReplies"
    /// Answers kept for a repeated request: longer than the Watch keeps one queued (RetryQueue, 24 h), a bounded few.
    public static let keptFor: TimeInterval = 48 * 3600
    public static let capacity = 50
    /// What the Watch shows for a reply that was not confirmed there.
    public static let unconfirmed = "confirm the reply first"
    public static let demo = DemoMode.replyNotSent

    public struct Answered: Sendable, Equatable, Codable {
        public var id: String
        public var success: Bool
        public var error: String
        public var at: TimeInterval
    }

    public private(set) var answered: [Answered] = []
    public private(set) var inFlight: Set<String> = []

    public init() {}

    /// What to do with one `reply_request`.
    public enum Step: Sendable, Equatable {
        /// Ask the Bridge; then call `finish`.
        case send(ReplyRequest)
        /// Answer the Watch now, without the Bridge.
        case answer(ReplyResult)
        /// A copy of a request still being sent: nothing to do.
        case ignore
    }

    public mutating func receive(_ ask: ReplyAsk, now: TimeInterval) -> Step {
        forgetOld(now: now)
        if let earlier = answered.first(where: { $0.id == ask.id }) {
            return .answer(Self.result(ask, success: earlier.success, error: earlier.error, now: now))
        }
        if inFlight.contains(ask.id) { return .ignore }
        if !ask.confirmed { return .answer(remember(ask, success: false, error: Self.unconfirmed, now: now)) }
        if ask.threadId.hasPrefix("demo-") { return .answer(remember(ask, success: false, error: Self.demo, now: now)) }
        let text = ask.text.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return .answer(remember(ask, success: false, error: "the reply is empty", now: now)) }
        inFlight.insert(ask.id)
        return .send(ReplyRequest(threadId: ask.threadId, source: ask.source, text: ask.text, confirmed: true))
    }

    /// The Bridge answered (`.success`) or could not be asked (`.failure`). The result for the Watch.
    public mutating func finish(_ ask: ReplyAsk, _ outcome: Result<ReplyResponse, Error>, now: TimeInterval) -> ReplyResult {
        inFlight.remove(ask.id)
        switch outcome {
        case .success(let response) where response.success:
            return remember(ask, success: true, error: "", now: now)
        case .success(let response):
            // A refusal is remembered too: the Watch's retry of the same id gets the same answer. The user's own
            // Retry on the Watch is a new request (a new id), so it is sent again.
            return remember(ask, success: false, error: Self.reason(ReplyOutcome.of(response, source: ask.source).message), now: now)
        case .failure(let error):
            // The Bridge was never reached (or answered nothing usable): not remembered, so a retry tries again.
            let bridge = error as? BridgeError ?? .unreachable(String(describing: error))
            return Self.result(ask, success: false, error: Self.reason(ReplyOutcome.of(bridge).message), now: now)
        }
    }

    /// Delete All.
    public mutating func clear() {
        answered = []
        inFlight = []
    }

    private mutating func remember(_ ask: ReplyAsk, success: Bool, error: String, now: TimeInterval) -> ReplyResult {
        answered.append(Answered(id: ask.id, success: success, error: error, at: now))
        if answered.count > Self.capacity { answered.removeFirst(answered.count - Self.capacity) }
        return Self.result(ask, success: success, error: error, now: now)
    }

    private mutating func forgetOld(now: TimeInterval) {
        answered.removeAll { now - $0.at > Self.keptFor }
    }

    private static func result(_ ask: ReplyAsk, success: Bool, error: String, now: TimeInterval) -> ReplyResult {
        ReplyResult(id: ask.id, timestamp: now, threadId: ask.threadId, success: success, error: error)
    }

    /// "Not sent - Gmail did not take it" -> "Gmail did not take it".
    static func reason(_ message: String) -> String {
        message.hasPrefix("Not sent - ") ? String(message.dropFirst("Not sent - ".count)) : message
    }

    // Only what is remembered is stored; a send in flight is not (after a relaunch it is not running any more).
    enum CodingKeys: String, CodingKey { case answered }
}

/// The reply proof's launch switches (.github/workflows/art-proof.yml stage "reply", AmikaPhoneUITests/PhoneWatchReplyUITests): the
/// iPhone app, a DEBUG build on a simulator only, is handed `reply_request` messages as if the Watch had sent them
/// (paired-simulator WatchConnectivity does not work on the runner, F-ci-64), and also posts each `reply_result` it
/// sends the Watch to a stand-in for the Watch on this machine, where the test reads it.
public enum WatchReplyArguments {
    /// `-AmikaUITestWatchReply <base64 of a JSON array of reply_request wire messages>`.
    public static let asks = "-AmikaUITestWatchReply"
    /// `-AmikaUITestWatchObserver <http://127.0.0.1:port/watch>`.
    public static let observer = "-AmikaUITestWatchObserver"

    /// The requests, decoded as the Watch's messages are (WCMessage); anything else in the array is left out.
    public static func requests(in arguments: [String]) -> [ReplyAsk] {
        guard let text = ArtProofArguments.value(after: asks, in: arguments), let data = Data(base64Encoded: text),
              let list = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [] }
        return list.compactMap {
            if case .replyRequest(let ask) = WCMessage(dictionary: $0) { return ask }
            return nil
        }
    }

    /// The stand-in Watch's address: this machine only, never anywhere else.
    public static func observerURL(in arguments: [String]) -> URL? {
        guard let text = ArtProofArguments.value(after: observer, in: arguments), let url = URL(string: text),
              url.scheme == "http", url.host == "127.0.0.1" else { return nil }
        return url
    }

    /// What the stand-in receives: the `reply_result` exactly as it goes to the Watch.
    public static func body(_ result: ReplyResult) -> Data {
        (try? JSONSerialization.data(withJSONObject: WCMessage.replyResult(result).dictionary(), options: [.sortedKeys])) ?? Data()
    }
}

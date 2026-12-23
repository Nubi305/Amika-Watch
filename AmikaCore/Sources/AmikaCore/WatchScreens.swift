import Foundation

// The Watch screens piece (docs/SPEC_STATUS.md 2.8; spec 4.1, 16.5, 16.8, 16.10, 19, 22.5, 23.5): the decisions and
// texts the Watch views need, kept here so they are tested on Linux. The app wires them to the mic, the player,
// WatchConnectivity and SwiftUI and holds no rule of its own.

// MARK: - "Tap to replay audio" (spec 4.1 screen 3, 4.6)

/// Her last reply, kept in memory only so it can be heard again: dropped when the next turn starts and 5 minutes
/// after it was said. Never written to disk (spec 2.7: no audio stored).
public struct ReplyReplay: Sendable, Equatable {
    /// How long a reply can be replayed.
    public static let lifetime: TimeInterval = 300
    /// 24 kHz 16-bit mono is 48 KB a second: about two minutes of her voice. A longer reply is replayed by the
    /// system voice from its text instead of holding more memory.
    public static let maxAudioBytes = 6_000_000
    public static let buttonTitle = "Replay"
    public static let accessibilityLabel = "Replay Amika's last answer"

    public enum Playback: Sendable, Equatable {
        /// Her own voice, the PCM chunks in order.
        case audio([Data])
        /// The system voice reads the text (no audio came, it was cut short, or it failed to play once).
        case systemVoice(String)
    }

    public private(set) var text = ""
    public private(set) var finishedAt: TimeInterval?
    private var audio: [Data] = []
    private var audioBytes = 0
    private var audioComplete = false
    private var audioDropped = false

    public init() {}

    /// A new turn starts (or Delete All): nothing of the old reply stays.
    public mutating func clear() {
        self = ReplyReplay()
    }

    /// Chunks handed to the player, in the order they play. `isLast` marks the end of her reply.
    public mutating func add(audio chunks: [Data], isLast: Bool) {
        guard !audioDropped else { return }
        for chunk in chunks where !chunk.isEmpty {
            audio.append(chunk)
            audioBytes += chunk.count
        }
        if audioBytes > Self.maxAudioBytes {
            dropAudio()
        } else if isLast {
            audioComplete = true
        }
    }

    /// Her full text arrived: from now on the reply can be replayed.
    public mutating func finish(text: String, now: TimeInterval) {
        self.text = text
        finishedAt = now
    }

    /// The kept audio would not play (or is too long): the next replay uses the system voice.
    public mutating func dropAudio() {
        audio = []
        audioBytes = 0
        audioComplete = false
        audioDropped = true
    }

    /// Drops the reply once it is 5 minutes old. Returns true when something was dropped.
    @discardableResult
    public mutating func expire(now: TimeInterval) -> Bool {
        guard let finishedAt, now - finishedAt >= Self.lifetime else { return false }
        clear()
        return true
    }

    public func isAvailable(now: TimeInterval) -> Bool {
        guard let finishedAt, !text.isEmpty else { return false }
        return now - finishedAt < Self.lifetime
    }

    /// What a replay plays, or nil when there is nothing (left) to replay.
    public func playback(now: TimeInterval) -> Playback? {
        guard isAvailable(now: now) else { return nil }
        return audioComplete && !audio.isEmpty ? .audio(audio) : .systemVoice(text)
    }

    /// Bytes of audio held right now (for the tests and the Lab).
    public var heldAudioBytes: Int { audioBytes }
}

/// What a tap on the Talk button does. "Tap to replay audio" must replay, not start a new listen (SPEC_STATUS 2.8).
public enum TalkTap: Sendable, Equatable {
    case talk
    case replay

    public static func route(talk: TalkState, replayAvailable: Bool) -> TalkTap {
        if case .replayOffered = talk, replayAvailable { return .replay }
        return .talk
    }
}

// MARK: - Talk failures: Retry, or type instead (spec 4.1 screen 3, 16.10, 22.5)

public enum TalkFailureAction: Sendable, Equatable {
    case retry
    case typeInstead

    public var title: String {
        switch self {
        case .retry: "Retry"
        case .typeInstead: "Type instead"
        }
    }
}

extension TalkFailure {
    /// The next step shown under the failure ("No Silent Failures: a message + a next action").
    /// Not paired has none: spec 22.5 "No, user must re-pair".
    public var action: TalkFailureAction? {
        switch self {
        case .micDenied, .micSilent: .typeInstead
        case .watchNotPaired: nil
        // watch-alive: "I'm not sure it went through" asks for no second telling; the iPhone may still answer it.
        case .linkLost(.unknown), .linkLost(.done): nil
        case .iPhoneNotReachable, .didNotHear, .tooSlow, .linkLost, .bridge: .retry
        }
    }
}

extension TalkState {
    /// watch-alone: with no iPhone, a spoken turn cannot be read on the Watch, a typed or dictated one can (WatchLone): the
    /// Type screen is offered beside Retry.
    public var offersTypingToo: Bool { self == .failed(.iPhoneNotReachable) || self == .failed(.linkLost(.notSent)) }

    /// The button under a failed turn, or nil.
    public var failureAction: TalkFailureAction? {
        if case .failed(let failure) = self { return failure.action }
        return nil
    }
}

/// The typed fallback when the mic is denied (spec 16.10 "Mic denied": text input fallback, `text_request`).
public enum TypedTalk {
    public static let prompt = "Type to Amika"
    public static let sendTitle = "Send"
    /// One `sendMessage` stays under 10 KB (spec 22.2); a typed line is far shorter.
    public static let maxLength = 500

    /// The text to send, or nil when there is nothing to send.
    public static func cleaned(_ draft: String) -> String? {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : String(text.prefix(maxLength))
    }

    /// watch-link step 8 (review-60 SHOULD): the link gave up on a typed line (up to its 45 s window later). It says
    /// "iPhone not reachable" only for that same turn while it still waits for her answer, and never over a care
    /// reply on screen; a newer turn, her answer or a failure already shown stays as it is.
    public static func giveUpApplies(to id: String, talkId: String, state: TalkState, careShown: Bool) -> Bool {
        guard !id.isEmpty, id == talkId, !careShown else { return false }
        if case .thinking = state { return true }
        return false
    }

    /// Whether a typed line may be sent now: never on top of a turn in progress.
    public static func canSend(during talk: TalkState) -> Bool {
        switch talk {
        case .listening, .thinking, .speaking: false
        case .idle, .replayOffered, .failed, .paused: true
        }
    }
}

/// Spec 23.5 "taps Talk twice quickly: must NOT start two sessions". The mic-permission answer takes a moment; a
/// second tap in that moment must not start the recorder again.
public struct MicPermissionGate: Sendable, Equatable {
    public private(set) var waiting = false

    public init() {}

    /// True for the caller that may ask; false while an earlier ask is still out.
    public mutating func begin() -> Bool {
        guard !waiting else { return false }
        waiting = true
        return true
    }

    public mutating func end() {
        waiting = false
    }
}

// MARK: - Retry on the status banner (spec 19.4 Home Error, 16.10, 22.5)

/// What "Retry" on the Watch's one-line banner does, from the banner's text (the model reports banners as strings).
public enum BannerRetry: Sendable, Equatable {
    /// Check the iPhone link again (and re-activate it if it never activated), then ask for the digest.
    case reconnect
    /// Ask the iPhone for a fresh digest (which also re-checks the Bridge).
    case refreshDigest
    /// Send the reply that failed again.
    case resendReply

    public static let title = "Retry"
    public static let stillAway = "iPhone not connected"

    public static func action(for banner: String?, hasFailedReply: Bool = false) -> BannerRetry? {
        guard let t = banner?.lowercased(), !t.isEmpty else { return nil }
        if t.hasPrefix("not sent") { return hasFailedReply ? .resendReply : nil }
        if t.contains("not paired") { return nil }  // spec 22.5: no retry, the user must re-pair
        if t.contains("iphone not connected") || t.contains("iphone not reachable") || t.contains("open iphone app") {
            return .reconnect
        }
        if t.hasPrefix("bridge offline") || t.hasPrefix("amika is sleeping") || t.hasPrefix("no internet")
            || t.hasPrefix("pc asleep") || t.hasPrefix("couldn't load")
        {
            return .refreshDigest
        }
        return nil
    }
}

// MARK: - a reply sent from the thread screen (spec 4.9, 16.10)

/// Follows one reply per thread from "Send" to the iPhone's `reply_result`, so the thread screen can show
/// Sending / Sent / Not sent + Retry and keep the text for the retry.
///
/// watch-link step 8 (review-60 MUST 1): the status follows the link, not a clock of its own. While the acked link
/// (LinkSender, up to its retry window) or the offline queue (RetryQueue) still holds the reply it is pending
/// (`sending` / `queued`), never "Not sent". A give-up that may have arrived reads "not sure" (`unsure`), never
/// "Not sent". Retry sends the same id again (`retry`), so the iPhone's dedupe (LinkReceiver) drops a second copy.
public struct ReplyTracker: Sendable, Equatable {
    /// After the iPhone acked the reply (it has it), the wait for its `reply_result` (the Bridge sends through Gmail
    /// or Outlook). Past this the Watch says it is not sure; it never says "Not sent" for a reply the iPhone took.
    public static let resultTimeout: TimeInterval = 60
    /// A backstop for a reply the link never reported on (the app relaunched under it): longer than the link's
    /// longest hold (its retry window plus one attempt's timeout), and it ends as "not sure", never "Not sent".
    /// (WatchReplyLinkTests holds it above `LinkPolicy.retryWindow` of a reply plus `LinkPolicy.attemptTimeout`.)
    public static let linkBackstop: TimeInterval = 150
    public static let noAnswer = "iPhone didn't answer"
    public static let unsureText = "Not sure it reached iPhone - check there before retrying"

    public enum Status: Sendable, Equatable {
        case sending
        /// The iPhone is away (or the link gave up and the queue keeps it): it goes when it connects.
        case queued
        case sent
        case failed(String)
        /// May have reached the iPhone: never "Not sent" (watch-link step 3's `unknown`).
        case unsure

        public var text: String {
            switch self {
            case .sending: "Sending..."
            case .queued: "Queued - will send when iPhone connects"
            case .sent: "Sent"
            case .failed(let error): error.isEmpty ? "Not sent" : "Not sent - \(error)"
            case .unsure: ReplyTracker.unsureText
            }
        }

        /// Retry sends the same id, so it is safe after "not sure" too: a copy the iPhone already has is dropped.
        public var offersRetry: Bool {
            switch self {
            case .failed, .unsure: true
            case .sending, .queued, .sent: false
            }
        }

        public var outcome: ActionOutcome {
            switch self {
            case .sending, .queued: .pending
            case .sent: .done
            case .failed: .notSent
            case .unsure: .unknown
            }
        }
    }

    public struct Entry: Sendable, Equatable {
        public var id: String
        public var threadId: String
        public var source: MessageSource
        public var text: String
        public var startedAt: TimeInterval
        public var status: Status
        /// When the iPhone acked it (the link's reply): it has the reply, only its result is awaited.
        public var ackedAt: TimeInterval?
        /// watch-link step 9: the iPhone itself answered that it did not send it (reply_result failed). It has that
        /// id, so a retry needs a new one (its dedupe would drop the same id for a day).
        public var refusedByPhone = false
    }

    public private(set) var entries: [String: Entry] = [:]  // by thread id

    public init() {}

    public mutating func start(id: String, threadId: String, source: MessageSource, text: String, queued: Bool,
                               now: TimeInterval) {
        entries[threadId] = Entry(id: id, threadId: threadId, source: source, text: text, startedAt: now,
                                  status: queued ? .queued : .sending)
    }

    /// The thread's reply to send again, with its text (nil when it is still pending or was sent). After "not sure" or
    /// a link give-up it keeps its id, so a copy the iPhone already has is dropped; after the iPhone said it did not
    /// send it, it takes `newId` (watch-link step 9, review-60 re-check MUST 1), so the iPhone sends it this time.
    public mutating func retry(threadId: String, queued: Bool, now: TimeInterval, newId: String) -> Entry? {
        guard var entry = entries[threadId], entry.status.offersRetry else { return nil }
        if entry.refusedByPhone, !newId.isEmpty {
            entry.id = newId
            entry.refusedByPhone = false
        }
        entry.status = queued ? .queued : .sending
        entry.startedAt = now
        entry.ackedAt = nil
        entries[threadId] = entry
        return entry
    }

    /// The iPhone's `reply_result`. Returns the thread's new status, or nil when the id is not a reply sent from here.
    @discardableResult
    public mutating func result(id: String, success: Bool, error: String) -> Status? {
        guard let threadId = threadId(of: id) else { return nil }
        let status: Status = success ? .sent : .failed(error)
        entries[threadId]?.status = status
        entries[threadId]?.refusedByPhone = !success
        return status
    }

    /// The link's ack: the iPhone has the reply. Still "Sending..." until its result.
    public mutating func linkAcked(id: String, now: TimeInterval) {
        guard let threadId = threadId(of: id), entries[threadId]?.status.outcome == .pending else { return }
        entries[threadId]?.status = .sending
        entries[threadId]?.ackedAt = now
    }

    /// The link gave up and the offline queue keeps it for when the iPhone is back: pending, not "Not sent".
    public mutating func requeued(id: String) {
        guard let threadId = threadId(of: id), entries[threadId]?.status.outcome == .pending,
              entries[threadId]?.ackedAt == nil else { return }
        entries[threadId]?.status = .queued
    }

    /// The queued copy went out again (the iPhone came back).
    public mutating func resent(id: String, now: TimeInterval) {
        guard let threadId = threadId(of: id), entries[threadId]?.status == .queued else { return }
        entries[threadId]?.status = .sending
        entries[threadId]?.startedAt = now
    }

    /// The link and the queue are done with it, unacked: `unknown` reads "not sure", anything else "Not sent".
    public mutating func gaveUp(id: String, _ outcome: ActionOutcome) {
        guard let threadId = threadId(of: id), entries[threadId]?.status.outcome == .pending else { return }
        entries[threadId]?.status = outcome == .unknown ? .unsure : .failed(Self.noAnswer)
    }

    /// A reply the iPhone took with no result in `resultTimeout`, or one the link never reported on in
    /// `linkBackstop`, is "not sure". Returns true when a status changed.
    @discardableResult
    public mutating func tick(now: TimeInterval) -> Bool {
        var changed = false
        for (threadId, entry) in entries where entry.status == .sending {
            let late = entry.ackedAt.map { now - $0 >= Self.resultTimeout } ?? (now - entry.startedAt >= Self.linkBackstop)
            if late {
                entries[threadId]?.status = .unsure
                changed = true
            }
        }
        return changed
    }

    /// What the link reports about a reply, in one call (the app's link callbacks go through here).
    public mutating func apply(_ event: ReplyLinkEvent, now: TimeInterval) {
        switch event {
        case .acked(let id): linkAcked(id: id, now: now)
        case .requeued(let id): requeued(id: id)
        case .resent(let id): resent(id: id, now: now)
        case .gaveUp(let id, let outcome): gaveUp(id: id, outcome)
        }
    }

    public func status(threadId: String) -> Status? { entries[threadId]?.status }

    /// The most recent reply that offers Retry (what the banner's Retry sends again).
    public var lastFailed: Entry? {
        entries.values.filter { $0.status.offersRetry }.max { $0.startedAt < $1.startedAt }
    }

    public mutating func clear() {
        entries = [:]
    }

    private func threadId(of id: String) -> String? {
        entries.first(where: { $0.value.id == id })?.key
    }
}

/// What the Watch's link says about a reply it carries (watch-link step 8).
public enum ReplyLinkEvent: Sendable, Equatable {
    /// The iPhone acked it: it has the reply.
    case acked(id: String)
    /// The link gave up; the offline queue keeps it for when the iPhone is back.
    case requeued(id: String)
    /// The queued copy went out again.
    case resent(id: String)
    /// The link and the queue are done with it, unacked.
    case gaveUp(id: String, ActionOutcome)
}

/// "Send to iPhone" (#35): "Sent" only once the iPhone acked it (watch-link step 8, review-60 MUST 3).
public enum PhoneHandoffWords {
    public static let sending = "Sending to iPhone..."
    public static let sent = "Sent to iPhone"
    public static let queued = "Queued - will send when iPhone connects"
}

// MARK: - thread actions: Mark Done, Open on iPhone (spec 4.1 ThreadDetailView)

public enum ThreadActionKind: String, Sendable, Codable, CaseIterable {
    case markDone = "mark_done"
    case openOnPhone = "open_on_phone"

    public var title: String {
        switch self {
        case .markDone: "Mark Done"
        case .openOnPhone: "Open on iPhone"
        }
    }

    public var symbol: String {
        switch self {
        case .markDone: "checkmark.circle.fill"
        case .openOnPhone: "iphone"
        }
    }
}

/// Watch -> iPhone `thread_action`. Carries ids only, never the sender or the text.
public struct ThreadActionAsk: Sendable, Equatable {
    public var id: String
    public var threadId: String
    public var source: MessageSource
    public var action: ThreadActionKind
    public var timestamp: TimeInterval

    public init(id: String, threadId: String, source: MessageSource, action: ThreadActionKind, timestamp: TimeInterval) {
        self.id = id
        self.threadId = threadId
        self.source = source
        self.action = action
        self.timestamp = timestamp
    }
}

/// iPhone -> Watch `thread_action_result`.
public struct ThreadActionResult: Sendable, Equatable {
    public var id: String
    public var threadId: String
    public var action: ThreadActionKind
    public var success: Bool
    public var error: String
    public var timestamp: TimeInterval

    public init(id: String, threadId: String, action: ThreadActionKind, success: Bool, error: String = "",
                timestamp: TimeInterval) {
        self.id = id
        self.threadId = threadId
        self.action = action
        self.success = success
        self.error = error
        self.timestamp = timestamp
    }

    /// The Watch banner for this result.
    public var watchBanner: String {
        switch (action, success) {
        case (.markDone, true): "Marked done"
        case (.markDone, false): error.isEmpty ? "Not marked done" : "Not marked done - \(error)"
        case (.openOnPhone, true): "Opened on iPhone"
        case (.openOnPhone, false): "Not opened - \(error.isEmpty ? "open the Amika app on your iPhone" : error)"
        }
    }
}

/// The iPhone's side of a thread action (the app only supplies the Bridge call and the navigation).
public enum ThreadActionRelay {
    public static let bridgeRefused = "the Bridge didn't take it"
    public static let openNotificationTitle = "Opened from your Watch"
    public static let openNotificationBody = "Tap to see the message in Amika."
    public static let openDeepLink = "amika://digest"
    public static let openNotificationIdentifierPrefix = "amika-open-thread-"

    /// Carries out `ask`: Mark Done through the Bridge (local only, spec 16.6), Open on iPhone through `open`.
    public static func answer(_ ask: ThreadActionAsk, now: TimeInterval,
                              markDone: (DoneRequest) async throws -> DigestActionResponse,
                              open: () async -> Void,
                              isolation: isolated (any Actor)? = #isolation) async -> ThreadActionResult {
        switch ask.action {
        case .markDone:
            do {
                let response = try await markDone(DoneRequest(threadId: ask.threadId, source: ask.source))
                return ThreadActionResult(id: ask.id, threadId: ask.threadId, action: .markDone, success: response.success,
                                          error: response.success ? "" : (response.error.isEmpty ? bridgeRefused : response.error),
                                          timestamp: now)
            } catch let error as BridgeError {
                return ThreadActionResult(id: ask.id, threadId: ask.threadId, action: .markDone, success: false,
                                          error: error.userMessage, timestamp: now)
            } catch {
                return ThreadActionResult(id: ask.id, threadId: ask.threadId, action: .markDone, success: false,
                                          error: bridgeRefused, timestamp: now)
            }
        case .openOnPhone:
            await open()
            return ThreadActionResult(id: ask.id, threadId: ask.threadId, action: .openOnPhone, success: true, timestamp: now)
        }
    }
}

extension DigestPush {
    /// The digest without one thread (Mark Done shows at once; the iPhone's fresh digest follows).
    public func removing(threadId: String) -> DigestPush {
        var copy = self
        guard let gone = items.first(where: { $0.id == threadId }) else { return copy }
        copy.items.removeAll { $0.id == threadId }
        if gone.urgency == .needsReply { copy.needsReplyCount = max(0, needsReplyCount - 1) }
        return copy
    }
}

extension WCMessage {
    func threadActionDictionary() -> [String: Any]? {
        switch self {
        case .threadAction(let m):
            return ["id": m.id, "thread_id": m.threadId, "source": m.source.rawValue, "action": m.action.rawValue,
                    "timestamp": m.timestamp]
        case .threadActionResult(let m):
            return ["id": m.id, "thread_id": m.threadId, "action": m.action.rawValue, "success": m.success,
                    "error": m.error, "timestamp": m.timestamp]
        default:
            return nil
        }
    }

    /// nil: not a thread-action type. .some(nil): one with a required key missing.
    static func threadActionMessage(type: String, _ d: [String: Any]) -> WCMessage?? {
        let r = Reader(d)
        let id = r.string("id") ?? ""
        let ts = r.double("timestamp") ?? 0
        switch type {
        case "thread_action":
            guard !id.isEmpty, let threadId = r.string("thread_id"), !threadId.isEmpty,
                  let source = r.string("source").flatMap(MessageSource.init(rawValue:)),
                  let action = r.string("action").flatMap(ThreadActionKind.init(rawValue:)) else { return .some(nil) }
            return .some(.threadAction(ThreadActionAsk(id: id, threadId: threadId, source: source, action: action, timestamp: ts)))
        case "thread_action_result":
            guard !id.isEmpty, let action = r.string("action").flatMap(ThreadActionKind.init(rawValue:)) else { return .some(nil) }
            return .some(.threadActionResult(ThreadActionResult(id: id, threadId: r.string("thread_id") ?? "", action: action,
                                                                success: r.bool("success") ?? false,
                                                                error: r.string("error") ?? "", timestamp: ts)))
        default:
            return nil
        }
    }
}

// MARK: - Look: stages, timeout, the last thing she saw (spec 4.1 screen 4, 16.5, 16.8, 19.4)

public enum LookStage {
    /// After this long with no error from WatchConnectivity the request has reached the iPhone, which takes the photo
    /// at once: the rest of the wait is her looking. (No message marks the moment; this is a clock, not a signal.)
    public static let lookingAfter: TimeInterval = 1.5
    /// Spec 16.5: 10 s without an answer.
    public static let timeout: TimeInterval = ErrorMatrix.spinnerTimeout
    public static let asking = "Asking phone to look..."
    public static let looking = "Amika is looking..."
    public static let timedOut = "Phone didn't respond - is it locked?"
    public static let off = "Look is off in Settings"
    public static let tryAgain = "Try Again"
    public static let cancel = "Cancel"
    public static let empty = "Amika hasn't looked yet"

    public static func isLooking(elapsed: TimeInterval) -> Bool { elapsed >= lookingAfter }

    public static func waitingText(elapsed: TimeInterval) -> String { isLooking(elapsed: elapsed) ? looking : asking }

    public static func hasTimedOut(elapsed: TimeInterval) -> Bool { elapsed > timeout }

    /// Try Again / Cancel under a failed Look. Not when Look is switched off: trying again cannot work.
    public static func offersTryAgain(afterFailure text: String) -> Bool { text != off }
}

/// The last Look, kept as text only (never a photo) for 7 days (spec 16.8, 20.2).
public struct LastLook: Codable, Sendable, Equatable {
    public static let key = "amika.lastLook"
    public static let keepFor: TimeInterval = 7 * 24 * 3600

    public var text: String
    public var at: Date

    public init(text: String, at: Date) {
        self.text = text
        self.at = at
    }

    public func isKept(now: Date) -> Bool { now.timeIntervalSince(at) < Self.keepFor }

    public var data: Data? { try? JSONEncoder().encode(self) }

    /// What was stored, or nil when there is none, it does not decode, or it is older than 7 days.
    public static func load(_ data: Data?, now: Date) -> LastLook? {
        guard let data, let look = try? JSONDecoder().decode(LastLook.self, from: data), look.isKept(now: now) else { return nil }
        return look
    }

    /// True when something is stored that `load` no longer gives back (older than 7 days, or unreadable): the
    /// stored text must be removed from the Watch, not just hidden (review B1).
    public static func mustPurge(_ data: Data?, now: Date) -> Bool {
        data != nil && load(data, now: now) == nil
    }
}

// MARK: - Watch storage: 5 MB, 7 days, "Storage full" (spec 16.8, 16.10)

public enum WatchStorage {
    public static let maxBytes = 5_000_000
    public static let keepFor: TimeInterval = 7 * 24 * 3600
    /// Spec 16.10 "Watch storage full".
    public static let fullMessage = "Storage full - clearing old digest"

    /// What can go when space is short, first to last. Settings are not in the list: they are never purged.
    public enum Kind: Int, Sendable, Comparable, CaseIterable {
        /// Hourly voice clips: the iPhone renders them again.
        case clips = 0
        /// The cached digest: the next push brings it back.
        case digest = 1
        /// The last Look's description.
        case lastLook = 2
        /// Her last line on Home.
        case lastText = 3

        public static func < (a: Kind, b: Kind) -> Bool { a.rawValue < b.rawValue }
    }

    public struct Item: Sendable, Equatable {
        public var kind: Kind
        public var bytes: Int
        /// When it was saved; nil when unknown (then age never purges it).
        public var savedAt: Date?

        public init(kind: Kind, bytes: Int, savedAt: Date?) {
            self.kind = kind
            self.bytes = bytes
            self.savedAt = savedAt
        }
    }

    public struct Plan: Sendable, Equatable {
        /// Older than 7 days.
        public var expired: [Kind]
        /// Removed to get back under 5 MB.
        public var evicted: [Kind]
        /// "Storage full - clearing old digest" when something was evicted for space, else nil.
        public var message: String?

        public var removed: [Kind] { expired + evicted }
    }

    public static func plan(_ items: [Item], now: Date) -> Plan {
        var expired: [Kind] = []
        var kept: [Item] = []
        for item in items {
            if let saved = item.savedAt, now.timeIntervalSince(saved) >= keepFor, item.kind != .lastText {
                expired.append(item.kind)
            } else {
                kept.append(item)
            }
        }
        var total = kept.reduce(0) { $0 + max(0, $1.bytes) }
        var evicted: [Kind] = []
        for item in kept.sorted(by: { $0.kind < $1.kind }) where total > maxBytes {
            evicted.append(item.kind)
            total -= max(0, item.bytes)
        }
        return Plan(expired: expired.sorted(), evicted: evicted, message: evicted.isEmpty ? nil : fullMessage)
    }
}

// MARK: - Digest: the skeleton times out, the row (spec 4.1 screen 2, 16.10, 19.4)

extension ListScreenState {
    public static let watchDigestTimedOut = "Couldn't load messages"

    /// The Watch Digest with the 10 s rule (spec 16.10 "Every spinner must timeout in 10s"): skeleton rows that have
    /// waited `waited` seconds for a first digest become the error state with Retry.
    public static func watchDigest(hasDigest: Bool, banner: String?, visibleCount: Int, waited: TimeInterval?) -> ListScreenState {
        let state = watchDigest(hasDigest: hasDigest, banner: banner, visibleCount: visibleCount)
        if case .loading = state, let waited, waited >= ErrorMatrix.spinnerTimeout { return .error(watchDigestTimedOut) }
        return state
    }
}

public enum DigestRowText {
    /// Spec 4.1 screen 2: "Sub: Snippet 1 line" (the thread screen shows it in full).
    public static let snippetLines = 1

    /// The circle at the start of a row: the sender's first letter or digit, "?" when the name has none.
    public static func initial(_ senderName: String) -> String {
        guard let first = senderName.unicodeScalars.first(where: { CharacterSet.alphanumerics.contains($0) }) else { return "?" }
        return String(first).uppercased()
    }

    public static func sourceBadge(_ source: MessageSource) -> String {
        switch source {
        case .gmail: "Gmail"
        case .outlook: "Outlook"
        }
    }

    /// "Name (bold if NEEDS REPLY)".
    public static func nameIsBold(_ urgency: Urgency) -> Bool { urgency == .needsReply }

    /// One VoiceOver sentence for the row: status first, never colour alone (spec 16.9).
    public static func accessibilityLabel(_ item: DigestItem, ago: String) -> String {
        let status = DigestText.pill(item.urgency).label.capitalized
        return [item.senderName, sourceBadge(item.source), ago, item.snippet, status].filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

// MARK: - Home layout and swipes (spec 4.1 screen 1, 19.1, 19.2)

public enum WatchHomeLayout {
    /// Spec 4.1: "Amika avatar, 120x120".
    public static let avatarSize: Double = 120
    /// The stage's glow needs a little room around her.
    public static let stageHeight: Double = 132
    /// Room the stage keeps around her face: the glow, and the motion piece's head turn (about 2 degrees about a
    /// neck pivot, which moves the top of a 120 pt head about 4 pt; `headTurnShift`).
    public static let stagePadding: Double = stageHeight - avatarSize
    /// The smallest she gets to keep her whole face on Home's first screen (large Dynamic Type on a 40 mm Watch).
    public static let smallestAvatar: Double = 72

    /// Her face's size so the whole face, eyes to chin, is on Home's first screen on every Watch (the lead's finding
    /// from art-proof's run 46999081091: on the 40 mm Watch her mouth was below the fold). `visibleHeight` is the
    /// screen's height and `aboveStage` everything above her on it (the system's top bar, the time line and the
    /// spacing, measured as the time line's bottom on screen); `belowFace` is the hold hint under her. Spec 4.1's 120 pt is the most; she shrinks only when the screen needs it. Before the
    /// first measurement (`visibleHeight` 0) she is drawn at 120.
    public static func fittedAvatarSize(visibleHeight: Double, aboveStage: Double, belowFace: Double) -> Double {
        guard visibleHeight > 0 else { return avatarSize }
        let room = visibleHeight - aboveStage - stagePadding - belowFace
        return min(avatarSize, max(smallestAvatar, room.rounded(.down)))
    }

    /// The stage around a face of `avatar` points.
    public static func stageHeight(avatar: Double) -> Double { avatar + stagePadding }

    /// How far the top of her head moves sideways when it turns `degrees` about a pivot at her chin.
    public static func headTurnShift(avatar: Double, degrees: Double = 2) -> Double {
        avatar * sin(degrees * .pi / 180)
    }
    /// Spec 4.1: "Last Amika text (2 lines max, truncated)".
    public static let lastTextLines = 2
    /// How many lines of her last reply the Watch's Home shows: twice as many at the accessibility sizes, and all of
    /// them (nil: no limit) while the crisis card is beside it (ship-fix 3: her fixed care line is never cut).
    public static func lastTextLimit(care: Bool, accessibilityText: Bool) -> Int? {
        care ? nil : lastTextLines * (accessibilityText ? 2 : 1)
    }
    /// The gap between the bottom buttons.
    public static let buttonGap: Double = AmikaSpacing.s

    /// The width each bottom button gets with `columns` in a row.
    public static func buttonWidth(screenWidth: Double, columns: Int) -> Double {
        let columns = max(1, columns)
        let inner = screenWidth - 2 * AmikaSpacing.watchPadding - Double(columns - 1) * buttonGap
        return inner / Double(columns)
    }

    /// The most buttons that fit in one row at 44 pt or more each (spec 19.1), at least 1.
    public static func buttonColumns(screenWidth: Double, buttons: Int) -> Int {
        var columns = max(1, buttons)
        while columns > 1, buttonWidth(screenWidth: screenWidth, columns: columns) < AmikaSpacing.minTap { columns -= 1 }
        // Four buttons in rows of three and one look broken: use even rows.
        if buttons == 4, columns == 3 { columns = 2 }
        return columns
    }
}

/// Talk while her reply is on screen (the lead's call after watch-ui-green's run 47069135932, where her streamed words
/// had no height on the 40 mm Watch: two flexible scroll views and her face shared the screen). From her first words
/// until the next turn, her words replace the transcript bubble, get at least three lines (more on larger Watches),
/// and her face gives way: smaller, beside the state line, still nodding and lip-syncing.
public enum WatchTalkLayout {
    /// The streamed text's font size (StreamingTextView).
    public static let streamFontSize: Double = 15
    /// Lines the streamed text always has room for.
    public static let streamMinLines = 3
    /// The share of the screen's height the text gets at least, so a larger Watch shows more lines.
    public static let streamScreenShare = 0.3
    /// The Talk button row's height (AmikaPrimaryButtonStyle(minHeight: minTap + 4)).
    public static let buttonRowHeight: Double = AmikaSpacing.minTap + 4

    /// Whether Talk's middle (her face, or Type instead) takes its place. Not when the Talk button itself is Retry, nor
    /// under the link's own words: with them, three lines on a 40 mm Watch went under the clock.
    public static func showsStage(_ state: TalkState) -> Bool {
        if case .failed(.linkLost) = state { return false }
        return state.failureAction != .retry
    }

    /// Her face while her words are up: never below this (smaller, not hidden)...
    public static let smallestStreamFace: Double = 32
    /// ...and no more than this, so her words keep the room.
    public static let largestStreamFace: Double = 64

    /// Her face while her words are up (the lead's call: a fixed 32 pt is too small for her lip-sync to read): the
    /// height left in `visibleHeight` once her words' least height (`streamMinHeight`), the Talk buttons, `extra`
    /// (the Lite badge, when shown) and the gaps are placed, clamped to 32...64 pt. The state line is not on screen
    /// then (her words say she is answering), so it takes no room. Before the first measurement (`visibleHeight` 0)
    /// she is drawn at the smallest.
    public static func streamFace(visibleHeight: Double, streamMinHeight: Double, extra: Double = 0) -> Double {
        guard visibleHeight > 0 else { return smallestStreamFace }
        let room = visibleHeight - streamMinHeight - buttonRowHeight - extra - 2 * AmikaSpacing.xs
        return min(largestStreamFace, max(smallestStreamFace, room.rounded(.down)))
    }

    /// The streamed text's least height: three lines at `lineHeight`, or the screen share when that is more.
    public static func streamMinHeight(screenHeight: Double, lineHeight: Double) -> Double {
        max((Double(streamMinLines) * lineHeight).rounded(.up), (screenHeight * streamScreenShare).rounded(.down))
    }

    /// Whether Talk shows her streamed words in place of the transcript: from her first words until the next turn
    /// (the stream is reset when listening starts again).
    public static func showsStream(streamText: String) -> Bool { !streamText.isEmpty }

    /// What takes Talk's room above her face.
    public enum Room: Sendable, Equatable {
        /// Her streamed words, with the crisis card under them in the same scroll.
        case words
        /// The crisis card, before any of her words (they are slow, failed, or never come): it comes first in the scroll.
        case card
        /// What she said before.
        case lines
    }

    /// care-after (the lead, 2026-12-22): a card that is up never waits for her words, and it is given their room at once.
    /// In the lines' layout (her 52 pt face, the state line and wider gaps) the 40 mm Watch had about 21 pt left for it.
    public static func room(streamText: String, cardUp: Bool) -> Room {
        showsStream(streamText: streamText) ? .words : (cardUp ? .card : .lines)
    }

    /// The height the card's scroll gets: all but the smallest face, the Talk buttons, `extra` (the Lite badge) and the gaps.
    public static func cardRoom(visibleHeight: Double, extra: Double = 0) -> Double {
        max(0, visibleHeight - smallestStreamFace - buttonRowHeight - extra - 2 * AmikaSpacing.xs)
    }
}

public enum SwipeDirection: Sendable, Equatable {
    case left, right, up, down

    /// Shorter drags are taps and wobbles.
    public static let minimumDistance: Double = 40

    /// The direction of a finished drag, or nil when it is short or diagonal (the long axis must be twice the other).
    public static func of(dx: Double, dy: Double) -> SwipeDirection? {
        let ax = abs(dx), ay = abs(dy)
        guard max(ax, ay) >= minimumDistance else { return nil }
        if ax >= 2 * ay { return dx < 0 ? .left : .right }
        if ay >= 2 * ax { return dy < 0 ? .up : .down }
        return nil
    }
}

/// Where a screen can be sent from outside its own buttons: a swipe, or "Open Digest" on the hourly (spec 4.4 step 7).
public enum WatchRoute: String, Sendable, Equatable {
    case digest, settings
    /// watch-alive step 3: a Talk asked from outside (her line, Siri, the control) shows on the Talk screen.
    case talk
}

public enum WatchSwipe {
    /// Spec 19.2: swipe left on Home = Digest, swipe up = Settings. Home scrolls, so "up" only counts when the page
    /// is already at its end (otherwise the swipe is the scroll). Nothing while a finger holds the talk area.
    /// Nothing either while an approval card covers Home: the card takes every touch.
    public static func homeRoute(dx: Double, dy: Double, atBottom: Bool, holdingToTalk: Bool,
                                 approvalShowing: Bool = false) -> WatchRoute? {
        guard !holdingToTalk, !approvalShowing else { return nil }
        switch SwipeDirection.of(dx: dx, dy: dy) {
        case .left: return .digest
        case .up: return atBottom ? .settings : nil
        default: return nil
        }
    }

    /// Spec 19.2: "Swipe down on Talk = cancel".
    public static func cancelsTalk(dx: Double, dy: Double) -> Bool {
        SwipeDirection.of(dx: dx, dy: dy) == .down
    }
}

// MARK: - Watch Settings rows (spec 4.1 screen 5)

public enum WatchSettingsText {
    public static func onOff(_ on: Bool) -> String { on ? "On" : "Off" }

    public static func voiceSpeed(_ speed: VoiceSpeed) -> String {
        switch speed {
        case .slow: "Slow"
        case .normal: "Normal"
        case .fast: "Fast"
        }
    }

    public static func connection(_ connected: Bool) -> String { connected ? "Connected" : "Disconnected" }

    /// Spec 4.1: "iMessage ON/OFF (Mac only, shows 'Requires Mac Bridge' if off)".
    public static func iMessage(_ on: Bool) -> String { on ? "On" : "Requires Mac Bridge" }

    public static func version(short: String?, build: String?) -> String {
        switch (short, build) {
        case (let s?, let b?) where !s.isEmpty && !b.isEmpty: "\(s) (\(b))"
        case (let s?, _) where !s.isEmpty: s
        default: "Unknown"
        }
    }
}

/// Her voice's volume on the Watch (spec 4.1 "Volume: Slider"): the app's own level on top of the system volume,
/// which an app cannot set.
public enum VoiceVolume {
    public static let key = "amika.voiceVolume"
    public static let standard: Double = 1
    public static let step: Double = 0.1
    /// Never silent from this slider: Voice OFF is the switch for that.
    public static let minimum: Double = 0.1

    public static func clamp(_ value: Double) -> Double {
        guard value.isFinite else { return standard }
        return min(1, max(minimum, (value / step).rounded() * step))
    }

    /// The stored level, or the standard one when nothing (or nonsense) is stored.
    public static func stored(_ value: Any?) -> Double {
        guard let number = value as? Double, number > 0 else { return standard }
        return clamp(number)
    }

    public static func percent(_ value: Double) -> String { "\(Int((clamp(value) * 100).rounded()))%" }
}

// MARK: - low battery: text only (spec 23.5)

public enum LowBattery {
    /// Spec 23.5 wording.
    public static let textOnlyMessage = "Low battery - Amika voice OFF, text only"

    /// At 5% her voice is off everywhere (Talk is already blocked by TalkGate): Look answers and the hourly are text
    /// and a haptic. An unknown level (nil, or the simulator's -1) never switches voice off.
    public static func textOnly(batteryLevel: Float?) -> Bool {
        guard let level = batteryLevel, level >= 0 else { return false }
        return level <= TalkGate.minimumBattery
    }

    /// Whether a Look answer is spoken.
    public static func speaksLook(voiceSetting: Bool, batteryLevel: Float?) -> Bool {
        voiceSetting && !textOnly(batteryLevel: batteryLevel)
    }
}

// MARK: - a reply that arrives while the Watch app is in the background (spec 22.5)

public enum BackgroundReply {
    public static let title = "Amika"
    public static let identifierPrefix = "amika-reply-"

    /// The notification of turn `turn`'s reply (one per turn: a late flag's fixed line replaces it under the same id).
    public static func identifier(turn: String) -> String { identifierPrefix + turn }
    public static let maxBody = 140

    /// "Haptic + notification when reply arrives": only when the app is not in front and there is something to show.
    public static func shouldNotify(appActive: Bool, text: String) -> Bool {
        !appActive && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Her reply, cut to a notification's length.
    public static func body(_ text: String) -> String {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return clean.count <= maxBody ? clean : String(clean.prefix(maxBody - 1)) + "…"
    }
}

// MARK: - the complication's approvals badge (docs/V15_DESIGN.md section 2)

extension PetComplicationEntry {
    /// The approvals badge for the circular and corner families: nil at zero, "9+" past nine (ApprovalsSummary.badge).
    public var approvalsBadge: String? { ApprovalsSummary(pendingCount: approvals).badge }

    /// The circular family has room for one count: replies first (the digest is the complication's job), else approvals.
    public var circularBadge: (text: String, isApprovals: Bool)? {
        if hasData && needsReply > 0 { return (circularText, false) }
        if let badge = approvalsBadge { return (badge, true) }
        return nil
    }
}

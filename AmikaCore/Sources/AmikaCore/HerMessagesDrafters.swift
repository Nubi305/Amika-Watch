import Foundation

// her-messages step 5 (docs/briefs/her-messages.md): "Her mind first; in the background, if her mind cannot load within
// iOS's background memory and time limits, Apple's on-device model (free, R-001); if neither, she holds and asks the
// person. Never a canned or wrong reply."
//
// - Her mind drafts on her governor with a ticket of its own: when its time is up, that reply alone is stopped, so her
//   Talk is never cut, and a Talk running first is waited for, inside the same time. A reply stopped part way or cut at
//   its length is never used (a cut text could say something she did not mean): only one she ended herself.
// - In the background her mind drafts only when her model is already loaded: loading gigabytes there could get the
//   app stopped by iOS (not measured on a device). In front, a load counts against the same time.
// - Her mind's prompt is the rules and the contact's words, apart, with no prefix of hers: nothing of her persona's memory and nothing of the
//   contact's message is learned or kept by her mind's learner (it never sees this reply).
// - Then Apple's on-device model; with neither, `decide` holds the message and asks the person (.unsure).

extension HerMessages {
    /// Her mind's share of the draft's time (the rest is Apple's model's, inside `LateFlag.verdictBound`).
    public static let mindWithin: TimeInterval = 18
    /// Her mind's draft at most this many tokens (a text, not a letter: `maxReply` characters).
    public static let mindTokens = 120

    /// Runs `fire` once `seconds` have gone: the bounds here. The app's is a GCD timer (as Deadline's: a timer task needs
    /// a free pool thread, and a pool full of blocking work has none); tests give their own and fire it themselves, so
    /// no test hangs on the real clock (R-024, R-97200: a loaded runner can stall a test's task past any real bound).
    public typealias After = @Sendable (_ seconds: TimeInterval, _ fire: @escaping @Sendable () -> Void) -> Void
    public static let gcdAfter: After = { seconds, fire in
        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + max(0, seconds), execute: fire)
    }

    /// The draft: her mind first, then Apple's on-device model; nil from both (she holds and asks).
    /// `mind` is bounded by `mindWithin` (+1 s for its own stop to land) here as well as by its own stop.
    public static func drafting(mind: Drafter?, onDevice: Drafter?, mindWithin: TimeInterval = mindWithin,
                                after: @escaping After = gcdAfter) -> Drafter {
        { contact, ask in
            if let mind, let text = await bounded(within: mindWithin + 1, after: after, { await mind(contact, ask) }),
               usable(text) {
                return text
            }
            if let onDevice, let text = await onDevice(contact, ask), usable(text) { return text }
            return nil
        }
    }

    /// `work`'s value, or nil once `after` fires first; the work runs on and its value is dropped.
    static func bounded(within seconds: TimeInterval, after: After,
                        _ work: @escaping @Sendable () async -> String?) async -> String? {
        await withCheckedContinuation { (continuation: CheckedContinuation<String?, Never>) in
            let once = OnceText(continuation)
            Task { once.resume(await work()) }
            after(seconds) { once.resume(nil) }
        }
    }

    static func usable(_ text: String) -> Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// Her mind's request for one draft: the rules (the system's part) and the contact's words (the user's) apart, no
    /// prefix, her sampling, short.
    public static func mindRequest(_ ask: Ask, seed: UInt32) -> MindRequest {
        var sampling = MindSampling.her(seed: seed)
        sampling.temperature = 0.7
        sampling.maxTokens = mindTokens
        return MindRequest(messages: [MindMessage(role: "system", content: ask.rules), MindMessage(role: "user", content: ask.message)],
                           prefixCount: 0, sampling: sampling)
    }
}

/// Her mind as a drafter of texts (step 5), on her governor.
public final class HerMessagesMindDraft: @unchecked Sendable {
    public let governor: MindGovernor
    /// Whether the app is in front now (a load is allowed only then).
    private let inFront: @Sendable () -> Bool
    private let after: HerMessages.After

    public init(_ governor: MindGovernor, inFront: @escaping @Sendable () -> Bool,
                after: @escaping HerMessages.After = HerMessages.gcdAfter) {
        self.governor = governor
        self.inFront = inFront
        self.after = after
    }

    /// Her draft, or nil: her model not loaded in the background, the time up, a stop, a failure or nothing said.
    public func draft(_ ask: HerMessages.Ask, within seconds: TimeInterval = HerMessages.mindWithin,
                      seed: UInt32 = 7) async -> String? {
        guard inFront() || governor.loadedCompute != nil else { return nil }
        let governor = governor
        let ticket = governor.ticket()
        let request = HerMessages.mindRequest(ask, seed: seed)
        // The bound (`after`) stops this reply only, wherever it is (waiting, loading, running); once it has ended, the
        // ticket names nothing and the stop does nothing.
        after(seconds) { governor.stop(ticket) }
        let text: String? = await withCheckedContinuation { (continuation: CheckedContinuation<String?, Never>) in
            DispatchQueue.global(qos: .userInitiated).async {
                let collected = TextBox()
                let limit = HerMessages.maxReply * 2
                let stop = try? governor.reply(request, ticket: ticket) { piece in collected.add(piece, limit: limit) }
                switch stop?.1 {
                case .end?: continuation.resume(returning: collected.text)
                // cut at its length, stopped part way or failed: a cut text is never used
                case .length?, .stopped?, nil: continuation.resume(returning: nil)
                }
            }
        }
        return text.flatMap { HerMessages.usable($0) ? $0 : nil }
    }
}

/// One resume of a continuation, from whichever comes first.
private final class OnceText: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<String?, Never>?
    init(_ continuation: CheckedContinuation<String?, Never>) { self.continuation = continuation }
    func resume(_ value: String?) {
        lock.lock()
        let c = continuation
        continuation = nil
        lock.unlock()
        c?.resume(returning: value)
    }
}

/// The reply's pieces, gathered on the governor's thread.
private final class TextBox: @unchecked Sendable {
    private let lock = NSLock()
    private var _text = ""
    var text: String { lock.lock(); defer { lock.unlock() }; return _text }
    /// False once past `limit` characters (the reply is stopped there and ends `.stopped`: not used).
    func add(_ piece: String, limit: Int) -> Bool {
        lock.lock(); defer { lock.unlock() }
        _text += piece
        return _text.count <= limit
    }
}

extension HerMessages {
    /// At most this many busy times go in her draft's prompt.
    public static let busyLimit = 6

    /// Step 5: when the person is busy, from now to the end of tomorrow, as times only ("today 6:00 PM to 8:00 PM",
    /// "all day tomorrow"): never an event's title or place, which a reply could pass on to the contact. Only for a
    /// person who turned Calendar on and allowed it (the caller asks). Their own data; it never leaves the phone.
    public static func busy(_ events: [CalendarEvent], now: Date, calendar: Calendar) -> [String] {
        let today = calendar.startOfDay(for: now)
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: today),
              let after = calendar.date(byAdding: .day, value: 2, to: today) else { return [] }
        let clock = DateFormatter()
        clock.locale = Locale(identifier: "en_US_POSIX")
        clock.calendar = calendar
        clock.timeZone = calendar.timeZone
        clock.dateFormat = "h:mm a"
        func day(_ date: Date) -> String { date < tomorrow ? "today" : "tomorrow" }
        return events
            .filter { event in (event.end ?? event.start) > now && event.start < after }
            .sorted { $0.start < $1.start }
            .prefix(busyLimit)
            .map { event in
                let shown = max(event.start, now)  // one that began earlier is busy "now"
                if event.isAllDay { return "all day " + day(max(event.start, today)) }
                guard let end = event.end, end > event.start else { return "\(day(shown)) at \(clock.string(from: event.start))" }
                let from = event.start < now ? "now" : "\(day(shown)) \(clock.string(from: event.start))"
                let endDay = calendar.isDate(end, inSameDayAs: shown) ? "" : end < after ? " tomorrow" : " after tomorrow"
                return "\(from) to \(clock.string(from: end))\(endDay)"
            }
    }
}

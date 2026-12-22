import Foundation

// her-messages step 4 (docs/briefs/her-messages.md): "A 'She sent' log, in the evening recap and on the Watch; one tap
// pauses everything (Settings, Control Center control, the Watch)."
//
// The log is what she sent: her replies the automation took and the messages the person's Amika Send shortcut sent.
// Only her own words and the name she sent to are kept, never a contact's message (D-009), on this iPhone, for 7 days at
// most, in her one file (Delete All removes it); Forget a person removes theirs. The recap names who she texted and how
// often, never the words (the Lock Screen may show it). The Watch gets the log in memory only, her words cut to fit,
// and can pause or resume her with one tap; the iPhone does the pausing.

extension HerMessages {
    /// One message she sent.
    public struct SentEntry: Codable, Sendable, Equatable, Identifiable {
        public enum How: String, Codable, Sendable {
            /// Her reply to their message (Reply for Me).
            case reply
            /// The person told her to text them ("text Sam …").
            case ordered
            /// A send the person booked for a time ("text Sam at 6 …").
            case timed
            /// A reply she held, which the person approved as she drafted it.
            case approved
        }

        public var id: String
        public var contactId: String?
        public var name: String
        public var text: String
        public var at: Date
        public var how: How
        /// True: the shortcut took it and gave no word back, so whether it went is not known. Nil: Shortcuts said it ran, or
        /// it is her reply the automation took.
        public var unconfirmed: Bool?

        public init(id: String = UUID().uuidString, contactId: String?, name: String, text: String, at: Date, how: How) {
            self.id = id
            self.contactId = contactId
            self.name = name
            self.text = text
            self.at = at
            self.how = how
        }
    }

    /// The log keeps a week, and at most 60 messages.
    public static let keepSentFor: TimeInterval = 7 * 24 * 3600
    public static let keepSent = 60

    /// The log with `entry` added, oldest first; what is older than a week before it, or past the cap, goes.
    static func logged(_ log: [SentEntry], _ entry: SentEntry) -> [SentEntry] {
        Array((log + [entry]).filter { entry.at.timeIntervalSince($0.at) <= keepSentFor }.suffix(keepSent))
    }

    /// What she sent from the start of `now`'s day (evening) or of the six days before it (weekly), oldest first.
    public static func sent(_ log: [SentEntry], for kind: RecapKind, at now: Date, calendar: Calendar) -> [SentEntry] {
        let day = calendar.startOfDay(for: now)
        let start = kind == .evening ? day : (calendar.date(byAdding: .day, value: -6, to: day) ?? day)
        return log.filter { $0.at >= start && $0.at <= now }
    }

    /// The recap's line: who she texted and how often, never what she said. nil when she sent nothing.
    /// "I texted for you today: Sam Rivera (2) and Alex Chen." / "I sent 9 texts for you this week: to Sam Rivera,
    /// Alex Chen and 2 more."
    /// Texts handed over with no word back are said apart: she does not know that they went.
    public static func recapLine(_ all: [SentEntry], kind: RecapKind) -> String? {
        let open = all.filter { $0.unconfirmed == true }
        guard open.isEmpty else {
            var names: [String] = []
            for e in open where !names.contains(e.name) { names.append(e.name) }
            let handed = "I handed \(open.count) \(open.count == 1 ? "text" : "texts") to Messages, not confirmed: for \(listed(names.count > 3 ? names.prefix(3) + ["\(names.count - 3) more"] : names))."
            return [recapLine(all.filter { $0.unconfirmed != true }, kind: kind), handed].compactMap { $0 }.joined(separator: " ")
        }
        let entries = all
        guard !entries.isEmpty else { return nil }
        var order: [String] = []
        var counts: [String: Int] = [:]
        for e in entries {
            if counts[e.name] == nil { order.append(e.name) }
            counts[e.name, default: 0] += 1
        }
        let shown = order.prefix(3)
        let more = order.count - shown.count
        switch kind {
        case .evening:
            var names = shown.map { name in (counts[name] ?? 1) > 1 ? "\(name) (\(counts[name] ?? 1))" : name }
            if more > 0 { names.append("\(more) more") }
            return "I texted for you today: \(listed(names))."
        case .weekly:
            var names = Array(shown)
            if more > 0 { names.append("\(more) more") }
            let n = entries.count
            return "I sent \(n) \(n == 1 ? "text" : "texts") for you this week: to \(listed(names))."
        }
    }

    static func listed(_ items: [String]) -> String {
        switch items.count {
        case 0: ""
        case 1: items[0]
        case 2: "\(items[0]) and \(items[1])"
        default: items.dropLast().joined(separator: ", ") + " and " + (items.last ?? "")
        }
    }

    // MARK: - One tap pauses everything

    /// The App Group key the Control Center control writes (it may run outside the app): true pauses her. The app
    /// takes it into its settings when it next reads them (`State.takePause`), and writes it on each change it makes.
    public static let pauseKey = "amika.herMessages.paused"

    /// The settings screen's, the control's and the Watch's words.
    public static let pauseTitle = "Pause Her Messages"
    public static func pauseSaid(_ paused: Bool) -> String {
        paused ? "Paused. I won't answer or send anything until you resume me." : "I'm answering and sending again."
    }
}

extension HerMessages.State {
    /// The control's (or the Watch's) choice, taken: true when it changed anything.
    @discardableResult
    public mutating func takePause(_ paused: Bool?) -> Bool {
        guard let paused, paused != settings.paused else { return false }
        settings.paused = paused
        return true
    }

    /// The log, newest first, as the setup screen and the Watch show it.
    public var sentNewestFirst: [HerMessages.SentEntry] { sentLog.reversed() }
}

// MARK: - On the Watch

/// One line of the log as the Watch gets it: the name, her words cut at 120, and when.
public struct HerSentWristItem: Sendable, Equatable {
    public var id: String
    public var name: String
    public var text: String
    public var at: TimeInterval
    /// Handed to Messages with no word back.
    public var unconfirmed: Bool

    public static let textLimit = 120
    public static let maxItems = 10

    public init(id: String, name: String, text: String, at: TimeInterval, unconfirmed: Bool = false) {
        self.unconfirmed = unconfirmed
        self.id = id
        self.name = name
        self.text = text
        self.at = at
    }

    public init(_ entry: HerMessages.SentEntry) {
        let one = entry.text.replacingOccurrences(of: "\n", with: " ")
        self.init(id: entry.id, name: String(entry.name.prefix(40)),
                  text: one.count > Self.textLimit ? String(one.prefix(Self.textLimit - 1)) + "…" : one,
                  at: entry.at.timeIntervalSince1970, unconfirmed: entry.unconfirmed == true)
    }

    var fields: [String: Any] {
        var f: [String: Any] = ["id": id, "name": name, "text": text, "at": at]
        if unconfirmed { f["unconfirmed"] = true }
        return f
    }

    init?(_ d: [String: Any]) {
        guard let id = d["id"] as? String, !id.isEmpty, let name = d["name"] as? String,
              let text = d["text"] as? String else { return nil }
        self.init(id: id, name: name, text: text, at: (d["at"] as? NSNumber)?.doubleValue ?? 0,
                  unconfirmed: (d["unconfirmed"] as? NSNumber)?.boolValue ?? false)
    }
}

/// her-messages on the Watch: three additive message types (an older build reads them as `.unknown` and ignores them).
public enum HerSentMessage: Sendable, Equatable {
    /// Watch -> iPhone: send the log.
    case request(id: String, timestamp: TimeInterval)
    /// iPhone -> Watch: whether she is paused, whether she answers anyone at all, and the log, newest first.
    case push(id: String, timestamp: TimeInterval, paused: Bool, on: Bool, items: [HerSentWristItem])
    /// Watch -> iPhone: pause (true) or resume (false), one tap.
    case pause(id: String, timestamp: TimeInterval, paused: Bool)

    public static let types: Set<String> = ["her_sent_request", "her_sent_push", "her_pause"]

    public var type: String {
        switch self {
        case .request: "her_sent_request"
        case .push: "her_sent_push"
        case .pause: "her_pause"
        }
    }

    /// The iPhone's push for `state`: at most 10 of her messages, newest first.
    public static func push(_ state: HerMessages.State, now: Date, id: String = UUID().uuidString) -> HerSentMessage {
        .push(id: id, timestamp: now.timeIntervalSince1970, paused: state.settings.paused,
              on: state.settings.enabled || state.settings.sendsForMe,
              items: state.sentNewestFirst.prefix(HerSentWristItem.maxItems).map(HerSentWristItem.init))
    }

    var fields: [String: Any] {
        switch self {
        case .request(let id, let ts): return ["id": id, "timestamp": ts]
        case .push(let id, let ts, let paused, let on, let items):
            return ["id": id, "timestamp": ts, "paused": paused, "on": on, "items": items.map(\.fields)]
        case .pause(let id, let ts, let paused): return ["id": id, "timestamp": ts, "paused": paused]
        }
    }

    init?(type: String, dictionary d: [String: Any]) {
        let r = Reader(d)
        let id = r.string("id") ?? ""
        guard !id.isEmpty else { return nil }
        let ts = r.double("timestamp") ?? 0
        switch type {
        case "her_sent_request":
            self = .request(id: id, timestamp: ts)
        case "her_sent_push":
            let items = (d["items"] as? [[String: Any]] ?? []).compactMap(HerSentWristItem.init)
            self = .push(id: id, timestamp: ts, paused: r.bool("paused") ?? false, on: r.bool("on") ?? false,
                         items: Array(items.prefix(HerSentWristItem.maxItems)))
        case "her_pause":
            guard let paused = r.bool("paused") else { return nil }
            self = .pause(id: id, timestamp: ts, paused: paused)
        default:
            return nil
        }
    }
}

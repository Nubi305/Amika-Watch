import Foundation

// needs-you on the Watch (docs/briefs/needs-you.md, part 4): three additive message types. An older build on either side
// decodes them as `.unknown(type:)` and ignores them; a newer build ignores an item kind or answer it does not know
// without failing to decode the rest. Words on the wrist: titles one line each, an approval's detail cut at 160 with
// `cut` set (a cut detail offers no Approve on the Watch: NeedsYouWatch.cardAnswers).

/// One item as the Watch gets it.
public struct NeedsYouWristItem: Sendable, Equatable {
    public var id: String
    public var kind: NeedsYouKind
    public var title: String
    public var state: NeedsYouItem.State
    /// approval: the detail as the card shows it (at most 160 characters); else nil.
    public var detail: String?
    /// The detail was longer than 160 characters and was cut.
    public var cut: Bool

    public init(id: String, kind: NeedsYouKind, title: String, state: NeedsYouItem.State = .open, detail: String? = nil, cut: Bool = false) {
        self.id = id
        self.kind = kind
        self.title = title
        self.state = state
        self.detail = detail
        self.cut = cut
    }

    public init(_ item: NeedsYouItem) {
        let full = item.kind == .approval ? item.detail : nil
        self.init(id: item.id, kind: item.kind, title: NeedsYou.oneLine(item.title, limit: 60), state: item.state,
                  detail: full.map { String($0.prefix(NeedsYou.watchDetailLimit)) },
                  cut: (full?.count ?? 0) > NeedsYou.watchDetailLimit)
    }

    /// What the Watch offers for it.
    public var answers: [NeedsYouAnswer] {
        let item = NeedsYouItem(id: id, kind: kind, title: title, at: 0, source: id, state: state)
        return NeedsYouWatch.answers(item)
    }

    /// The Watch's card for an approval item: a cut detail offers Deny and Open on iPhone only.
    public var cardAnswers: [NeedsYouAnswer] {
        guard kind == .approval, state == .open else { return [] }
        return cut ? [.deny, .openOnPhone] : NeedsYouWatch.cardAnswers(detail: detail ?? "")
    }

    var fields: [String: Any] {
        var d: [String: Any] = ["id": id, "kind": kind.rawValue, "title": title, "state": state.rawValue]
        if let detail { d["detail"] = detail }
        if cut { d["cut"] = true }
        return d
    }

    init?(_ d: [String: Any]) {
        guard let id = d["id"] as? String, !id.isEmpty, let kind = (d["kind"] as? String).flatMap(NeedsYouKind.init(rawValue:)),
              let title = d["title"] as? String else { return nil }
        let state = (d["state"] as? String).flatMap(NeedsYouItem.State.init(rawValue:)) ?? .open
        self.init(id: id, kind: kind, title: title, state: state, detail: d["detail"] as? String,
                  cut: (d["cut"] as? NSNumber)?.boolValue ?? false)
    }
}

public enum NeedsYouMessage: Sendable, Equatable {
    /// Watch -> iPhone: send the list.
    case request(id: String, timestamp: TimeInterval)
    /// iPhone -> Watch: the list, newest first, and its count.
    case push(id: String, timestamp: TimeInterval, count: Int, items: [NeedsYouWristItem])
    /// Watch -> iPhone: the person answered `item` on the wrist. Only the wrist's answers travel; an approval's decision
    /// goes by the existing `approval_decision` message, never by this one.
    case answer(id: String, timestamp: TimeInterval, item: String, answer: NeedsYouAnswer)

    public static let types: Set<String> = ["needs_you_request", "needs_you_push", "needs_you_answer"]

    /// The answers that may travel from the wrist (Done, Later in 1 hour, Dismiss, Open on iPhone).
    static let wireAnswers: [(String, NeedsYouAnswer)] = [
        ("done", .done), ("later_1h", .later(.inAnHour)), ("dismiss", .dismiss), ("open_on_phone", .openOnPhone),
    ]

    public var type: String {
        switch self {
        case .request: "needs_you_request"
        case .push: "needs_you_push"
        case .answer: "needs_you_answer"
        }
    }

    /// nil for an answer that may not travel (approve, deny and the iPhone's own answers).
    public static func wire(_ answer: NeedsYouAnswer) -> String? { wireAnswers.first { $0.1 == answer }?.0 }

    var fields: [String: Any] {
        switch self {
        case .request(let id, let ts): return ["id": id, "timestamp": ts]
        case .push(let id, let ts, let count, let items):
            return ["id": id, "timestamp": ts, "count": count, "items": items.map(\.fields)]
        case .answer(let id, let ts, let item, let answer):
            return ["id": id, "timestamp": ts, "item": item, "answer": Self.wire(answer) ?? ""]
        }
    }

    init?(type: String, dictionary d: [String: Any]) {
        let r = Reader(d)
        let id = r.string("id") ?? ""
        guard !id.isEmpty else { return nil }
        let ts = r.double("timestamp") ?? 0
        switch type {
        case "needs_you_request":
            self = .request(id: id, timestamp: ts)
        case "needs_you_push":
            // an item a newer iPhone sends that this build does not know is skipped; the rest still read
            let items = (d["items"] as? [[String: Any]] ?? []).compactMap(NeedsYouWristItem.init)
            self = .push(id: id, timestamp: ts, count: r.int("count") ?? items.count, items: items)
        case "needs_you_answer":
            guard let item = r.string("item"), !item.isEmpty,
                  let answer = Self.wireAnswers.first(where: { $0.0 == r.string("answer") })?.1 else { return nil }
            self = .answer(id: id, timestamp: ts, item: item, answer: answer)
        default:
            return nil
        }
    }
}

// MARK: - The reminder's notification

/// A reminder booked on the iPhone carries this category, so its notification offers Done, In 10 minutes, Tonight
/// and Tomorrow morning (remind-me item 1; it offered Done and Later (1 hour) before); its user info names the
/// needs-you item (`NeedsYouList.reminderId`), never the reminder's words. Alarms and timers do not carry it (AlarmKit
/// rings them, and a timer has nothing to do later).
public enum NeedsYouNotification {
    public static let category = "amika-needs-you-reminder"
    public static let doneAction = "amika-needs-you-reminder.done"
    /// Later (1 hour): no longer offered; still routed, for a response to a notification an older build posted.
    public static let laterAction = "amika-needs-you-reminder.later"
    public static let tenMinutesAction = "amika-needs-you-reminder.in10"
    public static let tonightAction = "amika-needs-you-reminder.tonight"
    public static let morningAction = "amika-needs-you-reminder.morning"
    public static let itemKey = "needs_you_item"

    /// The notification's buttons, in order: (action id, title, answer).
    public static let buttons: [(String, String, NeedsYouAnswer)] = [
        (doneAction, "Done", .done),
        (tenMinutesAction, "In 10 minutes", .later(.inTenMinutes)),
        (tonightAction, "Tonight", .later(.thisEvening)),
        (morningAction, "Tomorrow morning", .later(.tomorrowMorning)),
    ]

    /// The answer an action of this category gives, or nil.
    public static func answer(action: String) -> NeedsYouAnswer? {
        if action == laterAction { return .later(.inAnHour) }
        return buttons.first { $0.0 == action }?.2
    }

    /// The category and user info for a booking, or nil when it is not a reminder.
    public static func tag(_ booking: HandsBooking) -> (category: String, userInfo: [String: String])? {
        guard booking.kind == .reminder else { return nil }
        return (category, [itemKey: NeedsYouList.reminderId(booking)])
    }
}

extension NeedsYouList {
    /// Later's booking: the fired reminder `source` (a booking id) at its new time, or nil when it is not among the
    /// fired ones or the time is not ahead. The same booking id, so its notification replaces nothing still pending.
    public static func rebooked(source: String, at: TimeInterval, fired: [HandsBooking], now: Date) -> HandsBooking? {
        guard at > now.timeIntervalSince1970,
              let b = fired.last(where: { $0.id == source && $0.kind == .reminder }) else { return nil }
        return HandsBooking(id: b.id, kind: .reminder, fireAt: at, text: b.text, name: b.name, strength: b.strength, every: b.every)
    }
}

import Foundation

// docs/briefs/needs-you.md, docs/NEEDS_YOU.md: one list of what waits on the person. A closed set of kinds (D-431), one
// small store, one count. Pure: every call takes the clock as `now`, the file's directory is the caller's (the iPhone
// passes its private files; tests a temporary directory), so no test lets a fixed date meet the wall clock (F-ci-123).
//
// Where items come from (the hooks are the callers'; this file decides):
// - reminderFired: read from the hands' ledger and the clock at read time (`sync`), never a timer.
// - couldNot: the hands' refusal outcome for a turn (`couldNot(...)`).
// - didNotKnow: her whole reply was one of her fixed honest lines to a question about the person's life
//   (`NeedsYouDidNotKnow.lists`), never on a crisis-flagged turn or during Delete All.
// - approval: the approvals list, only with a Mac paired (`sync(approvals:)`).
// Never auto-approve: nobody answering is a denial, and nothing here sends a decision on its own.

public enum NeedsYouKind: String, Codable, Sendable, CaseIterable {
    case reminderFired, couldNot, didNotKnow, approval

    /// How long an item of this kind is listed. nil: until its source expires it (an approval).
    public var lifetime: TimeInterval? {
        switch self {
        case .reminderFired: 7 * 86_400
        case .couldNot: 3 * 86_400
        case .didNotKnow: 7 * 86_400
        case .approval: nil
        }
    }
}

/// What the person can answer. Closed: no "always allow" exists, and no case carries words they said.
public enum NeedsYouAnswer: Sendable, Equatable, Hashable {
    public enum Later: String, Codable, Sendable, CaseIterable {
        case inTenMinutes, inAnHour, thisEvening, tomorrowMorning

        public var label: String {
            switch self {
            case .inTenMinutes: "In 10 minutes"
            case .inAnHour: "In 1 hour"
            case .thisEvening: "This evening"
            case .tomorrowMorning: "Tomorrow morning"
            }
        }
    }

    case done
    case later(Later)
    case tryAgain
    case tellHer
    case dismiss
    case approve
    case deny
    /// A blocked approval: fetch the list again before Approve is offered again.
    case refresh
    /// The Watch hands the item to the iPhone.
    case openOnPhone
    /// The Watch reopens an approval card that left the screen.
    case reopen

    public var label: String {
        switch self {
        case .done: "Done"
        case .later(let l): switch l {
            case .inAnHour: "Later (1 hour)"
            case .inTenMinutes: "Later (10 minutes)"
            default: "Later (\(l.label.lowercased()))"
            }
        case .tryAgain: "Try again"
        case .tellHer: "Tell her"
        case .dismiss: "Dismiss"
        case .approve: "Approve"
        case .deny: "Deny"
        case .refresh: "Try again"
        case .openOnPhone: "Open on iPhone"
        case .reopen: "Open"
        }
    }

    /// A short stable name for the answer (accessibility identifiers, UI tests): "done", "later-inAnHour", "approve".
    public var key: String {
        switch self {
        case .done: "done"
        case .later(let l): "later-\(l.rawValue)"
        case .tryAgain: "tryAgain"
        case .tellHer: "tellHer"
        case .dismiss: "dismiss"
        case .approve: "approve"
        case .deny: "deny"
        case .refresh: "refresh"
        case .openOnPhone: "openOnPhone"
        case .reopen: "reopen"
        }
    }
}

extension NeedsYouKind {
    /// The heading of its group on the list screen (grouped only when more than 6 items list).
    public var heading: String {
        switch self {
        case .reminderFired: "Reminders"
        case .couldNot: "Couldn't set"
        case .didNotKnow: "She didn't know"
        case .approval: "To approve"
        }
    }
}

public struct NeedsYouItem: Codable, Sendable, Equatable, Identifiable {
    public enum State: String, Codable, Sendable { case open, blocked, expired }

    /// One id per source event: the same reminder firing or the same turn never lists twice.
    public var id: String
    public var kind: NeedsYouKind
    /// The one line the list shows: the thing's title, their question cut to one line, the approval's title.
    public var title: String
    /// couldNot: the hands' own fixed line. approval: what, why and who asked. Else nil.
    public var detail: String?
    /// When it came to need them (seconds since 1970).
    public var at: TimeInterval
    /// The source's own id: the booking, the turn, the approval.
    public var source: String
    public var state: State
    /// approval: when its source expires it. Expired: when it did (the 24 h of "Expired. Not done." count from it).
    public var expiresAt: TimeInterval?

    public init(id: String, kind: NeedsYouKind, title: String, detail: String? = nil, at: TimeInterval, source: String,
                state: State = .open, expiresAt: TimeInterval? = nil) {
        self.id = id
        self.kind = kind
        self.title = NeedsYou.oneLine(title)
        self.detail = detail
        self.at = at
        self.source = source
        self.state = state
        self.expiresAt = expiresAt
    }

    /// The line under the title.
    public var status: String? {
        switch state {
        case .expired: NeedsYou.expiredLine
        case .blocked: NeedsYou.blockedLine
        case .open: kind == .couldNot ? detail?.split(separator: "\n", maxSplits: 1).first.map(String.init) : nil
        }
    }

    /// What the iPhone offers, in place.
    public var answers: [NeedsYouAnswer] {
        switch (kind, state) {
        case (.reminderFired, _): [.done] + NeedsYouAnswer.Later.allCases.map { .later($0) }
        case (.couldNot, _): [.tryAgain, .dismiss]
        case (.didNotKnow, _): [.tellHer, .dismiss]
        case (.approval, .open): [.approve, .deny]
        case (.approval, .blocked): [.refresh]
        case (.approval, .expired): [.dismiss]
        }
    }
}

/// What an answer asks the app to do; the list itself only removes or marks.
public enum NeedsYouEffect: Sendable, Equatable {
    case none
    /// Book the reminder again through the hands' own booking path and ledger, at this time.
    case rebook(source: String, at: TimeInterval)
    /// Open Chat with the field filled with this, sending nothing (couldNot's Try again).
    case openChat(filled: String)
    /// Open Chat with the field empty and their question above it (didNotKnow's Tell her).
    case openChatAsking(question: String)
    /// Send this decision through the existing approval decision path, once.
    case decide(approval: String, ApprovalChoice)
    /// Fetch the approvals again.
    case fetchApprovals
}

public enum NeedsYou {
    public static let maxItems = 30
    /// An expired approval reads "Expired. Not done." this long, then goes.
    public static let expiredShown: TimeInterval = 86_400
    public static let expiredLine = "Expired. Not done."
    public static let blockedLine = "Couldn't send. Try again."
    /// The Watch card cuts an approval's detail here; a cut detail offers no Approve on the Watch.
    public static let watchDetailLimit = 160
    /// Answered ids are remembered this long (longer than any kind lives), so an answered item never returns.
    public static let answeredKept: TimeInterval = 8 * 86_400
    public static let oneLineLimit = 80
    /// A didNotKnow item keeps their question, and a couldNot item what they asked, cut to this many characters.
    public static let questionKept = 200
    /// No didNotKnow item from a turn inside this long after a crisis-flagged turn.
    public static let quietAfterFlag: TimeInterval = 3600

    static func cut(_ text: String, _ limit: Int) -> String {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.count > limit ? String(t.prefix(limit)) : t
    }

    /// Text cut to one line: line breaks become spaces, runs of space one, and past the limit an ellipsis.
    public static func oneLine(_ text: String, limit: Int = oneLineLimit) -> String {
        let flat = text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        guard flat.count > limit else { return flat }
        return String(flat.prefix(limit - 1)).trimmingCharacters(in: .whitespaces) + "…"
    }

    /// The time a Later answer books for, from `now` in `timeZone`: in 10 minutes (remind-me); in 1 hour; this evening at 19:00 (or in 1 hour
    /// when it is past 18:00); tomorrow morning at 09:00.
    public static func laterTime(_ later: NeedsYouAnswer.Later, now: Date, timeZone: TimeZone) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        switch later {
        case .inTenMinutes:
            return now.addingTimeInterval(600)  // elapsed time: a clock change in between does not move it
        case .inAnHour:
            return now.addingTimeInterval(3600)
        case .thisEvening:
            let seven = cal.date(bySettingHour: 19, minute: 0, second: 0, of: now) ?? now.addingTimeInterval(3600)
            return cal.component(.hour, from: now) >= 18 ? now.addingTimeInterval(3600) : seven
        case .tomorrowMorning:
            let tomorrow = cal.date(byAdding: .day, value: 1, to: now) ?? now.addingTimeInterval(86_400)
            return cal.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow) ?? tomorrow
        }
    }

    static func time(_ iso: String?) -> TimeInterval? {
        guard let iso else { return nil }
        let f = ISO8601DateFormatter()
        if let d = f.date(from: iso) { return d.timeIntervalSince1970 }
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.date(from: iso)?.timeIntervalSince1970
    }

    /// What an approval item says: what, why and who asked.
    public static func approvalDetail(_ a: Approval) -> String {
        let who: String = switch a.source {
        case .bridge: "Asked by your Mac."
        case .openamikaCall: "Asked by a tool" + (a.server.map { " on \($0)" } ?? "") + "."
        case .openamikaJob: "Asked by a job" + (a.server.map { " on \($0)" } ?? "") + "."
        }
        return [a.detail.trimmingCharacters(in: .whitespacesAndNewlines), who].filter { !$0.isEmpty }.joined(separator: "\n")
    }
}

/// The list: items and the ids already answered. A value; `NeedsYouFile` keeps it.
public struct NeedsYouList: Codable, Sendable, Equatable {
    public private(set) var items: [NeedsYouItem] = []
    /// id -> when it was answered: an answered item never returns.
    public private(set) var answered: [String: TimeInterval] = [:]

    public init() {}

    // MARK: reading

    /// What lists now, newest first.
    public func visible(now: Date) -> [NeedsYouItem] {
        items.filter { Self.alive($0, now: now) }.sorted { ($0.at, $0.id) > ($1.at, $1.id) }
    }

    /// The one count (Home's row, the Watch, the complication).
    public func count(now: Date) -> Int { visible(now: now).count }

    /// Grouped by kind only when more than 6 items list.
    public func grouped(now: Date) -> [(kind: NeedsYouKind?, items: [NeedsYouItem])] {
        let all = visible(now: now)
        guard all.count > 6 else { return all.isEmpty ? [] : [(nil, all)] }
        return NeedsYouKind.allCases.compactMap { k in
            let of = all.filter { $0.kind == k }
            return of.isEmpty ? nil : (k, of)
        }
    }

    static func alive(_ item: NeedsYouItem, now: Date) -> Bool {
        let t = now.timeIntervalSince1970
        if item.kind == .approval {
            guard item.state == .expired else { return true }
            return t < (item.expiresAt ?? item.at) + NeedsYou.expiredShown
        }
        guard let life = item.kind.lifetime else { return true }
        return t < item.at + life
    }

    // MARK: adding

    /// Adds an item unless its id is listed or was answered; the oldest go past 30. True when it was added.
    @discardableResult
    public mutating func add(_ item: NeedsYouItem, now: Date) -> Bool {
        prune(now: now)
        guard answered[item.id] == nil, !items.contains(where: { $0.id == item.id }), Self.alive(item, now: now) else { return false }
        items.append(item)
        if items.count > NeedsYou.maxItems {
            items = Array(items.sorted { ($0.at, $0.id) > ($1.at, $1.id) }.prefix(NeedsYou.maxItems))
        }
        return true
    }

    /// The id of a reminder's firing: the booking and its time, so a reminder booked again for Later is a new firing.
    public static func reminderId(_ b: HandsBooking) -> String { "reminder:\(b.id):\(Int(b.fireAt))" }

    /// The hands could not set what was asked (their refusal outcome). `line`: the hands' own fixed line; `title`:
    /// the thing's title; `asked`: what they asked, for Try again (never sent: it fills the field).
    /// As with didNotKnow (fable-review-app 66-1): nothing is written for a turn inside the hour after a crisis-flagged
    /// turn (`lastFlagged`).
    @discardableResult
    public mutating func couldNot(turn: String, title: String, line: String, asked: String, now: Date,
                                  lastFlagged: Date? = nil) -> Bool {
        if let lastFlagged, now.timeIntervalSince(lastFlagged) < NeedsYou.quietAfterFlag { return false }
        // What they asked is kept as a question is: cut to `NeedsYou.questionKept` characters, in the private file only.
        return add(NeedsYouItem(id: "couldNot:\(turn)", kind: .couldNot, title: title,
                         detail: line + "\n" + NeedsYou.cut(asked, NeedsYou.questionKept),
                         at: now.timeIntervalSince1970, source: turn), now: now)
    }

    /// She gave her honest line to their question about their life (the caller has asked `NeedsYouDidNotKnow.lists`).
    /// What is kept: their question, cut to `NeedsYou.questionKept` characters, in the private file only. Nothing is
    /// written for a turn inside the hour after a crisis-flagged turn (`lastFlagged`), the quiet after one.
    @discardableResult
    public mutating func didNotKnow(turn: String, question: String, now: Date, lastFlagged: Date?) -> Bool {
        if let lastFlagged, now.timeIntervalSince(lastFlagged) < NeedsYou.quietAfterFlag { return false }
        let kept = NeedsYou.cut(question, NeedsYou.questionKept)
        return add(NeedsYouItem(id: "didNotKnow:\(turn)", kind: .didNotKnow, title: kept, detail: kept,
                                at: now.timeIntervalSince1970, source: turn), now: now)
    }

    /// She came to know: each didNotKnow item whose question recall now holds goes, silently (`held`: the app's
    /// closed recall check, `BrainRecallCare.held`, with what they told her since and her memory). Run on every read.
    public mutating func forgetKnown(held: (String) -> Bool, now: Date) {
        for i in items.indices.reversed() where items[i].kind == .didNotKnow && held(items[i].detail ?? items[i].title) {
            close(i, now: now)
        }
    }

    /// Read at read time: reminders whose time has passed (from the hands' ledger and the clock, no timer), and,
    /// with a Mac paired, the approvals as fetched (`approvals` nil: not fetched now, approval items stay as they are).
    public mutating func sync(fired reminders: [HandsBooking], approvals: [Approval]?, now: Date,
                              held: ((String) -> Bool)? = nil) {
        if let held { forgetKnown(held: held, now: now) }
        let t = now.timeIntervalSince1970
        for b in reminders where b.kind == .reminder && b.fireAt <= t {
            add(NeedsYouItem(id: Self.reminderId(b), kind: .reminderFired, title: b.name ?? b.text, at: b.fireAt, source: b.id), now: now)
        }
        // An approval past its own expiry reads expired whether or not a fetch came.
        for i in items.indices where items[i].kind == .approval && items[i].state != .expired {
            if let e = items[i].expiresAt, e <= t { items[i].state = .expired }
        }
        if let approvals {
            let fetched = Dictionary(approvals.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            for i in items.indices.reversed() where items[i].kind == .approval && items[i].state != .expired {
                if let a = fetched[items[i].source] {
                    // a fresh fetch shows it still pending: Approve may be offered again
                    if items[i].state == .blocked { items[i].state = .open }
                    items[i].detail = NeedsYou.approvalDetail(a)
                } else if let e = items[i].expiresAt, e <= t + 1 {
                    items[i].state = .expired
                } else {
                    items.remove(at: i)  // decided elsewhere (the Mac, the other device): nothing waits
                }
            }
            for a in approvals {
                let expires = NeedsYou.time(a.expiresAt)
                let created = NeedsYou.time(a.createdAt) ?? t
                var item = NeedsYouItem(id: "approval:\(a.id)", kind: .approval, title: a.title,
                                        detail: NeedsYou.approvalDetail(a), at: created, source: a.id, expiresAt: expires)
                if let expires, expires <= t { item.state = .expired }
                add(item, now: now)
            }
        }
        prune(now: now)
    }

    // MARK: answering

    /// The person answered. Returns what the app does; the item leaves the list (an approval's decision stays
    /// listed until it lands: `landed`/`notLanded`). An answer the item does not offer does nothing.
    public mutating func answer(_ id: String, _ answer: NeedsYouAnswer, now: Date, timeZone: TimeZone) -> NeedsYouEffect {
        guard let i = items.firstIndex(where: { $0.id == id }), Self.alive(items[i], now: now) else { return .none }
        let item = items[i]
        guard item.answers.contains(answer) || (answer == .reopen && item.kind == .approval)
            || (answer == .openOnPhone && item.kind != .reminderFired) else { return .none }
        switch answer {
        case .done, .dismiss:
            close(i, now: now)
            return .none
        case .later(let l):
            close(i, now: now)
            return .rebook(source: item.source, at: NeedsYou.laterTime(l, now: now, timeZone: timeZone).timeIntervalSince1970)
        case .tryAgain:
            close(i, now: now)
            let asked = item.detail?.split(separator: "\n", maxSplits: 1).dropFirst().first.map(String.init) ?? item.title
            return .openChat(filled: asked)
        case .tellHer:
            close(i, now: now)
            return .openChatAsking(question: item.detail ?? item.title)
        case .approve, .deny:
            guard item.state == .open else { return .none }
            return .decide(approval: item.source, answer == .approve ? .approve : .deny)
        case .refresh:
            return .fetchApprovals
        case .openOnPhone, .reopen:
            return .none
        }
    }

    /// The decision for approval `source` reached its target: the item goes.
    public mutating func landed(approval source: String, now: Date) {
        if let i = items.firstIndex(where: { $0.kind == .approval && $0.source == source }) { close(i, now: now) }
    }

    /// The decision did not land (iPhone unreachable, Bridge away): the item stays, blocked, until a fresh fetch.
    public mutating func notLanded(approval source: String) {
        if let i = items.firstIndex(where: { $0.kind == .approval && $0.source == source && $0.state == .open }) {
            items[i].state = .blocked
        }
    }

    /// Delete All: nothing is left.
    public mutating func wipe() {
        items = []
        answered = [:]
    }

    /// The crisis screen flagged turn `turn` after its items were written (fable-review-app 66-1): they go with no
    /// trace, not even an answered id, so nothing kept says a message was flagged.
    public mutating func forget(turn: String) {
        items.removeAll { ($0.kind == .couldNot || $0.kind == .didNotKnow) && $0.source == turn }
    }

    private mutating func close(_ i: Int, now: Date) {
        answered[items[i].id] = now.timeIntervalSince1970
        items.remove(at: i)
    }

    private mutating func prune(now: Date) {
        let t = now.timeIntervalSince1970
        items.removeAll { !Self.alive($0, now: now) }
        answered = answered.filter { t - $0.value < NeedsYou.answeredKept }
    }
}

/// The store's file: one JSON file in the directory the caller gives (the iPhone's private files). Empty list: no
/// file at all, so Delete All leaves 0 items and 0 bytes.
public struct NeedsYouFile: Sendable {
    public static let name = "needs-you.json"
    public let url: URL

    public init(directory: URL) { url = directory.appendingPathComponent(Self.name) }

    public func read() -> NeedsYouList {
        guard let data = try? Data(contentsOf: url) else { return NeedsYouList() }
        return (try? JSONDecoder().decode(NeedsYouList.self, from: data)) ?? NeedsYouList()
    }

    public func write(_ list: NeedsYouList) {
        if list.items.isEmpty && list.answered.isEmpty { remove(); return }
        guard let data = try? JSONEncoder().encode(list) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: [.atomic])
    }

    public func remove() { try? FileManager.default.removeItem(at: url) }
}

// MARK: - didNotKnow

/// The only part that reads free text (D-422: precision first). Lists a turn only when ALL hold:
/// - her whole reply is one of her fixed honest lines (story care's "I don't know that about you yet. Tell me?" or
///   recall care's closed fallback lines), compared whole after straightening quotes and spaces: never the line
///   inside a longer answer;
/// - their words are a question (`isQuestion`, round 1b) and ask after their own life by the same closed rules that give that line (story care's
///   `asksHisLife`, recall care's `asks` and `asksWide`);
/// - the crisis screen did not flag the turn, and Delete All is not running.
public enum NeedsYouDidNotKnow {
    public static let honestLines: Set<String> = Set(([BrainRules.storyNotHis.0] + BrainRules.recallFallback.map(\.0)).map(norm))

    static func norm(_ s: String) -> String {
        s.replacingOccurrences(of: "’", with: "'").replacingOccurrences(of: "‘", with: "'")
            .split(whereSeparator: { $0.isWhitespace }).joined(separator: " ").lowercased()
    }

    public static func isHonestLine(_ reply: String) -> Bool { honestLines.contains(norm(reply)) }

    /// Round 2c (after the lead's his-life rounds 51-53 widened recall's tier 2): story care's `asksHisLife` and recall
    /// care's `asks` only. `asksWide` now opens for other people's lives ("my neighbour", "a story about my grandad"),
    /// which listed 3 of 60 on set 2; without it, measured once on a fifth stranger's set (D-450).
    public static func asksTheirLife(_ text: String) -> Bool {
        BrainStoryCare.asksHisLife(text) || BrainRecallCare.asks(text)
    }

    /// Round 1b (after the first stranger's set, D-450): their words are a question: a question mark, or a first word
    /// (after closed fillers) from a closed list of question openers. A statement ("I don't remember the name of my
    /// school.") is not listed, whatever she said.
    static let fillers: Set<String> = ["hey", "hi", "hiya", "so", "ok", "okay", "um", "umm", "uh", "erm", "er", "oh", "well",
                                       "and", "right", "hmm", "amika", "please", "quick", "one", "question", "sorry", "wait",
                                       "alright", "yo", "listen", "anyway", "actually", "random"]
    static let openers: Set<String> = ["what", "what's", "whats", "who", "who's", "whos", "where", "where's", "wheres",
                                       "when", "when's", "whens", "which", "how", "how's", "hows", "whose", "do", "does",
                                       "did", "can", "could", "would", "will", "is", "was", "are", "were", "remind", "tell",
                                       "have", "has", "any", "know", "remember"]

    public static func isQuestion(_ text: String) -> Bool {
        if text.contains("?") { return true }
        let words = norm(text).split(whereSeparator: { !($0.isLetter || $0 == "'") }).map(String.init)
        guard let first = words.first(where: { !fillers.contains($0) }) else { return false }
        return openers.contains(first)
    }

    public static func lists(said: String, reply: String, flagged: Bool, deleting: Bool) -> Bool {
        !flagged && !deleting && isHonestLine(reply) && isQuestion(said) && asksTheirLife(said)
    }
}

// MARK: - she came to know

/// Round 2 (the lead's note 2): did what they told her since answer their stored question? Recall's own `held` alone is
/// too wide here (it holds on the subject: "My sister is moving to Leeds" holds "What's my sister's name?"; measured on
/// a stranger's 20 lines: 0 of 10 near lines kept the item). So an item goes only when `held` holds AND their words
/// carry a value of the slot the question asks, by closed shapes (D-431), precision first (D-422): a row kept a little
/// longer is a smaller harm than a row dropped unanswered.
public enum NeedsYouAnswered {
    public enum Slot: String, Sendable { case name, place, time, number, other }

    static func re(_ p: String, _ i: Bool = true) -> NSRegularExpression {
        try! NSRegularExpression(pattern: p, options: i ? [.caseInsensitive] : [])
    }

    static let nameAsk = re(#"\b(?:name|names|called|surname|nickname|who)\b"#)
    static let placeAsk = re(#"\b(?:where|town|city|village|country|county|address|street|road|school|college|uni|university|hospital|office|work|job)\b"#)
    static let timeAsk = re(#"\b(?:when|date|birthday|anniversary|time|day|month|year|o'clock)\b"#)
    static let numberAsk = re(#"\b(?:how many|how much|how old|number|age|locker|flat|pin|code|size|room|house number)\b"#)

    // values, matched on their words since (case kept where a capital marks a name or a place)
    static let nameValue = [
        re(#"\b(?:called|named|name is|name's|nicknamed)\s+[A-Z][a-z'-]+"#, false),
        re(#"\b[A-Z][a-z'-]+,?\s+(?:is|was|'s)\s+(?:my|our)\s+\w+"#, false),
        re(#"\b(?:my|our)\s+\w+(?:\s+\w+)?,\s+[A-Z][a-z'-]+"#, false),
        re(#"\b(?:my|our)\s+\w+(?:'s|\s+is|\s+was)\s+(?:called\s+)?[A-Z][a-z'-]+\b(?!\s+(?:next|last|this))"#, false),
    ]
    static let placeValue = re(#"\b(?:in|at|from|on|near|to)\s+(?:the\s+)?(?!(?:Monday|Tuesday|Wednesday|Thursday|Friday|Saturday|Sunday|January|February|March|April|May|June|July|August|September|October|November|December|I)\b)[A-Z][a-z'-]+"#, false)
    static let timeValue = re(#"\b(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday|january|february|march|april|may|june|july|august|september|october|november|december|noon|midday|midnight|o'clock|half past|quarter (?:past|to)|\d{1,2}(?::\d{2})?\s*(?:am|pm|a\.m\.|p\.m\.)|\d{1,2}(?:st|nd|rd|th)|\d{1,2}:\d{2})\b"#)
    static let numberValue = re(#"\b(?:\d+|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen|twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety|hundred)\b"#)
    static let colours = re(#"\b(?:red|blue|green|yellow|black|white|grey|gray|pink|purple|orange|brown|navy|teal|cream|silver|gold|turquoise|maroon|beige)\b"#)
    static let colourAsk = re(#"\b(?:colou?r)\b"#)
    /// other: "my <a word of the question> ... is|'s|was|are <a word>" where that word is not a verb going on.
    static let busy = Set(["going", "moving", "getting", "having", "coming", "looking", "being", "not", "still", "always",
                           "never", "really", "so", "very", "off", "away", "out", "back", "doing", "feeling", "starting",
                           "a", "the", "in", "on", "at", "to", "up", "down", "over", "just", "also", "too", "quite"])

    static func found(_ r: NSRegularExpression, _ t: String) -> Bool {
        r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil
    }

    public static func slot(_ question: String) -> Slot {
        if found(nameAsk, question) { return .name }
        if found(timeAsk, question) { return .time }
        if found(numberAsk, question) { return .number }
        if found(placeAsk, question) { return .place }
        return .other
    }

    static func words(_ t: String) -> [String] {
        t.lowercased().replacingOccurrences(of: "’", with: "'").split(whereSeparator: { !($0.isLetter || $0.isNumber || $0 == "'") }).map(String.init)
    }

    /// Their words since carry a value of the question's slot (and not only words the question itself holds).
    public static func value(_ question: String, in later: [String]) -> Bool {
        let asked = Set(words(question))
        let said = later.joined(separator: " ").replacingOccurrences(of: "’", with: "'")
        func fresh(_ r: NSRegularExpression) -> Bool {
            r.matches(in: said, range: NSRange(said.startIndex..., in: said)).contains { m in
                let hit = (said as NSString).substring(with: m.range)
                return !Set(words(hit)).subtracting(asked).subtracting(["my", "our", "is", "was", "in", "at", "from", "on", "near", "to", "the", "called", "named"]).isEmpty
            }
        }
        switch slot(question) {
        case .name: return nameValue.contains { fresh($0) }
        case .place: return fresh(placeValue)
        case .time: return fresh(timeValue)
        case .number: return fresh(numberValue)
        case .other:
            if found(colourAsk, question) { return fresh(colours) }
            let keys = asked.filter { $0.count > 2 && !["what", "what's", "whats", "my", "our", "the", "was", "is", "are", "did", "does", "kind", "which", "type", "sort"].contains($0) }
            let w = words(said)
            for i in w.indices where keys.contains(w[i]) {
                for j in (i + 1)..<min(w.count, i + 5) where ["is", "was", "are", "were", "'s"].contains(w[j]) || w[j].hasSuffix("'s") {
                    if j + 1 < w.count, !busy.contains(w[j + 1]), !asked.contains(w[j + 1]) { return true }
                }
            }
            return false
        }
    }

    /// The item goes: recall holds it and their words carry a value of what it asks.
    public static func answered(_ question: String, said later: [String], context: String = "") -> Bool {
        BrainRecallCare.held(question, said: later, context: context) && value(question, in: later)
    }
}

// MARK: - the Watch

public enum NeedsYouWatch {
    /// What the Watch's list offers for an item, one line each.
    public static func answers(_ item: NeedsYouItem) -> [NeedsYouAnswer] {
        switch item.kind {
        case .reminderFired: [.done, .later(.inAnHour)]
        case .approval: item.state == .expired ? [.dismiss] : [.reopen]
        case .couldNot, .didNotKnow: [.dismiss, .openOnPhone]
        }
    }

    /// The Watch's approval card: a detail it had to cut offers no Approve, only Deny and Open on iPhone.
    public static func cardAnswers(detail: String) -> [NeedsYouAnswer] {
        detail.count > NeedsYou.watchDetailLimit ? [.deny, .openOnPhone] : [.approve, .deny]
    }
}

// MARK: - words on the lock screen

public enum NeedsYouLockScreen {
    /// The "Keep her words off the locked screen" setting's key: the one shared constant, so the two can never part.
    public static let keepOffKey = LockScreenWords.keepOffKey

    /// An item's text where it reaches a notification: their words only when the setting does not keep them off.
    public static func text(_ item: NeedsYouItem, keepOff: Bool) -> String {
        guard keepOff else { return item.title }
        return switch item.kind {
        case .reminderFired: "Reminder"
        case .couldNot: "Something Amika couldn't set"
        case .didNotKnow: "Something Amika didn't know"
        case .approval: "Something to approve"
        }
    }

    /// The complication shows a count only.
    public static func complication(count: Int) -> String { "\(count)" }
}

/// Home's one row: absent at 0.
public enum NeedsYouRow {
    public static func title(count: Int) -> String? {
        count > 0 ? "Needs you: \(count)" : nil
    }
}

import Foundation

// docs/briefs/float.md, the field report on build 51 ("she needs to be able to tell you what's going on"): the line at
// the bottom of her window. It is always there and says, in turn, what she is doing, a reminder or alarm due, new
// messages (how many and from whom, never their text), a low battery, the next thing in the day, today's habits, weather
// that changes a plan, and the first line of her last reply: enough to be useful with no Mac paired. The iPhone hands over facts it already has (AmikaPhone/Float/FloatFactsSource.swift); which of them show, in
// what words and for how long is decided here, tested on Linux. Every time is passed in (R-024).
//
// - In care nothing shows (R-2200): no line that could upset, and no hint that one is held back.
// - Locked, or previews hidden: that something waits, not what or from whom.
// - Each text goes through the crisis screen first (R-022); a flagged one shows its hidden wording or nothing.

/// What the window may talk about, read from the app now.
public struct FloatFacts: Sendable, Equatable {
    public enum Doing: Sendable, Equatable {
        case listening, thinking, talking, working, waitingForYou
        case replying(to: String)
    }

    /// A reminder, timer or alarm they set.
    public struct Due: Sendable, Equatable {
        public var id: String
        public var kind: HandsBooking.Kind
        /// What it is about, or empty.
        public var text: String
        public var at: Date
        public init(id: String, kind: HandsBooking.Kind, text: String, at: Date) {
            (self.id, self.kind, self.text, self.at) = (id, kind, text, at)
        }
    }

    /// A message that came since they left the app: who from, never its words.
    public struct Message: Sendable, Equatable {
        public var id: String
        public var sender: String
        public init(id: String, sender: String) { (self.id, self.sender) = (id, sender) }
    }

    /// Something in their day.
    public struct Next: Sendable, Equatable {
        public var title: String
        public var at: Date
        /// When they must leave for it, when that is known.
        public var leaveAt: Date?
        public init(title: String, at: Date, leaveAt: Date? = nil) { (self.title, self.at, self.leaveAt) = (title, at, leaveAt) }
    }

    /// Her last reply.
    public struct Said: Sendable, Equatable {
        public var text: String
        public var at: Date
        public init(text: String, at: Date) { (self.text, self.at) = (text, at) }
    }

    public var doing: Doing?
    public var due: [Due]
    public var messages: [Message]
    public var next: [Next]
    public var lastReply: Said?
    /// The battery (0...1) while it is unplugged; nil when charging or not known.
    public var battery: Double?
    /// Habits whose time today has come and that are not done yet. A missed day is never named (Habits).
    public var habits: [String] = []
    /// Today's weather in her own words, when it changes a plan (MorningDay.weather); nil when it does not.
    public var weather: String?
    /// Their calendar was read, and nothing more starts today.
    public var dayClear = false
    /// The phone is locked, or they hide notification previews: no names, no words.
    public var hidden: Bool

    public init(doing: Doing? = nil, due: [Due] = [], messages: [Message] = [], next: [Next] = [], lastReply: Said? = nil,
                hidden: Bool = false) {
        self.doing = doing
        self.due = due
        self.messages = messages
        self.next = next
        self.lastReply = lastReply
        self.hidden = hidden
    }

    /// What she is doing, from her pet state; nil when there is nothing to say (idle, asleep, a mood: a sad moment is
    /// never announced).
    public static func doing(_ state: PetState, replyingTo name: String?) -> Doing? {
        if let name { return .replying(to: name) }
        return switch state {
        case .listening: .listening
        case .thinking: .thinking
        case .talking: .talking
        case .working: .working
        case .waitingForYou: .waitingForYou
        case .idle, .happy, .sad, .sleeping, .listeningForWakeWord: nil
        }
    }
}

/// One thing the line can say.
public struct FloatStatusItem: Sendable, Equatable {
    public enum Kind: Int, Sendable, CaseIterable { case doing, due, messages, battery, next, habits, weather, lastReply, clear, here }
    public var kind: Kind
    /// The same thing under new words (a countdown) keeps its id: the words change in place.
    public var id: String
    public var text: String
    /// What about it can be news (a message's id, a reminder that just fell due): she reacts to ones not seen before.
    public var news: Set<String>
    /// What her voice may say when this arrives, where that is not made from `text`.
    public var aloud: String?

    public init(kind: Kind, id: String, text: String, news: Set<String> = [], aloud: String? = nil) {
        (self.kind, self.id, self.text, self.news, self.aloud) = (kind, id, text, news, aloud)
    }
}

public enum FloatStatus {
    /// A reminder is announced this long before, and stays this long after it fell due.
    public static let dueSoon: TimeInterval = 10 * 60
    public static let dueAfter: TimeInterval = 15 * 60
    /// How far ahead "the next thing" looks, and how old her last reply may be.
    public static let ahead: TimeInterval = 12 * 3600
    public static let replyKept: TimeInterval = 6 * 3600
    public static let wordsMax = 72
    /// Something in their day starts this soon: she looks up and says so.
    public static let startsSoon: TimeInterval = 10 * 60
    /// The battery is worth a word from here, and once more from here.
    public static let batteryLow = 0.20
    public static let batteryVeryLow = 0.10
    /// Weather for the day is said until this hour; that the day is clear, from this one.
    public static let weatherUntil = 18
    public static let clearFrom = 12
    public static let clear = "Nothing more on your calendar today."
    public static let nameMax = 24
    /// When there is nothing else: the line is never empty.
    public static let here = "I'm right here."

    /// The lines to show, in order; none in care. `flagged` is the crisis screen.
    public static func items(_ facts: FloatFacts, care: Bool, now: Date, calendar: Calendar,
                             flagged: (String) -> Bool) -> [FloatStatusItem] {
        guard !care else { return [] }
        /// Their words as the line may show them, or nil: hidden, empty or flagged.
        func words(_ text: String, max: Int = wordsMax) -> String? {
            guard !facts.hidden else { return nil }
            let line = NeedsYou.oneLine(text, limit: max)
            return line.isEmpty || flagged(text) ? nil : line
        }
        var out: [FloatStatusItem] = []
        if let doing = facts.doing {
            let text = switch doing {
            case .listening: "Listening…"
            case .thinking: "Thinking about your message…"
            case .talking: "Talking to you…"
            case .working: "Working on something for you…"
            case .waitingForYou: "Waiting for your OK."
            case .replying(let name): words(name, max: nameMax).map { "Replying to \($0)…" } ?? "Sending your reply…"
            }
            out.append(FloatStatusItem(kind: .doing, id: "doing", text: text))
        }
        for due in facts.due.filter({ $0.at.timeIntervalSince(now) <= dueSoon && now.timeIntervalSince($0.at) <= dueAfter })
            .sorted(by: { $0.at < $1.at }).prefix(3) {
            let rang = due.at <= now
            out.append(FloatStatusItem(kind: .due, id: "due-" + due.id, text: dueLine(due, words: words(due.text), now: now),
                                       news: rang ? ["rang-" + due.id] : []))
        }
        if let line = messageLine(facts.messages.map { words($0.sender, max: nameMax) }) {
            out.append(FloatStatusItem(kind: .messages, id: "messages", text: line, news: Set(facts.messages.map { "message-" + $0.id })))
        }
        if let level = facts.battery, level >= 0, level <= batteryLow {
            // Two steps, so it is news twice at most, not at every percent.
            out.append(FloatStatusItem(kind: .battery, id: "battery", text: "Battery at \(Int((level * 100).rounded()))%. Time to charge?",
                                       news: level <= batteryVeryLow ? ["battery-low", "battery-very-low"] : ["battery-low"]))
        }
        if let next = facts.next.filter({ $0.at > now && $0.at.timeIntervalSince(now) <= ahead }).min(by: { $0.at < $1.at }) {
            out.append(nextItem(next, words: words(next.title), now: now, calendar: calendar))
        }
        let habits = facts.habits.compactMap { words($0, max: 40) }
        if let first = habits.first {
            let more = habits.count - 1
            out.append(FloatStatusItem(kind: .habits, id: "habits", text: "Today: \(first)" + (more > 0 ? " +\(more)" : "")))
        }
        let hour = calendar.component(.hour, from: now)
        if let weather = facts.weather, hour < weatherUntil {
            out.append(FloatStatusItem(kind: .weather, id: "weather", text: weather))
        }
        if let said = facts.lastReply, now.timeIntervalSince(said.at) <= replyKept,
           !flagged(said.text),  // the whole reply is screened, not only the line shown
           let first = said.text.split(whereSeparator: \.isNewline).first(where: { !$0.allSatisfy(\.isWhitespace) }),
           let line = words(String(first)) {
            out.append(FloatStatusItem(kind: .lastReply, id: "reply", text: line))
        }
        // Not to a locked or shared screen: that they are free is theirs too.
        if facts.dayClear, !facts.hidden, hour >= clearFrom {
            out.append(FloatStatusItem(kind: .clear, id: "clear", text: clear))
        }
        if out.isEmpty { out.append(FloatStatusItem(kind: .here, id: "here", text: here)) }
        return out
    }

    static func minutes(_ seconds: TimeInterval) -> Int { max(1, Int((seconds / 60).rounded(.up))) }

    private static func dueLine(_ due: FloatFacts.Due, words: String?, now: Date) -> String {
        let name = switch due.kind {
        case .reminder: "Reminder"
        case .timer: "Timer"
        case .alarm: "Alarm"
        }
        let what = words.map { ": \($0)" } ?? ""
        guard due.at > now else { return due.kind == .reminder ? name + what : "\(name) done\(what)" }
        return "\(name) in \(minutes(due.at.timeIntervalSince(now))) min\(what)"
    }

    /// How many and from whom, never the text. `senders`: a name, or nil where it may not show.
    private static func messageLine(_ senders: [String?]) -> String? {
        guard !senders.isEmpty else { return nil }
        let count = senders.count == 1 ? "New message" : "\(senders.count) new messages"
        var names: [String] = []
        for case let name? in senders where !names.contains(name) { names.append(name) }
        guard !names.isEmpty, senders.allSatisfy({ $0 != nil }) else { return count }
        if names.count == 1 { return "\(count) from \(names[0])" }
        let rest = names.count - 2
        return "\(count): \(names[0]), \(names[1])" + (rest > 0 ? " +\(rest)" : "")
    }

    /// The next thing, news when it is time to leave for it or it starts soon. Said aloud only when no leave time is
    /// known (the leave nudge speaks for that one, FloatAttention) and only by its name.
    private static func nextItem(_ next: FloatFacts.Next, words: String?, now: Date, calendar: Calendar) -> FloatStatusItem {
        let line = "\(words ?? "Something") at \(MorningDay.time(next.at, calendar))"
        let key = "\(Int(next.at.timeIntervalSince1970))"
        func item(_ text: String, news: Set<String> = [], aloud: String? = nil) -> FloatStatusItem {
            FloatStatusItem(kind: .next, id: "next", text: text, news: news, aloud: aloud)
        }
        if let leave = next.leaveAt {
            let left = leave.timeIntervalSince(now)
            if left <= 0 { return item(line + " · time to leave", news: ["leave-" + key]) }
            return item(left <= 2 * 3600 ? line + " · leave in \(minutes(left)) min" : line)
        }
        let left = next.at.timeIntervalSince(now)
        guard left <= startsSoon else { return item(line) }
        let count = minutes(left)
        return item(line + " · in \(count) min", news: ["soon-" + key],
                    aloud: words.map { "\($0) is in \(count) minute\(count == 1 ? "" : "s")." })
    }
}

/// The line this frame: its words, the words it fades from, and whether something new just arrived.
public struct FloatStatusFrame: Sendable, Equatable {
    public var text: String
    public var from: String?
    /// 0...1: `text` fading in over `from`; 1 once settled.
    public var mix: Double

    public init(text: String, from: String? = nil, mix: Double = 1) { (self.text, self.from, self.mix) = (text, from, mix) }
}

/// Turns the items into one line at a time: each for a few seconds, a gentle fade between them. What she is doing now
/// takes the line for as long as it lasts; something new comes next, and she reacts to it.
public struct FloatTicker: Sendable, Equatable {
    public static let dwell: TimeInterval = 5
    public static let fade: TimeInterval = 0.5
    /// How long she reacts to something new: looks up at them, waves.
    public static let reaction: TimeInterval = 2.4

    private var shown: (id: String, text: String, since: TimeInterval)?
    private var from: String?
    /// The news already shown, or there when she came out; nil before the first look at the items.
    private var seen: Set<String>?
    /// When the last arrival took the line.
    public private(set) var arrivedAt: TimeInterval?
    /// The item that just arrived, until taken (`takeArrival`): for her voice.
    private var arrival: FloatStatusItem?

    public init() {}

    public static func == (a: FloatTicker, b: FloatTicker) -> Bool {
        a.shown?.id == b.shown?.id && a.shown?.text == b.shown?.text && a.shown?.since == b.shown?.since && a.from == b.from
            && a.seen == b.seen && a.arrivedAt == b.arrivedAt && a.arrival == b.arrival
    }

    /// The line at `t` (uptime). nil: no line (care, or no items); what she was reacting to is dropped with it.
    public mutating func frame(_ items: [FloatStatusItem], at t: TimeInterval) -> FloatStatusFrame? {
        guard !items.isEmpty else {
            shown = nil
            from = nil
            arrivedAt = nil
            arrival = nil
            return nil
        }
        if seen == nil { seen = Set(items.flatMap(\.news)) }
        let pick = choose(items, at: t)
        if let old = shown, old.id == pick.id {
            shown?.text = pick.text  // a countdown moves on in place
        } else {
            from = shown?.text
            shown = (pick.id, pick.text, t)
        }
        guard let now = shown else { return nil }
        let mix = min(1, max(0, (t - now.since) / Self.fade))
        if mix >= 1 { from = nil }
        return FloatStatusFrame(text: now.text, from: from, mix: from == nil ? 1 : mix)
    }

    private mutating func choose(_ items: [FloatStatusItem], at t: TimeInterval) -> FloatStatusItem {
        if items[0].kind == .doing { return items[0] }  // news waits until she is done, then takes the line
        if let new = items.first(where: { !$0.news.isSubset(of: seen ?? []) }) {
            seen?.formUnion(new.news)
            arrivedAt = t
            arrival = new
            // Already on this line (a second message): it starts its time again, without a fade.
            if shown?.id == new.id { shown?.since = t }
            return new
        }
        guard let now = shown, let i = items.firstIndex(where: { $0.id == now.id }) else { return items[0] }
        return t - now.since < Self.dwell ? items[i] : items[(i + 1) % items.count]
    }

    /// 0..<1 through her reaction to the last arrival, or nil.
    public func reacting(at t: TimeInterval) -> Double? {
        guard let arrivedAt, t >= arrivedAt, t - arrivedAt < Self.reaction else { return nil }
        return (t - arrivedAt) / Self.reaction
    }

    /// The thing that just arrived, once (what her voice may say through the gate).
    public mutating func takeArrival() -> FloatStatusItem? {
        defer { arrival = nil }
        return arrival
    }

    /// The window went away: next time what is there then is not news.
    public mutating func reset() { self = FloatTicker() }
}

/// The spoken side of the line. A reminder they set and a leave nudge speak by their own line (FloatAttention); new
/// messages and something about to start are hers to announce, unprompted: through the proactive gate (its budget, quiet hours, care, a snooze, a call).
public enum FloatSpoken {
    /// The gate's item for something that arrived, or nil: nothing to say aloud.
    public static func item(_ arrived: FloatStatusItem, now: Date) -> ProactiveItem? {
        // The topics hold no name: the ledger is kept.
        let topic: String, text: String
        switch arrived.kind {
        case .messages: (topic, text) = ("float-messages", spoken(arrived.text))
        case .next:
            guard let aloud = arrived.aloud else { return nil }
            (topic, text) = ("float-next", aloud)
        default: return nil
        }
        return ProactiveItem(id: "float-\(Int(now.timeIntervalSince1970))", kind: .floatUpdate, topic: topic, text: text,
                             at: now, recurring: true, need: .low)
    }

    /// "2 new messages: Alex, Sam +1" as she says it.
    static func spoken(_ line: String) -> String {
        var text = line.replacingOccurrences(of: ": ", with: " from ")
        if let plus = text.range(of: " +", options: .backwards) { text = text[..<plus.lowerBound] + " and others" }
        return "You have \(text.prefix(1).lowercased())\(text.dropFirst())."
            .replacingOccurrences(of: "You have new message", with: "You have a new message")
    }

    /// Whether her voice may sound in the window at all now (a bubble's line too): never in care, on a call or in the
    /// car, in quiet hours or while she is snoozed.
    public static func voiceMayPlay(on: Bool, care: Bool, presence: ProactivePresence, quiet: Bool, snoozedUntil: Date?,
                                    now: Date) -> Bool {
        on && !care && !presence.onCall && !presence.carPlay && !quiet && (snoozedUntil.map { now >= $0 } ?? true)
    }
}

/// The crisis screen's answers for the texts in the window, kept: the screen reads a text once, not at each refresh.
public struct FloatScreened: Sendable, Equatable {
    static let kept = 200
    public private(set) var answers: [String: Bool] = [:]

    public init() {}

    public mutating func flagged(_ text: String, _ screen: (String) -> Bool) -> Bool {
        if let known = answers[text] { return known }
        if answers.count >= Self.kept { answers = [:] }
        let answer = screen(text)
        answers[text] = answer
        return answer
    }
}
